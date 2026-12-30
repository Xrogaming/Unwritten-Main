extends CanvasLayer

# Anime ZZZ/Genshin style impact frame + comic speedlines + halftone flash + parry star + hitstop.

@onready var flash_rect: ColorRect = $ImpactFlash
@onready var halftone_rect: TextureRect = get_node_or_null("HalftoneOverlay") as TextureRect
@onready var speedlines_rect: TextureRect = get_node_or_null("SpeedlinesOverlay") as TextureRect
@onready var parry_spark: TextureRect = get_node_or_null("ParrySpark") as TextureRect
@onready var cutin_panel: PanelContainer = $CutInBanner
@onready var cutin_label: Label = $CutInBanner/MarginContainer/CutInLabel

var _shake_camera: Camera3D = null
var _shake_strength: float = 0.0


func _ready() -> void:
	if flash_rect:
		flash_rect.visible = false
	if halftone_rect:
		halftone_rect.visible = false
		if ResourceLoader.exists("res://assets/textures/vfx/hit_flash_halftone.png"):
			halftone_rect.texture = load("res://assets/textures/vfx/hit_flash_halftone.png") as Texture2D
	if speedlines_rect:
		speedlines_rect.visible = false
		if ResourceLoader.exists("res://assets/textures/vfx/impact_speedlines.png"):
			speedlines_rect.texture = load("res://assets/textures/vfx/impact_speedlines.png") as Texture2D
	if parry_spark:
		parry_spark.visible = false
		if ResourceLoader.exists("res://assets/textures/vfx/parry_spark_star.png"):
			parry_spark.texture = load("res://assets/textures/vfx/parry_spark_star.png") as Texture2D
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
	_pulse_hitstop(0.055, false, "", true)


func trigger_finisher_cutin(title: String, cam: Camera3D = null) -> void:
	if cam != null:
		_shake_camera = cam
	_shake_strength = 0.16
	_pulse_hitstop(0.11, true, title, false)


func _pulse_hitstop(duration_sec: float, show_cutin: bool, title: String, is_parry: bool) -> void:
	if flash_rect:
		flash_rect.visible = true
		flash_rect.color = Color(0.98, 0.96, 0.90, 0.42) if show_cutin else Color(1.0, 0.88, 0.52, 0.25)
	if halftone_rect and halftone_rect.texture != null:
		halftone_rect.visible = true
		halftone_rect.modulate = Color(1.0, 0.88, 0.45, 0.55) if is_parry else Color(1.0, 1.0, 1.0, 0.48)
	if speedlines_rect and speedlines_rect.texture != null:
		speedlines_rect.visible = show_cutin or is_parry
		speedlines_rect.modulate = Color(1.0, 0.92, 0.65, 0.85)
	if parry_spark and parry_spark.texture != null and is_parry:
		parry_spark.visible = true
		parry_spark.rotation_degrees = randf_range(-18.0, 18.0)
	if show_cutin and cutin_panel and cutin_label:
		cutin_label.text = title
		cutin_panel.visible = true

	Engine.time_scale = 0.08
	await get_tree().create_timer(duration_sec, true, false, true).timeout
	Engine.time_scale = 1.0

	if flash_rect:
		flash_rect.visible = false
	if halftone_rect:
		halftone_rect.visible = false
	if parry_spark:
		parry_spark.visible = false
	if speedlines_rect:
		speedlines_rect.visible = false
	if show_cutin and cutin_panel:
		await get_tree().create_timer(0.85, true, false, true).timeout
		cutin_panel.visible = false
