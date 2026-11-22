#!/usr/bin/env bash
# Lists missing keys per language compared to EN (the source) in Resources/lang/*.json.
#   scripts/i18n.sh            -> report for all languages (exit 1 when something is missing)
#   scripts/i18n.sh new de     -> creates de.json with all EN keys, empty ("")
#   scripts/i18n.sh fill nl    -> adds only the missing keys, empty, to nl.json (in EN order)
# Empty values fall back to EN in the app. Uses JavaScript for Automation, built into macOS.
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-report}" in
  report|new|fill) ;;
  *) echo "Usage: $0 [report|new <lang>|fill <lang>]"; exit 2 ;;
esac
[[ "${1:-report}" == report ]] || [[ -n "${2:-}" ]] || { echo "Language code missing, e.g. $0 $1 de" >&2; exit 2; }

exec osascript -l JavaScript - "${1:-report}" "${2:-}" Resources/lang <<'JS'
ObjC.import('Foundation');
ObjC.import('stdlib');

function read(path) {
  const s = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
  if (s.isNil()) throw new Error('Cannot read ' + path);
  return JSON.parse(s.js);
}
function write(path, obj) {
  $(JSON.stringify(obj, null, 2) + '\n').writeToFileAtomicallyEncodingError(path, true, $.NSUTF8StringEncoding, null);
}
function files(dir) {
  return ObjC.unwrap($.NSFileManager.defaultManager.contentsOfDirectoryAtPathError(dir, null))
    .map(f => ObjC.unwrap(f)).filter(f => f.endsWith('.json')).sort();
}

function run([cmd, lang, dir]) {
  const source = read(dir + '/en.json');
  const keys = Object.keys(source);
  const path = dir + '/' + lang + '.json';
  const fm = $.NSFileManager.defaultManager;

  if (cmd === 'new') {
    if (fm.fileExistsAtPath(path)) return path + ' already exists';
    const empty = {};
    keys.forEach(k => empty[k] = '');
    write(path, empty);
    return 'Created: ' + path + ' (' + keys.length + ' empty keys)';
  }
  if (cmd === 'fill') {
    if (!fm.fileExistsAtPath(path)) return path + ' does not exist; use: new ' + lang;
    const table = read(path), filled = {};
    let added = 0;
    keys.forEach(k => { if (k in table) filled[k] = table[k]; else { filled[k] = ''; added++; } });
    Object.keys(table).forEach(k => { if (!(k in filled)) filled[k] = table[k]; });  // keep extras visible
    write(path, filled);
    return added + ' missing keys added empty to ' + path;
  }

  let out = [], complete = true;
  for (const file of files(dir)) {
    const code = file.replace(/\.json$/, '');
    if (code === 'en') continue;
    const table = read(dir + '/' + file);
    const missing = keys.filter(k => !(k in table));
    const empty = keys.filter(k => k in table && String(table[k]).trim() === '');
    const extra = Object.keys(table).filter(k => !(k in source));
    // A translation must keep every {placeholder} of the EN text, and add none.
    const holders = s => (String(s).match(/\{[A-Za-z]+\}/g) || []).sort().join(' ');
    const placeholders = keys.filter(k => k in table && String(table[k]).trim() !== '' && holders(table[k]) !== holders(source[k]));
    if (!missing.length && !empty.length && !extra.length && !placeholders.length) { out.push('[' + code + '] complete'); continue; }
    complete = false;
    if (missing.length) out.push('[' + code + '] missing:\n' + missing.map(k => '  - ' + k).join('\n'));
    if (empty.length) out.push('[' + code + '] empty (falls back to EN):\n' + empty.map(k => '  - ' + k).join('\n'));
    if (extra.length) out.push('[' + code + '] not in EN:\n' + extra.map(k => '  - ' + k).join('\n'));
    if (placeholders.length) out.push('[' + code + '] placeholders differ from EN:\n' + placeholders.map(k => '  - ' + k + ' (EN: ' + (holders(source[k]) || 'none') + ')').join('\n'));
  }
  if (!complete) { console.log(out.join('\n')); $.exit(1); }
  return out.join('\n');
}
JS
