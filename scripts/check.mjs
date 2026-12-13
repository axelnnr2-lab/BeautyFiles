// Kontrola jakości przed publikacją: składnia skryptów, wymagane pliki, brak tajnych kluczy.
import { readFileSync, existsSync, writeFileSync, mkdtempSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';
import { tmpdir } from 'node:os';

const dir = process.argv[2] || 'app';
let ok = true;
const fail = m => { console.error('✗ ' + m); ok = false; };

for (const f of ['index.html', 'config.js', 'manifest.json', 'sw.js', 'vendor/supabase.js', 'assets/fur.webp', 'assets/icon-192.png', 'assets/icon-512.png'])
  if (!existsSync(join(dir, f))) fail('brak pliku ' + f);

const html = readFileSync(join(dir, 'index.html'), 'utf8');
const tmp = mkdtempSync(join(tmpdir(), 'bf-'));
[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].forEach((m, i) => {
  const f = join(tmp, `inline-${i}.js`);
  writeFileSync(f, m[1]);
  try { execFileSync(process.execPath, ['--check', f], { stdio: 'pipe' }); }
  catch (e) { fail(`błąd składni w skrypcie nr ${i + 1}:\n${e.stderr}`); }
});
for (const f of ['sw.js', 'config.js']) {
  try { execFileSync(process.execPath, ['--check', join(dir, f)], { stdio: 'pipe' }); }
  catch (e) { fail(`błąd składni w ${f}:\n${e.stderr}`); }
}
try { JSON.parse(readFileSync(join(dir, 'manifest.json'), 'utf8')); } catch { fail('manifest.json nie jest poprawnym JSON'); }

// klucz service_role nigdy nie może trafić do aplikacji
const cfg = readFileSync(join(dir, 'config.js'), 'utf8');
for (const part of cfg.match(/eyJ[\w-]+\.([\w-]+)\./g) || []) {
  try { if (JSON.parse(Buffer.from(part.split('.')[1], 'base64url')).role === 'service_role') fail('config.js zawiera klucz service_role!'); } catch {}
}
if (/sb_secret_/.test(cfg)) fail('config.js zawiera tajny klucz Supabase (sb_secret_)!');

if (!ok) process.exit(1);
console.log('✓ Kontrola przeszła pomyślnie');
