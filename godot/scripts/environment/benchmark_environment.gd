extends Node

# Switches Step 1 Gallowmere benchmark lighting between Noon Sun, Rain, and Candlelight Night,
# synchronizing sun, fog, lanterns, rain particles, and cel/world shader wetness uniforms.

@export var area_id: String = "gallowmere_street_01"
@export var sun_path: NodePath
@export var world_env_path: NodePath
@export var rain_particles_path: NodePath
@export var lanterns_group_path: NodePath

var _area_data: Dictionary = {}
var _preset_order: Array[String] = ["noon_sun", "rain", "candlelight"]
var _preset_index: int = 1


func _ready() -> void:
	_area_data = DataRegistry.get_area(area_id)
	if _area_data.is_empty():
		_area_data = DataRegistry.get_area("gallowmere_street_01")
	apply_preset("rain")


func cycle_preset() -> String:
	_preset_index = (_preset_index + 1) % _preset_order.size()
	var preset_id := _preset_order[_preset_index]
	apply_preset(preset_id)
	return preset_id


func apply_preset(preset_id: String) -> void:
	var presets: Dictionary = _area_data.get("lighting_presets", {})
	if not presets.has(preset_id):
		return

	var cfg: Dictionary = presets[preset_id]
	GameState.active_lighting_preset = preset_id

	var sun := get_node_or_null(sun_path) as DirectionalLight3D
	if sun != null:
		sun.light_energy = float(cfg.get("sun_energy", 1.0))
		sun.light_color = Color.html(String(cfg.get("sun_color", "#ffffff")))
		sun.rotation_degrees.x = float(cfg.get("sun_pitch_deg", -45.0))

	var world_env := get_node_or_null(world_env_path) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.ambient_light_color = Color.html(String(cfg.get("ambient_color", "#556475")))
		env.ambient_light_energy = float(cfg.get("ambient_energy", 0.5))
		env.fog_enabled = bool(cfg.get("fog_enabled", true))
		env.fog_density = float(cfg.get("fog_density", 0.015))
		env.fog_light_color = Color.html(String(cfg.get("fog_color", "#667788")))

	var rain := get_node_or_null(rain_particles_path) as GPUParticles3D
	if rain != null:
		rain.emitting = bool(cfg.get("rain_active", false))
		rain.visible = rain.emitting

	var lantern_energy := float(cfg.get("lantern_energy", 0.0))
	var lanterns_root := get_node_or_null(lanterns_group_path)
	if lanterns_root != null:
		for child in lanterns_root.get_children():
			if child is OmniLight3D:
				child.light_energy = lantern_energy
				child.visible = lantern_energy > 0.05

	var wetness := float(cfg.get("rain_wetness", 0.0))
	_sync_wetness_materials(get_tree().root, wetness)


func _sync_wetness_materials(node: Node, wetness: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var smat := mi.mesh.surface_get_material(i)
				if smat is ShaderMaterial:
					(smat as ShaderMaterial).set_shader_parameter("rain_wetness", wetness)
		for i in range(mi.get_surface_override_material_count()):
			var mat := mi.get_surface_override_material(i)
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("rain_wetness", wetness)
		if mi.material_override is ShaderMaterial:
			(mi.material_override as ShaderMaterial).set_shader_parameter("rain_wetness", wetness)
	for child in node.get_children():
		_sync_wetness_materials(child, wetness)
