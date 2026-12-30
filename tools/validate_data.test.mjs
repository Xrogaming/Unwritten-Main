import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { validateGameData } from './validate_data.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');

test('Step 1 game data schemas and cross-references validate cleanly', () => {
  const res = validateGameData();
  assert.equal(res.ok, true, res.errors.join('; '));
  assert.ok(res.counts.characters >= 1);
  assert.ok(res.counts.enemies >= 1);
  assert.ok(res.counts.areas >= 1);
  assert.ok(res.counts.quests >= 1);
  assert.ok(res.counts.dialogues >= 1);
});

test('Godot project.godot uses Mobile renderer and ETC2/ASTC compression', () => {
  const proj = fs.readFileSync(path.join(ROOT, 'godot', 'project.godot'), 'utf8');
  assert.match(proj, /renderer\/rendering_method="mobile"/);
  assert.match(proj, /renderer\/rendering_method\.mobile="mobile"/);
  assert.match(proj, /textures\/vram_compression\/import_etc2_astc=true/);
});

test('Step 1 scene references existing scripts and shaders only', () => {
  const tscn = fs.readFileSync(
    path.join(ROOT, 'godot', 'scenes', 'benchmark', 'gallowmere_street_benchmark.tscn'),
    'utf8'
  );
  const paths = [...tscn.matchAll(/path="res:\/\/([^"]+)"/g)].map((m) => m[1]);
  assert.ok(paths.length > 0);
  for (const rel of paths) {
    assert.equal(fs.existsSync(path.join(ROOT, 'godot', rel)), true, `Missing referenced resource: ${rel}`);
  }
});
