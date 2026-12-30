import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const GODOT_DIR = path.resolve(__dirname, '..', 'godot');

function readJson(filePath) {
  const raw = fs.readFileSync(filePath, 'utf8');
  return JSON.parse(raw);
}

function loadCategory(category) {
  const dir = path.join(GODOT_DIR, 'data', category);
  if (!fs.existsSync(dir)) {
    throw new Error(`Missing data directory: ${dir}`);
  }
  const map = new Map();
  for (const file of fs.readdirSync(dir)) {
    if (!file.endsWith('.json')) continue;
    const full = path.join(dir, file);
    const data = readJson(full);
    if (!data || typeof data.id !== 'string' || !data.id.trim()) {
      throw new Error(`Missing string 'id' in ${full}`);
    }
    if (map.has(data.id)) {
      throw new Error(`Duplicate id '${data.id}' in ${full}`);
    }
    map.set(data.id, { file: full, data });
  }
  return map;
}

function resExists(resPath) {
  if (typeof resPath !== 'string' || !resPath.startsWith('res://')) return false;
  const rel = resPath.slice('res://'.length);
  return fs.existsSync(path.join(GODOT_DIR, rel));
}

export function validateGameData() {
  const characters = loadCategory('characters');
  const enemies = loadCategory('enemies');
  const areas = loadCategory('areas');
  const quests = loadCategory('quests');
  const dialogues = loadCategory('dialogue');

  const errors = [];

  for (const [id, { data }] of characters) {
    if (!data.stances || !data.stances.digger || !data.stances.knight || !data.stances.cinder) {
      errors.push(`Character '${id}' missing digger/knight/cinder stances`);
    }
    if (data.visual?.shader_path && !resExists(data.visual.shader_path)) {
      errors.push(`Character '${id}' shader missing: ${data.visual.shader_path}`);
    }
    if (data.visual?.outline_shader_path && !resExists(data.visual.outline_shader_path)) {
      errors.push(`Character '${id}' outline shader missing: ${data.visual.outline_shader_path}`);
    }
  }

  for (const [id, { data }] of enemies) {
    if (!Array.isArray(data.attacks) || data.attacks.length === 0) {
      errors.push(`Enemy '${id}' has no attacks`);
    }
  }

  for (const [id, { data }] of areas) {
    if (data.scene_path && !resExists(data.scene_path)) {
      errors.push(`Area '${id}' scene missing: ${data.scene_path}`);
    }
    for (const preset of ['noon_sun', 'rain', 'candlelight']) {
      if (!data.lighting_presets?.[preset]) {
        errors.push(`Area '${id}' missing benchmark lighting preset '${preset}'`);
      }
    }
  }

  for (const [id, { data }] of quests) {
    if (typeof data.estimated_minutes !== 'number' || data.estimated_minutes <= 0) {
      errors.push(`Quest '${id}' missing positive estimated_minutes`);
    }
    if (data.region && !areas.has(data.region)) {
      errors.push(`Quest '${id}' references unknown area '${data.region}'`);
    }
    if (data.dialogue_id && !dialogues.has(data.dialogue_id)) {
      errors.push(`Quest '${id}' references unknown dialogue '${data.dialogue_id}'`);
    }
    for (const step of data.steps ?? []) {
      if (step.enemy_id && !enemies.has(step.enemy_id)) {
        errors.push(`Quest '${id}' step '${step.id}' references unknown enemy '${step.enemy_id}'`);
      }
    }
  }

  return {
    ok: errors.length === 0,
    counts: {
      characters: characters.size,
      enemies: enemies.size,
      areas: areas.size,
      quests: quests.size,
      dialogues: dialogues.size,
    },
    errors,
  };
}

if (process.argv[1] === __filename) {
  const result = validateGameData();
  if (!result.ok) {
    console.error('Data validation failed:\n' + result.errors.map((e) => ` - ${e}`).join('\n'));
    process.exit(1);
  }
  console.log('Data validation passed:', JSON.stringify(result.counts));
}
