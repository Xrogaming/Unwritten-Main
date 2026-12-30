class_name StylizedRigBuilder
extends RefCounted

# Builds Genshin / ZZZ inspired stylized anime character rigs, spiky layered hair,
# UV-exact anime faces, asymmetrical street-fantasy coats, fluttering scarves, textured
# weapons, and 3D anime slash-arc VFX using anime_character_cel + outline shaders.
# Automatically skipped when external .vrm / .glb models are placed in res://assets/.

const CHAR_SHADER: Shader = preload("res://shaders/anime_character_cel.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/anime_outline_hull.gdshader")


static func _make_cel_mat(
	col: Color,
	tex: Texture2D = null,
	shadow_col: Color = Color(0.18, 0.16, 0.28, 1.0),
	rim_col: Color = Color(1.0, 0.84, 0.44, 1.0),
	is_face: bool = false,
	sdf_tex: Texture2D = null,
	emissive_col: Color = Color(1.0, 0.78, 0.32, 1.0),
	emissive_str: float = 0.0
) -> ShaderMaterial:
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", Color(0.04, 0.03, 0.06, 1.0))
	outline.set_shader_parameter("outline_width", 0.0055 if is_face else 0.0075)

	var mat := ShaderMaterial.new()
	mat.shader = CHAR_SHADER
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("shadow_tint", shadow_col)
	mat.set_shader_parameter("midtone_tint", col.lerp(shadow_col, 0.36))
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("rim_strength", 0.45 if is_face else 0.68)
	mat.set_shader_parameter("rain_wetness", 0.65)
	mat.set_shader_parameter("emissive_color", emissive_col)
	mat.set_shader_parameter("emissive_strength", emissive_str)
	if tex != null:
		mat.set_shader_parameter("has_albedo_texture", true)
		mat.set_shader_parameter("albedo_texture", tex)
	if is_face and sdf_tex != null:
		mat.set_shader_parameter("use_face_shadow_map", true)
		mat.set_shader_parameter("face_shadow_map", sdf_tex)
	mat.next_pass = outline
	return mat


static func _load_tex_safe(res_path: String) -> Texture2D:
	if res_path == "" or not ResourceLoader.exists(res_path):
		return null
	return load(res_path) as Texture2D


static func _build_anime_face_plate_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = 12
	var rows: int = 12
	var w: float = 0.255
	var h: float = 0.275

	for iy: int in range(rows):
		var v0: float = float(iy) / float(rows)
		var v1: float = float(iy + 1) / float(rows)
		for ix: int in range(cols):
			var u0: float = float(ix) / float(cols)
			var u1: float = float(ix + 1) / float(cols)

			var p00: Vector3 = _face_point(u0, v0, w, h)
			var p10: Vector3 = _face_point(u1, v0, w, h)
			var p01: Vector3 = _face_point(u0, v1, w, h)
			var p11: Vector3 = _face_point(u1, v1, w, h)

			var n00: Vector3 = Vector3(p00.x * 2.1, (0.5 - v0) * 0.35, 0.88).normalized()
			var n10: Vector3 = Vector3(p10.x * 2.1, (0.5 - v0) * 0.35, 0.88).normalized()
			var n01: Vector3 = Vector3(p01.x * 2.1, (0.5 - v1) * 0.35, 0.88).normalized()
			var n11: Vector3 = Vector3(p11.x * 2.1, (0.5 - v1) * 0.35, 0.88).normalized()

			st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

			st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

	return st.commit()


static func _face_point(u: float, v: float, w: float, h: float) -> Vector3:
	var nx: float = (u - 0.5) * 2.0
	var ny: float = (0.5 - v) * 2.0
	var chin_taper: float = 1.0 - maxf(0.0, v - 0.54) * 0.96
	var brow_taper: float = 1.0 - maxf(0.0, 0.32 - v) * 0.32
	var x: float = nx * (w * 0.5) * chin_taper * brow_taper
	var y: float = ny * (h * 0.5)
	var curve_x: float = maxf(0.0, 1.0 - nx * nx)
	var curve_y: float = maxf(0.0, 1.0 - ny * ny * 0.6)
	var z: float = 0.088 + 0.066 * curve_x * curve_y
	return Vector3(x, y, z)


static func _add_box(parent: Node3D, pos: Vector3, size_v: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size_v
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_spike(parent: Node3D, pos: Vector3, size_v: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.left_to_right = 0.5
	pm.size = size_v
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = 14
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_decal_quad(parent: Node3D, pos: Vector3, size_v: Vector2, tex: Texture2D, rot_deg: Vector3 = Vector3.ZERO, emissive_str: float = 0.35) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size_v
	mi.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex != null:
		sm.albedo_texture = tex
	sm.emission_enabled = emissive_str > 0.01
	if sm.emission_enabled:
		sm.emission_texture = tex
		sm.emission_energy_multiplier = emissive_str
	mi.material_override = sm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func build_character_rig(parent_root: Node3D, archetype: String) -> Dictionary:
	var rig_root := Node3D.new()
	rig_root.name = "StylizedRig"
	parent_root.add_child(rig_root)

	var cfg: Dictionary = _get_archetype_palette(archetype)
	var scale_f: float = float(cfg.get("scale", 1.0))
	rig_root.scale = Vector3(scale_f, scale_f, scale_f)

	var face_tex: Texture2D = _load_tex_safe(String(cfg.get("face_tex", "")))
	var sdf_tex: Texture2D = _load_tex_safe("res://assets/textures/faces/face_shadow_sdf.png")
	var hair_tex: Texture2D = _load_tex_safe(String(cfg.get("hair_tex", "")))
	var coat_tex: Texture2D = _load_tex_safe(String(cfg.get("coat_tex", "")))
	var inner_tex: Texture2D = _load_tex_safe(String(cfg.get("inner_tex", "")))
	var trim_tex: Texture2D = _load_tex_safe(String(cfg.get("trim_tex", "")))
	var scarf_tex: Texture2D = _load_tex_safe(String(cfg.get("scarf_tex", "")))
	var boot_tex: Texture2D = _load_tex_safe(String(cfg.get("boot_tex", "res://assets/textures/outfits/rook_boot_buckle.png")))
	var glove_tex: Texture2D = _load_tex_safe(String(cfg.get("glove_tex", "res://assets/textures/outfits/rook_glove_trim.png")))
	var crest_tex: Texture2D = _load_tex_safe(String(cfg.get("crest_tex", "")))

	var skin_col: Color = cfg.get("skin", Color(0.97, 0.89, 0.84, 1.0))
	var rim_col: Color = cfg.get("rim", Color(1.0, 0.84, 0.44, 1.0))
	var hair_col: Color = Color(1.0, 1.0, 1.0, 1.0) if hair_tex != null else cfg.get("hair", Color(0.16, 0.16, 0.22, 1.0))
	var coat_col: Color = Color(1.0, 1.0, 1.0, 1.0) if coat_tex != null else cfg.get("coat", Color(0.2, 0.2, 0.26, 1.0))
	var inner_col: Color = Color(1.0, 1.0, 1.0, 1.0) if inner_tex != null else cfg.get("trim", Color(0.86, 0.66, 0.28, 1.0))
	var trim_col: Color = Color(1.0, 1.0, 1.0, 1.0) if trim_tex != null else cfg.get("trim", Color(0.86, 0.66, 0.28, 1.0))
	var scarf_col: Color = Color(1.0, 1.0, 1.0, 1.0) if scarf_tex != null else cfg.get("trim", Color(0.86, 0.66, 0.28, 1.0))

	var face_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), face_tex, Color(0.62, 0.50, 0.54, 1.0), rim_col, true, sdf_tex)
	var skin_mat: ShaderMaterial = _make_cel_mat(skin_col, null, Color(0.62, 0.50, 0.54, 1.0), rim_col)
	var hair_mat: ShaderMaterial = _make_cel_mat(hair_col, hair_tex, Color(0.18, 0.16, 0.26, 1.0), rim_col)
	var hair_tip_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/hair/hair_rook_cinder_tip.png"), Color(0.25, 0.12, 0.1, 1.0), Color(1.0, 0.72, 0.24, 1.0), false, null, Color(1.0, 0.62, 0.2, 1.0), 0.35)
	var coat_mat: ShaderMaterial = _make_cel_mat(coat_col, coat_tex, Color(0.12, 0.12, 0.20, 1.0), rim_col)
	var inner_mat: ShaderMaterial = _make_cel_mat(inner_col, inner_tex, Color(0.24, 0.18, 0.14, 1.0), rim_col)
	var trim_mat: ShaderMaterial = _make_cel_mat(trim_col, trim_tex, Color(0.26, 0.20, 0.16, 1.0), rim_col)
	var scarf_mat: ShaderMaterial = _make_cel_mat(scarf_col, scarf_tex, Color(0.16, 0.15, 0.24, 1.0), rim_col)
	var trousers_mat: ShaderMaterial = _make_cel_mat(cfg.get("trousers", Color(0.14, 0.14, 0.18, 1.0)), _load_tex_safe("res://assets/textures/outfits/cloth_weave_dark.png"), Color(0.08, 0.08, 0.13, 1.0), rim_col)
	var boot_mat: ShaderMaterial = _make_cel_mat(Color(0.95, 0.95, 0.98, 1.0), boot_tex, Color(0.09, 0.08, 0.12, 1.0), rim_col)
	var glove_mat: ShaderMaterial = _make_cel_mat(Color(0.95, 0.95, 0.98, 1.0), glove_tex, Color(0.12, 0.1, 0.14, 1.0), rim_col)
	var armor_tex: Texture2D = _load_tex_safe(String(cfg.get("armor_tex", "res://assets/textures/outfits/cassian_pauldron_silver.png")))
	var armor_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0) if armor_tex != null else Color(0.82, 0.85, 0.92, 1.0), armor_tex, Color(0.18, 0.20, 0.30, 1.0), rim_col)

	# Slender anime torso raised onto stylized legs
	var torso := Node3D.new()
	torso.position = Vector3(0.0, 0.98, 0.0)
	rig_root.add_child(torso)

	# Sleek V-tapered upper torso + asymmetrical cropped jacket + tech-strapped belt
	_add_cyl(torso, Vector3(0.0, 0.25, 0.0), 0.175, 0.125, 0.44, inner_mat)
	_add_box(torso, Vector3(0.0, 0.27, -0.015), Vector3(0.36, 0.40, 0.22), coat_mat)
	_add_box(torso, Vector3(0.0, 0.03, 0.0), Vector3(0.33, 0.09, 0.23), trim_mat) # Tech-strapped waist belt
	_add_box(torso, Vector3(0.11, -0.02, 0.09), Vector3(0.07, 0.14, 0.04), trim_mat, Vector3(0, 0, -14)) # Hanging belt tag

	# High anime collar + asymmetrical scarf + fluttering scarf tail
	_add_cyl(torso, Vector3(0.0, 0.46, 0.0), 0.135, 0.185, 0.12, scarf_mat)
	var scarf_tail := Node3D.new()
	scarf_tail.name = "ScarfTail"
	scarf_tail.position = Vector3(-0.10, 0.45, -0.11)
	torso.add_child(scarf_tail)
	_add_box(scarf_tail, Vector3(-0.04, -0.22, -0.12), Vector3(0.13, 0.44, 0.035), scarf_mat, Vector3(24, 10, -10))
	_add_box(scarf_tail, Vector3(-0.07, -0.48, -0.23), Vector3(0.11, 0.28, 0.03), trim_mat, Vector3(32, 12, -14))

	# Split Genshin / ZZZ asymmetrical floating coat tails (left flap, right flap, back tail)
	var coat_tails := Node3D.new()
	coat_tails.name = "CoatTails"
	coat_tails.position = Vector3(0.0, 0.02, 0.0)
	torso.add_child(coat_tails)
	_add_box(coat_tails, Vector3(-0.14, -0.26, -0.06), Vector3(0.18, 0.54, 0.045), coat_mat, Vector3(12, 16, 12))
	_add_box(coat_tails, Vector3(0.14, -0.22, -0.06), Vector3(0.17, 0.44, 0.045), coat_mat, Vector3(10, -16, -12))
	_add_box(coat_tails, Vector3(0.0, -0.30, -0.13), Vector3(0.24, 0.62, 0.04), inner_mat, Vector3(14, 0, 0))

	# Asymmetrical shoulder pauldron + House/Faction emblem crest
	if bool(cfg.get("armored", false)):
		_add_box(torso, Vector3(0.0, 0.28, 0.025), Vector3(0.37, 0.34, 0.23), armor_mat)
		_add_spike(torso, Vector3(-0.23, 0.43, 0.0), Vector3(0.18, 0.16, 0.18), armor_mat, Vector3(0, 0, 22))
		_add_spike(torso, Vector3(0.23, 0.43, 0.0), Vector3(0.18, 0.16, 0.18), armor_mat, Vector3(0, 0, -22))
	else:
		# Sleek single-shoulder ZZZ street-fantasy pauldron / cape clasp
		_add_box(torso, Vector3(-0.20, 0.44, 0.0), Vector3(0.14, 0.09, 0.17), armor_mat, Vector3(0, 0, 14))

	if crest_tex != null:
		_add_decal_quad(torso, Vector3(0.0, 0.29, 0.125), Vector2(0.13, 0.13), crest_tex, Vector3.ZERO, 0.45)

	# Head & Anime Face Plate
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.62, 0.0)
	torso.add_child(head)
	_add_cyl(head, Vector3(0.0, -0.09, 0.0), 0.052, 0.064, 0.12, skin_mat)
	_add_sphere(head, Vector3(0.0, 0.05, -0.01), 0.132, 0.265, skin_mat)

	var face_mi := MeshInstance3D.new()
	face_mi.name = "AnimeFacePlate"
	face_mi.mesh = _build_anime_face_plate_mesh()
	face_mi.material_override = face_mat
	face_mi.position = Vector3(0.0, 0.03, 0.0)
	head.add_child(face_mi)

	# Spiky Layered Genshin / ZZZ Anime Hair or Ornate Helm
	if bool(cfg.get("helmet", false)):
		_add_sphere(head, Vector3(0.0, 0.09, -0.01), 0.148, 0.25, armor_mat)
		_add_spike(head, Vector3(0.0, 0.24, -0.02), Vector3(0.08, 0.18, 0.26), trim_mat, Vector3(-14, 0, 0))
		_add_box(head, Vector3(0.0, 0.08, 0.11), Vector3(0.18, 0.05, 0.05), armor_mat)
	else:
		_build_anime_hair(head, archetype, hair_mat, hair_tip_mat, trim_mat)

	# Arms with forearm ZZZ gauntlets / cuff trim
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.22, 0.41, 0.0)
	torso.add_child(arm_l)
	_add_cyl(arm_l, Vector3(0.0, -0.14, 0.0), 0.058, 0.05, 0.26, coat_mat)
	_add_cyl(arm_l, Vector3(0.0, -0.34, 0.0), 0.058, 0.048, 0.22, glove_mat)
	_add_sphere(arm_l, Vector3(0.0, -0.47, 0.0), 0.05, 0.095, glove_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.22, 0.41, 0.0)
	torso.add_child(arm_r)
	_add_cyl(arm_r, Vector3(0.0, -0.14, 0.0), 0.058, 0.05, 0.26, coat_mat)
	_add_cyl(arm_r, Vector3(0.0, -0.34, 0.0), 0.058, 0.048, 0.22, glove_mat)
	_add_sphere(arm_r, Vector3(0.0, -0.47, 0.0), 0.05, 0.095, glove_mat)

	# Stylized slender legs + chunky cuffed ZZZ combat boots
	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.10, 0.94, 0.0)
	rig_root.add_child(leg_l)
	_add_cyl(leg_l, Vector3(0.0, -0.28, 0.0), 0.072, 0.056, 0.56, trousers_mat)
	_add_cyl(leg_l, Vector3(0.0, -0.68, 0.01), 0.074, 0.068, 0.36, boot_mat)
	_add_box(leg_l, Vector3(0.0, -0.86, 0.055), Vector3(0.115, 0.10, 0.23), boot_mat)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.10, 0.94, 0.0)
	rig_root.add_child(leg_r)
	_add_cyl(leg_r, Vector3(0.0, -0.28, 0.0), 0.072, 0.056, 0.56, trousers_mat)
	_add_cyl(leg_r, Vector3(0.0, -0.68, 0.01), 0.074, 0.068, 0.36, boot_mat)
	_add_box(leg_r, Vector3(0.0, -0.86, 0.055), Vector3(0.115, 0.10, 0.23), boot_mat)

	return {
		"root": rig_root,
		"torso": torso,
		"head": head,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"leg_l": leg_l,
		"leg_r": leg_r,
		"coat_tails": coat_tails,
		"scarf_tail": scarf_tail,
		"face_materials": [face_mat],
		"current_face_path": String(cfg.get("face_tex", "")),
	}


static func _build_anime_hair(head: Node3D, archetype: String, hair_mat: Material, tip_mat: Material, accent_mat: Material) -> void:
	var hair_root := Node3D.new()
	hair_root.name = "AnimeHair"
	head.add_child(hair_root)

	# Crown hair cap
	_add_sphere(hair_root, Vector3(0.0, 0.085, -0.025), 0.146, 0.27, hair_mat)

	# Signature Genshin/ZZZ layered spiky front bangs (tapered inverted prisms!)
	_add_spike(hair_root, Vector3(-0.075, 0.125, 0.108), Vector3(0.075, 0.135, 0.05), hair_mat, Vector3(165, 16, -18))
	_add_spike(hair_root, Vector3(-0.015, 0.120, 0.118), Vector3(0.070, 0.145, 0.05), tip_mat if archetype == "rook" else hair_mat, Vector3(162, 4, -8))
	_add_spike(hair_root, Vector3(0.055, 0.128, 0.112), Vector3(0.075, 0.135, 0.05), hair_mat, Vector3(165, -14, 16))

	# Swept temple locks framing cheeks
	_add_spike(hair_root, Vector3(-0.125, -0.005, 0.045), Vector3(0.06, 0.21, 0.07), hair_mat, Vector3(172, 8, 10))
	_add_spike(hair_root, Vector3(0.125, -0.005, 0.045), Vector3(0.06, 0.21, 0.07), hair_mat, Vector3(172, -8, -10))

	# Back spiky silhouette locks + top ahoge (expressive anime strand!)
	_add_spike(hair_root, Vector3(-0.065, 0.02, -0.14), Vector3(0.10, 0.22, 0.08), hair_mat, Vector3(-150, 14, -12))
	_add_spike(hair_root, Vector3(0.065, 0.02, -0.14), Vector3(0.10, 0.22, 0.08), hair_mat, Vector3(-150, -14, 12))
	_add_spike(hair_root, Vector3(0.0, 0.04, -0.155), Vector3(0.11, 0.24, 0.08), hair_mat, Vector3(-142, 0, 0))
	_add_spike(hair_root, Vector3(0.01, 0.245, -0.01), Vector3(0.032, 0.11, 0.035), hair_mat, Vector3(-28, 0, -24))

	if archetype == "lise":
		# Twin high-ribbon anime pigtails
		_add_box(hair_root, Vector3(-0.12, 0.11, -0.05), Vector3(0.05, 0.05, 0.05), accent_mat)
		_add_box(hair_root, Vector3(0.12, 0.11, -0.05), Vector3(0.05, 0.05, 0.05), accent_mat)
		_add_spike(hair_root, Vector3(-0.15, -0.06, -0.06), Vector3(0.075, 0.28, 0.075), hair_mat, Vector3(174, 0, 16))
		_add_spike(hair_root, Vector3(0.15, -0.06, -0.06), Vector3(0.075, 0.28, 0.075), hair_mat, Vector3(174, 0, -16))
	elif archetype == "sable":
		# ZZZ bandana headband + crimson ponytail
		_add_cyl(hair_root, Vector3(0.0, 0.14, 0.0), 0.142, 0.148, 0.055, accent_mat)
		_add_spike(hair_root, Vector3(0.0, -0.05, -0.18), Vector3(0.085, 0.30, 0.085), hair_mat, Vector3(-135, 0, 0))
	elif archetype == "cassian":
		# Swept noble high ponytail
		_add_spike(hair_root, Vector3(0.0, -0.02, -0.175), Vector3(0.085, 0.28, 0.085), hair_mat, Vector3(-132, 0, 0))


static func set_face_texture(rig: Dictionary, tex_path: String) -> void:
	if rig.is_empty() or tex_path == "":
		return
	if String(rig.get("current_face_path", "")) == tex_path:
		return
	var tex: Texture2D = _load_tex_safe(tex_path)
	if tex == null:
		return
	rig["current_face_path"] = tex_path
	var f_mats: Array = rig.get("face_materials", [])
	for fm: Variant in f_mats:
		if fm is ShaderMaterial:
			(fm as ShaderMaterial).set_shader_parameter("albedo_texture", tex)
			(fm as ShaderMaterial).set_shader_parameter("has_albedo_texture", true)


static func build_weapon_mesh(parent_pivot: Node3D, weapon_kind: String) -> Node3D:
	var w_root := Node3D.new()
	w_root.name = "StylizedWeapon"
	parent_pivot.add_child(w_root)

	var wood_mat: ShaderMaterial = _make_cel_mat(Color(0.95, 0.92, 0.88, 1.0), _load_tex_safe("res://assets/textures/weapons/spade_shaft_wrapped.png"), Color(0.14, 0.1, 0.08, 1.0))
	var guard_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/spade_gold_guard.png"), Color(0.32, 0.22, 0.10, 1.0), Color(1.0, 0.88, 0.45, 1.0), false, null, Color(1.0, 0.72, 0.22, 1.0), 0.22)
	var spade_blade_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/spade_blade_mourner.png"), Color(0.20, 0.22, 0.30, 1.0), Color(1.0, 0.82, 0.35, 1.0), false, null, Color(1.0, 0.68, 0.18, 1.0), 0.18)
	var estoc_blade_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/estoc_blade_froststeel.png"), Color(0.18, 0.24, 0.38, 1.0), Color(0.65, 0.88, 1.0, 1.0), false, null, Color(0.45, 0.75, 1.0, 1.0), 0.25)
	var halberd_blade_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/halberd_blade_harrow.png"), Color(0.24, 0.12, 0.14, 1.0), Color(1.0, 0.45, 0.38, 1.0))
	var crimson_mat: ShaderMaterial = _make_cel_mat(Color(0.76, 0.18, 0.20, 1.0), _load_tex_safe("res://assets/textures/outfits/harrow_brigandine_red.png"), Color(0.28, 0.06, 0.08, 1.0))

	if weapon_kind == "spade":
		_add_cyl(w_root, Vector3(0.0, 0.05, 0.0), 0.028, 0.03, 1.36, wood_mat)
		_add_cyl(w_root, Vector3(0.0, 0.73, 0.0), 0.026, 0.026, 0.24, guard_mat, Vector3(0, 0, 90))
		_add_cyl(w_root, Vector3(0.0, -0.58, 0.0), 0.048, 0.052, 0.18, guard_mat)
		_add_box(w_root, Vector3(0.0, -0.84, 0.0), Vector3(0.30, 0.40, 0.03), spade_blade_mat)
		_add_spike(w_root, Vector3(0.0, -1.10, 0.0), Vector3(0.28, 0.18, 0.028), guard_mat, Vector3(180, 0, 0))
	elif weapon_kind == "halberd":
		_add_cyl(w_root, Vector3(0.0, 0.0, 0.0), 0.028, 0.028, 1.95, wood_mat)
		_add_spike(w_root, Vector3(0.0, 1.12, 0.0), Vector3(0.09, 0.36, 0.035), halberd_blade_mat)
		_add_box(w_root, Vector3(0.15, 0.88, 0.0), Vector3(0.28, 0.30, 0.026), halberd_blade_mat, Vector3(0, 0, 12))
		_add_cyl(w_root, Vector3(0.0, 0.72, 0.0), 0.055, 0.065, 0.14, crimson_mat)
	elif weapon_kind == "estoc":
		_add_cyl(w_root, Vector3(0.0, -0.25, 0.0), 0.022, 0.024, 0.30, wood_mat)
		_add_box(w_root, Vector3(0.0, -0.09, 0.0), Vector3(0.28, 0.04, 0.055), guard_mat)
		_add_box(w_root, Vector3(0.0, 0.58, 0.0), Vector3(0.05, 1.32, 0.02), estoc_blade_mat)
		_add_spike(w_root, Vector3(0.0, 1.30, 0.0), Vector3(0.05, 0.16, 0.02), estoc_blade_mat)

	return w_root


static func create_slash_arc(parent: Node3D, tex_path: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 16
	var r_inner: float = 0.78
	var r_outer: float = 1.88
	var a_start: float = deg_to_rad(-108.0)
	var a_end: float = deg_to_rad(108.0)

	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var ang0: float = lerpf(a_start, a_end, t0)
		var ang1: float = lerpf(a_start, a_end, t1)

		var in0 := Vector3(sin(ang0) * r_inner, 0.0, cos(ang0) * r_inner)
		var out0 := Vector3(sin(ang0) * r_outer, 0.0, cos(ang0) * r_outer)
		var in1 := Vector3(sin(ang1) * r_inner, 0.0, cos(ang1) * r_inner)
		var out1 := Vector3(sin(ang1) * r_outer, 0.0, cos(ang1) * r_outer)

		st.set_normal(Vector3.UP); st.set_uv(Vector2(t0, 1.0)); st.add_vertex(in0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t0, 0.0)); st.add_vertex(out0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t1, 0.0)); st.add_vertex(out1)

		st.set_normal(Vector3.UP); st.set_uv(Vector2(t0, 1.0)); st.add_vertex(in0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t1, 0.0)); st.add_vertex(out1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t1, 1.0)); st.add_vertex(in1)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tex: Texture2D = _load_tex_safe(tex_path)
	if tex != null:
		mat.albedo_texture = tex
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 2.8
	mi.material_override = mat
	mi.visible = false
	mi.position = Vector3(0.0, 1.02, 0.15)
	parent.add_child(mi)
	return mi


static func create_lockon_ring(parent: Node3D) -> MeshInstance3D:
	var mi := _add_decal_quad(
		parent,
		Vector3(0.0, 1.15, 0.0),
		Vector2(1.45, 1.45),
		_load_tex_safe("res://assets/textures/vfx/lockon_reticle_anime.png"),
		Vector3.ZERO,
		2.0
	)
	var sm: StandardMaterial3D = mi.material_override as StandardMaterial3D
	if sm != null:
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sm.no_depth_test = true
	mi.visible = false
	return mi


static func animate_rig(rig: Dictionary, move_ratio: float, is_attacking: bool, is_blocking: bool, time_sec: float, delta: float) -> void:
	if rig.is_empty():
		return
	var torso: Node3D = rig.get("torso") as Node3D
	var arm_l: Node3D = rig.get("arm_l") as Node3D
	var arm_r: Node3D = rig.get("arm_r") as Node3D
	var leg_l: Node3D = rig.get("leg_l") as Node3D
	var leg_r: Node3D = rig.get("leg_r") as Node3D
	var coat: Node3D = rig.get("coat_tails") as Node3D
	var scarf: Node3D = rig.get("scarf_tail") as Node3D
	if torso == null or leg_l == null or leg_r == null:
		return

	var stride: float = sin(time_sec * (11.0 if move_ratio > 0.75 else 7.8)) * clampf(move_ratio, 0.0, 1.0)
	var bob: float = absf(cos(time_sec * 8.2)) * 0.04 * clampf(move_ratio, 0.0, 1.0) + sin(time_sec * 2.6) * 0.014
	torso.position.y = lerpf(torso.position.y, 0.98 + bob, minf(1.0, delta * 14.0))
	torso.rotation.x = lerpf(torso.rotation.x, 0.16 * move_ratio, minf(1.0, delta * 10.0))

	leg_l.rotation.x = lerpf(leg_l.rotation.x, stride * 0.68, minf(1.0, delta * 14.0))
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -stride * 0.68, minf(1.0, delta * 14.0))

	var wind_flutter: float = sin(time_sec * 6.4) * (0.06 + 0.10 * move_ratio)
	if coat:
		coat.rotation.x = lerpf(coat.rotation.x, -0.26 * move_ratio + wind_flutter * 0.6, minf(1.0, delta * 11.0))
	if scarf:
		scarf.rotation.x = lerpf(scarf.rotation.x, 0.35 * move_ratio + wind_flutter, minf(1.0, delta * 12.0))
		scarf.rotation.z = lerpf(scarf.rotation.z, cos(time_sec * 4.8) * 0.09, minf(1.0, delta * 10.0))

	if arm_l and arm_r:
		if is_blocking:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.18, minf(1.0, delta * 16.0))
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.98, minf(1.0, delta * 16.0))
		elif is_attacking:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.52, minf(1.0, delta * 20.0))
			arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.38, minf(1.0, delta * 14.0))
		else:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -stride * 0.58, minf(1.0, delta * 12.0))
			arm_r.rotation.x = lerpf(arm_r.rotation.x, stride * 0.48 - 0.18, minf(1.0, delta * 12.0))


static func _get_archetype_palette(archetype: String) -> Dictionary:
	match archetype:
		"rook":
			return {
				"scale": 1.0,
				"face_tex": "res://assets/textures/faces/rook_face.png",
				"hair_tex": "res://assets/textures/hair/hair_rook_black_gold.png",
				"coat_tex": "res://assets/textures/outfits/rook_coat_main.png",
				"inner_tex": "res://assets/textures/outfits/rook_coat_inner_gold.png",
				"trim_tex": "res://assets/textures/outfits/rook_belt_tech_straps.png",
				"scarf_tex": "res://assets/textures/outfits/rook_scarf_stripe.png",
				"armor_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"crest_tex": "res://assets/textures/eyes_decals/unwritten_spade_sigil.png",
				"skin": Color(0.98, 0.90, 0.85, 1.0),
				"trousers": Color(0.14, 0.14, 0.18, 1.0),
				"rim": Color(1.0, 0.82, 0.36, 1.0),
			}
		"cassian":
			return {
				"scale": 1.05,
				"face_tex": "res://assets/textures/faces/cassian_face.png",
				"hair_tex": "res://assets/textures/hair/hair_cassian_silver_blue.png",
				"coat_tex": "res://assets/textures/outfits/cassian_coat_navy_gold.png",
				"inner_tex": "res://assets/textures/outfits/cassian_cape_filigree.png",
				"trim_tex": "res://assets/textures/outfits/cassian_sash_royal.png",
				"scarf_tex": "res://assets/textures/outfits/cassian_cape_filigree.png",
				"armor_tex": "res://assets/textures/outfits/cassian_pauldron_silver.png",
				"crest_tex": "res://assets/textures/eyes_decals/house_harrow_crest.png",
				"skin": Color(0.99, 0.92, 0.88, 1.0),
				"trousers": Color(0.12, 0.14, 0.22, 1.0),
				"armored": true,
				"rim": Color(0.56, 0.84, 1.0, 1.0),
			}
		"harrow_captain":
			return {
				"scale": 1.12,
				"face_tex": "res://assets/textures/faces/harrow_face.png",
				"coat_tex": "res://assets/textures/outfits/harrow_brigandine_red.png",
				"inner_tex": "res://assets/textures/outfits/harrow_cloak_tatter.png",
				"trim_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"scarf_tex": "res://assets/textures/outfits/harrow_cloak_tatter.png",
				"armor_tex": "res://assets/textures/outfits/harrow_pauldron_iron.png",
				"crest_tex": "res://assets/textures/eyes_decals/house_harrow_crest.png",
				"skin": Color(0.92, 0.82, 0.76, 1.0),
				"trousers": Color(0.16, 0.14, 0.18, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(1.0, 0.48, 0.36, 1.0),
			}
		"inquisitor":
			return {
				"scale": 1.04,
				"face_tex": "res://assets/textures/faces/inquisitor_face.png",
				"coat_tex": "res://assets/textures/outfits/inquisitor_robe_obsidian.png",
				"inner_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"trim_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"scarf_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"armor_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color(0.94, 0.86, 0.82, 1.0),
				"trousers": Color(0.10, 0.10, 0.15, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.82, 0.88, 1.0, 1.0),
			}
		"lise":
			return {
				"scale": 0.82,
				"face_tex": "res://assets/textures/faces/lise_face.png",
				"hair_tex": "res://assets/textures/hair/hair_lise_chestnut_warm.png",
				"coat_tex": "res://assets/textures/outfits/lise_dress_plaid.png",
				"inner_tex": "res://assets/textures/outfits/cloth_weave_ivory.png",
				"trim_tex": "res://assets/textures/outfits/lise_ribbon_gold.png",
				"scarf_tex": "res://assets/textures/outfits/lise_ribbon_gold.png",
				"crest_tex": "res://assets/textures/eyes_decals/ember_gold_crest.png",
				"skin": Color(0.99, 0.91, 0.86, 1.0),
				"trousers": Color(0.24, 0.18, 0.16, 1.0),
				"rim": Color(1.0, 0.88, 0.56, 1.0),
			}
		"sable":
			return {
				"scale": 0.96,
				"face_tex": "res://assets/textures/faces/sable_face.png",
				"hair_tex": "res://assets/textures/hair/hair_sable_crimson_dark.png",
				"coat_tex": "res://assets/textures/outfits/sable_jacket_street.png",
				"inner_tex": "res://assets/textures/outfits/cloth_weave_dark.png",
				"trim_tex": "res://assets/textures/outfits/sable_bandana.png",
				"scarf_tex": "res://assets/textures/outfits/sable_bandana.png",
				"crest_tex": "res://assets/textures/eyes_decals/rebel_press_seal.png",
				"skin": Color(0.98, 0.90, 0.85, 1.0),
				"trousers": Color(0.14, 0.14, 0.18, 1.0),
				"rim": Color(1.0, 0.52, 0.45, 1.0),
			}
		"bram":
			return {
				"scale": 1.0,
				"face_tex": "res://assets/textures/faces/bram_face.png",
				"hair_tex": "res://assets/textures/hair/hair_bram_ash_grey.png",
				"coat_tex": "res://assets/textures/outfits/leather_worn_straps.png",
				"inner_tex": "res://assets/textures/outfits/bram_stole_rune.png",
				"trim_tex": "res://assets/textures/outfits/bram_stole_rune.png",
				"scarf_tex": "res://assets/textures/outfits/bram_stole_rune.png",
				"crest_tex": "res://assets/textures/eyes_decals/ember_gold_crest.png",
				"skin": Color(0.94, 0.85, 0.78, 1.0),
				"trousers": Color(0.16, 0.14, 0.13, 1.0),
				"rim": Color(0.95, 0.78, 0.46, 1.0),
			}
		_:
			return {
				"scale": 1.04,
				"face_tex": "res://assets/textures/faces/harrow_face.png",
				"coat_tex": "res://assets/textures/outfits/harrow_brigandine_red.png",
				"inner_tex": "res://assets/textures/outfits/harrow_cloak_tatter.png",
				"trim_tex": "res://assets/textures/outfits/metal_forged_iron.png",
				"scarf_tex": "res://assets/textures/outfits/harrow_cloak_tatter.png",
				"armor_tex": "res://assets/textures/outfits/harrow_pauldron_iron.png",
				"crest_tex": "res://assets/textures/eyes_decals/house_harrow_crest.png",
				"skin": Color(0.92, 0.82, 0.76, 1.0),
				"trousers": Color(0.16, 0.14, 0.18, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.85, 0.88, 0.98, 1.0),
			}
