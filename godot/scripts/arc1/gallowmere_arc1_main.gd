extends Node3D

# Orchestrates Arc 1: The Gravedigger (5-quest chapter)
# Enforces blueprint fidelity: Thomas falls and is removed, Lise is taken, magic locked until Thomas falls,
# mid-fight save/load restores encounters, Rook defeat triggers checkpoint retry, and Arc 1 completion
# unlocks and auto-continues into Arc 2.

const QUEST_ORDER: Array[String] = [
	"arc1_q1_parish_parley",
	"arc1_q2_return_the_ember",
	"arc1_q3_grave_echo_father",
	"arc1_q4_cassian_duel",
	"arc1_q5_marsh_sanctuary",
]

@onready var hud: CanvasLayer = $TouchHUD
@onready var impact_ctrl: CanvasLayer = $ImpactFrameController
@onready var rook: CharacterBody3D = $Rook
@onready var village_mount: Node3D = $GallowmereWorld/OptionalMegaKitMount

@onready var enemy_bailiff: CharacterBody3D = $Enemies/HarrowBailiff
@onready var enemy_captain: CharacterBody3D = $Enemies/WardenCaptain
@onready var enemy_cassian: CharacterBody3D = $Enemies/CassianVeyre
@onready var enemy_inquisitor: CharacterBody3D = $Enemies/TitheInquisitor

@onready var beacon_lise: Node3D = $Interactables/LiseBeacon
@onready var beacon_ledger: Node3D = $Interactables/ParishBookBeacon
@onready var beacon_bell: Node3D = $Interactables/TitheShrineBeacon
@onready var beacon_father: Node3D = $Interactables/FatherGraveBeacon
@onready var beacon_echo: Node3D = $Interactables/ThomasEchoBeacon
@onready var beacon_cassian: Node3D = $Interactables/CassianBeacon
@onready var beacon_bram: Node3D = $Interactables/BramSableBeacon
@onready var beacon_brazier: Node3D = $Interactables/MarshBrazierBeacon

var _all_beacons: Array[Node3D] = []
var _nearest_beacon: Node3D = null
var _active_enemy_node: CharacterBody3D = null
var _checkpoint_pos: Vector3 = Vector3(0.0, 0.2, 16.0)

var _dialogue_lines: Array = []
var _dialogue_choices: Array = []
var _dialogue_idx: int = 0
var _active_dialogue_id: String = ""
var _quality_idx: int = 1


func _ready() -> void:
	get_tree().paused = false
	AudioManager.set_track("gallowmere")
	_all_beacons = [
		beacon_lise, beacon_ledger, beacon_bell, beacon_father,
		beacon_echo, beacon_cassian, beacon_bram, beacon_brazier,
	]

	hud.quality_cycle_requested.connect(_on_cycle_quality)
	hud.dialogue_advance_requested.connect(_on_advance_dialogue)
	hud.dialogue_choice_selected.connect(_on_dialogue_choice_selected)
	hud.cold_open_finished.connect(_on_cold_open_finished)
	hud.interact_pressed.connect(_on_interact_triggered)
	hud.save_requested.connect(_on_save_requested)
	hud.load_requested.connect(_on_load_requested)
	hud.new_game_requested.connect(_on_new_game_requested)
	hud.chapter_switch_requested.connect(_on_chapter_switch_requested)
	hud.retry_checkpoint_requested.connect(_on_retry_checkpoint)
	rook.interact_requested.connect(_on_interact_triggered)
	rook.player_defeated.connect(_on_player_defeated)

	for en: CharacterBody3D in [enemy_bailiff, enemy_captain, enemy_cassian, enemy_inquisitor]:
		en.add_to_group("harrow_enemies")
		en.enemy_defeated.connect(_on_any_enemy_defeated)
		_deactivate_enemy(en)

	enemy_cassian.boss_phase_changed.connect(_on_boss_phase_changed)
	GameState.inquisitor_alerted.connect(_on_inquisitor_alerted)

	_mount_optional_village_kit()
	GameState.load_game()
	GameState.active_scene_path = GameState.ARC1_SCENE_PATH
	if GameState.has_saved_pos and not GameState.active_quest_id.begins_with("arc2_"):
		rook.global_position = GameState.saved_player_pos
		_checkpoint_pos = GameState.saved_player_pos
	else:
		_checkpoint_pos = rook.global_position

	_sync_world_to_quest_state()
	_restore_encounter_from_state()

	if not GameState.cold_open_seen:
		var cold: Dictionary = DataRegistry.get_dialogue("cold_open")
		hud.start_cold_open(cold.get("lines", []) as Array)
	else:
		_sync_objective_text()


func _process(delta: float) -> void:
	GameState.record_play_tick(delta)
	_update_nearest_interactable()


func _update_nearest_interactable() -> void:
	var best: Node3D = null
	var best_dist: float = 999.0
	for b: Node3D in _all_beacons:
		if b != null and b.has_method("is_player_in_range") and b.is_player_in_range(rook.global_position):
			var d: float = rook.global_position.distance_to(b.global_position)
			if d < best_dist:
				best_dist = d
				best = b
	_nearest_beacon = best
	if _nearest_beacon != null:
		hud.set_interact_prompt(String(_nearest_beacon.get("prompt_label")))
	else:
		hud.set_interact_prompt("")


func _on_cold_open_finished() -> void:
	GameState.cold_open_seen = true
	_sync_objective_text()
	GameState.save_game()


func _on_interact_triggered() -> void:
	if _nearest_beacon == null:
		return
	var iid: String = String(_nearest_beacon.get("interact_id"))
	match iid:
		"npc_lise":
			_start_dialogue("arc1_parish_lise")
		"clue_missing_name":
			GameState.record_clue(
				"clue_missing_name",
				"Gallowmere Parish Book",
				"Rook Halden's name is absent from the Tithe Register, yet Thomas lit one autumn candle every year."
			)
			_advance_step_if("inspect_parish_ledger")
			_activate_enemy(enemy_bailiff, "harrow_warden_scout")
			if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
				impact_ctrl.trigger_finisher_cutin("CLUE — UNWRITTEN LEDGER", rook.camera)
		"shrine_warden_bell":
			_start_dialogue("arc1_warden_camp")
		"npc_father":
			_start_dialogue("arc1_fathers_stand")
		"echo_thomas_lantern":
			GameState.mark_father_fallen()
			GameState.mark_thomas_removed()
			beacon_father.set_npc_removed(true)
			GameState.record_clue(
				"echo_thomas_lantern",
				"Grave Echo — Thomas Halden",
				"Beneath the autumn stone, Thomas's final defiance erupts in black-gold Gravefire from the spade."
			)
			GameState.grant_skill_direct("gravefire_buried_hands")
			GameState.add_overburn(24.0)
			if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
				impact_ctrl.trigger_finisher_cutin("AWAKENED — BURIED HANDS", rook.camera)
			_complete_current_quest()
		"npc_cassian":
			_start_dialogue("arc1_cassian_duel")
		"npc_bram_sable":
			_start_dialogue("arc1_marsh_bram_sable")
		"shrine_marsh_brazier":
			rook.cool_overburn_at_shrine()
			if impact_ctrl and impact_ctrl.has_method("trigger_parry_impact"):
				impact_ctrl.trigger_parry_impact(rook.camera)
			if GameState.active_quest_id == "arc1_q5_marsh_sanctuary":
				_complete_current_quest()
			else:
				GameState.set_objective("Overburn cooled and wounds mended at Bram's Brazier.")


func _start_dialogue(dialogue_id: String) -> void:
	var dlg: Dictionary = DataRegistry.get_dialogue(dialogue_id)
	if dlg.is_empty():
		return
	_active_dialogue_id = dialogue_id
	var raw_lines: Array = dlg.get("lines", []) as Array
	_dialogue_lines = raw_lines.duplicate()
	if GameState.is_journal_charred() and dlg.has("charred_warning_line"):
		_dialogue_lines.append({
			"speaker": "Memory Ash",
			"text": String(dlg.get("charred_warning_line", "")),
		})
	_dialogue_choices = dlg.get("choices", []) as Array
	_dialogue_idx = 0
	rook.movement_frozen = true
	if not _dialogue_lines.is_empty():
		var line: Dictionary = _dialogue_lines[0] as Dictionary
		var show_choices: Array = _dialogue_choices if (_dialogue_lines.size() == 1) else []
		hud.show_dialogue_line(String(line.get("speaker", "")), String(line.get("text", "")), show_choices)


func _on_advance_dialogue() -> void:
	_dialogue_idx += 1
	if _dialogue_idx < _dialogue_lines.size():
		var line: Dictionary = _dialogue_lines[_dialogue_idx] as Dictionary
		var is_last: bool = (_dialogue_idx == _dialogue_lines.size() - 1)
		var show_choices: Array = _dialogue_choices if (is_last and not _dialogue_choices.is_empty()) else []
		hud.show_dialogue_line(String(line.get("speaker", "")), String(line.get("text", "")), show_choices)
	else:
		_finish_active_dialogue()


func _on_dialogue_choice_selected(choice_data: Dictionary) -> void:
	GameState.adjust_meters(
		int(choice_data.get("station_delta", 0)),
		int(choice_data.get("legend_delta", 0)),
		0
	)
	_dialogue_choices = []
	var reply: String = String(choice_data.get("reply", ""))
	if reply != "":
		hud.show_dialogue_line("Reaction", reply, [])
	else:
		_finish_active_dialogue()


func _finish_active_dialogue() -> void:
	hud.hide_dialogue()
	rook.movement_frozen = false
	match _active_dialogue_id:
		"arc1_parish_lise":
			_advance_step_if("speak_lise")
		"arc1_warden_camp":
			_advance_step_if("reach_tithe_shrine")
			_activate_enemy(enemy_captain, "harrow_warden_captain")
		"arc1_fathers_stand":
			GameState.mark_father_fallen()
			beacon_father.set_npc_fallen(true)
			GameState.record_clue(
				"clue_autumn_candle",
				"Autumn Candle Stone",
				"Thomas never marked Rook's birthday—only lit one candle every autumn over a small buried ring."
			)
			_advance_step_if("enter_graveyard")
			GameState.save_game()
		"arc1_cassian_duel":
			_advance_step_if("confront_cassian")
			_activate_enemy(enemy_cassian, "boss_cassian_veyre")
		"arc1_marsh_bram_sable":
			_advance_step_if("reach_marsh_hut")
	_sync_world_to_quest_state()


func _deactivate_enemy(en: CharacterBody3D) -> void:
	en.set("combat_engaged", false)
	en.visible = false
	en.set_physics_process(false)
	en.collision_layer = 0


func _activate_enemy(en: CharacterBody3D, enemy_id_str: String) -> void:
	_checkpoint_pos = rook.global_position
	_active_enemy_node = en
	en.visible = true
	en.set_physics_process(true)
	en.collision_layer = 4
	en.load_enemy_config(enemy_id_str)
	en.begin_duel()
	GameState.set_active_encounter(enemy_id_str, true)
	rook.set_target_enemy(en)
	hud.bind_active_enemy(en)
	GameState.save_game()


func _restore_encounter_from_state() -> void:
	for en: CharacterBody3D in [enemy_bailiff, enemy_captain, enemy_cassian, enemy_inquisitor]:
		_deactivate_enemy(en)
	_active_enemy_node = null

	var eid: String = GameState.active_enemy_id
	var qid: String = GameState.active_quest_id
	var sidx: int = GameState.active_step_idx

	if not GameState.active_enemy_engaged or eid == "":
		if qid == "arc1_q1_parish_parley" and sidx >= 2:
			eid = "harrow_warden_scout"
		elif qid == "arc1_q2_return_the_ember" and sidx >= 1:
			eid = "harrow_warden_captain"
		elif qid == "arc1_q4_cassian_duel" and sidx >= 1:
			eid = "boss_cassian_veyre"
		elif GameState.inquisitor_spawned and GameState.father_fallen and eid == "tithe_inquisitor":
			eid = "tithe_inquisitor"

	match eid:
		"harrow_warden_scout":
			_activate_enemy(enemy_bailiff, "harrow_warden_scout")
		"harrow_warden_captain":
			_activate_enemy(enemy_captain, "harrow_warden_captain")
		"boss_cassian_veyre":
			_activate_enemy(enemy_cassian, "boss_cassian_veyre")
		"tithe_inquisitor":
			_activate_enemy(enemy_inquisitor, "tithe_inquisitor")
		_:
			GameState.set_active_encounter("", false)
			hud.bind_active_enemy(null)


func _on_player_defeated() -> void:
	hud.show_defeat_screen()


func _on_retry_checkpoint() -> void:
	rook.reset_after_defeat(_checkpoint_pos)
	if _active_enemy_node != null and is_instance_valid(_active_enemy_node):
		_active_enemy_node.reset_for_checkpoint()
		rook.set_target_enemy(_active_enemy_node)
		hud.bind_active_enemy(_active_enemy_node)
	else:
		hud.bind_active_enemy(null)


func _on_any_enemy_defeated(defeated_id: String) -> void:
	if _active_enemy_node != null and String(_active_enemy_node.get("enemy_id")) == defeated_id:
		_active_enemy_node = null
	GameState.set_active_encounter("", false)
	hud.bind_active_enemy(null)

	var en_data: Dictionary = DataRegistry.get_enemy(defeated_id)
	var rewards: Dictionary = en_data.get("rewards", {}) as Dictionary
	GameState.adjust_meters(
		int(rewards.get("station_delta", 0)),
		int(rewards.get("legend_delta", 10)),
		0
	)
	var sp_gain: int = int(rewards.get("skill_points", 0))
	if sp_gain > 0:
		GameState.skill_points += sp_gain
		GameState.emit_signal("skills_changed")

	if defeated_id == "harrow_warden_scout" and GameState.active_quest_id == "arc1_q1_parish_parley":
		_complete_current_quest()
	elif defeated_id == "harrow_warden_captain" and GameState.active_quest_id == "arc1_q2_return_the_ember":
		GameState.mark_village_freed("gallowmere_arc1")
		if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
			impact_ctrl.trigger_finisher_cutin("GALLOWMERE EMBER RETURNED", rook.camera)
		_complete_current_quest()
	elif defeated_id == "boss_cassian_veyre" and GameState.active_quest_id == "arc1_q4_cassian_duel":
		GameState.mark_lise_taken()
		beacon_lise.set_npc_removed(true)
		if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
			impact_ctrl.trigger_finisher_cutin("LISE TAKEN TO VAUNT", rook.camera)
		_complete_current_quest()


func _on_boss_phase_changed(_phase_num: int, cutin_title: String) -> void:
	if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
		impact_ctrl.trigger_finisher_cutin(cutin_title, rook.camera)


func _on_inquisitor_alerted() -> void:
	if not GameState.father_fallen:
		return
	if int(enemy_inquisitor.get("hp")) <= 0 or not enemy_inquisitor.visible:
		enemy_inquisitor.global_position = rook.global_position + Vector3(0.0, 0.2, -9.0)
		_activate_enemy(enemy_inquisitor, "tithe_inquisitor")
		GameState.set_objective("Suspicion >= 60%! Defeat the Register Inquisitor!")


func _advance_step_if(step_id: String) -> void:
	var q: Dictionary = DataRegistry.get_quest(GameState.active_quest_id)
	var steps: Array = q.get("steps", []) as Array
	if GameState.active_step_idx < steps.size():
		var cur_step: Dictionary = steps[GameState.active_step_idx] as Dictionary
		if String(cur_step.get("id", "")) == step_id:
			GameState.active_step_idx += 1
	_sync_objective_text()
	_sync_world_to_quest_state()


func _complete_current_quest() -> void:
	var cur_id: String = GameState.active_quest_id
	var q: Dictionary = DataRegistry.get_quest(cur_id)
	var rewards: Dictionary = q.get("rewards", {}) as Dictionary
	if not rewards.is_empty():
		GameState.adjust_meters(
			int(rewards.get("station_delta", 0)),
			int(rewards.get("legend_delta", 0)),
			0
		)
		var sp: int = int(rewards.get("skill_points", 0))
		if sp > 0:
			GameState.skill_points += sp
			GameState.emit_signal("skills_changed")

	var idx: int = QUEST_ORDER.find(cur_id)
	var next_id: String = "arc1_complete"
	if idx >= 0 and idx + 1 < QUEST_ORDER.size():
		next_id = QUEST_ORDER[idx + 1]
	GameState.complete_quest_and_advance(cur_id, next_id)
	GameState.saved_player_pos = rook.global_position
	GameState.save_game()

	# Auto-continue directly into Arc 2 once Arc 1 finishes!
	if cur_id == "arc1_q5_marsh_sanctuary":
		if GameState.enter_arc2_preserving_progress():
			get_tree().change_scene_to_file(GameState.ARC2_SCENE_PATH)
			return

	_sync_objective_text()
	_sync_world_to_quest_state()


func _sync_objective_text() -> void:
	if GameState.active_quest_id == "arc1_complete":
		GameState.set_objective("Arc 1 Complete! Continue to Arc 2: The Nameless Knight.")
		return
	var q: Dictionary = DataRegistry.get_quest(GameState.active_quest_id)
	var steps: Array = q.get("steps", []) as Array
	if GameState.active_step_idx >= 0 and GameState.active_step_idx < steps.size():
		var step: Dictionary = steps[GameState.active_step_idx] as Dictionary
		GameState.set_objective("[%s] %s" % [String(q.get("title", "Arc 1")), String(step.get("objective", ""))])


func _sync_world_to_quest_state() -> void:
	beacon_father.set_npc_removed(GameState.thomas_removed)
	if not GameState.thomas_removed:
		beacon_father.set_npc_fallen(GameState.father_fallen)
	beacon_lise.set_npc_removed(GameState.lise_taken)

	for b: Node3D in _all_beacons:
		if b != null and b.has_method("set_beacon_active"):
			b.set_beacon_active(false)

	var qid: String = GameState.active_quest_id
	var sidx: int = GameState.active_step_idx
	if qid == "arc1_q1_parish_parley":
		if sidx == 0:
			beacon_lise.set_beacon_active(true)
		elif sidx == 1:
			beacon_ledger.set_beacon_active(true)
	elif qid == "arc1_q2_return_the_ember":
		if sidx == 0:
			beacon_bell.set_beacon_active(true)
	elif qid == "arc1_q3_grave_echo_father":
		if sidx == 0:
			beacon_father.set_beacon_active(true)
		elif sidx == 1:
			beacon_echo.set_beacon_active(true)
	elif qid == "arc1_q4_cassian_duel":
		if sidx == 0:
			beacon_cassian.set_beacon_active(true)
	elif qid == "arc1_q5_marsh_sanctuary":
		if sidx == 0:
			beacon_bram.set_beacon_active(true)
		elif sidx == 1:
			beacon_brazier.set_beacon_active(true)
	else:
		beacon_brazier.set_beacon_active(true)


func _on_save_requested() -> void:
	GameState.saved_player_pos = rook.global_position
	GameState.active_scene_path = GameState.ARC1_SCENE_PATH
	GameState.save_game()


func _on_load_requested() -> void:
	if GameState.load_game():
		if GameState.active_scene_path != GameState.ARC1_SCENE_PATH:
			get_tree().change_scene_to_file(GameState.active_scene_path)
			return
		if GameState.has_saved_pos:
			rook.global_position = GameState.saved_player_pos
			_checkpoint_pos = GameState.saved_player_pos
		_sync_objective_text()
		_sync_world_to_quest_state()
		_restore_encounter_from_state()


func _on_new_game_requested() -> void:
	GameState.reset_new_game()
	rook.reset_after_defeat(Vector3(0.0, 0.2, 16.0))
	_checkpoint_pos = rook.global_position
	for en: CharacterBody3D in [enemy_bailiff, enemy_captain, enemy_cassian, enemy_inquisitor]:
		_deactivate_enemy(en)
	_active_enemy_node = null
	hud.bind_active_enemy(null)
	_sync_objective_text()
	_sync_world_to_quest_state()
	var cold: Dictionary = DataRegistry.get_dialogue("cold_open")
	hud.start_cold_open(cold.get("lines", []) as Array)


func _on_cycle_quality() -> void:
	_quality_idx = (_quality_idx + 1) % 3
	GameState.apply_quality_preset(_quality_idx)
	GameState.save_settings()


func _on_chapter_switch_requested(scene_path: String) -> void:
	if scene_path != "" and ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)


func _mount_optional_village_kit() -> void:
	var dir_path: String = "res://assets/environments/gallowmere_village"
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	var offset_x: float = -12.0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and (fname.ends_with(".glb") or fname.ends_with(".gltf") or fname.ends_with(".tscn")):
			var res: Resource = load(dir_path.path_join(fname))
			if res is PackedScene:
				var inst: Node3D = (res as PackedScene).instantiate() as Node3D
				if inst != null:
					inst.position = Vector3(offset_x, 0.0, -4.0)
					village_mount.add_child(inst)
					offset_x += 7.5
		fname = dir.get_next()
	dir.list_dir_end()
