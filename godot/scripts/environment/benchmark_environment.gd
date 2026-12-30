extends Node

# Switches Step 1 & Arc 1 lighting between Noon Sun, Rain, and Candlelight Night,
# mounts panoramic Genshin-style anime skies, brightens & tiles painted world textures,
# and builds lush anime foliage, meadow grass verges, lanterns, fences, and marsh dressing.

const WORLD_SHADER: Shader = preload("res://shaders/stylized_world_cel.gdshader")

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
	call_deferred("_setup_scene_visuals")


func _setup_scene_visuals() -> void:
	var parent_root: Node = get_parent()
	_apply_painted_world_textures(parent_root)
	_build_anime_world_dressing(parent_root)
	apply_preset(GameState.active_lighting_preset)


static func _safe_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null


static func _make_world_mat(tex: Texture2D, tint: Color, uv_scale: Vector2, wetness: float = 0.35) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = WORLD_SHADER
	sm.set_shader_parameter("base_tint", tint)
	sm.set_shader_parameter("shadow_tint", Color(0.32, 0.35, 0.46, 1.0))
	sm.set_shader_parameter("uv_scale", uv_scale)
	sm.set_shader_parameter("rain_wetness", wetness)
	if tex != null:
		sm.set_shader_parameter("albedo_texture", tex)
		sm.set_shader_parameter("has_albedo_texture", true)
	return sm


func _apply_painted_world_textures(root_node: Node) -> void:
	if root_node == null:
		return
	var tex_map: Dictionary = {
		"cobble": _safe_tex("res://assets/textures/world/cobble_albedo.png"),
		"cottage": _safe_tex("res://assets/textures/world/cottage_albedo.png"),
		"roof": _safe_tex("res://assets/textures/world/roof_slate_albedo.png"),
		"roof_copper": _safe_tex("res://assets/textures/world/roof_copper_patina.png"),
		"grave": _safe_tex("res://assets/textures/world/gravestone_albedo.png"),
		"grave_rune": _safe_tex("res://assets/textures/world/gravestone_rune_glow.png"),
		"shrine": _safe_tex("res://assets/textures/world/shrine_marble_cracked.png"),
		"fire": _safe_tex("res://assets/textures/vfx/gravefire_flipbook_4x4.png"),
		"glass": _safe_tex("res://assets/textures/world/cottage_stained_glass.png"),
		"door": _safe_tex("res://assets/textures/world/cottage_door_carved.png"),
		"banner": _safe_tex("res://assets/textures/world/banner_harrow_torn.png"),
		"gold_inlay": _safe_tex("res://assets/textures/world/shrine_gold_inlay.png"),
		"tourney_ground": _safe_tex("res://assets/textures/world/tourney_arena_ground.png"),
		"ducal_stone": _safe_tex("res://assets/textures/world/ducal_stone_wall.png"),
		"tourney_banner": _safe_tex("res://assets/textures/world/tourney_banner_crimson.png"),
	}
	var is_arc2: bool = root_node.name == "DucalMarchesArc2"
	_bind_textures_recursive(root_node, tex_map, is_arc2)


func _bind_textures_recursive(node: Node, tex_map: Dictionary, is_arc2: bool) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nlow: String = mi.name.to_lower()
		var p_low: String = mi.get_parent().name.to_lower() if mi.get_parent() != null else ""
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var mat: Material = mi.mesh.surface_get_material(0)
			if mat is ShaderMaterial:
				var sm: ShaderMaterial = mat as ShaderMaterial
				if is_arc2 and (nlow.contains("ground") or p_low.contains("ground")) and tex_map.get("tourney_ground") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("tourney_ground"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.96, 0.94, 0.90, 1.0))
					sm.set_shader_parameter("shadow_tint", Color(0.30, 0.28, 0.36, 1.0))
					sm.set_shader_parameter("uv_scale", Vector2(18.0, 20.0))
				elif is_arc2 and (nlow.contains("wall") or nlow.contains("pillar") or nlow.contains("gate") or nlow.contains("arch") or nlow.contains("crypt")) and tex_map.get("ducal_stone") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("ducal_stone"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.92, 0.92, 0.96, 1.0))
					sm.set_shader_parameter("shadow_tint", Color(0.24, 0.24, 0.32, 1.0))
					sm.set_shader_parameter("uv_scale", Vector2(3.0, 2.0))
				elif (nlow.contains("ground") or p_low.contains("ground")) and tex_map.get("cobble") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("cobble"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.88, 0.90, 0.94, 1.0))
					sm.set_shader_parameter("shadow_tint", Color(0.32, 0.35, 0.48, 1.0))
					sm.set_shader_parameter("uv_scale", Vector2(20.0, 22.0))
				elif nlow.contains("hut") and tex_map.get("cottage") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("cottage"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.82, 0.85, 0.80, 1.0))
					sm.set_shader_parameter("uv_scale", Vector2(2.0, 1.0))
					_attach_pitched_roof(mi, tex_map.get("roof_copper") as Texture2D)
					_attach_cottage_door(mi, tex_map.get("door") as Texture2D)
				elif nlow.contains("cottage") and tex_map.get("cottage") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("cottage"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.92, 0.90, 0.88, 1.0))
					sm.set_shader_parameter("uv_scale", Vector2(2.0, 1.0))
					_attach_pitched_roof(mi, tex_map.get("roof") as Texture2D)
					_attach_cottage_window(mi, tex_map.get("glass") as Texture2D)
					_attach_cottage_door(mi, tex_map.get("door") as Texture2D)
				elif nlow.contains("shrine") and tex_map.get("shrine") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("shrine"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.88, 0.88, 0.92, 1.0))
					sm.set_shader_parameter("uv_scale", Vector2(1.5, 1.5))
					_attach_shrine_accents(mi, tex_map.get("gold_inlay") as Texture2D, tex_map.get("banner") as Texture2D)
				elif nlow.contains("gravestonec") and tex_map.get("grave_rune") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("grave_rune"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.86, 0.84, 0.80, 1.0))
				elif nlow.contains("grave") and tex_map.get("grave") != null:
					sm.set_shader_parameter("albedo_texture", tex_map.get("grave"))
					sm.set_shader_parameter("has_albedo_texture", true)
					sm.set_shader_parameter("base_tint", Color(0.82, 0.84, 0.88, 1.0))
				elif (nlow.contains("gravefire") or nlow.contains("telegraph")) and tex_map.get("fire") != null:
					sm.set_shader_parameter("flipbook_texture", tex_map.get("fire"))
					sm.set_shader_parameter("has_flipbook_texture", true)
	for child: Node in node.get_children():
		_bind_textures_recursive(child, tex_map, is_arc2)


func _attach_pitched_roof(house_mi: MeshInstance3D, roof_tex: Texture2D) -> void:
	if house_mi.get_node_or_null("PitchedRoof") != null:
		return
	var roof_mi := MeshInstance3D.new()
	roof_mi.name = "PitchedRoof"
	var prism := PrismMesh.new()
	prism.left_to_right = 0.5
	prism.size = Vector3(7.6, 2.6, 9.0)
	roof_mi.mesh = prism
	roof_mi.material_override = _make_world_mat(roof_tex, Color(0.96, 0.98, 1.0, 1.0), Vector2(3.0, 2.5), 0.35)
	roof_mi.position = Vector3(0.0, 3.85, 0.0)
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
	sm.emission_energy_multiplier = 0.85
	win.material_override = sm
	var x_side: float = 3.46 if house_mi.position.x < 0.0 else -3.46
	win.position = Vector3(x_side, 0.45, 1.6)
	win.rotation_degrees = Vector3(0.0, 90.0 if house_mi.position.x < 0.0 else -90.0, 0.0)
	house_mi.add_child(win)


func _attach_cottage_door(house_mi: MeshInstance3D, door_tex: Texture2D) -> void:
	if door_tex == null or house_mi.get_node_or_null("CarvedDoor") != null:
		return
	var door := MeshInstance3D.new()
	door.name = "CarvedDoor"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.35, 2.35)
	door.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = door_tex
	door.material_override = sm
	var x_side: float = 3.46 if house_mi.position.x < 0.0 else -3.46
	door.position = Vector3(x_side, -1.42, -1.2)
	door.rotation_degrees = Vector3(0.0, 90.0 if house_mi.position.x < 0.0 else -90.0, 0.0)
	house_mi.add_child(door)


func _attach_shrine_accents(shrine_mi: MeshInstance3D, inlay_tex: Texture2D, banner_tex: Texture2D) -> void:
	if shrine_mi.get_node_or_null("ShrineInlay") == null and inlay_tex != null:
		var inlay := MeshInstance3D.new()
		inlay.name = "ShrineInlay"
		var qm := QuadMesh.new()
		qm.size = Vector2(2.6, 2.6)
		inlay.mesh = qm
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = inlay_tex
		sm.emission_enabled = true
		sm.emission_texture = inlay_tex
		sm.emission_energy_multiplier = 0.75
		inlay.material_override = sm
		inlay.position = Vector3(2.14, 0.1, 0.0)
		inlay.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		shrine_mi.add_child(inlay)

	if shrine_mi.get_node_or_null("HarrowBanner") == null and banner_tex != null:
		var banner := MeshInstance3D.new()
		banner.name = "HarrowBanner"
		var bqm := QuadMesh.new()
		bqm.size = Vector2(1.3, 2.8)
		banner.mesh = bqm
		var bsm := StandardMaterial3D.new()
		bsm.albedo_texture = banner_tex
		bsm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bsm.cull_mode = BaseMaterial3D.CULL_DISABLED
		banner.material_override = bsm
		banner.position = Vector3(0.0, 0.4, 2.16)
		shrine_mi.add_child(banner)


func _build_anime_world_dressing(root_node: Node) -> void:
	if root_node == null or root_node.get_node_or_null("AnimeWorldDressing") != null:
		return
	var dressing := Node3D.new()
	dressing.name = "AnimeWorldDressing"
	root_node.add_child(dressing)

	var grass_mat: ShaderMaterial = _make_world_mat(
		_safe_tex("res://assets/textures/world/grass_stylized_blade.png"),
		Color(0.96, 1.0, 0.96, 1.0),
		Vector2(6.0, 22.0),
		0.25
	)
	var marsh_mat: ShaderMaterial = _make_world_mat(
		_safe_tex("res://assets/textures/world/marsh_mud_painted.png"),
		Color(0.96, 0.98, 0.96, 1.0),
		Vector2(3.5, 3.5),
		0.55
	)
	var plank_mat: ShaderMaterial = _make_world_mat(
		_safe_tex("res://assets/textures/world/bridge_planks.png"),
		Color(0.96, 0.94, 0.90, 1.0),
		Vector2(1.5, 5.0),
		0.3
	)
	var bark_mat: ShaderMaterial = _make_world_mat(
		_safe_tex("res://assets/textures/world/tree_bark.png"),
		Color(0.95, 0.93, 0.90, 1.0),
		Vector2(1.5, 2.5),
		0.2
	)
	var canopy_mat: ShaderMaterial = _make_world_mat(
		_safe_tex("res://assets/textures/world/foliage_canopy.png"),
		Color(0.98, 1.0, 0.98, 1.0),
		Vector2(2.2, 2.2),
		0.2
	)

	var is_benchmark: bool = root_node.name == "GallowmereStreetBenchmark"
	var is_arc2: bool = root_node.name == "DucalMarchesArc2"
	if is_arc2:
		_build_arc2_tourney_dressing(dressing, bark_mat, canopy_mat)
		return

	# 0. Distant anime meadow apron below the street so the world flows seamlessly into horizon mountains
	var horizon_apron := MeshInstance3D.new()
	var h_mesh := BoxMesh.new()
	h_mesh.size = Vector3(220.0, 0.1, 220.0)
	horizon_apron.mesh = h_mesh
	horizon_apron.material_override = _make_world_mat(
		_safe_tex("res://assets/textures/world/grass_stylized_blade.png"),
		Color(0.86, 0.94, 0.88, 1.0),
		Vector2(28.0, 28.0),
		0.15
	)
	horizon_apron.position = Vector3(0.0, -0.14, -8.0)
	dressing.add_child(horizon_apron)

	# 1. Lush Genshin Grass Meadow Verges flanking the cobblestone parish street (flush top at y=+0.01)
	var lawn_w: float = 16.0 if is_benchmark else 30.0
	var lawn_len: float = 54.0 if is_benchmark else 90.0
	var lawn_x: float = 14.0 if is_benchmark else 21.0
	var lawn_z: float = 0.0 if is_benchmark else -8.0
	for side_x: float in [-lawn_x, lawn_x]:
		var lawn := MeshInstance3D.new()
		var p_mesh := BoxMesh.new()
		p_mesh.size = Vector3(lawn_w, 0.08, lawn_len)
		lawn.mesh = p_mesh
		lawn.material_override = grass_mat
		lawn.position = Vector3(side_x, -0.03, lawn_z)
		dressing.add_child(lawn)

	if not is_benchmark:
		# 2. Glowing Wisp Marshland Pool around Bram's Fen Hut (flush top at y=+0.02)
		var marsh_patch := MeshInstance3D.new()
		var m_mesh := BoxMesh.new()
		m_mesh.size = Vector3(20.0, 0.10, 20.0)
		marsh_patch.mesh = m_mesh
		marsh_patch.material_override = marsh_mat
		marsh_patch.position = Vector3(16.0, -0.03, -31.0)
		dressing.add_child(marsh_patch)

		# 3. Wooden Plank Causeway connecting Graveyard to Marsh Hut (flush top at y=+0.03)
		var bridge := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(2.8, 0.14, 14.0)
		bridge.mesh = b_mesh
		bridge.material_override = plank_mat
		bridge.position = Vector3(8.5, -0.04, -26.5)
		bridge.rotation_degrees = Vector3(0.0, -42.0, 0.0)
		dressing.add_child(bridge)

	# 4. Stylized Genshin-style Trees framing the road, cottages, graveyard, and fen
	var tree_positions: Array[Vector3] = [
		Vector3(-14.0, 0.0, 17.5),
		Vector3(14.0, 0.0, 16.0),
		Vector3(-15.0, 0.0, 3.0),
		Vector3(13.5, 0.0, 1.5),
		Vector3(-9.5, 0.0, -14.0),
		Vector3(8.5, 0.0, -14.5),
		Vector3(-8.5, 0.0, -24.0),
		Vector3(24.5, 0.0, -25.0),
		Vector3(12.0, 0.0, -37.5),
	]
	if is_benchmark:
		tree_positions = [
			Vector3(-14.0, 0.0, 11.5),
			Vector3(14.0, 0.0, 9.5),
			Vector3(-14.5, 0.0, -2.0),
			Vector3(13.5, 0.0, -5.0),
			Vector3(-9.5, 0.0, -15.5),
			Vector3(9.5, 0.0, -15.5),
		]
	for tpos: Vector3 in tree_positions:
		_spawn_stylized_tree(dressing, tpos, bark_mat, canopy_mat)

	# 5. Ornate Iron Graveyard Fence Segments
	var fence_tex: Texture2D = _safe_tex("res://assets/textures/world/iron_fence_ornate.png")
	if fence_tex != null:
		var fmat := StandardMaterial3D.new()
		fmat.albedo_texture = fence_tex
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for fx: float in [-5.8, 5.8]:
			for fz: float in [-16.0, -21.0]:
				var fence := MeshInstance3D.new()
				var fq := QuadMesh.new()
				fq.size = Vector2(3.6, 1.65)
				fence.mesh = fq
				fence.material_override = fmat
				fence.position = Vector3(fx, 0.82, fz)
				fence.rotation_degrees = Vector3(0.0, 90.0, 0.0)
				dressing.add_child(fence)

	# 6. Physical Anime Lantern Posts at every OmniLight3D in Lanterns group
	var lanterns_root: Node = get_node_or_null(lanterns_group_path) if not lanterns_group_path.is_empty() else null
	if lanterns_root != null:
		var iron_mat: ShaderMaterial = _make_world_mat(
			_safe_tex("res://assets/textures/outfits/metal_forged_iron.png"),
			Color(0.85, 0.88, 0.92, 1.0),
			Vector2.ONE,
			0.4
		)
		var glass_mat := StandardMaterial3D.new()
		var ltex: Texture2D = _safe_tex("res://assets/textures/weapons/lantern_glass_amber.png")
		if ltex != null:
			glass_mat.albedo_texture = ltex
			glass_mat.emission_enabled = true
			glass_mat.emission_texture = ltex
			glass_mat.emission_energy_multiplier = 2.4
		for child: Node in lanterns_root.get_children():
			if child is OmniLight3D:
				var lpos: Vector3 = (child as OmniLight3D).position
				var post := MeshInstance3D.new()
				var pcyl := CylinderMesh.new()
				pcyl.top_radius = 0.08
				pcyl.bottom_radius = 0.12
				pcyl.height = lpos.y
				post.mesh = pcyl
				post.material_override = iron_mat
				post.position = Vector3(lpos.x, lpos.y * 0.5, lpos.z)
				dressing.add_child(post)

				var bulb := MeshInstance3D.new()
				var b_box := BoxMesh.new()
				b_box.size = Vector3(0.38, 0.52, 0.38)
				bulb.mesh = b_box
				bulb.material_override = glass_mat
				bulb.position = lpos + Vector3(0.0, 0.18, 0.0)
				dressing.add_child(bulb)


func _spawn_stylized_tree(parent: Node3D, pos: Vector3, bark_mat: Material, canopy_mat: Material) -> void:
	# Mature Gothic northern pine / dark cypress silhouette (tiered cones, no round lollipop balls)
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)

	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.18
	tc.bottom_radius = 0.36
	tc.height = 4.2
	trunk.mesh = tc
	trunk.material_override = bark_mat
	trunk.position = Vector3(0.0, 2.1, 0.0)
	tree.add_child(trunk)

	var tiers: Array = [
		[2.85, 0.45, 2.15, 2.2],
		[4.15, 0.30, 1.72, 2.1],
		[5.35, 0.18, 1.28, 1.9],
		[6.40, 0.04, 0.84, 1.7],
	]
	for spec_v: Variant in tiers:
		var spec: Array = spec_v as Array
		var bough := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(spec[1])
		cm.bottom_radius = float(spec[2])
		cm.height = float(spec[3])
		cm.radial_segments = 9
		bough.mesh = cm
		bough.material_override = canopy_mat
		bough.position = Vector3(0.0, float(spec[0]), 0.0)
		bough.rotation_degrees = Vector3(0.0, float(spec[0]) * 18.0, 0.0)
		tree.add_child(bough)


func _build_arc2_tourney_dressing(dressing: Node3D, bark_mat: Material, canopy_mat: Material) -> void:
	var stone_mat: ShaderMaterial = _make_world_mat(
		_safe_tex("res://assets/textures/world/ducal_stone_wall.png"),
		Color(0.92, 0.92, 0.96, 1.0),
		Vector2(2.0, 2.0),
		0.35
	)
	var floor_mat: ShaderMaterial = _make_world_mat(
		_safe_tex("res://assets/textures/world/tourney_arena_ground.png"),
		Color(0.92, 0.90, 0.86, 1.0),
		Vector2(18.0, 18.0),
		0.25
	)
	var banner_tex: Texture2D = _safe_tex("res://assets/textures/world/tourney_banner_crimson.png")
	var banner_mat := StandardMaterial3D.new()
	banner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if banner_tex != null:
		banner_mat.albedo_texture = banner_tex

	# Distant slate-sand plain to horizon
	var apron := MeshInstance3D.new()
	var ap_mesh := BoxMesh.new()
	ap_mesh.size = Vector3(240.0, 0.1, 240.0)
	apron.mesh = ap_mesh
	apron.material_override = floor_mat
	apron.position = Vector3(0.0, -0.18, -4.0)
	dressing.add_child(apron)

	# Gothic stone colonnade pillars & hanging crimson heraldic banners around the lists
	for side_x: float in [-16.5, 16.5]:
		for pz: float in [14.0, 5.0, -4.0, -13.0, -22.0]:
			var pillar := MeshInstance3D.new()
			var p_box := BoxMesh.new()
			p_box.size = Vector3(2.2, 8.8, 2.2)
			pillar.mesh = p_box
			pillar.material_override = stone_mat
			pillar.position = Vector3(side_x, 4.4, pz)
			dressing.add_child(pillar)

			var cap := MeshInstance3D.new()
			var c_box := BoxMesh.new()
			c_box.size = Vector3(2.8, 0.7, 2.8)
			cap.mesh = c_box
			cap.material_override = stone_mat
			cap.position = Vector3(side_x, 8.95, pz)
			dressing.add_child(cap)

			if banner_tex != null:
				var ban := MeshInstance3D.new()
				var bq := QuadMesh.new()
				bq.size = Vector2(1.9, 4.4)
				ban.mesh = bq
				ban.material_override = banner_mat
				var bx: float = side_x + (-1.18 if side_x > 0.0 else 1.18)
				ban.position = Vector3(bx, 5.1, pz)
				ban.rotation_degrees = Vector3(0.0, -90.0 if side_x > 0.0 else 90.0, 0.0)
				dressing.add_child(ban)

	# Stone lintel balustrades linking colonnade tops
	for side_x: float in [-16.5, 16.5]:
		var rail := MeshInstance3D.new()
		var r_box := BoxMesh.new()
		r_box.size = Vector3(1.6, 1.4, 38.0)
		rail.mesh = r_box
		rail.material_override = stone_mat
		rail.position = Vector3(side_x, 0.7, -4.0)
		dressing.add_child(rail)

	# Back High Gallery backdrop wall facing player
	var back_wall := MeshInstance3D.new()
	var bw_box := BoxMesh.new()
	bw_box.size = Vector3(36.0, 9.6, 2.4)
	back_wall.mesh = bw_box
	back_wall.material_override = stone_mat
	back_wall.position = Vector3(0.0, 4.8, -26.5)
	dressing.add_child(back_wall)

	if banner_tex != null:
		for bx_back: float in [-8.0, 0.0, 8.0]:
			var gb := MeshInstance3D.new()
			var gbq := QuadMesh.new()
			gbq.size = Vector2(2.6, 5.6)
			gb.mesh = gbq
			gb.material_override = banner_mat
			gb.position = Vector3(bx_back, 5.2, -25.18)
			dressing.add_child(gb)

	# Perimeter dark Gothic pines framing the ducal skyline
	for tpos: Vector3 in [
		Vector3(-23.0, 0.0, 18.0), Vector3(23.0, 0.0, 18.0),
		Vector3(-24.5, 0.0, 2.0), Vector3(24.5, 0.0, 2.0),
		Vector3(-24.0, 0.0, -16.0), Vector3(24.0, 0.0, -16.0),
		Vector3(-12.0, 0.0, -34.0), Vector3(12.0, 0.0, -34.0),
	]:
		_spawn_stylized_tree(dressing, tpos, bark_mat, canopy_mat)

	# Iron Tourney Braziers at every OmniLight3D in Lanterns group
	var lanterns_root: Node = get_node_or_null(lanterns_group_path) if not lanterns_group_path.is_empty() else null
	if lanterns_root != null:
		var iron_mat: ShaderMaterial = _make_world_mat(
			_safe_tex("res://assets/textures/outfits/metal_forged_iron.png"),
			Color(0.82, 0.84, 0.90, 1.0),
			Vector2.ONE,
			0.4
		)
		var ember_mat := StandardMaterial3D.new()
		ember_mat.albedo_color = Color(1.0, 0.56, 0.20, 1.0)
		ember_mat.emission_enabled = true
		ember_mat.emission = Color(1.0, 0.48, 0.14, 1.0)
		ember_mat.emission_energy_multiplier = 2.8
		for child: Node in lanterns_root.get_children():
			if child is OmniLight3D:
				var lpos: Vector3 = (child as OmniLight3D).position
				var stand := MeshInstance3D.new()
				var scyl := CylinderMesh.new()
				scyl.top_radius = 0.55
				scyl.bottom_radius = 0.28
				scyl.height = 1.65
				stand.mesh = scyl
				stand.material_override = iron_mat
				stand.position = Vector3(lpos.x, 0.82, lpos.z)
				dressing.add_child(stand)

				var bowl := MeshInstance3D.new()
				var bcyl := CylinderMesh.new()
				bcyl.top_radius = 0.48
				bcyl.bottom_radius = 0.42
				bcyl.height = 0.28
				bowl.mesh = bcyl
				bowl.material_override = ember_mat
				bowl.position = Vector3(lpos.x, 1.72, lpos.z)
				dressing.add_child(bowl)


func cycle_preset() -> String:
	_preset_index = (_preset_index + 1) % _preset_order.size()
	var preset_id: String = _preset_order[_preset_index]
	apply_preset(preset_id)
	return preset_id


func apply_preset(preset_id: String) -> void:
	var presets: Dictionary = _area_data.get("lighting_presets", {}) as Dictionary
	if not presets.has(preset_id):
		return

	var cfg: Dictionary = presets.get(preset_id, {}) as Dictionary
	GameState.active_lighting_preset = preset_id

	var sun: DirectionalLight3D = (get_node_or_null(sun_path) as DirectionalLight3D) if not sun_path.is_empty() else null
	if sun != null:
		sun.light_energy = maxf(0.85, float(cfg.get("sun_energy", 1.0)))
		sun.light_color = Color.html(String(cfg.get("sun_color", "#ffffff")))
		sun.rotation_degrees.x = float(cfg.get("sun_pitch_deg", -45.0))

	var world_env: WorldEnvironment = (get_node_or_null(world_env_path) as WorldEnvironment) if not world_env_path.is_empty() else null
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.ambient_light_color = Color.html(String(cfg.get("ambient_color", "#6e829c")))
		env.ambient_light_energy = maxf(0.70, float(cfg.get("ambient_energy", 0.72)))
		env.fog_enabled = bool(cfg.get("fog_enabled", true))
		env.fog_density = minf(float(cfg.get("fog_density", 0.012)), 0.008)
		env.fog_light_color = Color.html(String(cfg.get("fog_color", "#667788")))

		var sky_path: String = "res://assets/textures/sky/sky_rain.png"
		if area_id == "ducal_marches_arc2" and preset_id == "rain":
			sky_path = "res://assets/textures/sky/sky_dusk_tourney.png"
		elif preset_id == "noon_sun":
			sky_path = "res://assets/textures/sky/sky_noon_sun.png"
		elif preset_id == "candlelight":
			sky_path = "res://assets/textures/sky/sky_candlelight.png"
		var sky_tex: Texture2D = _safe_tex(sky_path)
		if sky_tex != null:
			var psky := PanoramaSkyMaterial.new()
			psky.panorama = sky_tex
			psky.energy_multiplier = 1.25 if preset_id == "noon_sun" else 1.05
			var sky_obj := Sky.new()
			sky_obj.sky_material = psky
			env.background_mode = Environment.BG_SKY
			env.sky = sky_obj
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.55

	var rain: GPUParticles3D = (get_node_or_null(rain_particles_path) as GPUParticles3D) if not rain_particles_path.is_empty() else null
	if rain != null:
		rain.emitting = bool(cfg.get("rain_active", false))
		rain.visible = rain.emitting

	var lantern_energy: float = float(cfg.get("lantern_energy", 0.0))
	var lanterns_root: Node = get_node_or_null(lanterns_group_path) if not lanterns_group_path.is_empty() else null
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
