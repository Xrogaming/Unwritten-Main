import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { validateGameData } from './validate_data.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');

test('Step 1, Arc 1 & Arc 2 game data schemas and cross-references validate cleanly', () => {
  const res = validateGameData();
  assert.equal(res.ok, true, res.errors.join('; '));
  assert.ok(res.counts.characters >= 1);
  assert.ok(res.counts.enemies >= 8);
  assert.ok(res.counts.areas >= 3);
  assert.ok(res.counts.quests >= 11);
  assert.ok(res.counts.dialogues >= 12);
  assert.ok(res.counts.skills >= 1);
});

test('Godot project.godot uses Mobile renderer, ETC2/ASTC compression, and Arc 1 main scene', () => {
  const proj = fs.readFileSync(path.join(ROOT, 'godot', 'project.godot'), 'utf8');
  assert.match(proj, /renderer\/rendering_method="mobile"/);
  assert.match(proj, /renderer\/rendering_method\.mobile="mobile"/);
  assert.match(proj, /textures\/vram_compression\/import_etc2_astc=true/);
  assert.match(proj, /run\/main_scene="res:\/\/scenes\/arc1\/gallowmere_arc1\.tscn"/);
});

test('Step 1, Arc 1 & Arc 2 scenes reference existing scripts and shaders only', () => {
  const sceneFiles = [
    path.join(ROOT, 'godot', 'scenes', 'benchmark', 'gallowmere_street_benchmark.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'arc1', 'gallowmere_arc1.tscn'),
    path.join(ROOT, 'godot', 'scenes', 'arc2', 'ducal_marches_arc2.tscn'),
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

test('100+ Genshin/ZZZ-style anime textures exist across all 7 texture categories', () => {
  const texRoot = path.join(ROOT, 'godot', 'assets', 'textures');
  const walkPngs = (dir) => {
    let out = [];
    for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, ent.name);
      if (ent.isDirectory()) out = out.concat(walkPngs(full));
      else if (ent.name.endsWith('.png')) out.push(full);
    }
    return out;
  };
  const allPngs = walkPngs(texRoot);
  assert.ok(allPngs.length >= 110, `Expected >= 110 anime textures, found ${allPngs.length}`);

  const expectedTextures = [
    'faces/rook_face.png',
    'faces/rook_face_fierce.png',
    'faces/rook_face_overburn.png',
    'faces/cassian_face.png',
    'faces/cassian_face_phase2.png',
    'faces/sable_face.png',
    'faces/harrow_face.png',
    'faces/inquisitor_face.png',
    'faces/lise_face.png',
    'faces/bram_face.png',
    'faces/face_shadow_sdf.png',
    'hair/hair_rook_black_gold.png',
    'hair/hair_rook_cinder_tip.png',
    'hair/hair_cassian_silver_blue.png',
    'hair/hair_sable_crimson_dark.png',
    'outfits/rook_coat_main.png',
    'outfits/rook_belt_tech_straps.png',
    'outfits/cassian_coat_navy_gold.png',
    'outfits/sable_jacket_street.png',
    'weapons/spade_blade_mourner.png',
    'weapons/estoc_blade_froststeel.png',
    'weapons/halberd_blade_harrow.png',
    'eyes_decals/unwritten_spade_sigil.png',
    'eyes_decals/house_harrow_crest.png',
    'world/cobble_albedo.png',
    'world/cottage_albedo.png',
    'world/cottage_stained_glass.png',
    'world/roof_slate_albedo.png',
    'world/gravestone_albedo.png',
    'world/gravestone_rune_glow.png',
    'world/shrine_marble_cracked.png',
    'world/banner_harrow_torn.png',
    'world/grass_stylized_blade.png',
    'world/marsh_mud_painted.png',
    'world/foliage_canopy.png',
    'world/tree_bark.png',
    'sky/sky_noon_sun.png',
    'sky/sky_rain.png',
    'sky/sky_candlelight.png',
    'vfx/gravefire_flipbook_4x4.png',
    'vfx/slash_arc_gold.png',
    'vfx/slash_arc_black_ember.png',
    'vfx/slash_arc_steel_blue.png',
    'vfx/impact_speedlines.png',
    'vfx/hit_flash_halftone.png',
    'vfx/parry_spark_star.png',
    'faces/isolde_face.png',
    'hair/hair_isolde_silver_lilac.png',
    'outfits/isolde_coat_silver_plum.png',
    'outfits/aldric_surcoat_ash.png',
    'world/tourney_arena_ground.png',
    'world/ducal_stone_wall.png',
    'world/tourney_banner_crimson.png',
    'sky/sky_dusk_tourney.png',
    'vfx/lockon_reticle_anime.png',
  ];
  for (const rel of expectedTextures) {
    assert.equal(fs.existsSync(path.join(texRoot, rel)), true, `Missing texture: ${rel}`);
  }
});
