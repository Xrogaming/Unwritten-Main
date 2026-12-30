extends CanvasLayer

signal lighting_cycle_requested
signal quality_cycle_requested
signal dialogue_advance_requested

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
@onready var benchmark_btn: Button = $TopRight/VBox/Buttons/LightingButton
@onready var quality_btn: Button = $TopRight/VBox/Buttons/QualityButton
@onready var fps_label: Label = $TopRight/VBox/FPSLabel

@onready var dialogue_panel: PanelContainer = $DialoguePanel
@onready var speaker_label: Label = $DialoguePanel/Margin/VBox/Speaker
@onready var dialogue_text: Label = $DialoguePanel/Margin/VBox/LineText
@onready var next_dialogue_btn: Button = $DialoguePanel/Margin/VBox/NextButton

@onready var stick_base: Panel = $TouchControls/LeftStickBase
@onready var stick_knob: Panel = $TouchControls/LeftStickBase/Knob

@onready var light_btn: Button = $TouchControls/Buttons/LightBtn
@onready var heavy_btn: Button = $TouchControls/Buttons/HeavyBtn
@onready var parry_btn: Button = $TouchControls/Buttons/ParryBtn
@onready var dodge_btn: Button = $TouchControls/Buttons/DodgeBtn
@onready var skill_btn: Button = $TouchControls/Buttons/SkillBtn
@onready var stance_btn: Button = $TouchControls/Buttons/StanceBtn
@onready var lock_btn: Button = $TouchControls/Buttons/LockBtn

var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _stick_radius: float = 90.0
var _stick_home_pos: Vector2 = Vector2.ZERO
var _player: Node = null
var _combat_buttons: Array[Button] = []


func _ready() -> void:
	_player = get_node_or_null(player_path)
	if _player != null:
		_player.connect("stats_changed", _on_player_stats)
		if _player.has_signal("enemy_locked"):
			_player.connect("enemy_locked", _on_enemy_locked)
	var enemy: Node = get_node_or_null(enemy_path)
	if enemy != null:
		enemy.connect("enemy_stats_changed", _on_enemy_stats)

	GameState.connect("meters_changed", _on_meters_changed)
	GameState.connect("quality_preset_changed", _on_quality_changed)
	GameState.connect("quest_step_updated", _on_objective_updated)

	benchmark_btn.pressed.connect(func(): emit_signal("lighting_cycle_requested"))
	quality_btn.pressed.connect(func(): emit_signal("quality_cycle_requested"))
	next_dialogue_btn.pressed.connect(func(): emit_signal("dialogue_advance_requested"))

	_combat_buttons = [light_btn, heavy_btn, parry_btn, dodge_btn, skill_btn, stance_btn, lock_btn]
	_style_touch_controls()
	_wire_action_buttons()
	_refresh_labels()
	call_deferred("_cache_stick_home")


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
	stance_btn.button_down.connect(func():
		if _player: _player.cycle_stance()
	)
	lock_btn.button_down.connect(func():
		if _player: _player.toggle_lock_on()
	)


func _is_point_over_interactive_ui(pos: Vector2) -> bool:
	for btn: Button in _combat_buttons:
		if btn.visible and btn.get_global_rect().grow(8.0).has_point(pos):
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


func show_dialogue_line(speaker: String, text: String) -> void:
	dialogue_panel.visible = true
	$TouchControls.visible = false
	speaker_label.text = speaker
	dialogue_text.text = text


func hide_dialogue() -> void:
	dialogue_panel.visible = false
	$TouchControls.visible = true


func _on_player_stats(hp: int, m_hp: int, pos: float, m_pos: float, emb: float, m_emb: float, stance_label: String) -> void:
	hp_bar.max_value = m_hp
	hp_bar.value = hp
	posture_bar.max_value = m_pos
	posture_bar.value = pos
	ember_bar.max_value = m_emb
	ember_bar.value = emb
	stance_btn.text = stance_label
	status_label.text = "Stance: %s | Overburn: %d%% | Station: %d | Legend: %d" % [
		stance_label, int(GameState.overburn), GameState.station, GameState.legend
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
