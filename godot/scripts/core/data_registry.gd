extends Node

# Central JSON data loader for Unwritten: The Gravedigger's Crown.
# Keeps characters, enemies, areas, quests, and dialogue purely data-driven.

var characters: Dictionary = {}
var enemies: Dictionary = {}
var areas: Dictionary = {}
var quests: Dictionary = {}
var dialogues: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	characters = _load_folder("res://data/characters")
	enemies = _load_folder("res://data/enemies")
	areas = _load_folder("res://data/areas")
	quests = _load_folder("res://data/quests")
	dialogues = _load_folder("res://data/dialogue")


func _load_folder(dir_path: String) -> Dictionary:
	var result: Dictionary = {}
	var dir := DirAccess.open(dir_path)
	if dir == null:
		push_warning("DataRegistry: missing folder " + dir_path)
		return result

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var full_path := dir_path.path_join(file_name)
			var parsed := _read_json_file(full_path)
			if parsed is Dictionary and parsed.has("id"):
				result[String(parsed["id"])] = parsed
			else:
				push_error("DataRegistry: invalid JSON or missing 'id' in " + full_path)
		file_name = dir.get_next()
	dir.list_dir_end()
	return result


func _read_json_file(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataRegistry: cannot open " + path)
		return null
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	var err := json.parse(text)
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
