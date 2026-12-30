extends Node

# Headless Step 1 + Step 2 (Arc 1) automated verification smoke runner.
# Launched via: godot --headless --path godot --quit-after 60 res://tools/smoke_runner.tscn

const CombatMathScript := preload("res://scripts/combat/combat_math.gd")

func _ready() -> void:
	print("[smoke_runner] Starting Step 1 & Arc 1 headless verification...")
	var ok: bool = _validate_all_json_folders()

	var rook_json: Dictionary = DataRegistry.get_character("rook_halden")
	var enemy_json: Dictionary = DataRegistry.get_enemy("harrow_warden_scout")
	var cassian_json: Dictionary = DataRegistry.get_enemy("boss_cassian_veyre")
	var area_json: Dictionary = DataRegistry.get_area("gallowmere_arc1")
	var quest_json: Dictionary = DataRegistry.get_quest("arc1_q4_cassian_duel")
	var skill_json: Dictionary = DataRegistry.get_skill_tree("rook_skill_trees")

	ok = _check(rook_json.get("id") == "rook_halden", "Rook data loaded via DataRegistry") and ok
	ok = _check(enemy_json.get("id") == "harrow_warden_scout", "Harrow Bailiff data loaded") and ok
	ok = _check(cassian_json.get("id") == "boss_cassian_veyre", "Cassian Boss data loaded") and ok
	ok = _check(area_json.get("lighting_presets", {}).has("rain"), "Gallowmere Arc 1 rain preset exists") and ok
	ok = _check(int(quest_json.get("estimated_minutes", 0)) > 0, "Arc 1 Quest 4 playtime estimate exists") and ok
	ok = _check(skill_json.get("branches", {}).has("gravefire"), "Skill tree branches loaded") and ok

	if ok:
		var cinder_stance: Dictionary = rook_json["stances"]["cinder"]
		var heavy_dmg: int = CombatMathScript.compute_attack_damage(26.0, cinder_stance, true, false, 0.15)
		ok = _check(heavy_dmg > 26, "Cinder heavy attack with Steel skill bonus scales cleanly") and ok

		var parry_res: Dictionary = CombatMathScript.evaluate_defend(0.10, 0.22, true, 22, 26.0, cinder_stance)
		ok = _check(parry_res.get("result") == "parry" and int(parry_res.get("hp_damage", -1)) == 0, "Timed parry negates incoming damage") and ok

		var ob: float = CombatMathScript.compute_overburn_after_cast(0.0, rook_json["gravefire_skills"][0], "cinder", 0.25)
		ok = _check(ob > 10.0 and ob < 20.0, "Ash Discipline reduces Gravefire Overburn buildup") and ok

		# Verify GameState hierarchy, skill unlocks, Overburn charring, Suspicion alert, and Save/Load
		GameState.reset_new_game("user://smoke_test_save.json")
		ok = _check(GameState.get_station_rank_name() == "Unwritten", "Initial station rank is Unwritten") and ok
		ok = _check(GameState.unlock_skill("steel_heavy_edge", 1), "Skill unlock spends Skill Point cleanly") and ok
		GameState.add_overburn(70.0)
		ok = _check(GameState.is_journal_charred(), "Overburn >= 65 chars Journal") and ok
		GameState.cool_overburn(70.0)
		ok = _check(not GameState.is_journal_charred(), "Cooling Overburn restores Journal") and ok
		GameState.adjust_meters(25, 20, 65)
		ok = _check(GameState.inquisitor_spawned and GameState.get_station_rank_name() == "Burgher", "Station rank & Suspicion Inquisitor alert trigger") and ok
		ok = _check(GameState.save_game("user://smoke_test_save.json"), "Save game writes JSON slot") and ok
		GameState.station = 0
		ok = _check(GameState.load_game("user://smoke_test_save.json") and GameState.station == 25, "Load game restores saved state") and ok
		GameState.reset_new_game("user://smoke_test_save.json")

	# Test Arc 1 Main Scene
	var arc1_packed: PackedScene = load("res://scenes/arc1/gallowmere_arc1.tscn") as PackedScene
	ok = _check(arc1_packed != null, "Arc 1 scene resource loaded") and ok
	if ok and arc1_packed != null:
		var arc1_inst: Node = arc1_packed.instantiate()
		ok = _check(arc1_inst != null, "Arc 1 scene instantiated") and ok
		if arc1_inst != null:
			add_child(arc1_inst)
			await get_tree().process_frame
			await get_tree().process_frame

			var env_ctrl: Node = arc1_inst.get_node_or_null("BenchmarkEnvironment")
			ok = _check(env_ctrl != null, "Arc 1 BenchmarkEnvironment present") and ok
			if env_ctrl != null and env_ctrl.has_method("apply_preset"):
				env_ctrl.apply_preset("noon_sun")
				ok = _check(GameState.active_lighting_preset == "noon_sun", "Switched lighting to noon_sun") and ok
				env_ctrl.apply_preset("candlelight")
				ok = _check(GameState.active_lighting_preset == "candlelight", "Switched lighting to candlelight") and ok
				env_ctrl.apply_preset("rain")
				ok = _check(GameState.active_lighting_preset == "rain", "Switched lighting to rain") and ok

			var dressing: Node = arc1_inst.get_node_or_null("AnimeWorldDressing")
			var we: WorldEnvironment = arc1_inst.get_node_or_null("WorldEnvironment") as WorldEnvironment
			ok = _check(dressing != null, "Anime world dressing (trees, grass, lanterns) spawned") and ok
			ok = _check(we != null and we.environment != null and we.environment.background_mode == Environment.BG_SKY, "Panoramic anime skybox mounted") and ok

			var rook_node: Node = arc1_inst.get_node_or_null("Rook")
			var cassian_node: Node = arc1_inst.get_node_or_null("Enemies/CassianVeyre")
			ok = _check(rook_node != null and cassian_node != null, "Rook and CassianVeyre present in Arc 1") and ok
			if rook_node != null and cassian_node != null:
				var rook_rig: Node = rook_node.get_node_or_null("VisualRoot/StylizedRig")
				ok = _check(rook_rig != null, "Rook stylized anime character rig built") and ok
				if rook_rig != null:
					ok = _check(rook_rig.find_child("AnimeHair", true, false) != null, "Genshin/ZZZ spiky anime hair built") and ok
					ok = _check(rook_rig.find_child("ScarfTail", true, false) != null, "Fluttering scarf tail built") and ok
					ok = _check(rook_rig.find_child("CoatTails", true, false) != null, "Split coattails built") and ok
				rook_node.cycle_stance()
				cassian_node.load_enemy_config("boss_cassian_veyre")
				cassian_node.begin_duel()
				cassian_node.apply_buried_hands_restrain(1.5)
				cassian_node.receive_rook_hit(240, 170.0, false)
				ok = _check(bool(cassian_node.get("is_posture_broken")), "Cassian posture breaks under heavy posture damage") and ok
				ok = _check(int(cassian_node.get("phase")) == 2, "Cassian transitions to Phase 2 below 55% HP") and ok

			arc1_inst.queue_free()

	# Test Arc 2 Main Scene (Ducal Marches & Grand Tourney)
	var arc2_packed: PackedScene = load("res://scenes/arc2/ducal_marches_arc2.tscn") as PackedScene
	ok = _check(arc2_packed != null, "Arc 2 scene resource loaded") and ok
	if ok and arc2_packed != null:
		GameState.start_arc2_chapter()
		GameState.grant_skill_direct("gravefire_hollow_bell")
		ok = _check(GameState.has_skill("gravefire_hollow_bell"), "Hollow Bell skill unlocks cleanly") and ok
		var arc2_inst: Node = arc2_packed.instantiate()
		ok = _check(arc2_inst != null, "Arc 2 scene instantiated") and ok
		if arc2_inst != null:
			add_child(arc2_inst)
			await get_tree().process_frame
			await get_tree().process_frame

			var dressing2: Node = arc2_inst.get_node_or_null("AnimeWorldDressing")
			var we2: WorldEnvironment = arc2_inst.get_node_or_null("WorldEnvironment") as WorldEnvironment
			ok = _check(dressing2 != null, "Arc 2 tourney dressing (colonnade, banners, braziers) spawned") and ok
			ok = _check(we2 != null and we2.environment != null and we2.environment.background_mode == Environment.BG_SKY, "Arc 2 dusk tourney skybox mounted") and ok

			var isolde_node: Node = arc2_inst.get_node_or_null("Enemies/LadyIsoldeVael")
			ok = _check(isolde_node != null, "Lady Isolde Vael boss present in Arc 2") and ok
			if isolde_node != null:
				isolde_node.load_enemy_config("boss_isolde_vael")
				isolde_node.begin_duel()
				isolde_node.receive_rook_hit(310, 210.0, false)
				ok = _check(int(isolde_node.get("phase")) == 2, "Lady Isolde transitions to Phase 2 (Silver Eclipse)") and ok

			arc2_inst.queue_free()

	if ok:
		print("[smoke_runner] PASS: All Step 1, Arc 1 & Arc 2 data, combat, skills, save/load, and boss checks verified.")
		get_tree().quit(0)
	else:
		push_error("[smoke_runner] FAIL: One or more smoke checks failed.")
		get_tree().quit(1)


func _check(cond: bool, label: String) -> bool:
	if cond:
		print("  [PASS] " + label)
	else:
		push_error("  [FAIL] " + label)
	return cond


func _validate_all_json_folders() -> bool:
	var all_ok: bool = true
	var folders: Array[String] = [
		"res://data/characters",
		"res://data/enemies",
		"res://data/areas",
		"res://data/quests",
		"res://data/dialogue",
		"res://data/skills",
	]
	for folder: String in folders:
		var dir := DirAccess.open(folder)
		if dir == null:
			push_error("  [FAIL] Missing data folder: " + folder)
			all_ok = false
			continue
		dir.list_dir_begin()
		var fname: String = dir.get_next()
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
