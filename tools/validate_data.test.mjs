import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { validateGameData } from './validate_data.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');

function walkFiles(dir, extFilter) {
  let out = [];
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, ent.name);
    if (ent.isDirectory()) out = out.concat(walkFiles(full, extFilter));
    else if (!extFilter || extFilter.some((e) => ent.name.endsWith(e))) out.push(full);
  }
  return out;
}

test('Arc 1 & Arc 2 game data schemas validate cleanly with measured time fields only', () => {
  const res = validateGameData();
  assert.equal(res.ok, true, res.errors.join('; '));
  assert.ok(res.counts.characters >= 1);
  assert.ok(res.counts.enemies >= 8);
  assert.ok(res.counts.areas >= 3);
  assert.ok(res.counts.quests >= 11);
  assert.ok(res.counts.dialogues >= 12);
  assert.ok(res.counts.skills >= 1);
});

test('Godot project.godot uses Mobile renderer, ETC2/ASTC, Title Screen, and AudioManager autoload', () => {
  const proj = fs.readFileSync(path.join(ROOT, 'godot', 'project.godot'), 'utf8');
  assert.match(proj, /renderer\/rendering_method="mobile"/);
  assert.match(proj, /renderer\/rendering_method\.mobile="mobile"/);
  assert.match(proj, /textures\/vram_compression\/import_etc2_astc=true/);
  assert.match(proj, /run\/main_scene="res:\/\/scenes\/ui\/title_screen\.tscn"/);
  assert.match(proj, /AudioManager="\*res:\/\/scripts\/core\/audio_manager\.gd"/);
});

test('All active scenes reference existing scripts, scenes, and shaders only', () => {
  const sceneFiles = [
    path.join(ROOT, 'godot', 'scenes', 'ui', 'title_screen.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'ui', 'touch_hud.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'benchmark', 'gallowmere_street_benchmark.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'arc1', 'gallowmere_arc1.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'arc2', 'ducal_marches_arc2.tscn'),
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

test('Blocker 1 & UI fixes: multi-finger touch tracking, paused Journal, no LightingButton, Hollow Bell button', () => {
  const hudTscn = fs.readFileSync(path.join(ROOT, 'godot', 'scenes', 'ui', 'touch_hud.tscn'), 'utf8');
  const hudGd = fs.readFileSync(path.join(ROOT, 'godot', 'scripts', 'ui', 'touch_hud.gd'), 'utf8');

  assert.equal(hudTscn.includes('LightingButton'), false, 'LightingButton must be removed');
  assert.equal(hudTscn.includes('name="BellBtn"'), true, 'Hollow Bell button must exist');
  assert.equal(hudTscn.includes('name="DefeatOverlay"'), true, 'Defeat overlay must exist');
  assert.equal(hudTscn.includes('name="ConfirmDialog"'), true, 'Confirmation dialog must exist');
  assert.equal(hudTscn.includes('process_mode = 3'), true, 'TouchHUD must keep processing while paused');
  assert.match(hudGd, /_button_touch_ids/);
  assert.match(hudGd, /get_tree\(\)\.paused\s*=\s*true/);
  assert.match(hudGd, /gravefire_3/);
  assert.match(hudGd, /enemy_box\.visible\s*=\s*false/);
});

test('Blocker 4: CI workflow prefers permanent signing secrets, warns on temporary fallback, and raises version/code every build', () => {
  const wf = fs.readFileSync(path.join(ROOT, '.github', 'workflows', 'android_release.yml'), 'utf8');
  assert.match(wf, /ANDROID_KEYSTORE_BASE64/);
  assert.match(wf, /::warning::Signing secrets missing/);
  assert.match(wf, /keytool -genkeypair/);
  assert.match(wf, /::add-mask::/);
  assert.match(wf, /RESOLVED_KEYSTORE_PASSWORD/);
  assert.match(wf, /version\/code=/);
  assert.match(wf, /github\.run_number/);
});

test('Story fidelity (Items 9-12): no House Vael, no Ser Aldric, no invented Thomas line, Cassian Tourney Final, magic lock', () => {
  const files = walkFiles(path.join(ROOT, 'godot', 'data'), ['.json'])
    .concat([
      path.join(ROOT, 'godot', 'scenes', 'arc1', 'gallowmere_arc1.tscn'),
      path.join(ROOT, 'godot', 'scenes', 'arc2', 'ducal_marches_arc2.tscn'),
      path.join(ROOT, 'godot', 'scripts', 'arc1', 'gallowmere_arc1_main.gd'),
      path.join(ROOT, 'godot', 'scripts', 'arc2', 'ducal_marches_arc2_main.gd'),
    ]);

  for (const fp of files) {
    const text = fs.readFileSync(fp, 'utf8');
    assert.equal(text.includes('House Vael'), false, `Found invented House Vael in ${fp}`);
    assert.equal(text.includes('boss_isolde_vael'), false, `Found deleted boss_isolde_vael in ${fp}`);
    assert.equal(text.includes('Ser Aldric'), false, `Found ambiguous Ser Aldric in ${fp}`);
    assert.equal(text.includes("Never mind the Register. You're mine now, boy"), false, `Found cut line in ${fp}`);
  }

  const arc1Scene = fs.readFileSync(path.join(ROOT, 'godot', 'scenes', 'arc1', 'gallowmere_arc1.tscn'), 'utf8');
  assert.match(arc1Scene, /interact_id = "npc_father"[\s\S]{0,120}npc_archetype = "thomas"/);
  assert.match(arc1Scene, /enemy_path = NodePath\(""\)/);

  const arc2Scene = fs.readFileSync(path.join(ROOT, 'godot', 'scenes', 'arc2', 'ducal_marches_arc2.tscn'), 'utf8');
  assert.match(arc2Scene, /enemy_id = "boss_cassian_tourney"/);
  assert.match(arc2Scene, /prompt_label = "TALK: Princess Isolde"/);
  assert.match(arc2Scene, /prompt_label = "TALK: Ser Garrick"/);
  assert.match(arc2Scene, /enemy_path = NodePath\(""\)/);

  const rookJson = JSON.parse(fs.readFileSync(path.join(ROOT, 'godot', 'data', 'characters', 'rook.json'), 'utf8'));
  assert.equal(rookJson.stances.cinder.requires_magic, true);
  assert.equal(rookJson.gravefire_skills.some((s) => s.id === 'hollow_bell'), true);
});

test('100+ anime textures exist across all 7 texture categories', () => {
  const texRoot = path.join(ROOT, 'godot', 'assets', 'textures');
  const allPngs = walkFiles(texRoot, ['.png']);
  assert.ok(allPngs.length >= 110, `Expected >= 110 anime textures, found ${allPngs.length}`);
});

test('Smoke runner isolates save slot, checks default save cleanliness, and unpauses via retry', () => {
  const smokeGd = fs.readFileSync(path.join(ROOT, 'godot', 'tools', 'smoke_runner.gd'), 'utf8');
  const gameStateGd = fs.readFileSync(path.join(ROOT, 'godot', 'scripts', 'core', 'game_state.gd'), 'utf8');
  const hudGd = fs.readFileSync(path.join(ROOT, 'godot', 'scripts', 'ui', 'touch_hud.gd'), 'utf8');
  const wf = fs.readFileSync(path.join(ROOT, '.github', 'workflows', 'android_release.yml'), 'utf8');

  assert.equal(smokeGd.includes('enter_arc2_preserving_progress()'), false, 'smoke_runner.gd must pass SMOKE_SAVE_PATH to enter_arc2_preserving_progress');
  assert.match(smokeGd, /not FileAccess\.file_exists\(GameState\.SAVE_SLOT_DEFAULT\)/);
  assert.match(smokeGd, /hud\._on_retry_pressed\(\)/);
  assert.match(smokeGd, /get_tree\(\)\.paused == true/);
  assert.match(smokeGd, /get_tree\(\)\.paused == false/);
  assert.match(gameStateGd, /func enter_arc2_preserving_progress\(save_path: String = SAVE_SLOT_DEFAULT\)/);
  assert.match(gameStateGd, /func restart_arc2_chapter\(save_path: String = SAVE_SLOT_DEFAULT\)/);
  assert.match(hudGd, /hint_v != null/);
  assert.match(wf, /--quit-after 180/);
});

