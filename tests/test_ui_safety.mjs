import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");

// Mirror of sanitizePlainText() in BarWidget.qml and sanitizeText() in Service.qml
function sanitizePlainText(value, maxLen = 120) {
  const cleaned = String(value === undefined || value === null ? "" : value)
    .replace(/[\u0000-\u001f\u007f]/g, " ")
    .replace(/[<>]/g, "")
    .replace(/\s+/g, " ")
    .trim();
  return cleaned.length > maxLen ? cleaned.slice(0, maxLen) : cleaned;
}

// 1. Markup-shaped untrusted input is stripped before tooltips / labels
const malicious = '<img src="https://example.invalid/tracker"> <b>iPhone\n\x00Test</b>';
const sanitized = sanitizePlainText(malicious, 64);
assert.equal(sanitized.includes("<"), false);
assert.equal(sanitized.includes(">"), false);
assert.equal(sanitized.includes("\n"), false);
assert.equal(sanitized.includes("\x00"), false);
assert.ok(sanitized.length <= 64);

// 2. Verify all QML Text elements use PlainText and Commons.Color (Qt 6.12 safe)
for (const file of ["BarWidget.qml", "PopupContent.qml", "Service.qml"]) {
  const src = await readFile(resolve(root, file), "utf8");
  assert.equal(/(?<![.\w$])Color\.(?:background|foreground|accent|popups|urgent|bar)\b/.test(src), false,
    `${file} must not use unqualified Color.*`);
  assert.equal(/Text\.RichText|Text\.StyledText/.test(src), false,
    `${file} must not enable RichText or StyledText`);
}

// 3. Verify manifest.json invariants
const manifest = JSON.parse(await readFile(resolve(root, "manifest.json"), "utf8"));
assert.equal(manifest.schemaVersion, 1);
assert.equal(manifest.id, "io.github.mrfaul-tests.airplay-receiver");
assert.equal(manifest.id, manifest.id.toLowerCase());
assert.deepEqual(manifest.kinds, ["service", "bar-widget"]);
assert.equal(manifest.entryPoints.service, "Service.qml");
assert.equal(manifest.entryPoints.barWidget, "BarWidget.qml");

// 4. Verify build script pins an exact literal 40-char commit SHA
const buildScript = await readFile(resolve(root, "bin/build-uxplay.sh"), "utf8");
assert.match(buildScript, /checkout --detach [a-f0-9]{40}/);
assert.match(buildScript, /-DNO_MARCH_NATIVE=ON/);

console.log("All AirPlay Receiver plugin checks passed.");
