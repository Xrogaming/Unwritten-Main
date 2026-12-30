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
	_apply_painted_world_textures(get_parent())
	apply_preset("rain")


func _apply_painted_world_textures(root_node: Node) -> void:
	if root_node == null:
		return
	var cobble_tex: Texture2D = load("res://assets/textures/world/cobble_albedo.png") as Texture2D if ResourceLoader.exists("res://assets/textures/world/cobble_albedo.png") else null
	var cottage_tex: Texture2D = load("res://assets/textures/world/cottage_albedo.png") as Texture2D if ResourceLoader.exists("res://assets/textures/world/cottage_albedo.png") else null
	var roof_tex: Texture2D = load("res://assets/textures/world/roof_slate_albedo.png") as Texture2D if ResourceLoader.exists("res://assets/textures/world/roof_slate_albedo.png") else null
	var grave_tex: Texture2D = load("res://assets/textures/world/gravestone_albedo.png") as Texture2D if ResourceLoader.exists("res://assets/textures/world/gravestone_albedo.png") else null
	var fire_tex: Texture2D = load("res://assets/textures/vfx/gravefire_flipbook_4x4.png") as Texture2D if ResourceLoader.exists("res://assets/textures/vfx/gravefire_flipbook_4x4.png") else null

	_bind_textures_recursive(root_node, cobble_tex, cottage_tex, roof_tex, grave_tex, fire_tex)


func _bind_textures_recursive(node: Node, cobble_tex: Texture2D, cottage_tex: Texture2D, roof_tex: Texture2D, grave_tex: Texture2D, fire_tex: Texture2D) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nlow: String = mi.name.to_lower()
		var p_low: String = mi.get_parent().name.to_lower() if mi.get_parent() != null else ""
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var mat: Material = mi.mesh.surface_get_material(0)
			if mat is ShaderMaterial:
				var sm: ShaderMaterial = mat as ShaderMaterial
				if (nlow.contains("ground") or p_low.contains("ground")) and cobble_tex != null:
					sm.set_shader_parameter("albedo_texture", cobble_tex)
					sm.set_shader_parameter("has_albedo_texture", true)
				elif (nlow.contains("cottage") or nlow.contains("hut")) and cottage_tex != null:
					sm.set_shader_parameter("albedo_texture", cottage_tex)
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.88, 0.84, 0.78, 1.0))
					_attach_pitched_roof(mi, roof_tex)
				elif (nlow.contains("grave") or nlow.contains("shrine")) and grave_tex != null:
					sm.set_shader_parameter("albedo_texture", grave_tex)
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.85, 0.86, 0.88, 1.0))
				elif (nlow.contains("gravefire") or nlow.contains("telegraph")) and fire_tex != null:
					sm.set_shader_parameter("flipbook_texture", fire_tex)
					sm.set_shader_parameter("has_flipbook_texture", true)
	for child: Node in node.get_children():
		_bind_textures_recursive(child, cobble_tex, cottage_tex, roof_tex, grave_tex, fire_tex)


func _attach_pitched_roof(house_mi: MeshInstance3D, roof_tex: Texture2D) -> void:
	if house_mi.get_node_or_null("PitchedRoof") != null:
		return
	var roof_mi := MeshInstance3D.new()
	roof_mi.name = "PitchedRoof"
	var prism := PrismMesh.new()
	prism.left_to_right = 0.5
	prism.size = Vector3(7.4, 2.4, 8.8)
	roof_mi.mesh = prism
	var base_mat: Material = house_mi.mesh.surface_get_material(0)
	if base_mat is ShaderMaterial:
		var rmat: ShaderMaterial = (base_mat as ShaderMaterial).duplicate() as ShaderMaterial
		rmat.set_shader_parameter("base_tint", Color(0.55, 0.58, 0.68, 1.0))
		rmat.set_shader_parameter("uv_scale", Vector2(2.0, 2.0))
		if roof_tex != null:
			rmat.set_shader_parameter("albedo_texture", roof_tex)
			rmat.set_shader_parameter("has_albedo_texture", true)
		roof_mi.material_override = rmat
	roof_mi.position = Vector3(0.0, 3.8, 0.0)
	house_mi.add_child(roof_mi)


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
