extends CanvasLayer

signal lighting_cycle_requested
signal quality_cycle_requested
signal dialogue_advance_requested
signal dialogue_choice_selected(choice_data: Dictionary)
signal cold_open_finished
signal interact_pressed
signal save_requested
signal load_requested
signal new_game_requested
signal chapter_switch_requested(scene_path: String)

@export var player_path: NodePath
@export var enemy_path: NodePath

@onready var hp_bar: ProgressBar = $TopLeft/VBox/HPBar
@onready var posture_bar: ProgressBar = $TopLeft/VBox/PostureBar
@onready var ember_bar: ProgressBar = $TopLeft/VBox/EmberBar
@onready var status_label: Label = $TopLeft/VBox/StatusLabel

@onready var enemy_box: VBoxContainer = $TopCenter/EnemyBox
@onready var enemy_name_label: Label = $TopCenter/EnemyBox/EnemyName
@onready var enemy_hp_bar: ProgressBar = $TopCenter/EnemyBox/EnemyHPBar
@onready var enemy_posture_bar: ProgressBar = $TopCenter/EnemyBox/EnemyPostureBar

@onready var objective_label: Label = $TopRight/VBox/ObjectiveLabel
@onready var menu_btn: Button = $TopRight/VBox/Buttons/MenuButton
@onready var benchmark_btn: Button = $TopRight/VBox/Buttons/LightingButton
@onready var quality_btn: Button = $TopRight/VBox/Buttons/QualityButton
@onready var fps_label: Label = $TopRight/VBox/FPSLabel

@onready var dialogue_panel: PanelContainer = $DialoguePanel
@onready var speaker_label: Label = $DialoguePanel/Margin/VBox/Speaker
@onready var dialogue_text: Label = $DialoguePanel/Margin/VBox/LineText
@onready var choice_box: VBoxContainer = $DialoguePanel/Margin/VBox/ChoiceBox
@onready var next_dialogue_btn: Button = $DialoguePanel/Margin/VBox/NextButton

@onready var cold_open_overlay: ColorRect = $ColdOpenOverlay
@onready var cold_body_label: Label = $ColdOpenOverlay/Center/VBox/BodyLabel
@onready var next_cold_btn: Button = $ColdOpenOverlay/Center/VBox/HBox/NextColdBtn
@onready var skip_cold_btn: Button = $ColdOpenOverlay/Center/VBox/HBox/SkipColdBtn

@onready var journal_menu: PanelContainer = $JournalMenu
@onready var close_menu_btn: Button = $JournalMenu/Margin/VBox/Header/CloseMenuBtn
@onready var tab_journal_btn: Button = $JournalMenu/Margin/VBox/Tabs/TabJournalBtn
@onready var tab_skills_btn: Button = $JournalMenu/Margin/VBox/Tabs/TabSkillsBtn
@onready var tab_save_btn: Button = $JournalMenu/Margin/VBox/Tabs/TabSaveBtn
@onready var menu_content_box: VBoxContainer = $JournalMenu/Margin/VBox/Scroll/ContentBox

@onready var touch_controls: Control = $TouchControls
@onready var stick_base: Panel = $TouchControls/LeftStickBase
@onready var stick_knob: Panel = $TouchControls/LeftStickBase/Knob

@onready var light_btn: Button = $TouchControls/Buttons/LightBtn
@onready var heavy_btn: Button = $TouchControls/Buttons/HeavyBtn
@onready var parry_btn: Button = $TouchControls/Buttons/ParryBtn
@onready var dodge_btn: Button = $TouchControls/Buttons/DodgeBtn
@onready var skill_btn: Button = $TouchControls/Buttons/SkillBtn
@onready var skill2_btn: Button = $TouchControls/Buttons/Skill2Btn
@onready var interact_btn: Button = $TouchControls/Buttons/InteractBtn
@onready var stance_btn: Button = $TouchControls/Buttons/StanceBtn
@onready var lock_btn: Button = $TouchControls/Buttons/LockBtn

var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _stick_radius: float = 90.0
var _stick_home_pos: Vector2 = Vector2.ZERO
var _player: Node = null
var _enemy: Node = null
var _combat_buttons: Array[Button] = []
var _cold_lines: Array = []
var _cold_idx: int = 0
var _active_menu_tab: String = "journal"


func _ready() -> void:
	_player = get_node_or_null(player_path)
	if _player != null:
		_player.connect("stats_changed", _on_player_stats)
		if _player.has_signal("enemy_locked"):
			_player.connect("enemy_locked", _on_enemy_locked)
	_enemy = get_node_or_null(enemy_path)
	if _enemy != null:
		_enemy.connect("enemy_stats_changed", _on_enemy_stats)

	GameState.connect("meters_changed", _on_meters_changed)
	GameState.connect("quality_preset_changed", _on_quality_changed)
	GameState.connect("quest_step_updated", _on_objective_updated)
	GameState.connect("skills_changed", _on_skills_or_journal_changed)
	GameState.connect("journal_updated", _on_skills_or_journal_changed)

	menu_btn.pressed.connect(_open_journal_menu)
	close_menu_btn.pressed.connect(_close_journal_menu)
	tab_journal_btn.pressed.connect(func(): _switch_menu_tab("journal"))
	tab_skills_btn.pressed.connect(func(): _switch_menu_tab("skills"))
	tab_save_btn.pressed.connect(func(): _switch_menu_tab("save"))

	benchmark_btn.pressed.connect(func(): emit_signal("lighting_cycle_requested"))
	quality_btn.pressed.connect(func(): emit_signal("quality_cycle_requested"))
	next_dialogue_btn.pressed.connect(func(): emit_signal("dialogue_advance_requested"))
	next_cold_btn.pressed.connect(_on_next_cold_line)
	skip_cold_btn.pressed.connect(_finish_cold_open)

	_combat_buttons = [light_btn, heavy_btn, parry_btn, dodge_btn, skill_btn, skill2_btn, interact_btn, stance_btn, lock_btn]
	_style_touch_controls()
	_wire_action_buttons()
	_sync_skill_button_visibility()
	_refresh_labels()
	call_deferred("_cache_stick_home")


func bind_active_enemy(enemy_node: Node) -> void:
	if _enemy != null and is_instance_valid(_enemy) and _enemy.is_connected("enemy_stats_changed", _on_enemy_stats):
		_enemy.disconnect("enemy_stats_changed", _on_enemy_stats)
	_enemy = enemy_node
	if _enemy != null and is_instance_valid(_enemy):
		_enemy.connect("enemy_stats_changed", _on_enemy_stats)
		var e_name: String = String(_enemy.get("enemy_name"))
		var e_hp: int = int(_enemy.get("hp"))
		var e_mhp: int = int(_enemy.get("max_hp"))
		var e_pos: float = float(_enemy.get("posture"))
		var e_mpos: float = float(_enemy.get("max_posture"))
		var e_brk: bool = bool(_enemy.get("is_posture_broken"))
		_on_enemy_stats(e_name, e_hp, e_mhp, e_pos, e_mpos, e_brk)
	else:
		enemy_box.visible = false


func _cache_stick_home() -> void:
	if is_instance_valid(stick_base):
		_stick_home_pos = stick_base.position


func _style_touch_controls() -> void:
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.06, 0.08, 0.12, 0.42)
	base_style.border_color = Color(0.92, 0.76, 0.38, 0.65)
	base_style.set_border_width_all(3)
	base_style.set_corner_radius_all(120)
	stick_base.add_theme_stylebox_override("panel", base_style)

	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.95, 0.78, 0.36, 0.85)
	knob_style.border_color = Color(1.0, 0.94, 0.75, 0.95)
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(60)
	stick_knob.add_theme_stylebox_override("panel", knob_style)

	_apply_circle_button_style(light_btn, Color(0.95, 0.76, 0.34, 0.92), Color(0.16, 0.13, 0.09, 0.82))
	_apply_circle_button_style(heavy_btn, Color(0.88, 0.36, 0.28, 0.9), Color(0.16, 0.09, 0.1, 0.78))
	_apply_circle_button_style(parry_btn, Color(0.42, 0.76, 0.98, 0.9), Color(0.08, 0.13, 0.19, 0.78))
	_apply_circle_button_style(dodge_btn, Color(0.48, 0.9, 0.72, 0.88), Color(0.08, 0.15, 0.14, 0.76))
	_apply_circle_button_style(skill_btn, Color(0.96, 0.66, 0.24, 0.9), Color(0.14, 0.1, 0.08, 0.76))
	_apply_circle_button_style(skill2_btn, Color(0.96, 0.52, 0.2, 0.92), Color(0.15, 0.09, 0.07, 0.8))
	_apply_circle_button_style(interact_btn, Color(0.98, 0.86, 0.4, 0.98), Color(0.22, 0.17, 0.08, 0.88))
	_apply_circle_button_style(stance_btn, Color(0.78, 0.78, 0.86, 0.78), Color(0.1, 0.11, 0.15, 0.74))
	_apply_circle_button_style(lock_btn, Color(0.78, 0.78, 0.86, 0.78), Color(0.1, 0.11, 0.15, 0.74))


func _apply_circle_button_style(btn: Button, border_col: Color, bg_col: Color) -> void:
	var radius: int = int(maxf(btn.size.x, btn.size.y))
	if radius <= 0:
		radius = 80
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_col
	normal.border_color = border_col
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(radius)

	var pressed := StyleBoxFlat.new()
	pressed.bg_color = border_col * Color(1.0, 1.0, 1.0, 0.55)
	pressed.border_color = Color(1.0, 1.0, 1.0, 0.95)
	pressed.set_border_width_all(4)
	pressed.set_corner_radius_all(radius)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)


func _process(_delta: float) -> void:
	if fps_label:
		fps_label.text = "FPS: %d | %s" % [Engine.get_frames_per_second(), GameState.active_lighting_preset.to_upper()]


func _wire_action_buttons() -> void:
	light_btn.button_down.connect(func():
		if _player: _player.queue_action("attack_light")
	)
	heavy_btn.button_down.connect(func():
		if _player: _player.queue_action("attack_heavy")
	)
	parry_btn.button_down.connect(func():
		if _player: _player.set_blocking(true)
	)
	parry_btn.button_up.connect(func():
		if _player: _player.set_blocking(false)
	)
	dodge_btn.button_down.connect(func():
		if _player: _player.queue_action("dodge")
	)
	skill_btn.button_down.connect(func():
		if _player: _player.queue_action("gravefire_1")
	)
	skill2_btn.button_down.connect(func():
		if _player: _player.queue_action("gravefire_2")
	)
	interact_btn.button_down.connect(func():
		emit_signal("interact_pressed")
	)
	stance_btn.button_down.connect(func():
		if _player: _player.cycle_stance()
	)
	lock_btn.button_down.connect(func():
		if _player: _player.toggle_lock_on()
	)


func _is_point_over_interactive_ui(pos: Vector2) -> bool:
	if cold_open_overlay.visible or journal_menu.visible:
		return true
	for btn: Button in _combat_buttons:
		if btn.visible and btn.get_global_rect().grow(8.0).has_point(pos):
			return true
	if menu_btn.visible and menu_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if benchmark_btn.visible and benchmark_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if quality_btn.visible and quality_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if dialogue_panel.visible and dialogue_panel.get_global_rect().grow(4.0).has_point(pos):
		return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		var view_size: Vector2 = get_viewport().get_visible_rect().size
		if t.pressed:
			if _is_point_over_interactive_ui(t.position):
				return
			if not touch_controls.visible:
				return
			if t.position.x < view_size.x * 0.45 and t.position.y > view_size.y * 0.22 and _stick_touch_id == -1:
				_stick_touch_id = t.index
				_recenter_stick_at(t.position, view_size)
				_update_stick(t.position)
			elif t.position.x >= view_size.x * 0.35 and _look_touch_id == -1:
				_look_touch_id = t.index
		else:
			if t.index == _stick_touch_id:
				_stick_touch_id = -1
				stick_base.position = _stick_home_pos
				stick_knob.position = stick_base.size * 0.5 - stick_knob.size * 0.5
				if _player:
					_player.set_touch_move(Vector2.ZERO)
			elif t.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == _stick_touch_id:
			_update_stick(d.position)
		elif d.index == _look_touch_id and _player:
			_player.rotate_camera_by(d.relative)


func _recenter_stick_at(touch_pos: Vector2, view_size: Vector2) -> void:
	if _stick_home_pos == Vector2.ZERO:
		_stick_home_pos = stick_base.position
	var half: Vector2 = stick_base.size * 0.5
	var min_x: float = 16.0
	var max_x: float = maxf(min_x, view_size.x * 0.45 - stick_base.size.x)
	var min_y: float = view_size.y * 0.32
	var max_y: float = maxf(min_y, view_size.y - stick_base.size.y - 16.0)
	var clamped_x: float = clampf(touch_pos.x - half.x, min_x, max_x)
	var clamped_y: float = clampf(touch_pos.y - half.y, min_y, max_y)
	stick_base.global_position = Vector2(clamped_x, clamped_y)


func _update_stick(pos: Vector2) -> void:
	var center: Vector2 = stick_base.global_position + stick_base.size * 0.5
	var offset: Vector2 = pos - center
	var dist: float = offset.length()
	if dist > _stick_radius:
		offset = offset.normalized() * _stick_radius
	stick_knob.position = stick_base.size * 0.5 + offset - stick_knob.size * 0.5
	if _player:
		var norm: Vector2 = offset / _stick_radius
		if norm.length() < 0.1:
			norm = Vector2.ZERO
		_player.set_touch_move(norm)


func set_interact_prompt(prompt_text: String) -> void:
	if prompt_text == "":
		interact_btn.visible = false
	else:
		interact_btn.text = prompt_text
		interact_btn.visible = true


func start_cold_open(lines: Array) -> void:
	_cold_lines = lines
	_cold_idx = 0
	if _cold_lines.is_empty():
		_finish_cold_open()
		return
	cold_open_overlay.visible = true
	touch_controls.visible = false
	_show_cold_line()


func _show_cold_line() -> void:
	var line: Dictionary = _cold_lines[_cold_idx]
	var spk: String = String(line.get("speaker", ""))
	var txt: String = String(line.get("text", ""))
	cold_body_label.text = txt if spk == "Narration" or spk == "" else ("%s: %s" % [spk, txt])


func _on_next_cold_line() -> void:
	_cold_idx += 1
	if _cold_idx < _cold_lines.size():
		_show_cold_line()
	else:
		_finish_cold_open()


func _finish_cold_open() -> void:
	cold_open_overlay.visible = false
	touch_controls.visible = not dialogue_panel.visible and not journal_menu.visible
	emit_signal("cold_open_finished")


func show_dialogue_line(speaker: String, text: String, choices: Array = []) -> void:
	dialogue_panel.visible = true
	touch_controls.visible = false
	speaker_label.text = speaker
	dialogue_text.text = text

	for c: Node in choice_box.get_children():
		c.queue_free()

	if choices.is_empty():
		choice_box.visible = false
		next_dialogue_btn.visible = true
	else:
		choice_box.visible = true
		next_dialogue_btn.visible = false
		for ch_var: Variant in choices:
			var ch: Dictionary = ch_var
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 50)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 16)
			b.text = String(ch.get("label", "Choose"))
			b.pressed.connect(func(): emit_signal("dialogue_choice_selected", ch))
			choice_box.add_child(b)


func hide_dialogue() -> void:
	dialogue_panel.visible = false
	choice_box.visible = false
	next_dialogue_btn.visible = true
	touch_controls.visible = not cold_open_overlay.visible and not journal_menu.visible


func _open_journal_menu() -> void:
	journal_menu.visible = true
	touch_controls.visible = false
	if _player:
		_player.set("movement_frozen", true)
	_rebuild_menu_content()


func _close_journal_menu() -> void:
	journal_menu.visible = false
	touch_controls.visible = not cold_open_overlay.visible and not dialogue_panel.visible
	if _player:
		_player.set("movement_frozen", false)


func _switch_menu_tab(tab_name: String) -> void:
	_active_menu_tab = tab_name
	_rebuild_menu_content()


func _on_skills_or_journal_changed() -> void:
	_sync_skill_button_visibility()
	if journal_menu.visible:
		_rebuild_menu_content()


func _sync_skill_button_visibility() -> void:
	skill2_btn.visible = GameState.has_skill("gravefire_buried_hands") or GameState.has_skill("gravefire_hollow_bell")


func _rebuild_menu_content() -> void:
	for child: Node in menu_content_box.get_children():
		child.queue_free()

	if _active_menu_tab == "journal":
		_build_journal_tab()
	elif _active_menu_tab == "skills":
		_build_skills_tab()
	else:
		_build_save_tab()


func _build_journal_tab() -> void:
	var q_data: Dictionary = DataRegistry.get_quest(GameState.active_quest_id)
	var q_title: String = String(q_data.get("title", "Arc 1 Complete"))
	_add_menu_heading("Active Quest: " + q_title)
	_add_menu_text("Objective: " + GameState.current_objective)

	if GameState.is_journal_charred():
		_add_menu_heading("WARNING: OVERBURN >= 65% — PAGES CHARRED")
		_add_menu_text("Cool Overburn at Bram's Gravefire Brazier in Gallowmere Fen to restore burned memories and dialogue lines.")

	_add_menu_heading("Discovered Clues & Grave Echoes (%d)" % GameState.discovered_clues.size())
	if GameState.journal_entries.is_empty():
		_add_menu_text("Inspect Parish registers, autumn candle stones, and Grave Echoes to record clues.")
	else:
		for entry: Dictionary in GameState.journal_entries:
			var body: String = String(entry.get("body", ""))
			if GameState.is_journal_charred():
				body = "[ASH-SCORCHED] ...buried beneath the stone... (Cool Overburn to read clearly)"
			_add_menu_text("• %s: %s" % [String(entry.get("title", "Clue")), body])


func _build_skills_tab() -> void:
	_add_menu_heading("Available Skill Points: %d" % GameState.skill_points)
	var tree: Dictionary = DataRegistry.get_skill_tree("rook_skill_trees")
	var branches: Dictionary = tree.get("branches", {})
	for branch_id: String in ["steel", "gravefire", "station"]:
		if not branches.has(branch_id):
			continue
		var branch: Dictionary = branches[branch_id]
		_add_menu_heading("%s — %s" % [String(branch.get("label", branch_id)), String(branch.get("description", ""))])
		var nodes: Array = branch.get("nodes", [])
		for n_var: Variant in nodes:
			var n: Dictionary = n_var
			var sid: String = String(n.get("id", ""))
			var cost: int = int(n.get("cost", 1))
			var owned: bool = GameState.has_skill(sid)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
			lbl.add_theme_font_size_override("font_size", 16)
			lbl.text = "%s — %s" % [String(n.get("name", sid)), String(n.get("description", ""))]
			row.add_child(lbl)

			var btn := Button.new()
			btn.custom_minimum_size = Vector2(150, 46)
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_font_size_override("font_size", 15)
			if owned:
				btn.text = "UNLOCKED"
				btn.disabled = true
			elif cost == 0:
				btn.text = "Story Unlock"
				btn.disabled = true
			else:
				btn.text = "Unlock (%d SP)" % cost
				btn.disabled = GameState.skill_points < cost
				btn.pressed.connect(func():
					GameState.unlock_skill(sid, cost)
				)
			row.add_child(btn)
			menu_content_box.add_child(row)


func _build_save_tab() -> void:
	_add_menu_heading("Royal Hierarchy & Standing")
	_add_menu_text("Current Rung: %s (Station %d)" % [GameState.get_station_rank_name(), GameState.station])
	_add_menu_text("People's Legend: %d | Public Suspicion: %d%% | Overburn: %d%%" % [
		GameState.legend, GameState.suspicion, int(GameState.overburn)
	])
	_add_menu_text("Villages Freed (Return the Ember): %d | Completed Quests: %d" % [
		GameState.villages_freed.size(), GameState.completed_quests.size()
	])

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)

	var save_b := Button.new()
	save_b.custom_minimum_size = Vector2(180, 52)
	save_b.focus_mode = Control.FOCUS_NONE
	save_b.add_theme_font_size_override("font_size", 17)
	save_b.text = "Save Game"
	save_b.pressed.connect(func(): emit_signal("save_requested"))
	btn_row.add_child(save_b)

	var load_b := Button.new()
	load_b.custom_minimum_size = Vector2(180, 52)
	load_b.focus_mode = Control.FOCUS_NONE
	load_b.add_theme_font_size_override("font_size", 17)
	load_b.text = "Load Save"
	load_b.pressed.connect(func(): emit_signal("load_requested"))
	btn_row.add_child(load_b)

	var reset_b := Button.new()
	reset_b.custom_minimum_size = Vector2(190, 52)
	reset_b.focus_mode = Control.FOCUS_NONE
	reset_b.add_theme_font_size_override("font_size", 17)
	reset_b.text = "Restart Arc 1"
	reset_b.pressed.connect(func(): emit_signal("new_game_requested"))
	btn_row.add_child(reset_b)

	menu_content_box.add_child(btn_row)

	var chap_row := HBoxContainer.new()
	chap_row.add_theme_constant_override("separation", 14)

	var arc1_b := Button.new()
	arc1_b.custom_minimum_size = Vector2(210, 52)
	arc1_b.focus_mode = Control.FOCUS_NONE
	arc1_b.add_theme_font_size_override("font_size", 16)
	arc1_b.text = "Return to Arc 1"
	arc1_b.pressed.connect(func():
		_close_journal_menu()
		emit_signal("chapter_switch_requested", "res://scenes/arc1/gallowmere_arc1.tscn")
	)
	chap_row.add_child(arc1_b)

	var arc2_b := Button.new()
	arc2_b.custom_minimum_size = Vector2(260, 52)
	arc2_b.focus_mode = Control.FOCUS_NONE
	arc2_b.add_theme_font_size_override("font_size", 16)
	arc2_b.text = "Play Arc 2 (Grand Tourney)"
	arc2_b.pressed.connect(func():
		GameState.start_arc2_chapter()
		_close_journal_menu()
		emit_signal("chapter_switch_requested", "res://scenes/arc2/ducal_marches_arc2.tscn")
	)
	chap_row.add_child(arc2_b)

	menu_content_box.add_child(chap_row)


func _add_menu_heading(txt: String) -> void:
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.36, 1.0))
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.text = txt
	menu_content_box.add_child(lbl)


func _add_menu_text(txt: String) -> void:
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.text = txt
	menu_content_box.add_child(lbl)


func _on_player_stats(hp: int, m_hp: int, pos: float, m_pos: float, emb: float, m_emb: float, stance_label: String) -> void:
	hp_bar.max_value = m_hp
	hp_bar.value = hp
	posture_bar.max_value = m_pos
	posture_bar.value = pos
	ember_bar.max_value = m_emb
	ember_bar.value = emb
	stance_btn.text = stance_label
	status_label.text = "%s | %s | Overburn: %d%% | Suspicion: %d%%" % [
		GameState.get_station_rank_name(), stance_label, int(GameState.overburn), GameState.suspicion
	]


func _on_enemy_locked(target: Node3D) -> void:
	if target != null:
		lock_btn.text = "LOCKED"
		_apply_circle_button_style(lock_btn, Color(0.98, 0.82, 0.32, 0.98), Color(0.2, 0.16, 0.08, 0.85))
	else:
		lock_btn.text = "LOCK"
		_apply_circle_button_style(lock_btn, Color(0.78, 0.78, 0.86, 0.78), Color(0.1, 0.11, 0.15, 0.74))


func _on_enemy_stats(e_name: String, hp: int, m_hp: int, pos: float, m_pos: float, broken: bool) -> void:
	enemy_box.visible = hp > 0
	enemy_name_label.text = e_name + (" [POSTURE BROKEN — FINISH!]" if broken else "")
	enemy_hp_bar.max_value = m_hp
	enemy_hp_bar.value = hp
	enemy_posture_bar.max_value = m_pos
	enemy_posture_bar.value = pos


func _on_meters_changed(_st: int, _lg: int, _su: int, _ob: float) -> void:
	_refresh_labels()


func _on_quality_changed(preset_name: String) -> void:
	quality_btn.text = "Quality: " + preset_name


func _on_objective_updated(text: String) -> void:
	objective_label.text = text


func _refresh_labels() -> void:
	objective_label.text = GameState.current_objective
	status_label.text = "%s | Overburn: %d%% | Suspicion: %d%% | Legend: %d" % [
		GameState.get_station_rank_name(), int(GameState.overburn), GameState.suspicion, GameState.legend
	]
