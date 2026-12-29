#!/usr/bin/env node
// Verilog / SystemVerilog formatter: stdin -> stdout. Arguments go to Verible.
//
//   1. Verible formats the file if it can parse it. Otherwise (syntax error,
//      Verible missing) a tolerant line-based indenter is used, so code that is
//      still being written can be formatted too.
//   2. Declarations are aligned here, because Verible never aligns lines that
//      declare several names (`logic a, b;`). Blank lines separate groups.
//   3. The `=` / `<=` of consecutive assignments are aligned the same way.
//
// Only whitespace may change: if the tokens differ, the input is returned as is.
// `// verilog_format: off` / `on` protects a region.
"use strict";
const fs = require("fs");
const { spawnSync } = require("child_process");

const INDENT = "  ";
const VERIBLE = "verible-verilog-format";
// Declarations are aligned below, so Verible must not pad them itself.
const VERIBLE_ARGS = [
  "--failsafe_success=false",
  "--port_declarations_alignment=flush-left",
  "--module_net_variable_alignment=flush-left",
  "--parameter_declaration_alignment=flush-left",
  "--formal_parameters_alignment=flush-left",
  "--struct_union_members_alignment=flush-left",
  "--class_member_variable_alignment=flush-left",
  "--assignment_statement_alignment=flush-left",
];

const words = (s) => new Set(s.trim().split(/\s+/));

// ── Lexical helpers ─────────────────────────────────────

const TOKEN = /"(?:\\[\s\S]|[^"\\])*"|\/\/[^\n]*|\/\*[\s\S]*?\*\/|\\\S+|[\w$`]+|\S/g;
const tokens = (s) => (s.match(TOKEN) || []).map((t) =>
  /^\/[/*]/.test(t) ? t.replace(/\s+/g, " ").trim() : t);

function sameCode(a, b) {
  const x = tokens(a), y = tokens(b);
  return x.length === y.length && x.every((t, i) => t === y[i]);
}

// Split text into lines: { raw, code, comment, frozen }.
// `code` has strings blanked (same length) and comments removed. `frozen` lines
// must be output untouched: block comments, multi-line macros, disabled regions.
function scan(text) {
  let inBlock = false, inMacro = false, off = false;
  return text.split("\n").map((raw) => {
    const startsInBlock = inBlock, startsInMacro = inMacro;
    let code = "", comment = "", i = 0;
    while (i < raw.length) {
      if (inBlock) {
        const end = raw.indexOf("*/", i);
        const stop = end < 0 ? raw.length : end + 2;
        code += " ".repeat(stop - i);
        inBlock = end < 0;
        i = stop;
      } else if (raw.startsWith("//", i)) {
        comment = raw.slice(i);
        break;
      } else if (raw.startsWith("/*", i)) {
        inBlock = true;
        code += "  ";
        i += 2;
      } else if (raw[i] === '"') {
        let j = i + 1;
        while (j < raw.length && raw[j] !== '"') j += raw[j] === "\\" ? 2 : 1;
        j = Math.min(j + 1, raw.length);
        code += '"' + "_".repeat(Math.max(0, j - i - 2)) + (j - i > 1 ? '"' : "");
        i = j;
      } else {
        code += raw[i++];
      }
    }
    const macroStart = /^\s*`define\b/.test(code);
    inMacro = (startsInMacro || macroStart) && /\\\s*$/.test(raw);
    const pragma = comment.match(/^\/\/\s*verilog_format:\s*(on|off)\b/);
    if (pragma) off = pragma[1] === "off";
    return {
      raw, code, comment,
      macro: startsInMacro || macroStart,
      frozen: startsInBlock || startsInMacro || off,
      hasBlock: startsInBlock || /\/\*/.test(raw.slice(0, raw.length - comment.length)),
    };
  });
}

// ── Tolerant indenter ───────────────────────────────────

const CLOSERS = {
  end: ["begin"], endmodule: ["module", "macromodule"], endpackage: ["package"],
  endinterface: ["interface"], endprogram: ["program"], endclass: ["class"],
  endfunction: ["function"], endtask: ["task"], endcase: ["case", "casez", "casex", "randcase"],
  endgenerate: ["generate"], endgroup: ["covergroup"], endproperty: ["property"],
  endsequence: ["sequence"], endclocking: ["clocking"], endchecker: ["checker"],
  endspecify: ["specify"], endprimitive: ["primitive"], endtable: ["table"],
  join: ["fork"], join_any: ["fork"], join_none: ["fork"],
};
const OPENERS = new Set(Object.values(CLOSERS).flat());
const NO_HEADER = words("begin generate fork specify table randcase");
const CASES = words("case casez casex");
// Design units and subprograms: an unmatched `end` never closes past these.
const UNITS = words("module macromodule package interface program class function task checker primitive");
const TOP = words("module macromodule package program");
// These cannot appear inside parentheses: seeing one at the start of a line
// means a bracket was left open above, so recover there.
const STATEMENT = new Set([
  ...words("always always_ff always_comb always_latch assign initial final localparam typedef begin if else"),
  ...Object.keys(CLOSERS), ...words("module package program generate"),
]);
const BRACKET = { ")": "(", "]": "[", "}": "{" };
const NOT_OPENING = {
  fork: words("disable wait"),
  class: words("typedef interface"),
  interface: words("virtual"),
  property: words("assert assume cover restrict expect"),
  sequence: words("cover"),
  clocking: words("default global"),
};

function indentTolerant(text) {
  const root = () => ({ kind: "file", indent: -1, hang: 0, open: false });
  let stack = [root()];
  const branches = [];
  const top = () => stack[stack.length - 1];
  const isBracket = (f) => "([{".includes(f.kind);
  const clone = () => stack.map((f) => ({ ...f }));

  // Index of the frame closed by `tok`, or -1.
  function match(tok) {
    if (BRACKET[tok]) return top().kind === BRACKET[tok] ? stack.length - 1 : -1;
    const kinds = CLOSERS[tok];
    for (let i = stack.length - 1; i > 0; i--) {
      if (kinds.includes(stack[i].kind)) return i;
      if (UNITS.has(stack[i].kind) && !UNITS.has(kinds[0])) return -1;
    }
    return -1;
  }

  const out = scan(text).map((line) => {
    const code = line.code.trim();
    const body = line.raw.trim();
    if (line.macro) return line.raw;
    if (!body) return line.frozen ? line.raw : "";

    // Conditional compilation: every branch starts from the same state.
    const directive = code.match(/^`(\w+)/);
    if (directive) {
      const d = directive[1];
      if (d === "ifdef" || d === "ifndef") branches.push(clone());
      if ((d === "else" || d === "elsif") && branches.length)
        stack = branches[branches.length - 1].map((f) => ({ ...f }));
      if (d === "endif") branches.pop();
      if (/^(ifn?def|else|elsif|endif|include|timescale|undef|default_nettype|resetall)$/.test(d))
        return line.frozen ? line.raw : body;
    }

    const toks = code.match(/\\\S+|`?[A-Za-z_][\w$]*|"[^"]*"|\d[\w']*|::|\S/g) || [];
    const first = toks[0];

    if (STATEMENT.has(first)) {
      // `if`/`else`/`begin` are only a sign of an error in ( and [; constraints use {.
      const soft = first === "if" || first === "else" || first === "begin";
      while (isBracket(top()) && !(soft && top().kind === "{")) {
        stack.pop();
        if (!isBracket(top())) { top().open = false; top().hang = 0; top().header = false; }
      }
    }
    if (TOP.has(first)) stack = [root()];

    // Indentation of this line
    const frame = top();
    if (toks.length && !isBracket(frame)) {
      // Put `else` under its `if`, even without begin/end
      const ifs = frame.ifs || [];
      if (first === "else" && ifs.length) {
        frame.hang = ifs[ifs.length - 1];
        frame.ifs = toks[1] === "if" ? ifs : ifs.slice(0, -1);
      } else if (first === "if") frame.ifs = frame.hang ? [...ifs, frame.hang] : [0];
      else if (!frame.hang && !CLOSERS[first]) frame.ifs = [];
    }
    const closed = first && (BRACKET[first] || CLOSERS[first]) ? match(first) : -1;
    let level;
    if (closed > 0) level = stack[closed].indent;
    else if (frame.header && /^#?\(/.test(code)) level = frame.indent;
    else {
      level = frame.indent + 1;
      if (!isBracket(frame) && !frame.header && first !== "begin") level += frame.hang;
      else if (first === "begin") level += Math.max(0, frame.hang - 1);
    }
    level = Math.max(0, level);

    // Update the state
    toks.forEach((t, i) => {
      const prev = toks[i - 1];
      if (prev === ":" && /^(begin|fork|end\w*|join\w*)$/.test(toks[i - 2] || "")) return;
      if (t === ":" && /^(begin|fork|end\w*|join\w*)$/.test(prev || "")) return;
      let f = top();
      if ("([{".includes(t)) {
        f.open = true;
        stack.push({ kind: t, indent: level, hang: 0, open: false });
      } else if (BRACKET[t]) {
        const m = match(t);
        if (m > 0) {
          stack.length = m;
          if (CASES.has(top().kind) && top().header) {
            Object.assign(top(), { header: false, open: false, hang: 0 });
          }
        }
      } else if (Object.hasOwn(CLOSERS, t)) {
        const m = match(t);
        if (m > 0) stack.length = m;
        Object.assign(top(), { open: false, hang: 0 });
      } else if (OPENERS.has(t) && prev !== "." && !isBracket(f) &&
                 !(NOT_OPENING[t] && NOT_OPENING[t].has(prev)) &&
                 !((t === "function" || t === "task") &&
                   toks.slice(0, i).some((x) => /^(extern|import|export|pure)$/.test(x)))) {
        Object.assign(f, { open: false, hang: 0 });
        stack.push({ kind: t, indent: level, hang: 0, open: false, header: !NO_HEADER.has(t) });
      } else if (t === ";") {
        if (isBracket(f)) return;
        if (f.header && f.importing) f.importing = false;
        else f.header = false;
        Object.assign(f, { open: false, hang: 0 });
      } else if (!(t === "inside" && CASES.has(f.kind))) {
        if (f.header && t === "import") f.importing = true;
        f.open = true;
      }
    });

    // Does the next line continue this statement?
    const f = top();
    if (toks.length && !isBracket(f) && !f.header && f.open) {
      if (first[0] === "`" && /^`\w+\s*(\(.*\))?$/.test(code)) {
        Object.assign(f, { open: false, hang: 0 }); // macro call without `;`
      } else if (/^(if|else|for|foreach|while|repeat|forever|always\w*|initial|final|@)/.test(code) &&
                 /(\)|\belse|\bforever|\binitial|\bfinal|\balways\w*|\*)$/.test(code)) {
        f.hang += 1;
      } else if (f.hang === 0) f.hang = 1;
    }
    return line.frozen ? line.raw : INDENT.repeat(level) + body;
  });
  return out.join("\n");
}

// ── Declaration aligner ─────────────────────────────────

const DIRECTIONS = words("input output inout ref");
const QUALIFIERS = words("const static automatic rand randc local protected var");
const NOT_A_TYPE = words(`
  alias always always_comb always_ff always_latch and assert assign assume begin bind break buf
  case casex casez class clocking constraint continue cover covergroup coverpoint cross deassign
  default defparam disable do else end endcase endfunction endmodule endtask export extends extern
  final for force foreach forever fork function generate global if iff import initial inside
  interface join join_any join_none modport module nand new nor not or package posedge negedge
  priority program property pure randcase release repeat return sequence solve super task this
  typedef unique unique0 virtual wait while with xor xnor`);

// Index just after the bracket group opening at `i`, or -1.
function skipBrackets(s, i) {
  let depth = 0;
  for (; i < s.length; i++) {
    if ("([{".includes(s[i])) depth++;
    else if (")]}".includes(s[i]) && --depth === 0) return i + 1;
  }
  return -1;
}

const squeeze = (s) => s.trim().replace(/\s+/g, " ");

// Parse a one-line declaration, or return null.
function parseDecl(line) {
  if (line.frozen || line.macro || line.hasBlock || !line.code.trim()) return null;
  const code = line.code.trimEnd();
  const lead = code.match(/^\s*/)[0];
  const src = line.raw;          // same offsets as code, with real strings
  let i = lead.length;
  const parts = [];              // { word, start } | { dims, start, end }
  for (;;) {
    while (code[i] === " " || code[i] === "\t") i++;
    if (code[i] === "[") {
      const end = skipBrackets(code, i);
      if (end < 0) return null;
      parts.push({ dims: true, start: i, end });
      i = end;
      continue;
    }
    const m = code.slice(i).match(/^[A-Za-z_][\w$]*(?:(?:::|\.)[A-Za-z_][\w$]*)*/);
    if (!m) break;
    let end = i + m[0].length;
    const param = code.slice(end).match(/^\s*#\s*\(/);
    if (param) {
      end = skipBrackets(code, end + param[0].length - 1);
      if (end < 0) return null;
    }
    parts.push({ word: m[0], start: i, end });
    i = end;
  }
  // The name is the last word; dimensions before it are packed.
  let n = parts.length - 1;
  while (n >= 0 && parts[n].dims) n--;
  if (n < 1 || parts[0].dims) return null;
  const head = parts.slice(0, n);
  if (head.some((p) => NOT_A_TYPE.has(p.word)) || NOT_A_TYPE.has(parts[n].word)) return null;
  if (parts[n].word.includes(".") || parts[n].word.includes("::")) return null;
  const firstDim = head.findIndex((p) => p.dims);
  if (firstDim >= 0 && head.slice(firstDim).some((p) => !p.dims)) return null;

  const after = code.slice(i);
  if (after && !/^[,;=)]/.test(after)) return null;
  if (/^[=!<>]=/.test(after)) return null;

  const first = parts[0].word;
  const kind = DIRECTIONS.has(first) ? "port"
    : first === "parameter" || first === "localparam" ? "param" : "signal";
  if (kind === "signal" && !after.endsWith(";")) return null;
  // More than one statement on the line
  if (kind !== "port" && /;.*;/.test(after)) return null;

  let t = 0;
  if (kind !== "signal") t = 1;
  else if (QUALIFIERS.has(first) && n > 1) while (t < n - 1 && QUALIFIERS.has(parts[t].word)) t++;
  const typeEnd = firstDim < 0 ? n : firstDim;
  if (kind === "signal" && t >= typeEnd) return null;
  const text = (from, to) =>
    from < to ? squeeze(src.slice(parts[from].start, parts[to - 1].end)) : "";

  let name = src.slice(parts[n].start, code.length).trim();
  let init = "";
  if (after.startsWith("=")) {
    // Align `=` only when it is the single initialiser of the line.
    let depth = 0, several = false;
    for (const c of after.replace(/[,;]$/, "")) {
      if ("([{".includes(c)) depth++;
      else if (")]}".includes(c)) depth--;
      else if (c === "," && depth === 0) several = true;
    }
    if (!several) {
      name = src.slice(parts[n].start, i).trim();
      init = "= " + src.slice(i + 1, code.length).trim();
    }
  }
  return {
    kind, lead,
    qual: text(0, t), type: text(t, typeEnd), dims: text(typeEnd, n),
    name, init, comment: line.comment.trim(),
  };
}

function render(group, out) {
  const decls = group.filter((g) => g.decl);
  const width = (key, list = decls) => Math.max(0, ...list.map((g) => g.decl[key].length));
  const w = {
    qual: width("qual"), type: width("type"), dims: width("dims"),
    name: width("name", decls.filter((g) => g.decl.init)),
  };
  const col = (s, n) => (n ? s.padEnd(n) + " " : "");
  for (const g of decls) {
    const d = g.decl;
    g.text = d.lead + col(d.qual, w.qual) + col(d.type, w.type) + col(d.dims, w.dims) +
      (d.init ? d.name.padEnd(w.name) + " " + d.init : d.name);
  }
  const nameCol = decls[0].decl.lead.length +
    ["qual", "type", "dims"].reduce((s, k) => s + (w[k] ? w[k] + 1 : 0), 0);
  for (const g of group) if (g.cont) g.text = " ".repeat(nameCol) + g.cont;
  const commented = group.filter((g) => g.text !== undefined && g.comment);
  const end = Math.max(0, ...commented.map((g) => g.text.length));
  for (const g of group) {
    if (g.text === undefined) continue;
    out[g.index] = g.comment ? g.text.padEnd(end) + "  " + g.comment : g.text;
  }
}

function alignDeclarations(text) {
  const lines = scan(text);
  const out = lines.map((l) => l.raw);
  let group = [], last = null;
  const flush = () => { if (last) render(group, out); group = []; last = null; };
  lines.forEach((line, index) => {
    const decl = parseDecl(line);
    if (decl) {
      if (last && (last.kind !== decl.kind || last.lead !== decl.lead)) flush();
      group.push({ index, decl, comment: decl.comment });
      last = decl;
    } else if (last && !line.frozen && !line.code.trim() && line.comment) {
      // A comment line does not end the group
    } else if (last && last.kind === "port" && !line.frozen && !line.hasBlock &&
               /^\s*[A-Za-z_][\w$]*\s*(\[[^\]]*\]\s*)*,?\s*$/.test(line.code) &&
               /,$/.test(lines[index - 1].code.trimEnd())) {
      // `input logic a,` / `b,`: put b under a
      group.push({ index, cont: line.code.trim(), comment: line.comment.trim() });
    } else {
      flush();
    }
  });
  flush();
  return out.join("\n");
}

// ── Assignment aligner ──────────────────────────────────

// Parse a line starting an assignment (`assign a = ...`, `a <= ...`), or return
// null. The right-hand side may continue on the next lines.
function parseAssign(line) {
  if (line.frozen || line.macro || line.hasBlock) return null;
  const code = line.code.trimEnd();
  const [lead, assign] = code.match(/^\s*(assign\s+)?/);
  // First `=` outside brackets
  let depth = 0, eq = lead.length;
  for (; eq < code.length; eq++) {
    const c = code[eq];
    if ("([{".includes(c)) depth++;
    else if (")]}".includes(c)) depth--;
    else if (c === "=" && depth === 0) break;
  }
  if (eq >= code.length || code[eq + 1] === "=") return null;
  const op = code.slice(lead.length, eq + 1).match(/(?:<<<|>>>|<<|>>|[-+*\/%&|^<])?=$/)[0];
  const lhs = line.raw.slice(lead.length, eq + 1 - op.length).trim();
  // A concatenation, or a single name with selects and members
  if (!/^(\{.*\}|[A-Za-z_`][\w$]*(\s*\[[^=]*\]|(\.|::)[A-Za-z_][\w$]*)*)$/.test(lhs)) return null;
  // More than one statement on the line
  if (/;.*\S/.test(code.slice(eq))) return null;
  return {
    kind: assign ? "assign" : "statement",
    lead: lead.match(/^\s*/)[0],
    head: assign ? "assign " + lhs : lhs,
    op, rhs: line.raw.slice(eq + 1, code.length).trim(),
    comment: line.comment.trim(),
  };
}

function alignAssignments(text) {
  const lines = scan(text);
  const out = lines.map((l) => l.raw);
  let group = [], depth = 0, starts = true;
  const flush = () => {
    if (group.length > 1) {
      const head = Math.max(...group.map((g) => g.head.length));
      const op = Math.max(...group.map((g) => g.op.length));
      for (const g of group)
        g.text = (g.lead + g.head.padEnd(head) + " " + g.op.padStart(op) + " " + g.rhs).trimEnd();
      const end = Math.max(...group.filter((g) => g.comment).map((g) => g.text.length));
      for (const g of group)
        out[g.index] = g.comment ? g.text.padEnd(end) + "  " + g.comment : g.text;
    }
    group = [];
  };
  lines.forEach((line, index) => {
    const code = line.code.trim();
    const a = starts && depth === 0 ? parseAssign(line) : null;
    if (a) {
      const last = group[group.length - 1];
      if (last && (last.kind !== a.kind || last.lead !== a.lead)) flush();
      group.push({ ...a, index });
    } else if (code || !line.comment || line.frozen) {
      flush();                 // a comment line does not end the group
    }
    if (!code) return;
    for (const c of code) {
      if ("([{".includes(c)) depth++;
      else if (")]}".includes(c)) depth = Math.max(0, depth - 1);
    }
    // Can the next line start a statement, or does it continue this one?
    starts = /[;:)}]$/.test(code) || /^`/.test(code) ||
      /\b(begin|fork|else|end\w*|join\w*|generate)(\s*:\s*\w+)?$/.test(code);
  });
  flush();
  return out.join("\n");
}

// Verible puts each port name on its own line. Join again the names that the
// user had written on one line (`input logic clk, rst_n,`).
function rejoinPorts(original, formatted) {
  const together = new Set();
  for (const l of scan(original)) {
    if (!/^\s*(input|output|inout|ref)\b/.test(l.code)) continue;
    const names = l.code.split(",").map((p) =>
      (p.match(/([A-Za-z_][\w$]*)\s*(\[[^\]]*\]\s*)*$/) || [])[1]);
    for (let i = 1; i < names.length; i++) together.add(names[i - 1] + "," + names[i]);
  }
  if (!together.size) return formatted;
  const out = [];
  let prev = null;     // last port name on the previous line
  for (const l of scan(formatted)) {
    const cont = l.code.match(/^\s*([A-Za-z_][\w$]*)\s*(\[[^\]]*\]\s*)*,?\s*$/);
    if (prev && cont && !l.frozen && !l.hasBlock && together.has(prev + "," + cont[1])) {
      out[out.length - 1] += " " + l.raw.trim();
    } else out.push(l.raw);
    const isPort = /^\s*(input|output|inout|ref)\b/.test(l.code) || (prev && cont);
    const m = l.code.match(/([A-Za-z_][\w$]*)\s*(\[[^\]]*\]\s*)*,\s*$/);
    prev = isPort && m && !l.comment && !l.frozen && !l.hasBlock ? m[1] : null;
  }
  return out.join("\n");
}

// ── Main ────────────────────────────────────────────────

function runVerible(input, args) {
  const r = spawnSync(VERIBLE, [...args, ...VERIBLE_ARGS, "-"], {
    input, encoding: "utf8", maxBuffer: 1 << 28, timeout: 10000,
  });
  if (r.status === 0 && (r.stdout || !input.trim())) return r.stdout;
  const why = r.error ? r.error.message : (r.stderr || "").split("\n")[0];
  process.stderr.write(`sv-beautify: Verible failed, indenting only: ${why}\n`);
  return null;
}

function format(input, args) {
  const parsed = runVerible(input, args);
  const base = parsed === null ? indentTolerant(input) : rejoinPorts(input, parsed);
  const result = alignAssignments(alignDeclarations(base));
  if (sameCode(input, result)) return result;
  process.stderr.write("sv-beautify: internal error, code would change; file left as is\n");
  return input;
}

const input = fs.readFileSync(0, "utf8").replace(/\r\n/g, "\n");
process.stdout.write(format(input, process.argv.slice(2)));
