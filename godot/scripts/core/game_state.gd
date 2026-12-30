extends Node

signal meters_changed(station: int, legend: int, suspicion: int, overburn: float)
signal quality_preset_changed(preset_name: String)
signal quest_step_updated(step_title: String)

enum QualityPreset {
	LOW_30FPS,
	BALANCED,
	HIGH_60FPS,
}

var station: int = 0
var legend: int = 10
var suspicion: int = 0
var overburn: float = 0.0
var max_overburn: float = 100.0

var active_quality: QualityPreset = QualityPreset.BALANCED
var active_lighting_preset: String = "rain"
var current_objective: String = "Walk Old Parish Row and test lighting."


func _ready() -> void:
	apply_quality_preset(QualityPreset.BALANCED)


func adjust_meters(d_station: int, d_legend: int, d_suspicion: int) -> void:
	station = clampi(station + d_station, -100, 100)
	legend = clampi(legend + d_legend, 0, 100)
	suspicion = clampi(suspicion + d_suspicion, 0, 100)
	emit_signal("meters_changed", station, legend, suspicion, overburn)


func add_overburn(amount: float) -> void:
	overburn = clampf(overburn + amount, 0.0, max_overburn)
	emit_signal("meters_changed", station, legend, suspicion, overburn)


func cool_overburn(amount: float) -> void:
	overburn = clampf(overburn - amount, 0.0, max_overburn)
	emit_signal("meters_changed", station, legend, suspicion, overburn)


func is_journal_charred() -> bool:
	return overburn >= 65.0


func set_objective(text: String) -> void:
	current_objective = text
	emit_signal("quest_step_updated", text)


func apply_quality_preset(preset: int) -> void:
	active_quality = preset as QualityPreset
	var is_headless := DisplayServer.get_name() == "headless"
	var vp := get_viewport()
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
