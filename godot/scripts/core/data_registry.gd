extends Node

# Central JSON data loader for Unwritten: The Gravedigger's Crown.
# Keeps characters, enemies, areas, quests, dialogue, and skill trees purely data-driven.

var characters: Dictionary = {}
var enemies: Dictionary = {}
var areas: Dictionary = {}
var quests: Dictionary = {}
var dialogues: Dictionary = {}
var skills: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	var manifest: Variant = _read_json_file("res://data/manifest.json")
	var m_dict: Dictionary = manifest if manifest is Dictionary else {}
	characters = _load_category("res://data/characters", m_dict.get("characters", []))
	enemies = _load_category("res://data/enemies", m_dict.get("enemies", []))
	areas = _load_category("res://data/areas", m_dict.get("areas", []))
	quests = _load_category("res://data/quests", m_dict.get("quests", []))
	dialogues = _load_category("res://data/dialogue", m_dict.get("dialogue", []))
	skills = _load_category("res://data/skills", m_dict.get("skills", []))


func _load_category(dir_path: String, manifest_paths: Array) -> Dictionary:
	var result: Dictionary = {}
	var dir := DirAccess.open(dir_path)
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".json"):
				var full_path: String = dir_path.path_join(file_name)
				_register_json_entry(full_path, result)
			file_name = dir.get_next()
		dir.list_dir_end()

	if result.is_empty():
		for path_var: Variant in manifest_paths:
			_register_json_entry(String(path_var), result)
	return result


func _register_json_entry(full_path: String, target: Dictionary) -> void:
	var parsed: Variant = _read_json_file(full_path)
	if parsed is Dictionary and parsed.has("id"):
		target[String(parsed["id"])] = parsed
	else:
		push_error("DataRegistry: invalid JSON or missing 'id' in " + full_path)


func _read_json_file(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataRegistry: cannot open " + path)
		return null
	var text: String = f.get_as_text()
	f.close()
	var json := JSON.new()
	var err: Error = json.parse(text)
	if err != OK:
		push_error("DataRegistry: JSON parse error in %s at line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data


func get_character(id: String) -> Dictionary:
	return characters.get(id, {})


func get_enemy(id: String) -> Dictionary:
	return enemies.get(id, {})


func get_area(id: String) -> Dictionary:
	return areas.get(id, {})


func get_quest(id: String) -> Dictionary:
	return quests.get(id, {})


func get_dialogue(id: String) -> Dictionary:
	return dialogues.get(id, {})


func get_skill_tree(id: String) -> Dictionary:
	return skills.get(id, {})
