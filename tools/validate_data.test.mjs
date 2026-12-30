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

test('Full 5-Arc game data schemas validate cleanly with measured time fields only', () => {
  const res = validateGameData();
  assert.equal(res.ok, true, res.errors.join('; '));
  assert.ok(res.counts.characters >= 1);
  assert.ok(res.counts.enemies >= 19);
  assert.ok(res.counts.areas >= 6);
  assert.ok(res.counts.quests >= 26);
  assert.ok(res.counts.dialogues >= 26);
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
    path.join(ROOT, 'godot', 'scenes', 'arc3', 'vaunt_capital_arc3.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'arc4', 'shattered_register_arc4.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'arc5', 'eclipse_spire_arc5.tscn'),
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
  assert.equal(hudTscn.includes('name="EndingOverlay"'), true, 'Ending overlay must exist');
  assert.equal(hudTscn.includes('name="ConfirmDialog"'), true, 'Confirmation dialog must exist');
  assert.equal(hudTscn.includes('process_mode = 3'), true, 'TouchHUD must keep processing while paused');
  assert.match(hudGd, /_button_touch_ids/);
  assert.match(hudGd, /get_tree\(\)\.paused\s*=\s*true/);
  assert.match(hudGd, /gravefire_3/);
  assert.match(hudGd, /enemy_box\.visible\s*=\s*false/);
  assert.match(hudGd, /func show_ending_screen\(/);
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
      path.join(ROOT, 'godot', 'scenes', 'arc3', 'vaunt_capital_arc3.tscn'),
      path.join(ROOT, 'godot', 'scenes', 'arc4', 'shattered_register_arc4.tscn'),
      path.join(ROOT, 'godot', 'scenes', 'arc5', 'eclipse_spire_arc5.tscn'),
      path.join(ROOT, 'godot', 'scripts', 'arc1', 'gallowmere_arc1_main.gd'),
      path.join(ROOT, 'godot', 'scripts', 'arc2', 'ducal_marches_arc2_main.gd'),
      path.join(ROOT, 'godot', 'scripts', 'arc3', 'vaunt_capital_arc3_main.gd'),
      path.join(ROOT, 'godot', 'scripts', 'arc4', 'shattered_register_arc4_main.gd'),
      path.join(ROOT, 'godot', 'scripts', 'arc5', 'eclipse_spire_arc5_main.gd'),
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
  assert.match(gameStateGd, /func enter_arc3_preserving_progress\(save_path: String = SAVE_SLOT_DEFAULT\)/);
  assert.match(gameStateGd, /func enter_arc4_preserving_progress\(save_path: String = SAVE_SLOT_DEFAULT\)/);
  assert.match(gameStateGd, /func enter_arc5_preserving_progress\(save_path: String = SAVE_SLOT_DEFAULT\)/);
  assert.match(gameStateGd, /func restart_arc2_chapter\(save_path: String = SAVE_SLOT_DEFAULT\)/);
  assert.match(gameStateGd, /func complete_game_with_ending\(/);
  assert.match(hudGd, /hint_v != null/);
  assert.match(wf, /--quit-after 180/);
});

test('Arc 5 Crown choice provides 3 distinct endings', () => {
  const dlg = JSON.parse(fs.readFileSync(path.join(ROOT, 'godot', 'data', 'dialogue', 'arc5_crown_choice.json'), 'utf8'));
  const endingIds = (dlg.choices ?? []).map((c) => c.ending_id).filter(Boolean);
  assert.deepEqual(endingIds, ['unwritten_dawn', 'gravediggers_crown', 'autumn_candle']);
});

function parseTscnNodeTree(scenePath) {
  const text = fs.readFileSync(scenePath, 'utf8');
  const extMap = new Map();
  for (const m of text.matchAll(/^\[ext_resource\s+([^\]]+)\]/gm)) {
    const idM = m[1].match(/id="([^"]+)"/);
    const pathM = m[1].match(/path="res:\/\/([^"]+)"/);
    if (idM && pathM) extMap.set(idM[1], pathM[1]);
  }
  const nodes = new Map();
  for (const m of text.matchAll(/^\[node\s+([^\]]+)\]/gm)) {
    const nameM = m[1].match(/name="([^"]+)"/);
    const parentM = m[1].match(/parent="([^"]*)"/);
    const instM = m[1].match(/instance=ExtResource\("([^"]+)"\)/);
    if (!nameM) continue;
    const key = !parentM ? '' : (parentM[1] === '.' ? nameM[1] : `${parentM[1]}/${nameM[1]}`);
    nodes.set(key, instM ? instM[1] : null);
  }
  const expanded = new Set(nodes.keys());
  for (const [nodePath, instId] of nodes.entries()) {
    if (!instId || !extMap.has(instId)) continue;
    const subRel = extMap.get(instId);
    if (!subRel.endsWith('.tscn')) continue;
    const subTree = parseTscnNodeTree(path.join(ROOT, 'godot', subRel));
    for (const sp of subTree) {
      if (sp) expanded.add(nodePath ? `${nodePath}/${sp}` : sp);
    }
  }
  return expanded;
}

test('Smoke runner get_node_or_null paths match actual .tscn node trees', () => {
  const smokeGd = fs.readFileSync(path.join(ROOT, 'godot', 'tools', 'smoke_runner.gd'), 'utf8');
  const varToScene = {
    title_inst: path.join(ROOT, 'godot', 'scenes', 'ui', 'title_screen.tscn'),
    arc1_inst: path.join(ROOT, 'godot', 'scenes', 'arc1', 'gallowmere_arc1.tscn'),
    arc2_inst: path.join(ROOT, 'godot', 'scenes', 'arc2', 'ducal_marches_arc2.tscn'),
    arc3_inst: path.join(ROOT, 'godot', 'scenes', 'arc3', 'vaunt_capital_arc3.tscn'),
    arc4_inst: path.join(ROOT, 'godot', 'scenes', 'arc4', 'shattered_register_arc4.tscn'),
    arc5_inst: path.join(ROOT, 'godot', 'scenes', 'arc5', 'eclipse_spire_arc5.tscn'),
    hud: path.join(ROOT, 'godot', 'scenes', 'ui', 'touch_hud.tscn'),
    hud2: path.join(ROOT, 'godot', 'scenes', 'ui', 'touch_hud.tscn'),
    hud3: path.join(ROOT, 'godot', 'scenes', 'ui', 'touch_hud.tscn'),
    hud5: path.join(ROOT, 'godot', 'scenes', 'ui', 'touch_hud.tscn'),
  };
  const expectedMissing = new Set(['Enemies/SerAldric', 'Enemies/LadyIsoldeVael']);
  const treeCache = new Map();
  for (const [k, sc] of Object.entries(varToScene)) {
    treeCache.set(k, parseTscnNodeTree(sc));
  }
  const missing = [];
  for (const m of smokeGd.matchAll(/(\w+)\.get_node_or_null\("([^"]+)"\)/g)) {
    const [, varName, nodePath] = m;
    assert.ok(treeCache.has(varName), `Unmapped smoke_runner var: ${varName}`);
    if (expectedMissing.has(nodePath)) continue;
    if (!treeCache.get(varName).has(nodePath)) {
      missing.push(`${varName}.get_node_or_null("${nodePath}")`);
    }
  }
  assert.deepEqual(missing, [], `Missing scene nodes referenced by smoke_runner.gd: ${missing.join(', ')}`);
});


