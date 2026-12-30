extends Node

signal meters_changed(station: int, legend: int, suspicion: int, overburn: float)
signal quality_preset_changed(preset_name: String)
signal quest_step_updated(step_title: String)
signal skills_changed
signal journal_updated
signal inquisitor_alerted
signal save_status_changed(message: String)
signal settings_changed
signal story_flags_changed

enum QualityPreset {
	LOW_30FPS,
	BALANCED,
	HIGH_60FPS,
}

const SAVE_SLOT_DEFAULT: String = "user://unwritten_save_slot_1.json"
const SETTINGS_PATH: String = "user://unwritten_settings.json"
const ARC1_SCENE_PATH: String = "res://scenes/arc1/gallowmere_arc1.tscn"
const ARC2_SCENE_PATH: String = "res://scenes/arc2/ducal_marches_arc2.tscn"
const ARC3_SCENE_PATH: String = "res://scenes/arc3/vaunt_capital_arc3.tscn"
const ARC4_SCENE_PATH: String = "res://scenes/arc4/shattered_register_arc4.tscn"
const ARC5_SCENE_PATH: String = "res://scenes/arc5/eclipse_spire_arc5.tscn"

var station: int = 0
var legend: int = 10
var suspicion: int = 0
var overburn: float = 0.0
var max_overburn: float = 100.0

var skill_points: int = 1
var unlocked_skills: Array[String] = []
var discovered_clues: Array[String] = []
var journal_entries: Array[Dictionary] = []
var completed_quests: Array[String] = []
var villages_freed: Array[String] = []
var quest_elapsed_seconds: Dictionary = {}

var active_quest_id: String = "arc1_q1_parish_parley"
var active_step_idx: int = 0
var active_scene_path: String = ARC1_SCENE_PATH
var active_enemy_id: String = ""
var active_enemy_engaged: bool = false

var cold_open_seen: bool = false
var father_fallen: bool = false
var thomas_removed: bool = false
var lise_taken: bool = false
var arc1_completed: bool = false
var arc2_completed: bool = false
var arc3_completed: bool = false
var arc4_completed: bool = false
var game_completed: bool = false
var chosen_ending_id: String = ""
var chosen_ending_title: String = ""
var chosen_ending_epilogue: String = ""
var inquisitor_spawned: bool = false

var saved_player_pos: Vector3 = Vector3(0.0, 0.2, 16.0)
var has_saved_pos: bool = false

var active_quality: QualityPreset = QualityPreset.BALANCED
var active_lighting_preset: String = "rain"
var current_objective: String = "Speak with Lise near the cottage on Old Parish Row."

# Settings (persisted separately so restarting a save keeps player preferences)
var music_volume: float = 0.65
var sfx_volume: float = 0.85
var vibration_enabled: bool = true
var parry_window_bonus: float = 0.0


func _ready() -> void:
	load_settings()
	apply_quality_preset(active_quality)


func has_magic_awakened() -> bool:
	return father_fallen


func is_arc2_unlocked() -> bool:
	return arc1_completed or completed_quests.has("arc1_q5_marsh_sanctuary")


func is_arc3_unlocked() -> bool:
	return arc2_completed or completed_quests.has("arc2_q5_silver_eclipse")


func is_arc4_unlocked() -> bool:
	return arc3_completed or completed_quests.has("arc3_q5_harrow_reckoning")


func is_arc5_unlocked() -> bool:
	return arc4_completed or completed_quests.has("arc4_q5_aldric_audition")


func get_current_arc_number() -> int:
	match active_scene_path:
		ARC2_SCENE_PATH:
			return 2
		ARC3_SCENE_PATH:
			return 3
		ARC4_SCENE_PATH:
			return 4
		ARC5_SCENE_PATH:
			return 5
		_:
			return 1


func is_valid_scene_path(path: String) -> bool:
	return path == ARC1_SCENE_PATH or path == ARC2_SCENE_PATH or path == ARC3_SCENE_PATH or path == ARC4_SCENE_PATH or path == ARC5_SCENE_PATH


func get_station_rank_name() -> String:
	if station < 5:
		return "Unwritten"
	elif station < 20:
		return "Commoner"
	elif station < 35:
		return "Burgher"
	elif station < 50:
		return "Tithe Clergy"
	elif station < 65:
		return "Knight"
	elif station < 80:
		return "Lesser Nobility"
	elif station < 95:
		return "High House"
	return "Sovereign"


func record_play_tick(delta: float) -> void:
	if active_quest_id == "" or active_quest_id.ends_with("_complete"):
		return
	var prev: float = float(quest_elapsed_seconds.get(active_quest_id, 0.0))
	quest_elapsed_seconds[active_quest_id] = prev + delta


func get_measured_quest_label(quest_id: String) -> String:
	var sec: float = float(quest_elapsed_seconds.get(quest_id, 0.0))
	if sec < 1.0:
		return "Unmeasured"
	var mins: int = int(sec / 60.0)
	var rem_s: int = int(sec) % 60
	return "%dm %02ds measured" % [mins, rem_s]


func get_total_measured_playtime_label() -> String:
	var total_sec: float = 0.0
	for k: Variant in quest_elapsed_seconds.keys():
		total_sec += maxf(0.0, float(quest_elapsed_seconds[k]))
	if total_sec < 1.0:
		return "Unmeasured"
	var hrs: int = int(total_sec / 3600.0)
	var mins: int = int(fmod(total_sec, 3600.0) / 60.0)
	var rem_s: int = int(total_sec) % 60
	if hrs > 0:
		return "%dh %02dm %02ds measured" % [hrs, mins, rem_s]
	return "%dm %02ds measured" % [mins, rem_s]


func adjust_meters(d_station: int, d_legend: int, d_suspicion: int) -> void:
	var final_station: int = d_station
	var final_legend: int = d_legend
	var final_suspicion: int = d_suspicion

	if final_station > 0:
		final_station += int(get_skill_bonus("bonus_station_gain", 0.0))
	if final_legend > 0:
		final_legend += int(get_skill_bonus("bonus_legend_gain", 0.0))
	if final_suspicion > 0:
		var red: float = clampf(get_skill_bonus("suspicion_reduction_mult", 0.0), 0.0, 0.75)
		final_suspicion = maxi(1, int(round(float(final_suspicion) * (1.0 - red))))

	station = clampi(station + final_station, -100, 100)
	legend = clampi(legend + final_legend, 0, 100)
	suspicion = clampi(suspicion + final_suspicion, 0, 100)
	emit_signal("meters_changed", station, legend, suspicion, overburn)

	if suspicion >= 60 and not inquisitor_spawned and father_fallen:
		inquisitor_spawned = true
		emit_signal("inquisitor_alerted")


func add_overburn(amount: float) -> void:
	if not father_fallen:
		return
	overburn = clampf(overburn + amount, 0.0, max_overburn)
	emit_signal("meters_changed", station, legend, suspicion, overburn)


func cool_overburn(amount: float) -> void:
	overburn = clampf(overburn - amount, 0.0, max_overburn)
	suspicion = maxi(0, suspicion - 15)
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("journal_updated")


func is_journal_charred() -> bool:
	return overburn >= 65.0


func set_objective(text: String) -> void:
	current_objective = text
	emit_signal("quest_step_updated", text)


func set_active_encounter(enemy_id_str: String, engaged: bool) -> void:
	active_enemy_id = enemy_id_str
	active_enemy_engaged = engaged


func mark_father_fallen() -> void:
	if not father_fallen:
		father_fallen = true
		emit_signal("story_flags_changed")
		emit_signal("skills_changed")


func mark_thomas_removed() -> void:
	if not thomas_removed:
		thomas_removed = true
		emit_signal("story_flags_changed")


func mark_lise_taken() -> void:
	if not lise_taken:
		lise_taken = true
		emit_signal("story_flags_changed")


func has_skill(skill_id: String) -> bool:
	return unlocked_skills.has(skill_id)


func unlock_skill(skill_id: String, cost: int) -> bool:
	if unlocked_skills.has(skill_id):
		return false
	if skill_points < cost:
		return false
	skill_points -= cost
	unlocked_skills.append(skill_id)
	emit_signal("skills_changed")
	return true


func grant_skill_direct(skill_id: String) -> void:
	if not unlocked_skills.has(skill_id):
		unlocked_skills.append(skill_id)
		emit_signal("skills_changed")


func get_skill_bonus(bonus_key: String, default_val: float = 0.0) -> float:
	var tree: Dictionary = DataRegistry.get_skill_tree("rook_skill_trees")
	var branches: Dictionary = tree.get("branches", {}) as Dictionary
	var total: float = default_val
	for branch_key: Variant in branches.keys():
		var branch: Dictionary = branches[branch_key] as Dictionary
		var nodes: Array = branch.get("nodes", []) as Array
		for node_var: Variant in nodes:
			var n: Dictionary = node_var as Dictionary
			if unlocked_skills.has(String(n.get("id", ""))) and n.has(bonus_key):
				total += float(n.get(bonus_key, 0.0))
	return total


func record_clue(clue_id: String, title: String, body: String) -> void:
	if not discovered_clues.has(clue_id):
		discovered_clues.append(clue_id)
		journal_entries.append({
			"id": clue_id,
			"title": title,
			"body": body,
		})
		emit_signal("journal_updated")


func mark_village_freed(area_id: String) -> void:
	if not villages_freed.has(area_id):
		villages_freed.append(area_id)
		emit_signal("journal_updated")


func complete_quest_and_advance(quest_id: String, next_quest_id: String) -> void:
	if not completed_quests.has(quest_id):
		completed_quests.append(quest_id)
	if quest_id == "arc1_q5_marsh_sanctuary":
		arc1_completed = true
	elif quest_id == "arc2_q5_silver_eclipse":
		arc2_completed = true
	elif quest_id == "arc3_q5_harrow_reckoning":
		arc3_completed = true
	elif quest_id == "arc4_q5_aldric_audition":
		arc4_completed = true
	active_quest_id = next_quest_id
	active_step_idx = 0
	active_enemy_id = ""
	active_enemy_engaged = false
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")


func complete_game_with_ending(ending_id: String, title: String, epilogue: String) -> void:
	game_completed = true
	chosen_ending_id = ending_id
	chosen_ending_title = title
	chosen_ending_epilogue = epilogue
	active_quest_id = "arc5_complete"
	active_step_idx = 0
	active_enemy_id = ""
	active_enemy_engaged = false
	save_game()
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")


func export_save_dict() -> Dictionary:
	return {
		"version": 4,
		"station": station,
		"legend": legend,
		"suspicion": suspicion,
		"overburn": overburn,
		"skill_points": skill_points,
		"unlocked_skills": unlocked_skills,
		"discovered_clues": discovered_clues,
		"journal_entries": journal_entries,
		"completed_quests": completed_quests,
		"villages_freed": villages_freed,
		"quest_elapsed_seconds": quest_elapsed_seconds,
		"active_quest_id": active_quest_id,
		"active_step_idx": active_step_idx,
		"active_scene_path": active_scene_path,
		"active_enemy_id": active_enemy_id,
		"active_enemy_engaged": active_enemy_engaged,
		"cold_open_seen": cold_open_seen,
		"father_fallen": father_fallen,
		"thomas_removed": thomas_removed,
		"lise_taken": lise_taken,
		"arc1_completed": arc1_completed,
		"arc2_completed": arc2_completed,
		"arc3_completed": arc3_completed,
		"arc4_completed": arc4_completed,
		"game_completed": game_completed,
		"chosen_ending_id": chosen_ending_id,
		"chosen_ending_title": chosen_ending_title,
		"chosen_ending_epilogue": chosen_ending_epilogue,
		"inquisitor_spawned": inquisitor_spawned,
		"player_pos": [saved_player_pos.x, saved_player_pos.y, saved_player_pos.z],
	}


func import_save_dict(data: Dictionary) -> void:
	station = int(data.get("station", 0))
	legend = int(data.get("legend", 10))
	suspicion = int(data.get("suspicion", 0))
	overburn = float(data.get("overburn", 0.0))
	skill_points = int(data.get("skill_points", 1))

	unlocked_skills.clear()
	for s: Variant in data.get("unlocked_skills", []):
		unlocked_skills.append(String(s))

	discovered_clues.clear()
	for c: Variant in data.get("discovered_clues", []):
		discovered_clues.append(String(c))

	journal_entries.clear()
	for e: Variant in data.get("journal_entries", []):
		if e is Dictionary:
			journal_entries.append(e)

	completed_quests.clear()
	for q: Variant in data.get("completed_quests", []):
		completed_quests.append(String(q))

	villages_freed.clear()
	for v: Variant in data.get("villages_freed", []):
		villages_freed.append(String(v))

	var saved_qsec: Variant = data.get("quest_elapsed_seconds", {})
	if saved_qsec is Dictionary:
		quest_elapsed_seconds = (saved_qsec as Dictionary).duplicate()
	else:
		quest_elapsed_seconds = {}

	active_quest_id = String(data.get("active_quest_id", "arc1_q1_parish_parley"))
	active_step_idx = int(data.get("active_step_idx", 0))
	var sp: String = String(data.get("active_scene_path", ""))
	if is_valid_scene_path(sp):
		active_scene_path = sp
	elif active_quest_id.begins_with("arc5_"):
		active_scene_path = ARC5_SCENE_PATH
	elif active_quest_id.begins_with("arc4_"):
		active_scene_path = ARC4_SCENE_PATH
	elif active_quest_id.begins_with("arc3_"):
		active_scene_path = ARC3_SCENE_PATH
	elif active_quest_id.begins_with("arc2_"):
		active_scene_path = ARC2_SCENE_PATH
	else:
		active_scene_path = ARC1_SCENE_PATH

	var past_arc1: bool = active_quest_id.begins_with("arc2_") or active_quest_id.begins_with("arc3_") or active_quest_id.begins_with("arc4_") or active_quest_id.begins_with("arc5_")
	var past_arc2: bool = active_quest_id.begins_with("arc3_") or active_quest_id.begins_with("arc4_") or active_quest_id.begins_with("arc5_")
	var past_arc3: bool = active_quest_id.begins_with("arc4_") or active_quest_id.begins_with("arc5_")
	var past_arc4: bool = active_quest_id.begins_with("arc5_")

	active_enemy_id = String(data.get("active_enemy_id", ""))
	active_enemy_engaged = bool(data.get("active_enemy_engaged", false))
	cold_open_seen = bool(data.get("cold_open_seen", past_arc1))
	father_fallen = bool(data.get("father_fallen", completed_quests.has("arc1_q3_grave_echo_father") or past_arc1))
	thomas_removed = bool(data.get("thomas_removed", completed_quests.has("arc1_q3_grave_echo_father") or past_arc1))
	lise_taken = bool(data.get("lise_taken", (completed_quests.has("arc1_q4_cassian_duel") or past_arc1) and not completed_quests.has("arc3_q2_prison_bridge")))
	arc1_completed = bool(data.get("arc1_completed", completed_quests.has("arc1_q5_marsh_sanctuary") or past_arc1))
	arc2_completed = bool(data.get("arc2_completed", completed_quests.has("arc2_q5_silver_eclipse") or past_arc2))
	arc3_completed = bool(data.get("arc3_completed", completed_quests.has("arc3_q5_harrow_reckoning") or past_arc3))
	arc4_completed = bool(data.get("arc4_completed", completed_quests.has("arc4_q5_aldric_audition") or past_arc4))
	game_completed = bool(data.get("game_completed", active_quest_id == "arc5_complete"))
	chosen_ending_id = String(data.get("chosen_ending_id", ""))
	chosen_ending_title = String(data.get("chosen_ending_title", ""))
	chosen_ending_epilogue = String(data.get("chosen_ending_epilogue", ""))
	inquisitor_spawned = bool(data.get("inquisitor_spawned", false))

	var pos_arr: Array = data.get("player_pos", [0.0, 0.2, 16.0]) as Array
	if pos_arr.size() >= 3:
		saved_player_pos = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		has_saved_pos = true

	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")


func has_save_file(path: String = SAVE_SLOT_DEFAULT) -> bool:
	return FileAccess.file_exists(path)


func save_game(path: String = SAVE_SLOT_DEFAULT) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		emit_signal("save_status_changed", "Save failed.")
		return false
	f.store_string(JSON.stringify(export_save_dict(), "  "))
	f.close()
	emit_signal("save_status_changed", "Progress saved.")
	return true


func load_game(path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		import_save_dict(parsed as Dictionary)
		emit_signal("save_status_changed", "Save loaded.")
		return true
	return false


func reset_new_game(path: String = SAVE_SLOT_DEFAULT) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	station = 0
	legend = 10
	suspicion = 0
	overburn = 0.0
	skill_points = 1
	unlocked_skills.clear()
	discovered_clues.clear()
	journal_entries.clear()
	completed_quests.clear()
	villages_freed.clear()
	quest_elapsed_seconds = {}
	active_quest_id = "arc1_q1_parish_parley"
	active_step_idx = 0
	active_scene_path = ARC1_SCENE_PATH
	active_enemy_id = ""
	active_enemy_engaged = false
	cold_open_seen = false
	father_fallen = false
	thomas_removed = false
	lise_taken = false
	arc1_completed = false
	arc2_completed = false
	arc3_completed = false
	arc4_completed = false
	game_completed = false
	chosen_ending_id = ""
	chosen_ending_title = ""
	chosen_ending_epilogue = ""
	inquisitor_spawned = false
	saved_player_pos = Vector3(0.0, 0.2, 16.0)
	has_saved_pos = false
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")
	emit_signal("save_status_changed", "Started new Arc 1 save.")


func enter_arc2_preserving_progress(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc2_unlocked():
		return false
	active_scene_path = ARC2_SCENE_PATH
	if not active_quest_id.begins_with("arc2_"):
		active_quest_id = "arc2_q1_forged_writ"
		active_step_idx = 0
		active_enemy_id = ""
		active_enemy_engaged = false
		saved_player_pos = Vector3(0.0, 0.2, 20.0)
		has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	lise_taken = true
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("story_flags_changed")
	emit_signal("journal_updated")
	return true


func restart_arc2_chapter(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc2_unlocked():
		return false
	active_scene_path = ARC2_SCENE_PATH
	active_quest_id = "arc2_q1_forged_writ"
	active_step_idx = 0
	active_enemy_id = ""
	active_enemy_engaged = false
	saved_player_pos = Vector3(0.0, 0.2, 20.0)
	has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	lise_taken = true
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")
	emit_signal("save_status_changed", "Restarted Arc 2: The Nameless Knight.")
	return true


func enter_arc3_preserving_progress(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc3_unlocked():
		return false
	active_scene_path = ARC3_SCENE_PATH
	if not active_quest_id.begins_with("arc3_"):
		active_quest_id = "arc3_q1_vaunt_gate"
		active_step_idx = 0
		active_enemy_id = ""
		active_enemy_engaged = false
		saved_player_pos = Vector3(0.0, 0.2, 22.0)
		has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("story_flags_changed")
	emit_signal("journal_updated")
	return true


func restart_arc3_chapter(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc3_unlocked():
		return false
	active_scene_path = ARC3_SCENE_PATH
	active_quest_id = "arc3_q1_vaunt_gate"
	active_step_idx = 0
	active_enemy_id = ""
	active_enemy_engaged = false
	saved_player_pos = Vector3(0.0, 0.2, 22.0)
	has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	lise_taken = true
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")
	emit_signal("save_status_changed", "Restarted Arc 3: The Capital of Vaunt.")
	return true


func enter_arc4_preserving_progress(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc4_unlocked():
		return false
	active_scene_path = ARC4_SCENE_PATH
	if not active_quest_id.begins_with("arc4_"):
		active_quest_id = "arc4_q1_sunken_steps"
		active_step_idx = 0
		active_enemy_id = ""
		active_enemy_engaged = false
		saved_player_pos = Vector3(0.0, 0.2, 20.0)
		has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	lise_taken = false
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("story_flags_changed")
	emit_signal("journal_updated")
	return true


func restart_arc4_chapter(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc4_unlocked():
		return false
	active_scene_path = ARC4_SCENE_PATH
	active_quest_id = "arc4_q1_sunken_steps"
	active_step_idx = 0
	active_enemy_id = ""
	active_enemy_engaged = false
	saved_player_pos = Vector3(0.0, 0.2, 20.0)
	has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	lise_taken = false
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")
	emit_signal("save_status_changed", "Restarted Arc 4: The Shattered Register.")
	return true


func enter_arc5_preserving_progress(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc5_unlocked():
		return false
	active_scene_path = ARC5_SCENE_PATH
	if not active_quest_id.begins_with("arc5_"):
		active_quest_id = "arc5_q1_spire_ascent"
		active_step_idx = 0
		active_enemy_id = ""
		active_enemy_engaged = false
		saved_player_pos = Vector3(0.0, 0.2, 22.0)
		has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	lise_taken = false
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("story_flags_changed")
	emit_signal("journal_updated")
	return true


func restart_arc5_chapter(save_path: String = SAVE_SLOT_DEFAULT) -> bool:
	if not is_arc5_unlocked():
		return false
	active_scene_path = ARC5_SCENE_PATH
	active_quest_id = "arc5_q1_spire_ascent"
	active_step_idx = 0
	active_enemy_id = ""
	active_enemy_engaged = false
	game_completed = false
	chosen_ending_id = ""
	chosen_ending_title = ""
	chosen_ending_epilogue = ""
	saved_player_pos = Vector3(0.0, 0.2, 22.0)
	has_saved_pos = false
	father_fallen = true
	thomas_removed = true
	lise_taken = false
	cold_open_seen = true
	if save_path != "":
		save_game(save_path)
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("story_flags_changed")
	emit_signal("save_status_changed", "Restarted Arc 5: The Gravedigger's Crown.")
	return true


func save_settings(path: String = SETTINGS_PATH) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var cfg: Dictionary = {
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"vibration_enabled": vibration_enabled,
		"parry_window_bonus": parry_window_bonus,
		"quality_preset": int(active_quality),
	}
	f.store_string(JSON.stringify(cfg, "  "))
	f.close()
	emit_signal("settings_changed")


func load_settings(path: String = SETTINGS_PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		music_volume = clampf(float(d.get("music_volume", 0.65)), 0.0, 1.0)
		sfx_volume = clampf(float(d.get("sfx_volume", 0.85)), 0.0, 1.0)
		vibration_enabled = bool(d.get("vibration_enabled", true))
		parry_window_bonus = clampf(float(d.get("parry_window_bonus", 0.0)), 0.0, 0.14)
		active_quality = clampi(int(d.get("quality_preset", QualityPreset.BALANCED)), 0, 2) as QualityPreset


func apply_quality_preset(preset: int) -> void:
	active_quality = clampi(preset, 0, 2) as QualityPreset
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var vp: Viewport = get_viewport()
	match active_quality:
		QualityPreset.LOW_30FPS:
			Engine.max_fps = 30
			if vp and not is_headless:
				vp.scaling_3d_scale = 0.72
				vp.msaa_3d = Viewport.MSAA_DISABLED
			if not is_headless:
				RenderingServer.directional_shadow_atlas_set_size(1024, false)
			emit_signal("quality_preset_changed", "Low")
		QualityPreset.BALANCED:
			Engine.max_fps = 45
			if vp and not is_headless:
				vp.scaling_3d_scale = 0.85
				vp.msaa_3d = Viewport.MSAA_2X
			if not is_headless:
				RenderingServer.directional_shadow_atlas_set_size(2048, false)
			emit_signal("quality_preset_changed", "Balanced")
		QualityPreset.HIGH_60FPS:
			Engine.max_fps = 60
			if vp and not is_headless:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_2X
			if not is_headless:
				RenderingServer.directional_shadow_atlas_set_size(2048, false)
			emit_signal("quality_preset_changed", "High")
