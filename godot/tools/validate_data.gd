extends SceneTree

# Headless Godot 4 data integrity validator.
# Run in CI: godot --headless --path godot --script res://tools/validate_data.gd --quit

func _init() -> void:
	var errors: Array[String] = []
	var folders: Array[String] = [
		"res://data/characters",
		"res://data/enemies",
		"res://data/areas",
		"res://data/quests",
		"res://data/dialogue",
	]

	for folder: String in folders:
		var dir := DirAccess.open(folder)
		if dir == null:
			errors.append("Missing data folder: " + folder)
			continue
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".json"):
				var path: String = folder.path_join(fname)
				var f := FileAccess.open(path, FileAccess.READ)
				if f == null:
					errors.append("Cannot read: " + path)
				else:
					var parsed: Variant = JSON.parse_string(f.get_as_text())
					f.close()
					if not (parsed is Dictionary) or not parsed.has("id"):
						errors.append("Invalid JSON object or missing 'id': " + path)
			fname = dir.get_next()
		dir.list_dir_end()

	if errors.is_empty():
		print("[validate_data.gd] PASS: All JSON data files parsed with valid IDs.")
		quit(0)
	else:
		for err in errors:
			push_error("[validate_data.gd] FAIL: " + err)
		quit(1)
