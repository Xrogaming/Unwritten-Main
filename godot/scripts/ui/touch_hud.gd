extends CanvasLayer

signal quality_cycle_requested
signal dialogue_advance_requested
signal dialogue_choice_selected(choice_data: Dictionary)
signal cold_open_finished
signal interact_pressed
signal save_requested
signal load_requested
signal new_game_requested
signal chapter_switch_requested(scene_path: String)
signal retry_checkpoint_requested

@export var player_path: NodePath
@export var enemy_path: NodePath

@onready var hp_bar: ProgressBar = $TopLeft/VBox/HPRow/HPBar
@onready var posture_bar: ProgressBar = $TopLeft/VBox/PostureRow/PostureBar
@onready var ember_bar: ProgressBar = $TopLeft/VBox/EmberRow/EmberBar
@onready var status_label: Label = $TopLeft/VBox/StatusLabel

@onready var enemy_box: VBoxContainer = $TopCenter/EnemyBox
@onready var enemy_name_label: Label = $TopCenter/EnemyBox/EnemyName
@onready var enemy_hp_bar: ProgressBar = $TopCenter/EnemyBox/EnemyHPRow/EnemyHPBar
@onready var enemy_posture_bar: ProgressBar = $TopCenter/EnemyBox/EnemyPosRow/EnemyPostureBar
@onready var enemy_hint_label: Label = $TopCenter/EnemyBox/EnemyHint

@onready var objective_label: Label = $TopRight/VBox/ObjectiveLabel
@onready var menu_btn: Button = $TopRight/VBox/Buttons/MenuButton
@onready var settings_btn: Button = $TopRight/VBox/Buttons/SettingsButton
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
@onready var tab_settings_btn: Button = $JournalMenu/Margin/VBox/Tabs/TabSettingsBtn
@onready var menu_content_box: VBoxContainer = $JournalMenu/Margin/VBox/Scroll/ContentBox

@onready var confirm_dialog: PanelContainer = $ConfirmDialog
@onready var confirm_text: Label = $ConfirmDialog/Margin/VBox/ConfirmText
@onready var confirm_yes_btn: Button = $ConfirmDialog/Margin/VBox/BtnRow/ConfirmYesBtn
@onready var confirm_no_btn: Button = $ConfirmDialog/Margin/VBox/BtnRow/ConfirmNoBtn

@onready var defeat_overlay: ColorRect = $DefeatOverlay
@onready var retry_btn: Button = $DefeatOverlay/Center/VBox/RetryBtn

@onready var ending_overlay: ColorRect = $EndingOverlay
@onready var ending_title_lbl: Label = $EndingOverlay/Center/VBox/EndingTitle
@onready var ending_epilogue_lbl: Label = $EndingOverlay/Center/VBox/EndingEpilogue
@onready var ending_stats_lbl: Label = $EndingOverlay/Center/VBox/EndingStats
@onready var ending_title_btn: Button = $EndingOverlay/Center/VBox/BtnRow/EndingTitleBtn
@onready var ending_new_game_btn: Button = $EndingOverlay/Center/VBox/BtnRow/EndingNewGameBtn

@onready var touch_controls: Control = $TouchControls
@onready var stick_base: Panel = $TouchControls/LeftStickBase
@onready var stick_knob: Panel = $TouchControls/LeftStickBase/Knob

@onready var light_btn: Button = $TouchControls/Buttons/LightBtn
@onready var heavy_btn: Button = $TouchControls/Buttons/HeavyBtn
@onready var parry_btn: Button = $TouchControls/Buttons/ParryBtn
@onready var dodge_btn: Button = $TouchControls/Buttons/DodgeBtn
@onready var skill_btn: Button = $TouchControls/Buttons/SkillBtn
@onready var skill2_btn: Button = $TouchControls/Buttons/Skill2Btn
@onready var bell_btn: Button = $TouchControls/Buttons/BellBtn
@onready var interact_btn: Button = $TouchControls/Buttons/InteractBtn
@onready var stance_btn: Button = $TouchControls/Buttons/StanceBtn
@onready var lock_btn: Button = $TouchControls/Buttons/LockBtn

var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _button_touch_ids: Dictionary = {}
var _mouse_active_btn: Button = null
var _stick_radius: float = 90.0
var _stick_home_pos: Vector2 = Vector2.ZERO
var _player: Node = null
var _enemy: Node = null
var _combat_buttons: Array[Button] = []
var _cold_lines: Array = []
var _cold_idx: int = 0
var _active_menu_tab: String = "journal"
var _pending_confirm_action: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enemy_box.visible = false

	_player = get_node_or_null(player_path)
	if _player != null:
		_player.connect("stats_changed", _on_player_stats)
		if _player.has_signal("enemy_locked"):
			_player.connect("enemy_locked", _on_enemy_locked)

	if not enemy_path.is_empty():
		var init_en: Node = get_node_or_null(enemy_path)
		if init_en != null and bool(init_en.get("combat_engaged")):
			bind_active_enemy(init_en)

	GameState.connect("meters_changed", _on_meters_changed)
	GameState.connect("quality_preset_changed", _on_quality_changed)
	GameState.connect("quest_step_updated", _on_objective_updated)
	GameState.connect("skills_changed", _on_skills_or_journal_changed)
	GameState.connect("journal_updated", _on_skills_or_journal_changed)
	GameState.connect("story_flags_changed", _on_skills_or_journal_changed)

	menu_btn.pressed.connect(func(): _open_journal_menu("journal"))
	settings_btn.pressed.connect(func(): _open_journal_menu("settings"))
	close_menu_btn.pressed.connect(_close_journal_menu)
	tab_journal_btn.pressed.connect(func(): _switch_menu_tab("journal"))
	tab_skills_btn.pressed.connect(func(): _switch_menu_tab("skills"))
	tab_save_btn.pressed.connect(func(): _switch_menu_tab("save"))
	tab_settings_btn.pressed.connect(func(): _switch_menu_tab("settings"))

	quality_btn.pressed.connect(func():
		AudioManager.play_sfx("ui")
		emit_signal("quality_cycle_requested")
	)
	next_dialogue_btn.pressed.connect(func():
		AudioManager.play_sfx("ui")
		emit_signal("dialogue_advance_requested")
	)
	next_cold_btn.pressed.connect(_on_next_cold_line)
	skip_cold_btn.pressed.connect(_finish_cold_open)
	confirm_yes_btn.pressed.connect(_on_confirm_yes)
	confirm_no_btn.pressed.connect(_on_confirm_no)
	retry_btn.pressed.connect(_on_retry_pressed)
	ending_title_btn.pressed.connect(func():
		AudioManager.play_sfx("ui")
		ending_overlay.visible = false
		get_tree().paused = false
		emit_signal("chapter_switch_requested", "res://scenes/ui/title_screen.tscn")
	)
	ending_new_game_btn.pressed.connect(func():
		AudioManager.play_sfx("ui")
		ending_overlay.visible = false
		get_tree().paused = false
		GameState.reset_new_game()
		emit_signal("chapter_switch_requested", GameState.ARC1_SCENE_PATH)
	)

	_combat_buttons = [
		light_btn, heavy_btn, parry_btn, dodge_btn,
		skill_btn, skill2_btn, bell_btn, interact_btn, stance_btn, lock_btn,
	]
	_style_touch_controls()
	_sync_skill_button_visibility()
	_refresh_labels()
	call_deferred("_cache_stick_home")


func bind_active_enemy(enemy_node: Node) -> void:
	if _enemy != null and is_instance_valid(_enemy) and _enemy.is_connected("enemy_stats_changed", _on_enemy_stats):
		_enemy.disconnect("enemy_stats_changed", _on_enemy_stats)
	_enemy = enemy_node
	if _enemy != null and is_instance_valid(_enemy) and bool(_enemy.get("combat_engaged")) and int(_enemy.get("hp")) > 0:
		_enemy.connect("enemy_stats_changed", _on_enemy_stats)
		var e_name: String = String(_enemy.get("enemy_name"))
		var e_hp: int = int(_enemy.get("hp"))
		var e_mhp: int = int(_enemy.get("max_hp"))
		var e_pos: float = float(_enemy.get("posture"))
		var e_mpos: float = float(_enemy.get("max_posture"))
		var e_brk: bool = bool(_enemy.get("is_posture_broken"))
		var hint_v: Variant = _enemy.get("_hint_text")
		var e_hint: String = String(hint_v) if hint_v != null else ""
		_on_enemy_stats(e_name, e_hp, e_mhp, e_pos, e_mpos, e_brk, e_hint)
	else:
		enemy_box.visible = false
		enemy_hint_label.text = ""


func show_defeat_screen() -> void:
	_clear_all_touch_holds()
	defeat_overlay.visible = true
	touch_controls.visible = false
	get_tree().paused = true


func hide_defeat_screen() -> void:
	defeat_overlay.visible = false
	get_tree().paused = false
	touch_controls.visible = not cold_open_overlay.visible and not dialogue_panel.visible and not journal_menu.visible


func _on_retry_pressed() -> void:
	AudioManager.play_sfx("ui")
	hide_defeat_screen()
	emit_signal("retry_checkpoint_requested")


func show_ending_screen(title_text: String, epilogue_text: String) -> void:
	_clear_all_touch_holds()
	if ending_title_lbl != null:
		ending_title_lbl.text = title_text
	if ending_epilogue_lbl != null:
		ending_epilogue_lbl.text = epilogue_text
	if ending_stats_lbl != null:
		ending_stats_lbl.text = "Station: %s (%d)  |  Legend: %d  |  Suspicion: %d%%\nQuests Completed: %d  |  Playtime: %s" % [
			GameState.get_station_rank_name(),
			GameState.station,
			GameState.legend,
			GameState.suspicion,
			GameState.completed_quests.size(),
			GameState.get_total_measured_playtime_label(),
		]
	ending_overlay.visible = true
	touch_controls.visible = false
	get_tree().paused = true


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
	_apply_circle_button_style(bell_btn, Color(0.86, 0.72, 0.98, 0.94), Color(0.15, 0.10, 0.19, 0.82))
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
		fps_label.text = "FPS: %d" % [Engine.get_frames_per_second()]


func _trigger_button_down(btn: Button) -> void:
	if btn == light_btn:
		if _player: _player.queue_action("attack_light")
	elif btn == heavy_btn:
		if _player: _player.queue_action("attack_heavy")
	elif btn == parry_btn:
		if _player: _player.set_blocking(true)
	elif btn == dodge_btn:
		if _player: _player.queue_action("dodge")
	elif btn == skill_btn:
		if _player: _player.queue_action("gravefire_1")
	elif btn == skill2_btn:
		if _player: _player.queue_action("gravefire_2")
	elif btn == bell_btn:
		if _player: _player.queue_action("gravefire_3")
	elif btn == interact_btn:
		AudioManager.play_sfx("ui")
		emit_signal("interact_pressed")
	elif btn == stance_btn:
		if _player: _player.cycle_stance()
	elif btn == lock_btn:
		if _player: _player.toggle_lock_on()


func _trigger_button_up(btn: Button) -> void:
	if btn == parry_btn and _player:
		_player.set_blocking(false)


func _find_combat_button_at(pos: Vector2) -> Button:
	for btn: Button in _combat_buttons:
		if btn.visible and btn.get_global_rect().grow(10.0).has_point(pos):
			return btn
	return null


func _is_point_over_top_ui(pos: Vector2) -> bool:
	if menu_btn.visible and menu_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if settings_btn.visible and settings_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if quality_btn.visible and quality_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if dialogue_panel.visible and dialogue_panel.get_global_rect().grow(4.0).has_point(pos):
		return true
	return false


func _is_modal_open() -> bool:
	return cold_open_overlay.visible or journal_menu.visible or defeat_overlay.visible or confirm_dialog.visible


func _clear_all_touch_holds() -> void:
	for k: Variant in _button_touch_ids.keys():
		var b: Button = _button_touch_ids[k] as Button
		if is_instance_valid(b):
			b.button_pressed = false
			_trigger_button_up(b)
	_button_touch_ids.clear()
	if _mouse_active_btn != null and is_instance_valid(_mouse_active_btn):
		_mouse_active_btn.button_pressed = false
		_trigger_button_up(_mouse_active_btn)
	_mouse_active_btn = null
	_stick_touch_id = -1
	_look_touch_id = -1
	if is_instance_valid(stick_base) and is_instance_valid(stick_knob):
		stick_base.position = _stick_home_pos
		stick_knob.position = stick_base.size * 0.5 - stick_knob.size * 0.5
	if _player:
		_player.set_touch_move(Vector2.ZERO)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		var view_size: Vector2 = get_viewport().get_visible_rect().size
		if t.pressed:
			if _is_modal_open() or not touch_controls.visible or _is_point_over_top_ui(t.position):
				return
			# Multi-finger fix: check combat buttons FIRST by finger index, regardless of stick hold!
			var hit_btn: Button = _find_combat_button_at(t.position)
			if hit_btn != null:
				_button_touch_ids[t.index] = hit_btn
				hit_btn.button_pressed = true
				_trigger_button_down(hit_btn)
				return
			if t.position.x < view_size.x * 0.45 and t.position.y > view_size.y * 0.22 and _stick_touch_id == -1:
				_stick_touch_id = t.index
				_recenter_stick_at(t.position, view_size)
				_update_stick(t.position)
			elif t.position.x >= view_size.x * 0.35 and _look_touch_id == -1:
				_look_touch_id = t.index
		else:
			if _button_touch_ids.has(t.index):
				var rel_btn: Button = _button_touch_ids[t.index] as Button
				_button_touch_ids.erase(t.index)
				if is_instance_valid(rel_btn):
					rel_btn.button_pressed = false
					_trigger_button_up(rel_btn)
			elif t.index == _stick_touch_id:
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
	elif event is InputEventMouseButton:
		# Desktop mouse fallback (ignored when multi-touch fingers are active)
		if _button_touch_ids.size() > 0 or _stick_touch_id != -1:
			return
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if _is_modal_open() or not touch_controls.visible or _is_point_over_top_ui(mb.position):
				return
			var m_btn: Button = _find_combat_button_at(mb.position)
			if m_btn != null:
				_mouse_active_btn = m_btn
				m_btn.button_pressed = true
				_trigger_button_down(m_btn)
		else:
			if _mouse_active_btn != null:
				var rel_m: Button = _mouse_active_btn
				_mouse_active_btn = null
				if is_instance_valid(rel_m):
					rel_m.button_pressed = false
					_trigger_button_up(rel_m)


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
	var line: Dictionary = _cold_lines[_cold_idx] as Dictionary
	var spk: String = String(line.get("speaker", ""))
	var txt: String = String(line.get("text", ""))
	cold_body_label.text = txt if spk == "Narration" or spk == "" else ("%s: %s" % [spk, txt])


func _on_next_cold_line() -> void:
	AudioManager.play_sfx("ui")
	_cold_idx += 1
	if _cold_idx < _cold_lines.size():
		_show_cold_line()
	else:
		_finish_cold_open()


func _finish_cold_open() -> void:
	AudioManager.play_sfx("ui")
	cold_open_overlay.visible = false
	touch_controls.visible = not dialogue_panel.visible and not journal_menu.visible and not defeat_overlay.visible
	emit_signal("cold_open_finished")


func show_dialogue_line(speaker: String, text: String, choices: Array = []) -> void:
	_clear_all_touch_holds()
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
			var ch: Dictionary = ch_var as Dictionary
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 50)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 16)
			b.text = String(ch.get("label", "Choose"))
			b.pressed.connect(func():
				AudioManager.play_sfx("ui")
				emit_signal("dialogue_choice_selected", ch)
			)
			choice_box.add_child(b)


func hide_dialogue() -> void:
	dialogue_panel.visible = false
	choice_box.visible = false
	next_dialogue_btn.visible = true
	touch_controls.visible = not cold_open_overlay.visible and not journal_menu.visible and not defeat_overlay.visible


func _open_journal_menu(tab_name: String = "journal") -> void:
	AudioManager.play_sfx("ui")
	_clear_all_touch_holds()
	_active_menu_tab = tab_name
	journal_menu.visible = true
	touch_controls.visible = false
	get_tree().paused = true
	if _player:
		_player.set("movement_frozen", true)
	_rebuild_menu_content()


func _close_journal_menu() -> void:
	AudioManager.play_sfx("ui")
	journal_menu.visible = false
	confirm_dialog.visible = false
	if not defeat_overlay.visible and not ending_overlay.visible:
		get_tree().paused = false
	touch_controls.visible = not cold_open_overlay.visible and not dialogue_panel.visible and not defeat_overlay.visible and not ending_overlay.visible
	if _player and not defeat_overlay.visible and not ending_overlay.visible:
		_player.set("movement_frozen", false)


func _request_confirmation(prompt: String, action: Callable) -> void:
	confirm_text.text = prompt
	_pending_confirm_action = action
	confirm_dialog.visible = true


func _on_confirm_yes() -> void:
	AudioManager.play_sfx("ui")
	confirm_dialog.visible = false
	var act: Callable = _pending_confirm_action
	_pending_confirm_action = Callable()
	if act.is_valid():
		act.call()


func _on_confirm_no() -> void:
	AudioManager.play_sfx("ui")
	confirm_dialog.visible = false
	_pending_confirm_action = Callable()


func _switch_menu_tab(tab_name: String) -> void:
	AudioManager.play_sfx("ui")
	_active_menu_tab = tab_name
	_rebuild_menu_content()


func _on_skills_or_journal_changed() -> void:
	_sync_skill_button_visibility()
	if journal_menu.visible:
		_rebuild_menu_content()


func _sync_skill_button_visibility() -> void:
	var magic_ready: bool = GameState.has_magic_awakened()
	skill_btn.visible = magic_ready
	skill2_btn.visible = magic_ready and GameState.has_skill("gravefire_buried_hands")
	bell_btn.visible = magic_ready and GameState.has_skill("gravefire_hollow_bell")


func _rebuild_menu_content() -> void:
	for child: Node in menu_content_box.get_children():
		child.queue_free()

	if _active_menu_tab == "journal":
		_build_journal_tab()
	elif _active_menu_tab == "skills":
		_build_skills_tab()
	elif _active_menu_tab == "settings":
		_build_settings_tab()
	else:
		_build_save_tab()


func _build_journal_tab() -> void:
	var q_data: Dictionary = DataRegistry.get_quest(GameState.active_quest_id)
	var q_title: String = String(q_data.get("title", "Chapter Complete"))
	_add_menu_heading("Active Quest: " + q_title)
	_add_menu_text("Objective: " + GameState.current_objective)
	_add_menu_text("Playtime (this quest): " + GameState.get_measured_quest_label(GameState.active_quest_id))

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
	if not GameState.has_magic_awakened():
		_add_menu_text("Gravefire is sealed until Thomas falls defending the graveyard.")
	var tree: Dictionary = DataRegistry.get_skill_tree("rook_skill_trees")
	var branches: Dictionary = tree.get("branches", {}) as Dictionary
	for branch_id: String in ["steel", "gravefire", "station"]:
		if not branches.has(branch_id):
			continue
		var branch: Dictionary = branches[branch_id] as Dictionary
		_add_menu_heading("%s — %s" % [String(branch.get("label", branch_id)), String(branch.get("description", ""))])
		var nodes: Array = branch.get("nodes", []) as Array
		for n_var: Variant in nodes:
			var n: Dictionary = n_var as Dictionary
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
				var magic_locked: bool = (branch_id == "gravefire" and not GameState.has_magic_awakened())
				btn.text = "Sealed" if magic_locked else ("Unlock (%d SP)" % cost)
				btn.disabled = magic_locked or GameState.skill_points < cost
				btn.pressed.connect(func():
					AudioManager.play_sfx("ui")
					GameState.unlock_skill(sid, cost)
				)
			row.add_child(btn)
			menu_content_box.add_child(row)


func _build_save_tab() -> void:
	var cur_arc: int = GameState.get_current_arc_number()
	_add_menu_heading("Royal Hierarchy & Standing")
	_add_menu_text("Current Rung: %s (Station %d)" % [GameState.get_station_rank_name(), GameState.station])
	_add_menu_text("People's Legend: %d | Public Suspicion: %d%% | Overburn: %d%%" % [
		GameState.legend, GameState.suspicion, int(GameState.overburn)
	])
	_add_menu_text("Villages Freed: %d | Completed Quests: %d | %s" % [
		GameState.villages_freed.size(), GameState.completed_quests.size(), GameState.get_total_measured_playtime_label()
	])

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)

	var save_b := Button.new()
	save_b.custom_minimum_size = Vector2(160, 52)
	save_b.focus_mode = Control.FOCUS_NONE
	save_b.add_theme_font_size_override("font_size", 16)
	save_b.text = "Save Game"
	save_b.pressed.connect(func():
		AudioManager.play_sfx("ui")
		emit_signal("save_requested")
	)
	btn_row.add_child(save_b)

	var load_b := Button.new()
	load_b.custom_minimum_size = Vector2(160, 52)
	load_b.focus_mode = Control.FOCUS_NONE
	load_b.add_theme_font_size_override("font_size", 16)
	load_b.text = "Load Save"
	load_b.pressed.connect(func():
		AudioManager.play_sfx("ui")
		_close_journal_menu()
		emit_signal("load_requested")
	)
	btn_row.add_child(load_b)

	var reset_b := Button.new()
	reset_b.custom_minimum_size = Vector2(180, 52)
	reset_b.focus_mode = Control.FOCUS_NONE
	reset_b.add_theme_font_size_override("font_size", 16)
	reset_b.text = "Restart Arc %d" % cur_arc
	var reset_msg: String = (
		"Erase your save and restart Arc 1 from the beginning?"
		if cur_arc == 1
		else ("Restart Arc %d from quest 1? Your earlier progress and skills stay intact." % cur_arc)
	)
	reset_b.pressed.connect(func():
		_request_confirmation(reset_msg, func():
			_close_journal_menu()
			emit_signal("new_game_requested")
		)
	)
	btn_row.add_child(reset_b)

	var title_b := Button.new()
	title_b.custom_minimum_size = Vector2(160, 52)
	title_b.focus_mode = Control.FOCUS_NONE
	title_b.add_theme_font_size_override("font_size", 16)
	title_b.text = "Title Screen"
	title_b.pressed.connect(func():
		_close_journal_menu()
		emit_signal("chapter_switch_requested", "res://scenes/ui/title_screen.tscn")
	)
	btn_row.add_child(title_b)

	menu_content_box.add_child(btn_row)

	_add_menu_heading("Chronicle Chapters")
	var chap_row := HBoxContainer.new()
	chap_row.add_theme_constant_override("separation", 10)

	var chap_defs: Array[Dictionary] = [
		{"arc": 1, "label": "Arc 1", "unlocked": true, "scene": GameState.ARC1_SCENE_PATH},
		{"arc": 2, "label": "Arc 2", "unlocked": GameState.is_arc2_unlocked(), "scene": GameState.ARC2_SCENE_PATH},
		{"arc": 3, "label": "Arc 3", "unlocked": GameState.is_arc3_unlocked(), "scene": GameState.ARC3_SCENE_PATH},
		{"arc": 4, "label": "Arc 4", "unlocked": GameState.is_arc4_unlocked(), "scene": GameState.ARC4_SCENE_PATH},
		{"arc": 5, "label": "Arc 5", "unlocked": GameState.is_arc5_unlocked(), "scene": GameState.ARC5_SCENE_PATH},
	]
	for ch: Dictionary in chap_defs:
		var a_num: int = int(ch["arc"])
		var is_unl: bool = bool(ch["unlocked"])
		var sc_path: String = String(ch["scene"])
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(150, 50)
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", 15)
		if a_num == cur_arc:
			cb.text = "%s (Here)" % String(ch["label"])
			cb.disabled = true
		elif is_unl:
			cb.text = String(ch["label"])
			cb.disabled = false
		else:
			cb.text = "%s (Locked)" % String(ch["label"])
			cb.disabled = true
		cb.pressed.connect(func():
			AudioManager.play_sfx("ui")
			var entered: bool = false
			match a_num:
				1:
					GameState.active_scene_path = GameState.ARC1_SCENE_PATH
					GameState.save_game()
					entered = true
				2:
					entered = GameState.enter_arc2_preserving_progress()
				3:
					entered = GameState.enter_arc3_preserving_progress()
				4:
					entered = GameState.enter_arc4_preserving_progress()
				5:
					entered = GameState.enter_arc5_preserving_progress()
			if entered:
				_close_journal_menu()
				emit_signal("chapter_switch_requested", sc_path)
		)
		chap_row.add_child(cb)

	menu_content_box.add_child(chap_row)


func _build_settings_tab() -> void:
	_add_menu_heading("Audio, Controls & Display")

	var music_row := HBoxContainer.new()
	var m_lbl := Label.new()
	m_lbl.custom_minimum_size = Vector2(200, 0)
	m_lbl.text = "Music Volume"
	music_row.add_child(m_lbl)
	var m_sl := HSlider.new()
	m_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_sl.max_value = 1.0
	m_sl.step = 0.05
	m_sl.value = GameState.music_volume
	m_sl.value_changed.connect(func(v: float):
		GameState.music_volume = v
		AudioManager.apply_volumes()
		GameState.save_settings()
	)
	music_row.add_child(m_sl)
	menu_content_box.add_child(music_row)

	var sfx_row := HBoxContainer.new()
	var s_lbl := Label.new()
	s_lbl.custom_minimum_size = Vector2(200, 0)
	s_lbl.text = "SFX Volume"
	sfx_row.add_child(s_lbl)
	var s_sl := HSlider.new()
	s_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_sl.max_value = 1.0
	s_sl.step = 0.05
	s_sl.value = GameState.sfx_volume
	s_sl.value_changed.connect(func(v: float):
		GameState.sfx_volume = v
		AudioManager.apply_volumes()
		GameState.save_settings()
	)
	sfx_row.add_child(s_sl)
	menu_content_box.add_child(sfx_row)

	var parry_row := HBoxContainer.new()
	var p_lbl := Label.new()
	p_lbl.custom_minimum_size = Vector2(200, 0)
	p_lbl.text = "Parry Assist (+s)"
	parry_row.add_child(p_lbl)
	var p_sl := HSlider.new()
	p_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_sl.max_value = 0.14
	p_sl.step = 0.02
	p_sl.value = GameState.parry_window_bonus
	p_sl.value_changed.connect(func(v: float):
		GameState.parry_window_bonus = v
		GameState.save_settings()
	)
	parry_row.add_child(p_sl)
	menu_content_box.add_child(parry_row)

	var vib := CheckButton.new()
	vib.focus_mode = Control.FOCUS_NONE
	vib.text = "Vibration Feedback"
	vib.button_pressed = GameState.vibration_enabled
	vib.toggled.connect(func(on: bool):
		GameState.vibration_enabled = on
		GameState.save_settings()
		if on:
			AudioManager.vibrate(35)
	)
	menu_content_box.add_child(vib)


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


func _on_enemy_stats(e_name: String, hp: int, m_hp: int, pos: float, m_pos: float, broken: bool, hint_text: String) -> void:
	var show_bar: bool = (_enemy != null and is_instance_valid(_enemy) and bool(_enemy.get("combat_engaged")) and hp > 0)
	enemy_box.visible = show_bar
	if not show_bar:
		return
	enemy_name_label.text = e_name + (" [POSTURE BROKEN — FINISH!]" if broken else "")
	enemy_hp_bar.max_value = m_hp
	enemy_hp_bar.value = hp
	enemy_posture_bar.max_value = m_pos
	enemy_posture_bar.value = pos
	enemy_hint_label.text = hint_text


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
