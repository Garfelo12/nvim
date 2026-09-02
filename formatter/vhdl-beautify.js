#!/usr/bin/env node
import fs from "fs";
import {
    beautify,
    BeautifierSettings,
    NewLineSettings,
    signAlignSettings
} from "./formatter.js";

// Lecture du VHDL depuis stdin
const input = fs.readFileSync(0, "utf8");

// Lecture optionnelle d'un fichier settings.json
let userSettings = {};
try {
    userSettings = JSON.parse(fs.readFileSync("./settings.json", "utf8"));
} catch {}

// Construction des paramètres
const settings = new BeautifierSettings(
    userSettings.removeComments ?? false,
    userSettings.removeAsserts ?? false,
    false,
    new signAlignSettings(false, true, "local", []),
    userSettings.keywordCase ?? "lowercase",
    userSettings.typeNameCase ?? "lowercase",
    userSettings.indentation ?? "  ",
    new NewLineSettings(),
    "\n",
    true,
);

// Application du formatter
const output = beautify(input, settings);

// Sortie
process.stdout.write(output);

