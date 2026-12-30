import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { validateGameData } from './validate_data.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');

test('Step 1 & Arc 1 game data schemas and cross-references validate cleanly', () => {
  const res = validateGameData();
  assert.equal(res.ok, true, res.errors.join('; '));
  assert.ok(res.counts.characters >= 1);
  assert.ok(res.counts.enemies >= 4);
  assert.ok(res.counts.areas >= 2);
  assert.ok(res.counts.quests >= 6);
  assert.ok(res.counts.dialogues >= 7);
  assert.ok(res.counts.skills >= 1);
});

test('Godot project.godot uses Mobile renderer, ETC2/ASTC compression, and Arc 1 main scene', () => {
  const proj = fs.readFileSync(path.join(ROOT, 'godot', 'project.godot'), 'utf8');
  assert.match(proj, /renderer\/rendering_method="mobile"/);
  assert.match(proj, /renderer\/rendering_method\.mobile="mobile"/);
  assert.match(proj, /textures\/vram_compression\/import_etc2_astc=true/);
  assert.match(proj, /run\/main_scene="res:\/\/scenes\/arc1\/gallowmere_arc1\.tscn"/);
});

test('Step 1 & Arc 1 scenes reference existing scripts and shaders only', () => {
  const sceneFiles = [
    path.join(ROOT, 'godot', 'scenes', 'benchmark', 'gallowmere_street_benchmark.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'arc1', 'gallowmere_arc1.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'ui', 'touch_hud.tscn'),
  ];
  for (const scenePath of sceneFiles) {
    const tscn = fs.readFileSync(scenePath, 'utf8');
    const paths = [...tscn.matchAll(/path="res:\/\/([^"]+)"/g)].map((m) => m[1]);
    assert.ok(paths.length > 0, `No res:// refs in ${scenePath}`);
    for (const rel of paths) {
      assert.equal(fs.existsSync(path.join(ROOT, 'godot', rel)), true, `Missing referenced resource: ${rel} in ${scenePath}`);
    }
  }
});
