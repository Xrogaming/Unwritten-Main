extends Node

# Headless verification smoke runner covering Arcs 1 & 2, multi-finger touch events,
# encounter save/reload, chapter reopen persistence, Rook defeat/retry, magic gating,
# Hollow Bell, Journal pause, enemy bar visibility, and blueprint bosses.

const CombatMathScript := preload("res://scripts/combat/combat_math.gd")
const SMOKE_SAVE_PATH: String = "user://smoke_test_save.json"

func _ready() -> void:
	print("[smoke_runner] Starting full Arc 1 & Arc 2 regression verification...")
	# Ensure a clean default save state in headless CI so stale encounters never leak across runs.
	if FileAccess.file_exists(GameState.SAVE_SLOT_DEFAULT):
		DirAccess.remove_absolute(GameState.SAVE_SLOT_DEFAULT)
	if FileAccess.file_exists(SMOKE_SAVE_PATH):
		DirAccess.remove_absolute(SMOKE_SAVE_PATH)

	var ok: bool = _validate_all_json_folders()

	var rook_json: Dictionary = DataRegistry.get_character("rook_halden")
	var enemy_json: Dictionary = DataRegistry.get_enemy("harrow_warden_scout")
	var cassian_json: Dictionary = DataRegistry.get_enemy("boss_cassian_veyre")
	var cassian_t_json: Dictionary = DataRegistry.get_enemy("boss_cassian_tourney")
	var area_json: Dictionary = DataRegistry.get_area("gallowmere_arc1")
	var quest_json: Dictionary = DataRegistry.get_quest("arc1_q4_cassian_duel")
	var skill_json: Dictionary = DataRegistry.get_skill_tree("rook_skill_trees")

	ok = _check(rook_json.get("id") == "rook_halden", "Rook data loaded via DataRegistry") and ok
	ok = _check(enemy_json.get("id") == "harrow_warden_scout", "Harrow Bailiff data loaded") and ok
	ok = _check(cassian_json.get("id") == "boss_cassian_veyre", "Cassian Arc 1 Boss data loaded") and ok
	ok = _check(cassian_t_json.get("id") == "boss_cassian_tourney", "Cassian Arc 2 Tourney Final Boss data loaded") and ok
	ok = _check(DataRegistry.get_enemy("boss_isolde_vael").is_empty(), "Invented boss_isolde_vael removed") and ok
	ok = _check(area_json.get("lighting_presets", {}).has("rain"), "Gallowmere Arc 1 rain preset exists") and ok
	ok = _check(not quest_json.has("estimated_minutes") and quest_json.has("measured_seconds"), "Quest uses measured time fields (no fake estimate)") and ok
	ok = _check(skill_json.get("branches", {}).has("gravefire"), "Skill tree branches loaded") and ok

	if ok:
		var cinder_stance: Dictionary = rook_json["stances"]["cinder"] as Dictionary
		var heavy_dmg: int = CombatMathScript.compute_attack_damage(26.0, cinder_stance, true, false, 0.15)
		ok = _check(heavy_dmg > 26, "Cinder heavy attack with Steel skill bonus scales cleanly") and ok

		var parry_res: Dictionary = CombatMathScript.evaluate_defend(0.10, 0.22, true, 22, 26.0, cinder_stance, true)
		ok = _check(parry_res.get("result") == "parry" and int(parry_res.get("hp_damage", -1)) == 0, "Timed parry negates parryable attack") and ok

		var unparry_res: Dictionary = CombatMathScript.evaluate_defend(0.10, 0.22, true, 22, 26.0, cinder_stance, false)
		ok = _check(unparry_res.get("result") == "hit" and int(unparry_res.get("hp_damage", 0)) > 0, "Unblockable/dodge-only attack pierces guard & parry") and ok

		var ob: float = CombatMathScript.compute_overburn_after_cast(0.0, rook_json["gravefire_skills"][0], "cinder", 0.25)
		ok = _check(ob > 10.0 and ob < 20.0, "Ash Discipline reduces Gravefire Overburn buildup") and ok

		# GameState: magic lock, Arc 2 unlock gating, encounter persistence, non-destructive Arc 2 entry
		GameState.reset_new_game(SMOKE_SAVE_PATH)
		ok = _check(not GameState.has_magic_awakened(), "Magic locked before Thomas falls") and ok
		ok = _check(not GameState.is_arc2_unlocked(), "Arc 2 locked before completing Arc 1") and ok
		ok = _check(not GameState.enter_arc2_preserving_progress(SMOKE_SAVE_PATH), "Cannot enter Arc 2 before Arc 1 complete") and ok
		GameState.add_overburn(50.0)
		ok = _check(GameState.overburn == 0.0, "Overburn cannot rise before father falls") and ok
		GameState.mark_father_fallen()
		ok = _check(GameState.has_magic_awakened(), "Magic awakens after Thomas falls") and ok
		ok = _check(GameState.get_station_rank_name() == "Unwritten", "Initial station rank is Unwritten") and ok
		ok = _check(GameState.unlock_skill("steel_heavy_edge", 1), "Skill unlock spends Skill Point cleanly") and ok
		GameState.add_overburn(70.0)
		ok = _check(GameState.is_journal_charred(), "Overburn >= 65 chars Journal") and ok
		GameState.cool_overburn(70.0)
		ok = _check(not GameState.is_journal_charred(), "Cooling Overburn restores Journal") and ok
		GameState.adjust_meters(25, 20, 65)
		ok = _check(GameState.inquisitor_spawned and GameState.get_station_rank_name() == "Burgher", "Station rank & Suspicion Inquisitor alert trigger") and ok
		GameState.set_active_encounter("harrow_warden_scout", true)
		GameState.active_scene_path = GameState.ARC2_SCENE_PATH
		GameState.active_quest_id = "arc2_q3_ash_oath"
		GameState.arc1_completed = true
		ok = _check(GameState.save_game(SMOKE_SAVE_PATH), "Save game writes JSON slot") and ok
		GameState.active_scene_path = GameState.ARC1_SCENE_PATH
		GameState.active_enemy_id = ""
		GameState.active_enemy_engaged = false
		GameState.active_quest_id = "arc1_q1_parish_parley"
		ok = _check(GameState.load_game(SMOKE_SAVE_PATH), "Load game reads JSON slot") and ok
		ok = _check(GameState.active_scene_path == GameState.ARC2_SCENE_PATH, "Reload preserves Arc 2 scene path") and ok
		ok = _check(GameState.active_enemy_engaged and GameState.active_enemy_id == "harrow_warden_scout", "Reload preserves active encounter state") and ok
		ok = _check(GameState.enter_arc2_preserving_progress(SMOKE_SAVE_PATH) and GameState.active_quest_id == "arc2_q3_ash_oath", "Enter Arc 2 never resets active Arc 2 quest progress") and ok
		ok = _check(not FileAccess.file_exists(GameState.SAVE_SLOT_DEFAULT), "Smoke save test never polluted default save slot") and ok
		GameState.reset_new_game(SMOKE_SAVE_PATH)

	# Test Title Screen
	var title_packed: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	ok = _check(title_packed != null, "Title Screen scene resource loaded") and ok
	if ok and title_packed != null:
		var title_inst: Node = title_packed.instantiate()
		add_child(title_inst)
		await get_tree().process_frame
		ok = _check(title_inst.get_node_or_null("Center/Panel/Margin/VBox/ContinueBtn") != null, "Title Screen Continue button present") and ok
		title_inst.queue_free()
		await get_tree().process_frame

	# Test Arc 1 Main Scene
	GameState.reset_new_game(SMOKE_SAVE_PATH)
	var arc1_packed: PackedScene = load("res://scenes/arc1/gallowmere_arc1.tscn") as PackedScene
	ok = _check(arc1_packed != null, "Arc 1 scene resource loaded") and ok
	if ok and arc1_packed != null:
		var arc1_inst: Node = arc1_packed.instantiate()
		add_child(arc1_inst)
		await get_tree().process_frame
		await get_tree().process_frame

		var hud: CanvasLayer = arc1_inst.get_node_or_null("TouchHUD") as CanvasLayer
		var enemy_box: Control = hud.get_node_or_null("TopCenter/EnemyBox") as Control
		ok = _check(
			enemy_box != null and not enemy_box.visible,
			"Enemy bar hidden outside fights in Arc 1 (visible=%s, active_enemy_id=%s, engaged=%s)" % [
				str(enemy_box.visible) if enemy_box != null else "null",
				GameState.active_enemy_id,
				str(GameState.active_enemy_engaged),
			]
		) and ok

		# Real multi-finger InputEventScreenTouch test: finger 0 holds movement stick, finger 1 hits LightBtn & finger 2 hits ParryBtn
		var stick_base: Control = hud.get_node_or_null("TouchControls/LeftStickBase") as Control
		var light_btn: Button = hud.get_node_or_null("TouchControls/Buttons/LightBtn") as Button
		var parry_btn: Button = hud.get_node_or_null("TouchControls/Buttons/ParryBtn") as Button
		var touch_controls: Control = hud.get_node_or_null("TouchControls") as Control
		var cold_open: Control = hud.get_node_or_null("ColdOpenOverlay") as Control
		cold_open.visible = false
		touch_controls.visible = true

		var f0_down := InputEventScreenTouch.new()
		f0_down.index = 0
		f0_down.pressed = true
		f0_down.position = stick_base.get_global_rect().get_center()
		hud._input(f0_down)
		ok = _check(
			int(hud.get("_stick_touch_id")) == 0,
			"Finger 0 captured movement stick (stick_touch_id=%s, pos=%s, rect=%s)" % [
				str(hud.get("_stick_touch_id")),
				str(f0_down.position),
				str(stick_base.get_global_rect()),
			]
		) and ok

		var f1_light := InputEventScreenTouch.new()
		f1_light.index = 1
		f1_light.pressed = true
		f1_light.position = light_btn.get_global_rect().get_center()
		hud._input(f1_light)
		ok = _check(
			light_btn.button_pressed and int(hud.get("_stick_touch_id")) == 0,
			"Multi-finger touch presses ATTACK while stick finger 0 stays held (pressed=%s, stick_id=%s)" % [
				str(light_btn.button_pressed),
				str(hud.get("_stick_touch_id")),
			]
		) and ok

		var f1_light_up := InputEventScreenTouch.new()
		f1_light_up.index = 1
		f1_light_up.pressed = false
		f1_light_up.position = light_btn.get_global_rect().get_center()
		hud._input(f1_light_up)
		ok = _check(not light_btn.button_pressed and int(hud.get("_stick_touch_id")) == 0, "Releasing finger 1 releases ATTACK without dropping stick finger 0") and ok

		var f2_parry := InputEventScreenTouch.new()
		f2_parry.index = 2
		f2_parry.pressed = true
		f2_parry.position = parry_btn.get_global_rect().get_center()
		hud._input(f2_parry)
		var rook_node: Node = arc1_inst.get_node_or_null("Rook")
		ok = _check(parry_btn.button_pressed and bool(rook_node.get("_is_blocking")), "Multi-finger touch engages PARRY/guard while stick held") and ok

		var f2_parry_up := InputEventScreenTouch.new()
		f2_parry_up.index = 2
		f2_parry_up.pressed = false
		f2_parry_up.position = parry_btn.get_global_rect().get_center()
		hud._input(f2_parry_up)
		ok = _check(not bool(rook_node.get("_is_blocking")), "Releasing finger 2 drops PARRY/guard") and ok

		var f0_up := InputEventScreenTouch.new()
		f0_up.index = 0
		f0_up.pressed = false
		f0_up.position = f0_down.position
		hud._input(f0_up)

		# Journal pauses the game tree
		hud._open_journal_menu("journal")
		ok = _check(get_tree().paused == true, "Opening Journal menu pauses game tree") and ok
		hud._close_journal_menu()
		ok = _check(get_tree().paused == false, "Closing Journal menu unpauses game tree") and ok

		# Rook death does NOT refill HP instantly, triggers DefeatOverlay & pause, and retry unpauses cleanly
		var defeated_flag: Array[bool] = [false]
		rook_node.player_defeated.connect(func(): defeated_flag[0] = true)
		rook_node.receive_enemy_attack(999, 100.0, null, false)
		ok = _check(int(rook_node.get("hp")) == 0 and defeated_flag[0] and bool(rook_node.get("is_defeated")) and get_tree().paused == true, "Rook can die without instant HP refill and pauses on defeat screen") and ok
		hud._on_retry_pressed()
		ok = _check(int(rook_node.get("hp")) == int(rook_node.get("max_hp")) and not bool(rook_node.get("is_defeated")) and get_tree().paused == false, "Retry Checkpoint restores Rook and unpauses game tree") and ok

		# Cassian Arc 1 boss checks
		var cassian_node: Node = arc1_inst.get_node_or_null("Enemies/CassianVeyre")
		ok = _check(rook_node != null and cassian_node != null, "Rook and CassianVeyre present in Arc 1") and ok
		if cassian_node != null:
			cassian_node.load_enemy_config("boss_cassian_veyre")
			cassian_node.begin_duel()
			cassian_node.receive_rook_hit(320, 220.0, false)
			ok = _check(
				bool(cassian_node.get("is_posture_broken")) and int(cassian_node.get("phase")) == 2,
				"Cassian Arc 1 breaks posture and enters Phase 2 (broken=%s, phase=%s, hp=%s)" % [
					str(cassian_node.get("is_posture_broken")),
					str(cassian_node.get("phase")),
					str(cassian_node.get("hp")),
				]
			) and ok

		arc1_inst.queue_free()
		await get_tree().process_frame

	# Test Arc 2 Main Scene
	GameState.reset_new_game(SMOKE_SAVE_PATH)
	var arc2_packed: PackedScene = load("res://scenes/arc2/ducal_marches_arc2.tscn") as PackedScene
	ok = _check(arc2_packed != null, "Arc 2 scene resource loaded") and ok
	if ok and arc2_packed != null:
		GameState.arc1_completed = true
		GameState.mark_father_fallen()
		GameState.grant_skill_direct("gravefire_hollow_bell")
		GameState.enter_arc2_preserving_progress(SMOKE_SAVE_PATH)
		var arc2_inst: Node = arc2_packed.instantiate()
		add_child(arc2_inst)
		await get_tree().process_frame
		await get_tree().process_frame

		var hud2: CanvasLayer = arc2_inst.get_node_or_null("TouchHUD") as CanvasLayer
		var enemy_box2: Control = hud2.get_node_or_null("TopCenter/EnemyBox") as Control
		var bell_btn: Button = hud2.get_node_or_null("TouchControls/Buttons/BellBtn") as Button
		ok = _check(enemy_box2 != null and not enemy_box2.visible, "Enemy bar hidden at Arc 2 open (no Arc 1 Bailiff leak)") and ok
		ok = _check(bell_btn != null and bell_btn.visible, "Hollow Bell button visible once awakened & unlocked") and ok

		var garrick_node: Node = arc2_inst.get_node_or_null("Enemies/SerGarrick")
		var cassian_final: Node = arc2_inst.get_node_or_null("Enemies/CassianFinal")
		ok = _check(garrick_node != null and arc2_inst.get_node_or_null("Enemies/SerAldric") == null, "Ser Garrick replaces Ser Aldric") and ok
		ok = _check(cassian_final != null and arc2_inst.get_node_or_null("Enemies/LadyIsoldeVael") == null, "Cassian Tourney Final replaces Lady Isolde Vael") and ok
		if cassian_final != null:
			cassian_final.load_enemy_config("boss_cassian_tourney")
			cassian_final.begin_duel()
			cassian_final.receive_rook_hit(410, 260.0, false)
			ok = _check(
				int(cassian_final.get("phase")) == 2,
				"Cassian Tourney Final enters Phase 2 (phase=%s, hp=%s)" % [
					str(cassian_final.get("phase")),
					str(cassian_final.get("hp")),
				]
			) and ok

		arc2_inst.queue_free()
		await get_tree().process_frame

	if FileAccess.file_exists(SMOKE_SAVE_PATH):
		DirAccess.remove_absolute(SMOKE_SAVE_PATH)

	if ok:
		print("[smoke_runner] PASS: All Arc 1 & Arc 2 regression checks verified.")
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
		var dir: DirAccess = DirAccess.open(folder)
		if dir == null:
			push_error("  [FAIL] Missing data folder: " + folder)
			all_ok = false
			continue
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".json"):
				var path: String = folder.path_join(fname)
				var f: FileAccess = FileAccess.open(path, FileAccess.READ)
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
