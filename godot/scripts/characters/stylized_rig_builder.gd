class_name StylizedRigBuilder
extends RefCounted

# Builds articulated stylized anime character rigs, UV-exact anime faces, and detailed
# 3D weapons (Grave Spade, Harrow Halberd, Cassian Estoc) using anime_character_cel + outline shaders.
# Automatically hidden if user drops external .vrm / .glb models into res://assets/.

const CHAR_SHADER: Shader = preload("res://shaders/anime_character_cel.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/anime_outline_hull.gdshader")


static func _make_cel_mat(col: Color, tex: Texture2D = null, shadow_col: Color = Color(0.16, 0.15, 0.24, 1.0), rim_col: Color = Color(0.95, 0.78, 0.38, 1.0), is_face: bool = false, sdf_tex: Texture2D = null) -> ShaderMaterial:
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", Color(0.05, 0.05, 0.08, 1.0))
	outline.set_shader_parameter("outline_width", 0.011)

	var mat := ShaderMaterial.new()
	mat.shader = CHAR_SHADER
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("shadow_tint", shadow_col)
	mat.set_shader_parameter("midtone_tint", col.lerp(shadow_col, 0.42))
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("rim_strength", 0.36)
	mat.set_shader_parameter("rain_wetness", 0.75)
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
	var w: float = 0.25
	var h: float = 0.27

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

			var n00: Vector3 = Vector3(p00.x * 2.2, (0.5 - v0) * 0.4, 0.85).normalized()
			var n10: Vector3 = Vector3(p10.x * 2.2, (0.5 - v0) * 0.4, 0.85).normalized()
			var n01: Vector3 = Vector3(p01.x * 2.2, (0.5 - v1) * 0.4, 0.85).normalized()
			var n11: Vector3 = Vector3(p11.x * 2.2, (0.5 - v1) * 0.4, 0.85).normalized()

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
	# Taper width slightly near brow & sharply toward anime chin
	var chin_taper: float = 1.0 - maxf(0.0, v - 0.56) * 0.92
	var brow_taper: float = 1.0 - maxf(0.0, 0.35 - v) * 0.35
	var x: float = nx * (w * 0.5) * chin_taper * brow_taper
	var y: float = ny * (h * 0.5)
	var curve_x: float = maxf(0.0, 1.0 - nx * nx)
	var curve_y: float = maxf(0.0, 1.0 - ny * ny * 0.65)
	var z: float = 0.085 + 0.065 * curve_x * curve_y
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


static func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 12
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


static func build_character_rig(parent_root: Node3D, archetype: String) -> Dictionary:
	var rig_root := Node3D.new()
	rig_root.name = "StylizedRig"
	parent_root.add_child(rig_root)

	var cfg: Dictionary = _get_archetype_palette(archetype)
	var scale_f: float = float(cfg.get("scale", 1.0))
	rig_root.scale = Vector3(scale_f, scale_f, scale_f)

	var face_tex: Texture2D = _load_tex_safe(String(cfg.get("face_tex", "")))
	var sdf_tex: Texture2D = _load_tex_safe("res://assets/textures/faces/face_shadow_sdf.png")
	var skin_col: Color = cfg.get("skin", Color(0.92, 0.84, 0.78, 1.0))
	var rim_col: Color = cfg.get("rim", Color(0.95, 0.78, 0.38, 1.0))

	var face_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), face_tex, Color(0.55, 0.45, 0.46, 1.0), rim_col, true, sdf_tex)
	var skin_mat: ShaderMaterial = _make_cel_mat(skin_col, null, Color(0.55, 0.45, 0.46, 1.0), rim_col)
	var hair_mat: ShaderMaterial = _make_cel_mat(cfg.get("hair", Color(0.14, 0.14, 0.18, 1.0)), null, Color(0.08, 0.08, 0.12, 1.0), rim_col)
	var coat_mat: ShaderMaterial = _make_cel_mat(cfg.get("coat", Color(0.18, 0.18, 0.22, 1.0)), null, Color(0.09, 0.09, 0.14, 1.0), rim_col)
	var trim_mat: ShaderMaterial = _make_cel_mat(cfg.get("trim", Color(0.76, 0.56, 0.26, 1.0)), null, Color(0.32, 0.22, 0.14, 1.0), rim_col)
	var trousers_mat: ShaderMaterial = _make_cel_mat(cfg.get("trousers", Color(0.15, 0.14, 0.16, 1.0)), null, Color(0.07, 0.07, 0.1, 1.0), rim_col)
	var boot_mat: ShaderMaterial = _make_cel_mat(Color(0.12, 0.1, 0.09, 1.0), null, Color(0.05, 0.05, 0.07, 1.0), rim_col)
	var armor_mat: ShaderMaterial = _make_cel_mat(Color(0.32, 0.35, 0.4, 1.0), null, Color(0.14, 0.16, 0.22, 1.0), rim_col)

	var torso := Node3D.new()
	torso.position = Vector3(0.0, 0.92, 0.0)
	rig_root.add_child(torso)

	# Upper torso coat / tunic + shoulders
	_add_cyl(torso, Vector3(0.0, 0.24, 0.0), 0.19, 0.16, 0.48, coat_mat)
	_add_box(torso, Vector3(0.0, 0.02, 0.0), Vector3(0.36, 0.08, 0.24), trim_mat) # Belt

	# Scarf / high collar / surcoat trim
	_add_cyl(torso, Vector3(0.0, 0.46, 0.0), 0.15, 0.2, 0.12, trim_mat)

	# Flared lower coat tails / cloak skirt
	var coat_tails := Node3D.new()
	coat_tails.position = Vector3(0.0, 0.0, 0.0)
	torso.add_child(coat_tails)
	_add_cyl(coat_tails, Vector3(0.0, -0.22, -0.02), 0.18, 0.3, 0.48, coat_mat)

	if bool(cfg.get("armored", false)):
		_add_box(torso, Vector3(0.0, 0.26, 0.02), Vector3(0.38, 0.36, 0.24), armor_mat)
		_add_sphere(torso, Vector3(-0.24, 0.4, 0.0), 0.11, 0.16, armor_mat)
		_add_sphere(torso, Vector3(0.24, 0.4, 0.0), 0.11, 0.16, armor_mat)

	# Head & Anime Face Plate
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.64, 0.0)
	torso.add_child(head)
	_add_cyl(head, Vector3(0.0, -0.1, 0.0), 0.06, 0.07, 0.12, skin_mat) # Neck
	_add_sphere(head, Vector3(0.0, 0.05, -0.01), 0.135, 0.27, skin_mat) # Cranium

	var face_mi := MeshInstance3D.new()
	face_mi.mesh = _build_anime_face_plate_mesh()
	face_mi.material_override = face_mat
	face_mi.position = Vector3(0.0, 0.03, 0.0)
	head.add_child(face_mi)

	# Hair / Helmet
	if bool(cfg.get("helmet", false)):
		_add_sphere(head, Vector3(0.0, 0.09, -0.01), 0.15, 0.26, armor_mat)
		_add_box(head, Vector3(0.0, 0.23, -0.03), Vector3(0.05, 0.1, 0.26), trim_mat, Vector3(-12, 0, 0)) # Crest
	else:
		# Back & crown anime hair
		_add_sphere(head, Vector3(0.0, 0.08, -0.03), 0.148, 0.28, hair_mat)
		# Swept front bangs + side locks framing the anime face
		_add_box(head, Vector3(-0.07, 0.12, 0.1), Vector3(0.09, 0.11, 0.06), hair_mat, Vector3(14, 18, -16))
		_add_box(head, Vector3(0.07, 0.12, 0.1), Vector3(0.09, 0.11, 0.06), hair_mat, Vector3(14, -18, 16))
		_add_box(head, Vector3(0.0, 0.15, 0.11), Vector3(0.14, 0.07, 0.07), hair_mat, Vector3(18, 0, 0))
		_add_box(head, Vector3(-0.125, -0.01, 0.03), Vector3(0.06, 0.18, 0.09), hair_mat, Vector3(0, 0, 8))
		_add_box(head, Vector3(0.125, -0.01, 0.03), Vector3(0.06, 0.18, 0.09), hair_mat, Vector3(0, 0, -8))
		if archetype == "lise":
			_add_box(head, Vector3(-0.12, -0.1, -0.04), Vector3(0.07, 0.22, 0.08), hair_mat, Vector3(8, 0, 10))
			_add_box(head, Vector3(0.12, -0.1, -0.04), Vector3(0.07, 0.22, 0.08), hair_mat, Vector3(8, 0, -10))

	# Arms
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.24, 0.42, 0.0)
	torso.add_child(arm_l)
	_add_cyl(arm_l, Vector3(0.0, -0.22, 0.0), 0.065, 0.055, 0.44, coat_mat)
	_add_sphere(arm_l, Vector3(0.0, -0.46, 0.0), 0.055, 0.1, skin_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.24, 0.42, 0.0)
	torso.add_child(arm_r)
	_add_cyl(arm_r, Vector3(0.0, -0.22, 0.0), 0.065, 0.055, 0.44, coat_mat)
	_add_sphere(arm_r, Vector3(0.0, -0.46, 0.0), 0.055, 0.1, skin_mat)

	# Legs & Boots
	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.11, 0.88, 0.0)
	rig_root.add_child(leg_l)
	_add_cyl(leg_l, Vector3(0.0, -0.28, 0.0), 0.08, 0.065, 0.56, trousers_mat)
	_add_cyl(leg_l, Vector3(0.0, -0.68, 0.02), 0.072, 0.075, 0.34, boot_mat)
	_add_box(leg_l, Vector3(0.0, -0.82, 0.06), Vector3(0.11, 0.09, 0.22), boot_mat)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.11, 0.88, 0.0)
	rig_root.add_child(leg_r)
	_add_cyl(leg_r, Vector3(0.0, -0.28, 0.0), 0.08, 0.065, 0.56, trousers_mat)
	_add_cyl(leg_r, Vector3(0.0, -0.68, 0.02), 0.072, 0.075, 0.34, boot_mat)
	_add_box(leg_r, Vector3(0.0, -0.82, 0.06), Vector3(0.11, 0.09, 0.22), boot_mat)

	return {
		"root": rig_root,
		"torso": torso,
		"head": head,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"leg_l": leg_l,
		"leg_r": leg_r,
		"coat_tails": coat_tails,
		"face_materials": [face_mat],
	}


static func build_weapon_mesh(parent_pivot: Node3D, weapon_kind: String) -> Node3D:
	var w_root := Node3D.new()
	w_root.name = "StylizedWeapon"
	parent_pivot.add_child(w_root)

	var wood_mat: ShaderMaterial = _make_cel_mat(Color(0.28, 0.19, 0.13, 1.0), null, Color(0.12, 0.08, 0.06, 1.0))
	var steel_mat: ShaderMaterial = _make_cel_mat(Color(0.62, 0.66, 0.72, 1.0), null, Color(0.24, 0.27, 0.34, 1.0), Color(0.95, 0.82, 0.42, 1.0))
	var gold_mat: ShaderMaterial = _make_cel_mat(Color(0.88, 0.68, 0.26, 1.0), null, Color(0.36, 0.24, 0.1, 1.0))
	var crimson_mat: ShaderMaterial = _make_cel_mat(Color(0.68, 0.16, 0.18, 1.0), null, Color(0.28, 0.06, 0.08, 1.0))

	if weapon_kind == "spade":
		# Ash wood shaft + forged T-grip + iron socket + pointed grave-spade blade
		_add_cyl(w_root, Vector3(0.0, 0.05, 0.0), 0.028, 0.03, 1.32, wood_mat)
		_add_cyl(w_root, Vector3(0.0, 0.71, 0.0), 0.024, 0.024, 0.22, steel_mat, Vector3(0, 0, 90))
		_add_cyl(w_root, Vector3(0.0, -0.58, 0.0), 0.042, 0.045, 0.16, gold_mat)
		_add_box(w_root, Vector3(0.0, -0.82, 0.0), Vector3(0.28, 0.36, 0.028), steel_mat)
		_add_box(w_root, Vector3(0.0, -1.02, 0.0), Vector3(0.16, 0.12, 0.022), gold_mat, Vector3(0, 0, 45))
	elif weapon_kind == "halberd":
		_add_cyl(w_root, Vector3(0.0, 0.0, 0.0), 0.028, 0.028, 1.9, wood_mat)
		_add_box(w_root, Vector3(0.0, 1.06, 0.0), Vector3(0.06, 0.34, 0.03), steel_mat)
		_add_box(w_root, Vector3(0.14, 0.86, 0.0), Vector3(0.26, 0.28, 0.025), steel_mat, Vector3(0, 0, 12))
		_add_cyl(w_root, Vector3(0.0, 0.72, 0.0), 0.05, 0.06, 0.12, crimson_mat)
	elif weapon_kind == "estoc":
		_add_cyl(w_root, Vector3(0.0, -0.25, 0.0), 0.022, 0.024, 0.28, wood_mat)
		_add_box(w_root, Vector3(0.0, -0.09, 0.0), Vector3(0.24, 0.035, 0.05), gold_mat)
		_add_box(w_root, Vector3(0.0, 0.56, 0.0), Vector3(0.045, 1.25, 0.018), steel_mat)

	return w_root


static func animate_rig(rig: Dictionary, move_ratio: float, is_attacking: bool, is_blocking: bool, time_sec: float, delta: float) -> void:
	if rig.is_empty():
		return
	var torso: Node3D = rig.get("torso") as Node3D
	var arm_l: Node3D = rig.get("arm_l") as Node3D
	var arm_r: Node3D = rig.get("arm_r") as Node3D
	var leg_l: Node3D = rig.get("leg_l") as Node3D
	var leg_r: Node3D = rig.get("leg_r") as Node3D
	var coat: Node3D = rig.get("coat_tails") as Node3D
	if torso == null or leg_l == null or leg_r == null:
		return

	var stride: float = sin(time_sec * (10.5 if move_ratio > 0.75 else 7.5)) * clampf(move_ratio, 0.0, 1.0)
	var bob: float = absf(cos(time_sec * 8.0)) * 0.035 * clampf(move_ratio, 0.0, 1.0) + sin(time_sec * 2.4) * 0.012
	torso.position.y = lerpf(torso.position.y, 0.92 + bob, minf(1.0, delta * 14.0))
	torso.rotation.x = lerpf(torso.rotation.x, 0.14 * move_ratio, minf(1.0, delta * 10.0))

	leg_l.rotation.x = lerpf(leg_l.rotation.x, stride * 0.65, minf(1.0, delta * 14.0))
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -stride * 0.65, minf(1.0, delta * 14.0))
	if coat:
		coat.rotation.x = lerpf(coat.rotation.x, -0.22 * move_ratio, minf(1.0, delta * 10.0))

	if arm_l and arm_r:
		if is_blocking:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.15, minf(1.0, delta * 16.0))
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.95, minf(1.0, delta * 16.0))
		elif is_attacking:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.45, minf(1.0, delta * 18.0))
			arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.35, minf(1.0, delta * 14.0))
		else:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -stride * 0.55, minf(1.0, delta * 12.0))
			arm_r.rotation.x = lerpf(arm_r.rotation.x, stride * 0.45 - 0.18, minf(1.0, delta * 12.0))


static func _get_archetype_palette(archetype: String) -> Dictionary:
	match archetype:
		"rook":
			return {
				"scale": 1.0,
				"face_tex": "res://assets/textures/faces/rook_face.png",
				"skin": Color(0.92, 0.84, 0.78, 1.0),
				"hair": Color(0.14, 0.13, 0.17, 1.0),
				"coat": Color(0.18, 0.18, 0.23, 1.0),
				"trim": Color(0.84, 0.65, 0.28, 1.0),
				"trousers": Color(0.14, 0.13, 0.15, 1.0),
				"rim": Color(0.95, 0.78, 0.38, 1.0),
			}
		"cassian":
			return {
				"scale": 1.04,
				"face_tex": "res://assets/textures/faces/cassian_face.png",
				"skin": Color(0.95, 0.88, 0.83, 1.0),
				"hair": Color(0.24, 0.27, 0.36, 1.0),
				"coat": Color(0.14, 0.22, 0.38, 1.0),
				"trim": Color(0.86, 0.74, 0.36, 1.0),
				"trousers": Color(0.12, 0.14, 0.2, 1.0),
				"armored": true,
				"rim": Color(0.62, 0.8, 1.0, 1.0),
			}
		"harrow_captain":
			return {
				"scale": 1.12,
				"face_tex": "res://assets/textures/faces/harrow_face.png",
				"skin": Color(0.87, 0.77, 0.7, 1.0),
				"coat": Color(0.42, 0.14, 0.16, 1.0),
				"trim": Color(0.76, 0.6, 0.26, 1.0),
				"trousers": Color(0.16, 0.14, 0.16, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.92, 0.45, 0.35, 1.0),
			}
		"inquisitor":
			return {
				"scale": 1.03,
				"face_tex": "res://assets/textures/faces/harrow_face.png",
				"skin": Color(0.88, 0.8, 0.76, 1.0),
				"coat": Color(0.11, 0.11, 0.16, 1.0),
				"trim": Color(0.76, 0.78, 0.84, 1.0),
				"trousers": Color(0.09, 0.09, 0.12, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.8, 0.85, 0.96, 1.0),
			}
		"lise":
			return {
				"scale": 0.78,
				"face_tex": "res://assets/textures/faces/lise_face.png",
				"skin": Color(0.96, 0.87, 0.81, 1.0),
				"hair": Color(0.38, 0.26, 0.19, 1.0),
				"coat": Color(0.46, 0.3, 0.24, 1.0),
				"trim": Color(0.82, 0.68, 0.44, 1.0),
				"trousers": Color(0.24, 0.2, 0.18, 1.0),
			}
		"bram":
			return {
				"scale": 1.0,
				"face_tex": "res://assets/textures/faces/bram_face.png",
				"skin": Color(0.88, 0.78, 0.71, 1.0),
				"hair": Color(0.42, 0.41, 0.44, 1.0),
				"coat": Color(0.26, 0.22, 0.19, 1.0),
				"trim": Color(0.55, 0.48, 0.36, 1.0),
				"trousers": Color(0.16, 0.14, 0.12, 1.0),
			}
		_:
			return {
				"scale": 1.04,
				"face_tex": "res://assets/textures/faces/harrow_face.png",
				"skin": Color(0.87, 0.77, 0.7, 1.0),
				"coat": Color(0.48, 0.18, 0.2, 1.0),
				"trim": Color(0.68, 0.68, 0.74, 1.0),
				"trousers": Color(0.16, 0.14, 0.16, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.85, 0.88, 0.98, 1.0),
			}
