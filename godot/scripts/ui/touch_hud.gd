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

@onready var stick_base: Control = $TouchControls/LeftStickBase
@onready var stick_knob: ColorRect = $TouchControls/LeftStickBase/Knob

var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _stick_radius: float = 56.0
var _player: Node = null


func _ready() -> void:
	_player = get_node_or_null(player_path)
	if _player != null:
		_player.connect("stats_changed", _on_player_stats)
	var enemy := get_node_or_null(enemy_path)
	if enemy != null:
		enemy.connect("enemy_stats_changed", _on_enemy_stats)

	GameState.connect("meters_changed", _on_meters_changed)
	GameState.connect("quality_preset_changed", _on_quality_changed)
	GameState.connect("quest_step_updated", _on_objective_updated)

	benchmark_btn.pressed.connect(func(): emit_signal("lighting_cycle_requested"))
	quality_btn.pressed.connect(func(): emit_signal("quality_cycle_requested"))
	next_dialogue_btn.pressed.connect(func(): emit_signal("dialogue_advance_requested"))

	_wire_action_buttons()
	_refresh_labels()


func _process(_delta: float) -> void:
	if fps_label:
		fps_label.text = "FPS: %d | %s" % [Engine.get_frames_per_second(), GameState.active_lighting_preset.to_upper()]


func _wire_action_buttons() -> void:
	$TouchControls/Buttons/LightBtn.pressed.connect(func():
		if _player: _player.queue_action("attack_light")
	)
	$TouchControls/Buttons/HeavyBtn.pressed.connect(func():
		if _player: _player.queue_action("attack_heavy")
	)
	$TouchControls/Buttons/ParryBtn.button_down.connect(func():
		if _player: _player.set_blocking(true)
	)
	$TouchControls/Buttons/ParryBtn.button_up.connect(func():
		if _player: _player.set_blocking(false)
	)
	$TouchControls/Buttons/DodgeBtn.pressed.connect(func():
		if _player: _player.queue_action("dodge")
	)
	$TouchControls/Buttons/SkillBtn.pressed.connect(func():
		if _player: _player.queue_action("gravefire_1")
	)
	$TouchControls/Buttons/StanceBtn.pressed.connect(func():
		if _player: _player.cycle_stance()
	)
	$TouchControls/Buttons/LockBtn.pressed.connect(func():
		if _player: _player.toggle_lock_on()
	)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var screen_w := get_viewport().get_visible_rect().size.x
		if t.pressed:
			if t.position.x < screen_w * 0.42 and _stick_touch_id == -1:
				if stick_base.get_global_rect().grow(30.0).has_point(t.position):
					_stick_touch_id = t.index
					_update_stick(t.position)
			elif t.position.x >= screen_w * 0.42 and _look_touch_id == -1:
				_look_touch_id = t.index
		else:
			if t.index == _stick_touch_id:
				_stick_touch_id = -1
				stick_knob.position = stick_base.size * 0.5 - stick_knob.size * 0.5
				if _player:
					_player.set_touch_move(Vector2.ZERO)
			elif t.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stick_touch_id:
			_update_stick(d.position)
		elif d.index == _look_touch_id and _player:
			_player.rotate_camera_by(d.relative)


func _update_stick(pos: Vector2) -> void:
	var center := stick_base.global_position + stick_base.size * 0.5
	var offset := pos - center
	if offset.length() > _stick_radius:
		offset = offset.normalized() * _stick_radius
	stick_knob.position = stick_base.size * 0.5 + offset - stick_knob.size * 0.5
	if _player:
		_player.set_touch_move(offset / _stick_radius)


func show_dialogue_line(speaker: String, text: String) -> void:
	dialogue_panel.visible = true
	speaker_label.text = speaker
	dialogue_text.text = text


func hide_dialogue() -> void:
	dialogue_panel.visible = false


func _on_player_stats(hp: int, m_hp: int, pos: float, m_pos: float, emb: float, m_emb: float, stance_label: String) -> void:
	hp_bar.max_value = m_hp
	hp_bar.value = hp
	posture_bar.max_value = m_pos
	posture_bar.value = pos
	ember_bar.max_value = m_emb
	ember_bar.value = emb
	status_label.text = "Stance: %s | Overburn: %d%% | Station: %d | Legend: %d" % [
		stance_label, int(GameState.overburn), GameState.station, GameState.legend
	]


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
