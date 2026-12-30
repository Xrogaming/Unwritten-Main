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
  const skills = loadCategory('skills');

  const errors = [];
  const skillNodeIds = new Set();

  for (const [id, { data }] of skills) {
    if (!data.branches || typeof data.branches !== 'object') {
      errors.push(`Skill tree '${id}' missing branches`);
      continue;
    }
    for (const [bKey, branch] of Object.entries(data.branches)) {
      if (!Array.isArray(branch.nodes) || branch.nodes.length === 0) {
        errors.push(`Skill tree '${id}' branch '${bKey}' has no nodes`);
        continue;
      }
      for (const n of branch.nodes) {
        if (!n.id) errors.push(`Skill node in '${bKey}' missing id`);
        else skillNodeIds.add(n.id);
      }
    }
  }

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
    if ('estimated_minutes' in data) {
      errors.push(`Quest '${id}' still contains estimated_minutes; use measured_seconds/measured_minutes instead`);
    }
    if (!('measured_seconds' in data) || (data.measured_seconds !== null && (typeof data.measured_seconds !== 'number' || data.measured_seconds < 0))) {
      errors.push(`Quest '${id}' must have measured_seconds as null or non-negative number`);
    }
    if (!('measured_minutes' in data) || (data.measured_minutes !== null && (typeof data.measured_minutes !== 'number' || data.measured_minutes < 0))) {
      errors.push(`Quest '${id}' must have measured_minutes as null or non-negative number`);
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
      if (step.dialogue_id && !dialogues.has(step.dialogue_id)) {
        errors.push(`Quest '${id}' step '${step.id}' references unknown dialogue '${step.dialogue_id}'`);
      }
      if (step.unlock_skill && !skillNodeIds.has(step.unlock_skill)) {
        errors.push(`Quest '${id}' step '${step.id}' references unknown skill '${step.unlock_skill}'`);
      }
    }
  }

  // Verify manifest lists every data file
  const manifestPath = path.join(GODOT_DIR, 'data', 'manifest.json');
  if (!fs.existsSync(manifestPath)) {
    errors.push('Missing godot/data/manifest.json');
  } else {
    const manifest = readJson(manifestPath);
    for (const cat of ['characters', 'enemies', 'areas', 'quests', 'dialogue', 'skills']) {
      const list = manifest[cat] ?? [];
      for (const resPath of list) {
        if (!resExists(resPath)) {
          errors.push(`Manifest entry missing on disk: ${resPath}`);
        }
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
      skills: skills.size,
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
