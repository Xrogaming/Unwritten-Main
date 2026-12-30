extends Node3D

# Orchestrates Arc 4: The Shattered Register (Archive Vault, Thomas's buried ring truth,
# Vault Executor boss, King Aldric IV duel, and auto-transition into Arc 5: The Gravedigger's Crown).

const QUEST_ORDER: Array[String] = [
	"arc4_q1_sunken_steps",
	"arc4_q2_buried_ring",
	"arc4_q3_cassian_pact",
	"arc4_q4_oath_of_ash",
	"arc4_q5_aldric_audition",
]

@onready var hud: CanvasLayer = $TouchHUD
@onready var impact_ctrl: CanvasLayer = $ImpactFrameController
@onready var rook: CharacterBody3D = $Rook
@onready var kit_mount: Node3D = $RegisterWorld/OptionalMegaKitMount

@onready var enemy_sentinel: CharacterBody3D = $Enemies/ArchiveSentinel
@onready var enemy_assassin: CharacterBody3D = $Enemies/BlackInkBlade
@onready var enemy_executor: CharacterBody3D = $Enemies/VaultExecutor
@onready var enemy_king: CharacterBody3D = $Enemies/KingAldricIV

@onready var beacon_bram: Node3D = $Interactables/BramVaultBeacon
@onready var beacon_ring: Node3D = $Interactables/BuriedRingBeacon
@onready var beacon_isolde: Node3D = $Interactables/IsoldeVaultBeacon
@onready var beacon_executor: Node3D = $Interactables/ExecutorBeacon
@onready var beacon_king: Node3D = $Interactables/KingAldricBeacon

var _all_beacons: Array[Node3D] = []
var _nearest_beacon: Node3D = null
var _active_enemy_node: CharacterBody3D = null
var _checkpoint_pos: Vector3 = Vector3(0.0, 0.2, 22.0)

var _dialogue_lines: Array = []
var _dialogue_choices: Array = []
var _dialogue_idx: int = 0
var _active_dialogue_id: String = ""
var _quality_idx: int = 1


func _ready() -> void:
	get_tree().paused = false
	AudioManager.set_track("vault")
	_all_beacons = [beacon_bram, beacon_ring, beacon_isolde, beacon_executor, beacon_king]

	hud.quality_cycle_requested.connect(_on_cycle_quality)
	hud.dialogue_advance_requested.connect(_on_advance_dialogue)
	hud.dialogue_choice_selected.connect(_on_dialogue_choice_selected)
	hud.interact_pressed.connect(_on_interact_triggered)
	hud.save_requested.connect(_on_save_requested)
	hud.load_requested.connect(_on_load_requested)
	hud.new_game_requested.connect(_on_restart_arc4_requested)
	hud.chapter_switch_requested.connect(_on_chapter_switch_requested)
	hud.retry_checkpoint_requested.connect(_on_retry_checkpoint)
	rook.interact_requested.connect(_on_interact_triggered)
	rook.player_defeated.connect(_on_player_defeated)

	for en: CharacterBody3D in [enemy_sentinel, enemy_assassin, enemy_executor, enemy_king]:
		en.add_to_group("harrow_enemies")
		en.enemy_defeated.connect(_on_any_enemy_defeated)
		_deactivate_enemy(en)

	enemy_executor.boss_phase_changed.connect(_on_boss_phase_changed)
	enemy_king.boss_phase_changed.connect(_on_boss_phase_changed)

	_mount_optional_kit()
	GameState.active_scene_path = GameState.ARC4_SCENE_PATH
	if not QUEST_ORDER.has(GameState.active_quest_id) and GameState.active_quest_id != "arc4_complete":
		if GameState.is_arc4_unlocked():
			GameState.enter_arc4_preserving_progress()
	elif GameState.has_saved_pos and GameState.active_quest_id.begins_with("arc4_"):
		rook.global_position = GameState.saved_player_pos
		_checkpoint_pos = GameState.saved_player_pos
	else:
		_checkpoint_pos = rook.global_position

	_sync_objective_text()
	_sync_world_to_quest_state()
	_restore_encounter_from_state()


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


func _on_interact_triggered() -> void:
	if _nearest_beacon == null:
		return
	var iid: String = String(_nearest_beacon.get("interact_id"))
	match iid:
		"npc_bram_vault":
			_start_dialogue("arc4_bram_vault")
		"echo_buried_ring":
			GameState.record_clue(
				"clue_buried_ring",
				"Thomas's Buried Ring — Un-Named Bloodline",
				"The ring matches the oldest seal of the Crown. Rook was hidden in Gallowmere the night Regent Varek purged the line."
			)
			rook.cool_overburn_at_shrine()
			if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
				impact_ctrl.trigger_finisher_cutin("TRUTH — THE AUTUMN RING", rook.camera)
			_complete_current_quest()
		"npc_isolde_vault":
			_start_dialogue("arc4_isolde_pact")
		"npc_executor":
			_start_dialogue("arc4_executor_stand")
		"npc_king_aldric":
			_start_dialogue("arc4_king_aldric")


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
		"arc4_bram_vault":
			_advance_step_if("speak_bram_vault")
			_activate_enemy(enemy_sentinel, "archive_sentinel")
		"arc4_isolde_pact":
			_advance_step_if("speak_isolde_vault")
			_activate_enemy(enemy_assassin, "black_ink_assassin")
		"arc4_executor_stand":
			_advance_step_if("confront_executor")
			_activate_enemy(enemy_executor, "boss_vault_executor")
		"arc4_king_aldric":
			_advance_step_if("confront_king_aldric")
			_activate_enemy(enemy_king, "boss_king_aldric")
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
	for en: CharacterBody3D in [enemy_sentinel, enemy_assassin, enemy_executor, enemy_king]:
		_deactivate_enemy(en)
	_active_enemy_node = null

	var eid: String = GameState.active_enemy_id
	var qid: String = GameState.active_quest_id
	var sidx: int = GameState.active_step_idx

	if not GameState.active_enemy_engaged or eid == "":
		if qid == "arc4_q1_sunken_steps" and sidx >= 1:
			eid = "archive_sentinel"
		elif qid == "arc4_q3_cassian_pact" and sidx >= 1:
			eid = "black_ink_assassin"
		elif qid == "arc4_q4_oath_of_ash" and sidx >= 1:
			eid = "boss_vault_executor"
		elif qid == "arc4_q5_aldric_audition" and sidx >= 1:
			eid = "boss_king_aldric"

	match eid:
		"archive_sentinel":
			_activate_enemy(enemy_sentinel, "archive_sentinel")
		"black_ink_assassin":
			_activate_enemy(enemy_assassin, "black_ink_assassin")
		"boss_vault_executor":
			_activate_enemy(enemy_executor, "boss_vault_executor")
		"boss_king_aldric":
			_activate_enemy(enemy_king, "boss_king_aldric")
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
		int(rewards.get("legend_delta", 12)),
		0
	)
	var sp_gain: int = int(rewards.get("skill_points", 0))
	if sp_gain > 0:
		GameState.skill_points += sp_gain
		GameState.emit_signal("skills_changed")

	if defeated_id == "archive_sentinel" and GameState.active_quest_id == "arc4_q1_sunken_steps":
		_complete_current_quest()
	elif defeated_id == "black_ink_assassin" and GameState.active_quest_id == "arc4_q3_cassian_pact":
		_complete_current_quest()
	elif defeated_id == "boss_vault_executor" and GameState.active_quest_id == "arc4_q4_oath_of_ash":
		if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
			impact_ctrl.trigger_finisher_cutin("FOLIO SECURED", rook.camera)
		_complete_current_quest()
	elif defeated_id == "boss_king_aldric" and GameState.active_quest_id == "arc4_q5_aldric_audition":
		GameState.mark_village_freed("shattered_register_arc4")
		if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
			impact_ctrl.trigger_finisher_cutin("REGISTER SHATTERED", rook.camera)
		_complete_current_quest()


func _on_boss_phase_changed(_phase_num: int, cutin_title: String) -> void:
	if impact_ctrl and impact_ctrl.has_method("trigger_finisher_cutin"):
		impact_ctrl.trigger_finisher_cutin(cutin_title, rook.camera)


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
	var next_id: String = "arc4_complete"
	if idx >= 0 and idx + 1 < QUEST_ORDER.size():
		next_id = QUEST_ORDER[idx + 1]
	GameState.complete_quest_and_advance(cur_id, next_id)
	GameState.saved_player_pos = rook.global_position
	GameState.save_game()

	if cur_id == "arc4_q5_aldric_audition":
		if GameState.enter_arc5_preserving_progress():
			get_tree().change_scene_to_file(GameState.ARC5_SCENE_PATH)
			return

	_sync_objective_text()
	_sync_world_to_quest_state()


func _sync_objective_text() -> void:
	if GameState.active_quest_id == "arc4_complete":
		GameState.set_objective("Arc 4 Complete! Ascend into Arc 5: The Gravedigger's Crown.")
		return
	var q: Dictionary = DataRegistry.get_quest(GameState.active_quest_id)
	var steps: Array = q.get("steps", []) as Array
	if GameState.active_step_idx >= 0 and GameState.active_step_idx < steps.size():
		var step: Dictionary = steps[GameState.active_step_idx] as Dictionary
		GameState.set_objective("[%s] %s" % [String(q.get("title", "Arc 4")), String(step.get("objective", ""))])


func _sync_world_to_quest_state() -> void:
	for b: Node3D in _all_beacons:
		if b != null and b.has_method("set_beacon_active"):
			b.set_beacon_active(false)

	var qid: String = GameState.active_quest_id
	var sidx: int = GameState.active_step_idx
	if qid == "arc4_q1_sunken_steps":
		if sidx == 0:
			beacon_bram.set_beacon_active(true)
	elif qid == "arc4_q2_buried_ring":
		beacon_ring.set_beacon_active(true)
	elif qid == "arc4_q3_cassian_pact":
		if sidx == 0:
			beacon_isolde.set_beacon_active(true)
	elif qid == "arc4_q4_oath_of_ash":
		if sidx == 0:
			beacon_executor.set_beacon_active(true)
	elif qid == "arc4_q5_aldric_audition":
		if sidx == 0:
			beacon_king.set_beacon_active(true)
	else:
		beacon_king.set_beacon_active(true)


func _on_save_requested() -> void:
	GameState.saved_player_pos = rook.global_position
	GameState.active_scene_path = GameState.ARC4_SCENE_PATH
	GameState.save_game()


func _on_load_requested() -> void:
	if GameState.load_game():
		if GameState.active_scene_path != GameState.ARC4_SCENE_PATH:
			get_tree().change_scene_to_file(GameState.active_scene_path)
			return
		if GameState.has_saved_pos and GameState.active_quest_id.begins_with("arc4_"):
			rook.global_position = GameState.saved_player_pos
			_checkpoint_pos = GameState.saved_player_pos
		_sync_objective_text()
		_sync_world_to_quest_state()
		_restore_encounter_from_state()


func _on_restart_arc4_requested() -> void:
	if GameState.restart_arc4_chapter():
		rook.reset_after_defeat(Vector3(0.0, 0.2, 22.0))
		_checkpoint_pos = rook.global_position
		for en: CharacterBody3D in [enemy_sentinel, enemy_assassin, enemy_executor, enemy_king]:
			_deactivate_enemy(en)
		_active_enemy_node = null
		hud.bind_active_enemy(null)
		_sync_objective_text()
		_sync_world_to_quest_state()


func _on_chapter_switch_requested(scene_path: String) -> void:
	if scene_path != "" and ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)


func _on_cycle_quality() -> void:
	_quality_idx = (_quality_idx + 1) % 3
	GameState.apply_quality_preset(_quality_idx)
	GameState.save_settings()


func _mount_optional_kit() -> void:
	var dir_path: String = "res://assets/environments/shattered_register"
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
					kit_mount.add_child(inst)
					offset_x += 7.5
		fname = dir.get_next()
	dir.list_dir_end()
