extends CanvasLayer

# Anime impact frame + hitstop + cut-in overlay for parries, posture breaks, and Gravefire finishers.

@onready var flash_rect: ColorRect = $ImpactFlash
@onready var cutin_panel: PanelContainer = $CutInBanner
@onready var cutin_label: Label = $CutInBanner/MarginContainer/CutInLabel

var _shake_camera: Camera3D = null
var _shake_strength: float = 0.0


func _ready() -> void:
	if flash_rect:
		flash_rect.visible = false
	if cutin_panel:
		cutin_panel.visible = false


func _process(delta: float) -> void:
	if _shake_camera != null and _shake_strength > 0.001:
		_shake_camera.h_offset = randf_range(-_shake_strength, _shake_strength)
		_shake_camera.v_offset = randf_range(-_shake_strength, _shake_strength)
		_shake_strength = lerpf(_shake_strength, 0.0, minf(1.0, delta * 14.0))
	elif _shake_camera != null:
		_shake_camera.h_offset = 0.0
		_shake_camera.v_offset = 0.0


func register_camera(cam: Camera3D) -> void:
	_shake_camera = cam


func trigger_parry_impact(cam: Camera3D = null) -> void:
	if cam != null:
		_shake_camera = cam
	_shake_strength = 0.09
	_pulse_hitstop(0.055, false, "")


func trigger_finisher_cutin(title: String, cam: Camera3D = null) -> void:
	if cam != null:
		_shake_camera = cam
	_shake_strength = 0.16
	_pulse_hitstop(0.11, true, title)


func _pulse_hitstop(duration_sec: float, show_cutin: bool, title: String) -> void:
	if flash_rect:
		flash_rect.visible = true
		flash_rect.color = Color(0.98, 0.96, 0.90, 0.72) if show_cutin else Color(1.0, 0.88, 0.52, 0.35)
	if show_cutin and cutin_panel and cutin_label:
		cutin_label.text = title
		cutin_panel.visible = true

	Engine.time_scale = 0.08
	await get_tree().create_timer(duration_sec, true, false, true).timeout
	Engine.time_scale = 1.0

	if flash_rect:
		flash_rect.visible = false
	if show_cutin and cutin_panel:
		await get_tree().create_timer(0.85, true, false, true).timeout
		cutin_panel.visible = false
