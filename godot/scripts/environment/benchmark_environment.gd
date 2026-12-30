extends Node

# Switches Step 1 & Arc 1 lighting between Noon Sun, Rain, and Candlelight Night,
# synchronizing sun, fog, lanterns, rain particles, cel wetness, and painted world textures.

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


static func _safe_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null


func _apply_painted_world_textures(root_node: Node) -> void:
	if root_node == null:
		return
	var tex_map: Dictionary = {
		"cobble": _safe_tex("res://assets/textures/world/cobble_albedo.png"),
		"cottage": _safe_tex("res://assets/textures/world/cottage_albedo.png"),
		"roof": _safe_tex("res://assets/textures/world/roof_slate_albedo.png"),
		"grave": _safe_tex("res://assets/textures/world/gravestone_albedo.png"),
		"grave_rune": _safe_tex("res://assets/textures/world/gravestone_rune_glow.png"),
		"shrine": _safe_tex("res://assets/textures/world/shrine_marble_cracked.png"),
		"marsh": _safe_tex("res://assets/textures/world/marsh_mud_painted.png"),
		"fire": _safe_tex("res://assets/textures/vfx/gravefire_flipbook_4x4.png"),
		"glass": _safe_tex("res://assets/textures/world/cottage_stained_glass.png"),
		"banner": _safe_tex("res://assets/textures/world/banner_harrow_torn.png"),
		"gold_inlay": _safe_tex("res://assets/textures/world/shrine_gold_inlay.png"),
	}
	_bind_textures_recursive(root_node, tex_map)


func _bind_textures_recursive(node: Node, tex_map: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nlow: String = mi.name.to_lower()
		var p_low: String = mi.get_parent().name.to_lower() if mi.get_parent() != null else ""
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var mat: Material = mi.mesh.surface_get_material(0)
			if mat is ShaderMaterial:
				var sm: ShaderMaterial = mat as ShaderMaterial
				if (nlow.contains("ground") or p_low.contains("ground")) and tex_map.get("cobble") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("cobble"))
					sm.set_shader_parameter("has_albedo_texture", true)
				elif nlow.contains("hut") and tex_map.get("marsh") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("marsh"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.84, 0.88, 0.82, 1.0))
					_attach_pitched_roof(mi, tex_map.get("roof") as Texture2D)
				elif nlow.contains("cottage") and tex_map.get("cottage") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("cottage"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.92, 0.88, 0.82, 1.0))
					_attach_pitched_roof(mi, tex_map.get("roof") as Texture2D)
					_attach_cottage_window(mi, tex_map.get("glass") as Texture2D)
				elif nlow.contains("shrine") and tex_map.get("shrine") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("shrine"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.92, 0.92, 0.95, 1.0))
					_attach_shrine_accents(mi, tex_map.get("gold_inlay") as Texture2D, tex_map.get("banner") as Texture2D)
				elif nlow.contains("gravestonec") and tex_map.get("grave_rune") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("grave_rune"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.95, 0.92, 0.84, 1.0))
				elif nlow.contains("grave") and tex_map.get("grave") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("grave"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.88, 0.89, 0.92, 1.0))
				elif (nlow.contains("gravefire") or nlow.contains("telegraph")) and tex_map.get("fire") != null:
					sm.set_shader_parameter("flipbook_texture", tex_map.get("fire"))
					sm.set_shader_parameter("has_flipbook_texture", true)
	for child: Node in node.get_children():
		_bind_textures_recursive(child, tex_map)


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
		rmat.set_shader_parameter("base_tint", Color(0.62, 0.65, 0.76, 1.0))
		rmat.set_shader_parameter("uv_scale", Vector2(2.0, 2.0))
		if roof_tex != null:
			rmat.set_shader_parameter("albedo_texture", roof_tex)
			rmat.set_shader_parameter("has_albedo_texture", true)
		roof_mi.material_override = rmat
	roof_mi.position = Vector3(0.0, 3.8, 0.0)
	house_mi.add_child(roof_mi)


func _attach_cottage_window(house_mi: MeshInstance3D, glass_tex: Texture2D) -> void:
	if glass_tex == null or house_mi.get_node_or_null("StainedWindow") != null:
		return
	var win := MeshInstance3D.new()
	win.name = "StainedWindow"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.4, 1.9)
	win.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = glass_tex
	sm.emission_enabled = true
	sm.emission_texture = glass_tex
	sm.emission_energy_multiplier = 1.35
	win.material_override = sm
	var x_side: float = 3.45 if house_mi.position.x < 0.0 else -3.45
	win.position = Vector3(x_side, 0.35, 0.0)
	win.rotation_degrees = Vector3(0.0, 90.0 if house_mi.position.x < 0.0 else -90.0, 0.0)
	house_mi.add_child(win)


func _attach_shrine_accents(shrine_mi: MeshInstance3D, inlay_tex: Texture2D, banner_tex: Texture2D) -> void:
	if shrine_mi.get_node_or_null("ShrineInlay") == null and inlay_tex != null:
		var inlay := MeshInstance3D.new()
		inlay.name = "ShrineInlay"
		var qm := QuadMesh.new()
		qm.size = Vector2(2.4, 2.4)
		inlay.mesh = qm
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = inlay_tex
		sm.emission_enabled = true
		sm.emission_texture = inlay_tex
		sm.emission_energy_multiplier = 0.65
		inlay.material_override = sm
		inlay.position = Vector3(2.14, 0.1, 0.0)
		inlay.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		shrine_mi.add_child(inlay)

	if shrine_mi.get_node_or_null("HarrowBanner") == null and banner_tex != null:
		var banner := MeshInstance3D.new()
		banner.name = "HarrowBanner"
		var bqm := QuadMesh.new()
		bqm.size = Vector2(1.2, 2.6)
		banner.mesh = bqm
		var bsm := StandardMaterial3D.new()
		bsm.albedo_texture = banner_tex
		bsm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bsm.cull_mode = BaseMaterial3D.CULL_DISABLED
		banner.material_override = bsm
		banner.position = Vector3(0.0, 0.4, 2.16)
		shrine_mi.add_child(banner)


func cycle_preset() -> String:
	_preset_index = (_preset_index + 1) % _preset_order.size()
	var preset_id: String = _preset_order[_preset_index]
	apply_preset(preset_id)
	return preset_id


func apply_preset(preset_id: String) -> void:
	var presets: Dictionary = _area_data.get("lighting_presets", {})
	if not presets.has(preset_id):
		return

	var cfg: Dictionary = presets[preset_id]
	GameState.active_lighting_preset = preset_id

	var sun: DirectionalLight3D = get_node_or_null(sun_path) as DirectionalLight3D
	if sun != null:
		sun.light_energy = float(cfg.get("sun_energy", 1.0))
		sun.light_color = Color.html(String(cfg.get("sun_color", "#ffffff")))
		sun.rotation_degrees.x = float(cfg.get("sun_pitch_deg", -45.0))

	var world_env: WorldEnvironment = get_node_or_null(world_env_path) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.ambient_light_color = Color.html(String(cfg.get("ambient_color", "#556475")))
		env.ambient_light_energy = float(cfg.get("ambient_energy", 0.5))
		env.fog_enabled = bool(cfg.get("fog_enabled", true))
		env.fog_density = float(cfg.get("fog_density", 0.015))
		env.fog_light_color = Color.html(String(cfg.get("fog_color", "#667788")))

	var rain: GPUParticles3D = get_node_or_null(rain_particles_path) as GPUParticles3D
	if rain != null:
		rain.emitting = bool(cfg.get("rain_active", false))
		rain.visible = rain.emitting

	var lantern_energy: float = float(cfg.get("lantern_energy", 0.0))
	var lanterns_root: Node = get_node_or_null(lanterns_group_path)
	if lanterns_root != null:
		for child: Node in lanterns_root.get_children():
			if child is OmniLight3D:
				(child as OmniLight3D).light_energy = lantern_energy
				(child as OmniLight3D).visible = lantern_energy > 0.05

	var wetness: float = float(cfg.get("rain_wetness", 0.0))
	_sync_wetness_materials(get_tree().root, wetness)


func _sync_wetness_materials(node: Node, wetness: float) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var smat: Material = mi.mesh.surface_get_material(i)
				if smat is ShaderMaterial:
					(smat as ShaderMaterial).set_shader_parameter("rain_wetness", wetness)
		for i: int in range(mi.get_surface_override_material_count()):
			var mat: Material = mi.get_surface_override_material(i)
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("rain_wetness", wetness)
		if mi.material_override is ShaderMaterial:
			(mi.material_override as ShaderMaterial).set_shader_parameter("rain_wetness", wetness)
	for child: Node in node.get_children():
		_sync_wetness_materials(child, wetness)
