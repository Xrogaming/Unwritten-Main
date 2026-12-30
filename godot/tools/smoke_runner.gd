extends Node

# Headless Step 1 automated playthrough smoke runner.
# Launched via: godot --headless --path godot res://tools/smoke_runner.tscn
# Because it launches a .tscn, Godot initializes DataRegistry and GameState autoloads normally.

const CombatMathScript := preload("res://scripts/combat/combat_math.gd")

func _ready() -> void:
	print("[smoke_runner] Starting Step 1 headless playthrough verification...")
	var ok := _validate_all_json_folders()

	var rook_json: Dictionary = DataRegistry.get_character("rook_halden")
	var enemy_json: Dictionary = DataRegistry.get_enemy("harrow_warden_scout")
	var area_json: Dictionary = DataRegistry.get_area("gallowmere_street_01")
	var quest_json: Dictionary = DataRegistry.get_quest("step1_benchmark_slice")

	ok = _check(rook_json.get("id") == "rook_halden", "Rook data loaded via DataRegistry") and ok
	ok = _check(enemy_json.get("id") == "harrow_warden_scout", "Enemy data loaded via DataRegistry") and ok
	ok = _check(area_json.get("lighting_presets", {}).has("rain"), "Gallowmere rain lighting preset exists") and ok
	ok = _check(int(quest_json.get("estimated_minutes", 0)) > 0, "Step 1 quest playtime estimate exists") and ok

	if ok:
		var cinder_stance: Dictionary = rook_json["stances"]["cinder"]
		var heavy_dmg: int = CombatMathScript.compute_attack_damage(26.0, cinder_stance, true, false)
		ok = _check(heavy_dmg > 26, "Cinder heavy attack scales above base damage") and ok

		var parry_res: Dictionary = CombatMathScript.evaluate_defend(0.10, 0.22, true, 22, 26.0, cinder_stance)
		ok = _check(parry_res.get("result") == "parry" and int(parry_res.get("hp_damage", -1)) == 0, "Timed parry negates incoming damage") and ok

		var ob: float = CombatMathScript.compute_overburn_after_cast(0.0, rook_json["gravefire_skills"][0], "cinder")
		ok = _check(ob > 18.0, "Cinder stance amplifies Gravefire Overburn") and ok

	var bench_packed := load("res://scenes/benchmark/gallowmere_street_benchmark.tscn") as PackedScene
	ok = _check(bench_packed != null, "Benchmark scene resource loaded") and ok

	if ok and bench_packed != null:
		var bench_inst: Node = bench_packed.instantiate()
		ok = _check(bench_inst != null, "Benchmark scene instantiated") and ok
		if bench_inst != null:
			add_child(bench_inst)
			await get_tree().process_frame

			var env_ctrl: Node = bench_inst.get_node_or_null("BenchmarkEnvironment")
			ok = _check(env_ctrl != null, "BenchmarkEnvironment node present") and ok
			if env_ctrl != null and env_ctrl.has_method("apply_preset"):
				env_ctrl.apply_preset("noon_sun")
				ok = _check(GameState.active_lighting_preset == "noon_sun", "Switched lighting to noon_sun") and ok
				env_ctrl.apply_preset("candlelight")
				ok = _check(GameState.active_lighting_preset == "candlelight", "Switched lighting to candlelight") and ok
				env_ctrl.apply_preset("rain")
				ok = _check(GameState.active_lighting_preset == "rain", "Switched lighting to rain") and ok

			var rook_node: Node = bench_inst.get_node_or_null("Rook")
			var bailiff_node: Node = bench_inst.get_node_or_null("HarrowBailiff")
			ok = _check(rook_node != null and bailiff_node != null, "Rook and HarrowBailiff spawned") and ok
			if rook_node != null and bailiff_node != null:
				rook_node.cycle_stance()
				bailiff_node.begin_duel()
				bailiff_node.receive_rook_hit(40, 95.0, false)
				ok = _check(bool(bailiff_node.get("is_posture_broken")), "Bailiff posture breaks under heavy posture damage") and ok

			bench_inst.queue_free()

	if ok:
		print("[smoke_runner] PASS: All Step 1 data, combat math, lighting presets, and duel flow verified.")
		get_tree().quit(0)
	else:
		push_error("[smoke_runner] FAIL: One or more Step 1 smoke checks failed.")
		get_tree().quit(1)


func _check(cond: bool, label: String) -> bool:
	if cond:
		print("  [PASS] " + label)
	else:
		push_error("  [FAIL] " + label)
	return cond


func _validate_all_json_folders() -> bool:
	var all_ok := true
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
			push_error("  [FAIL] Missing data folder: " + folder)
			all_ok = false
			continue
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".json"):
				var path: String = folder.path_join(fname)
				var f := FileAccess.open(path, FileAccess.READ)
				if f == null:
					push_error("  [FAIL] Cannot read: " + path)
					all_ok = false
				else:
					var parsed: Variant = JSON.parse_string(f.get_as_text())
					f.close()
					if not (parsed is Dictionary) or not parsed.has("id"):
						push_error("  [FAIL] Invalid JSON or missing id: " + path)
						all_ok = false
			fname = dir.get_next()
		dir.list_dir_end()
	return _check(all_ok, "All JSON data folders parsed with valid IDs")
