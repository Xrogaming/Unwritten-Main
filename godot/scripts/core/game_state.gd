extends Node

signal meters_changed(station: int, legend: int, suspicion: int, overburn: float)
signal quality_preset_changed(preset_name: String)
signal quest_step_updated(step_title: String)
signal skills_changed
signal journal_updated
signal inquisitor_alerted
signal save_status_changed(message: String)

enum QualityPreset {
	LOW_30FPS,
	BALANCED,
	HIGH_60FPS,
}

const SAVE_SLOT_DEFAULT: String = "user://unwritten_save_slot_1.json"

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

var active_quest_id: String = "arc1_q1_parish_parley"
var active_step_idx: int = 0
var cold_open_seen: bool = false
var inquisitor_spawned: bool = false
var saved_player_pos: Vector3 = Vector3(0.0, 0.2, 16.0)
var has_saved_pos: bool = false

var active_quality: QualityPreset = QualityPreset.BALANCED
var active_lighting_preset: String = "rain"
var current_objective: String = "Speak with Lise near the cottage on Old Parish Row."


func _ready() -> void:
	apply_quality_preset(QualityPreset.BALANCED)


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

	if suspicion >= 60 and not inquisitor_spawned:
		inquisitor_spawned = true
		emit_signal("inquisitor_alerted")


func add_overburn(amount: float) -> void:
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
	var branches: Dictionary = tree.get("branches", {})
	var total: float = default_val
	for branch_key: Variant in branches.keys():
		var branch: Dictionary = branches[branch_key]
		var nodes: Array = branch.get("nodes", [])
		for node_var: Variant in nodes:
			var n: Dictionary = node_var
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
	active_quest_id = next_quest_id
	active_step_idx = 0
	emit_signal("journal_updated")


func export_save_dict() -> Dictionary:
	return {
		"version": 2,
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
		"active_quest_id": active_quest_id,
		"active_step_idx": active_step_idx,
		"cold_open_seen": cold_open_seen,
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

	active_quest_id = String(data.get("active_quest_id", "arc1_q1_parish_parley"))
	active_step_idx = int(data.get("active_step_idx", 0))
	cold_open_seen = bool(data.get("cold_open_seen", false))
	inquisitor_spawned = bool(data.get("inquisitor_spawned", false))

	var pos_arr: Array = data.get("player_pos", [0.0, 0.2, 16.0])
	if pos_arr.size() >= 3:
		saved_player_pos = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		has_saved_pos = true

	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")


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
	active_quest_id = "arc1_q1_parish_parley"
	active_step_idx = 0
	cold_open_seen = false
	inquisitor_spawned = false
	saved_player_pos = Vector3(0.0, 0.2, 16.0)
	has_saved_pos = false
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("save_status_changed", "Started new Arc 1 save.")


func start_arc2_chapter() -> void:
	cold_open_seen = true
	if not completed_quests.has("arc1_q5_marsh_sanctuary"):
		grant_skill_direct("gravefire_buried_hands")
	active_quest_id = "arc2_q1_forged_writ"
	active_step_idx = 0
	saved_player_pos = Vector3(0.0, 0.2, 20.0)
	has_saved_pos = false
	emit_signal("meters_changed", station, legend, suspicion, overburn)
	emit_signal("skills_changed")
	emit_signal("journal_updated")
	emit_signal("save_status_changed", "Entered Arc 2: The Nameless Knight.")


func apply_quality_preset(preset: int) -> void:
	active_quality = preset as QualityPreset
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var vp: Viewport = get_viewport()
	match preset:
		QualityPreset.LOW_30FPS:
			Engine.max_fps = 30
			if vp and not is_headless:
				vp.scaling_3d_scale = 0.72
				vp.msaa_3d = Viewport.MSAA_DISABLED
			if not is_headless:
				RenderingServer.directional_shadow_atlas_set_size(1024, false)
			emit_signal("quality_preset_changed", "Low (30 fps)")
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
			emit_signal("quality_preset_changed", "High (60 fps)")
