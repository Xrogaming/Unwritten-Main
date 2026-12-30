class_name StylizedRigBuilder
extends RefCounted

# Builds sculpted Genshin / Zenless Zone Zero style 3D anime characters:
# - Smooth sculpted V-jaw anime head with seamless UV-projected face textures
# - Multi-strand curved 3D ribbon hair locks (bangs, cheek locks, spikes, ponytails/pigtails)
# - Tailored open-front flared coat, slim waist, contoured legs, heeled boots, gloved hands
# - Billowing scarf, glowing Vision/Ember gem core, textured weapons, and 3D slash arcs
# Automatically skipped if user provides external .vrm / .glb models in res://assets/.

const CHAR_SHADER: Shader = preload("res://shaders/anime_character_cel.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/anime_outline_hull.gdshader")

static var _mesh_cache: Dictionary = {}


static func _make_cel_mat(
	col: Color,
	tex: Texture2D = null,
	shadow_col: Color = Color(0.20, 0.18, 0.28, 1.0),
	rim_col: Color = Color(0.86, 0.78, 0.58, 1.0),
	is_face: bool = false,
	sdf_tex: Texture2D = null,
	emissive_col: Color = Color(0.95, 0.70, 0.30, 1.0),
	emissive_str: float = 0.0,
	uv_scale: Vector2 = Vector2.ONE,
	is_hair: bool = false
) -> ShaderMaterial:
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", Color(0.04, 0.04, 0.06, 1.0))
	var out_w: float = 0.0018 if is_hair else (0.0032 if is_face else 0.0040)
	outline.set_shader_parameter("outline_width", out_w)

	var mat := ShaderMaterial.new()
	mat.shader = CHAR_SHADER
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("shadow_tint", shadow_col)
	mat.set_shader_parameter("midtone_tint", col.lerp(shadow_col, 0.36))
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("rim_strength", 0.28 if is_face else (0.38 if is_hair else 0.42))
	mat.set_shader_parameter("rain_wetness", 0.45)
	mat.set_shader_parameter("band_softness", 0.068 if is_hair else 0.036)
	mat.set_shader_parameter("emissive_color", emissive_col)
	mat.set_shader_parameter("emissive_strength", emissive_str)
	if tex != null:
		mat.set_shader_parameter("has_albedo_texture", true)
		mat.set_shader_parameter("albedo_texture", tex)
	if is_face and sdf_tex != null:
		mat.set_shader_parameter("use_face_shadow_map", true)
		mat.set_shader_parameter("face_shadow_map", sdf_tex)
	if uv_scale != Vector2.ONE:
		mat.set_shader_parameter("band_softness", 0.048)
	mat.next_pass = outline
	return mat


static func _load_tex_safe(res_path: String) -> Texture2D:
	if res_path == "" or not ResourceLoader.exists(res_path):
		return null
	return load(res_path) as Texture2D


# ---------------------------------------------------------------------------
# SMOOTH SCULPTED ANATOMICAL 3D ANIME MESHES (CACHED)
# ---------------------------------------------------------------------------

static func _get_sculpted_anime_head_mesh() -> ArrayMesh:
	if _mesh_cache.has("anime_head"):
		return _mesh_cache["anime_head"] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 16 vertical contour rings from chin bottom (-0.115) to crown (+0.145)
	# Each entry: [y, rx, rz_front, rz_back, z_shift, chin_pinch]
	var profile: Array = [
		[-0.115, 0.018, 0.022, 0.018, 0.015, 0.35],
		[-0.102, 0.046, 0.056, 0.036, 0.014, 0.28],
		[-0.082, 0.074, 0.082, 0.058, 0.010, 0.16],
		[-0.056, 0.092, 0.098, 0.078, 0.006, 0.08],
		[-0.026, 0.104, 0.108, 0.094, 0.003, 0.03],
		[ 0.006, 0.110, 0.112, 0.105, 0.000, 0.00],
		[ 0.040, 0.112, 0.113, 0.112, -0.002, 0.00],
		[ 0.076, 0.108, 0.108, 0.112, -0.004, 0.00],
		[ 0.108, 0.092, 0.092, 0.098, -0.005, 0.00],
		[ 0.132, 0.062, 0.062, 0.068, -0.005, 0.00],
		[ 0.146, 0.016, 0.016, 0.018, -0.005, 0.00],
	]

	var radial: int = 28
	var rings: Array = []
	var centers: Array[Vector3] = []

	for r_idx: int in range(profile.size()):
		var spec: Array = profile[r_idx]
		var yy: float = float(spec[0])
		var rx: float = float(spec[1])
		var rz_f: float = float(spec[2])
		var rz_b: float = float(spec[3])
		var z_sh: float = float(spec[4])
		var pinch: float = float(spec[5])
		var ring: Array[Vector3] = []
		centers.append(Vector3(0.0, yy, z_sh))

		for j: int in range(radial + 1):
			var frac: float = float(j) / float(radial)
			# theta sweeps from -PI (back) through 0 (front +Z) to +PI (back)
			var theta: float = (frac - 0.5) * TAU
			var sx: float = sin(theta)
			var cz: float = cos(theta)
			var rz: float = rz_f if cz >= 0.0 else rz_b
			var px: float = sx * rx
			var pz: float = cz * rz + z_sh
			# Sharpen V-line jaw along front center-bottom
			if cz > 0.0 and pinch > 0.0:
				pz += pow(cz, 2.5) * 0.012 * pinch
			# Subtle cute anime nose ridge on front centerline around y = -0.026
			if cz > 0.86 and yy > -0.048 and yy < 0.008:
				var nose_y: float = 1.0 - absf(yy + 0.024) / 0.032
				var nose_x: float = pow(maxf(0.0, (cz - 0.86) / 0.14), 1.6)
				pz += maxf(0.0, nose_y) * nose_x * 0.016
			ring.append(Vector3(px, yy, pz))
		rings.append(ring)

	for i: int in range(rings.size() - 1):
		var r0: Array[Vector3] = rings[i]
		var r1: Array[Vector3] = rings[i + 1]
		var c0: Vector3 = centers[i]
		var c1: Vector3 = centers[i + 1]
		for j: int in range(radial):
			var p00: Vector3 = r0[j]
			var p10: Vector3 = r0[j + 1]
			var p01: Vector3 = r1[j]
			var p11: Vector3 = r1[j + 1]

			var n00: Vector3 = (p00 - c0).normalized()
			var n10: Vector3 = (p10 - c0).normalized()
			var n01: Vector3 = (p01 - c1).normalized()
			var n11: Vector3 = (p11 - c1).normalized()

			var uv00: Vector2 = _head_face_uv(p00)
			var uv10: Vector2 = _head_face_uv(p10)
			var uv01: Vector2 = _head_face_uv(p01)
			var uv11: Vector2 = _head_face_uv(p11)

			st.set_normal(n01); st.set_uv(uv01); st.add_vertex(p01)
			st.set_normal(n11); st.set_uv(uv11); st.add_vertex(p11)
			st.set_normal(n10); st.set_uv(uv10); st.add_vertex(p10)

			st.set_normal(n01); st.set_uv(uv01); st.add_vertex(p01)
			st.set_normal(n10); st.set_uv(uv10); st.add_vertex(p10)
			st.set_normal(n00); st.set_uv(uv00); st.add_vertex(p00)

	var mesh: ArrayMesh = st.commit()
	_mesh_cache["anime_head"] = mesh
	return mesh


static func _head_face_uv(p: Vector3) -> Vector2:
	# Maps front anime face seamlessly onto UV [0.04..0.96] while back/sides sample solid skin margin
	if p.z <= 0.005:
		return Vector2(0.03, 0.03)
	var ang: float = atan2(p.x, p.z)
	var u: float = clampf(0.5 - (ang / 0.92) * 0.44, 0.03, 0.97)
	var v: float = clampf(0.45 - (p.y - 0.012) * 3.10, 0.04, 0.96)
	return Vector2(u, v)


static func _make_lofted_body_mesh(cache_key: String, profile: Array, radial: int = 16, open_front_rad: float = 0.0) -> ArrayMesh:
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var start_ang: float = -PI + open_front_rad
	var end_ang: float = PI - open_front_rad
	if open_front_rad > 0.01:
		# Start just past front-right opening and wrap around back to front-left
		start_ang = open_front_rad
		end_ang = TAU - open_front_rad

	var rings: Array = []
	var centers: Array[Vector3] = []
	for spec_v: Variant in profile:
		var spec: Array = spec_v as Array
		var yy: float = float(spec[0])
		var rx: float = float(spec[1])
		var rz: float = float(spec[2])
		var cz: float = float(spec[3]) if spec.size() > 3 else 0.0
		var ring: Array[Vector3] = []
		centers.append(Vector3(0.0, yy, cz))
		for j: int in range(radial + 1):
			var frac: float = float(j) / float(radial)
			var theta: float = lerpf(start_ang, end_ang, frac)
			var px: float = sin(theta) * rx
			var pz: float = cos(theta) * rz + cz
			ring.append(Vector3(px, yy, pz))
		rings.append(ring)

	for i: int in range(rings.size() - 1):
		var r0: Array[Vector3] = rings[i]
		var r1: Array[Vector3] = rings[i + 1]
		var c0: Vector3 = centers[i]
		var c1: Vector3 = centers[i + 1]
		var v0: float = 1.0 - float(i) / float(rings.size() - 1)
		var v1: float = 1.0 - float(i + 1) / float(rings.size() - 1)
		for j: int in range(radial):
			var u0: float = float(j) / float(radial)
			var u1: float = float(j + 1) / float(radial)
			var p00: Vector3 = r0[j]
			var p10: Vector3 = r0[j + 1]
			var p01: Vector3 = r1[j]
			var p11: Vector3 = r1[j + 1]

			var n00: Vector3 = (p00 - c0).normalized()
			var n10: Vector3 = (p10 - c0).normalized()
			var n01: Vector3 = (p01 - c1).normalized()
			var n11: Vector3 = (p11 - c1).normalized()

			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)

			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[cache_key] = mesh
	return mesh


static func _make_hair_lock_mesh(pts: Array[Vector3], widths: Array[float], thicks: Array[float]) -> ArrayMesh:
	# Builds a smooth curved 3D 6-sided crescent hair ribbon (outer arch + recessed inner face)
	# tapering organically to a fine feather tip with continuous vertical UVs for silky hair strands.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []

	for i: int in range(pts.size()):
		var p: Vector3 = pts[i]
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tang = (pts[i] - pts[i - 1]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()

		var raw_out := Vector3(p.x, p.y * 0.25, p.z)
		var outward: Vector3 = raw_out.normalized() if raw_out.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
		if absf(outward.dot(tang)) > 0.92:
			outward = Vector3(0.0, 0.0, 1.0)
		var raw_side: Vector3 = outward.cross(tang)
		var side: Vector3 = raw_side.normalized() if raw_side.length_squared() > 0.0001 else Vector3(1.0, 0.0, 0.0)
		var out_perp: Vector3 = tang.cross(side).normalized()

		var w: float = widths[i] * 0.5
		var t: float = thicks[i] * 0.5
		# 6-point curved lens cross-section preserving identical CW winding
		rings.append([
			p - side * w,
			p - side * (w * 0.48) + out_perp * (t * 0.85),
			p + out_perp * t,
			p + side * (w * 0.48) + out_perp * (t * 0.85),
			p + side * w,
			p - out_perp * (t * 0.45),
		])

	var ring_n: int = 6
	for i: int in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var c0: Vector3 = pts[i]
		var c1: Vector3 = pts[i + 1]
		var v0: float = float(i) / float(rings.size() - 1)
		var v1: float = float(i + 1) / float(rings.size() - 1)
		for k: int in range(ring_n):
			var kn: int = (k + 1) % ring_n
			var p00: Vector3 = r0[k]
			var p10: Vector3 = r0[kn]
			var p01: Vector3 = r1[k]
			var p11: Vector3 = r1[kn]

			var n00: Vector3 = (p00 - c0).normalized()
			var n10: Vector3 = (p10 - c0).normalized()
			var n01: Vector3 = (p01 - c1).normalized()
			var n11: Vector3 = (p11 - c1).normalized()

			var u0: float = float(k) / float(ring_n)
			var u1: float = float(k + 1) / float(ring_n)

			st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

			st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

	return st.commit()


static func _make_curved_cloth_mesh(cache_key: String, pts: Array[Vector3], widths: Array[float], thick: float = 0.018) -> ArrayMesh:
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key] as ArrayMesh
	var thicks: Array[float] = []
	for _i: int in range(pts.size()):
		thicks.append(thick)
	var mesh: ArrayMesh = _make_hair_lock_mesh(pts, widths, thicks)
	_mesh_cache[cache_key] = mesh
	return mesh


static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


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


static func _add_decal_quad(parent: Node3D, pos: Vector3, size_v: Vector2, tex: Texture2D, rot_deg: Vector3 = Vector3.ZERO, emissive_str: float = 0.45) -> MeshInstance3D:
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


# ---------------------------------------------------------------------------
# CHARACTER ASSEMBLY (GENSHIN / ZZZ PROPORTIONS & SILHOUETTES)
# ---------------------------------------------------------------------------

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
	var boot_tex: Texture2D = _load_tex_safe("res://assets/textures/outfits/rook_boot_buckle.png")
	var glove_tex: Texture2D = _load_tex_safe("res://assets/textures/outfits/rook_glove_trim.png")
	var crest_tex: Texture2D = _load_tex_safe(String(cfg.get("crest_tex", "")))

	var skin_col: Color = cfg.get("skin", Color.html("#fbd1b1")) as Color
	var rim_col: Color = cfg.get("rim", Color(1.0, 0.86, 0.48, 1.0)) as Color
	var hair_col: Color = Color(1.0, 1.0, 1.0, 1.0) if hair_tex != null else (cfg.get("hair", Color(0.16, 0.16, 0.22, 1.0)) as Color)
	var coat_col: Color = Color(1.0, 1.0, 1.0, 1.0) if coat_tex != null else (cfg.get("coat", Color(0.2, 0.2, 0.26, 1.0)) as Color)
	var inner_col: Color = Color(1.0, 1.0, 1.0, 1.0) if inner_tex != null else (cfg.get("trim", Color(0.86, 0.66, 0.28, 1.0)) as Color)
	var trim_col: Color = Color(1.0, 1.0, 1.0, 1.0) if trim_tex != null else (cfg.get("trim", Color(0.86, 0.66, 0.28, 1.0)) as Color)
	var scarf_col: Color = Color(1.0, 1.0, 1.0, 1.0) if scarf_tex != null else (cfg.get("trim", Color(0.86, 0.66, 0.28, 1.0)) as Color)
	var trousers_col: Color = cfg.get("trousers", Color(0.16, 0.16, 0.22, 1.0)) as Color

	var face_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), face_tex, Color(0.64, 0.54, 0.58, 1.0), rim_col, true, sdf_tex)
	var skin_mat: ShaderMaterial = _make_cel_mat(skin_col, null, Color(0.64, 0.54, 0.58, 1.0), rim_col)
	var hair_mat: ShaderMaterial = _make_cel_mat(hair_col, hair_tex, Color(0.20, 0.19, 0.28, 1.0), rim_col, false, null, Color.BLACK, 0.0, Vector2.ONE, true)
	var hair_tip_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/hair/hair_rook_cinder_tip.png"), Color(0.24, 0.14, 0.10, 1.0), Color(0.95, 0.72, 0.36, 1.0), false, null, Color(0.95, 0.62, 0.24, 1.0), 0.16, Vector2.ONE, true)
	var coat_mat: ShaderMaterial = _make_cel_mat(coat_col, coat_tex, Color(0.14, 0.14, 0.22, 1.0), rim_col)
	var inner_mat: ShaderMaterial = _make_cel_mat(inner_col, inner_tex, Color(0.22, 0.20, 0.19, 1.0), rim_col)
	var trim_mat: ShaderMaterial = _make_cel_mat(trim_col, trim_tex, Color(0.22, 0.18, 0.16, 1.0), rim_col)
	var scarf_mat: ShaderMaterial = _make_cel_mat(scarf_col, scarf_tex, Color(0.16, 0.14, 0.20, 1.0), rim_col)
	var trousers_mat: ShaderMaterial = _make_cel_mat(trousers_col, _load_tex_safe("res://assets/textures/outfits/cloth_weave_dark.png"), Color(0.08, 0.09, 0.13, 1.0), rim_col)
	var boot_mat: ShaderMaterial = _make_cel_mat(Color(0.92, 0.92, 0.95, 1.0), boot_tex, Color(0.09, 0.08, 0.12, 1.0), rim_col)
	var glove_mat: ShaderMaterial = _make_cel_mat(Color(0.92, 0.92, 0.95, 1.0), glove_tex, Color(0.10, 0.09, 0.14, 1.0), rim_col)
	var leather_mat: ShaderMaterial = _make_cel_mat(Color(0.90, 0.86, 0.82, 1.0), _load_tex_safe("res://assets/textures/outfits/leather_worn_straps.png"), Color(0.12, 0.09, 0.08, 1.0), rim_col)
	var brass_mat: ShaderMaterial = _make_cel_mat(Color(0.84, 0.72, 0.44, 1.0), _load_tex_safe("res://assets/textures/outfits/metal_brushed_gold.png"), Color(0.32, 0.24, 0.12, 1.0), Color(0.98, 0.86, 0.56, 1.0))
	var armor_tex: Texture2D = _load_tex_safe(String(cfg.get("armor_tex", "res://assets/textures/outfits/cassian_pauldron_silver.png")))
	var armor_mat: ShaderMaterial = _make_cel_mat(Color(0.94, 0.95, 0.98, 1.0) if armor_tex != null else Color(0.68, 0.72, 0.80, 1.0), armor_tex, Color(0.18, 0.20, 0.28, 1.0), rim_col)
	var gem_mat: ShaderMaterial = _make_cel_mat(Color(0.92, 0.72, 0.30, 1.0), null, Color(0.45, 0.26, 0.08, 1.0), rim_col, false, null, rim_col, 1.1)

	# --- SCULPTED MATURE DARK-FANTASY TORSO & GREATCOAT ---
	var torso := Node3D.new()
	torso.position = Vector3(0.0, 0.96, 0.0)
	rig_root.add_child(torso)

	# Tailored long wool coat hugging slim waist & broadening cleanly to structured shoulders
	var jacket_mesh: ArrayMesh = _make_lofted_body_mesh("anime_tailored_jacket", [
		[-0.07, 0.144, 0.102, 0.0],
		[ 0.05, 0.112, 0.082, 0.002],
		[ 0.20, 0.138, 0.096, 0.008],
		[ 0.36, 0.166, 0.108, 0.006],
		[ 0.46, 0.146, 0.088, 0.0],
		[ 0.50, 0.070, 0.064, 0.0],
	], 20)
	_add_mesh(torso, jacket_mesh, coat_mat)

	# Tailored V-front inner waistcoat & high shirt panel
	var vest_mesh: ArrayMesh = _make_curved_cloth_mesh("anime_chest_vest", [
		Vector3(0.0, 0.46, 0.074),
		Vector3(0.0, 0.31, 0.108),
		Vector3(0.0, 0.14, 0.094),
		Vector3(0.0, 0.04, 0.082),
	], [0.105, 0.096, 0.068, 0.048], 0.022)
	_add_mesh(torso, vest_mesh, inner_mat)

	# Structured double-breasted folded coat lapels framing the V-front
	var lapel_l: ArrayMesh = _make_curved_cloth_mesh("anime_lapel_l", [
		Vector3(-0.078, 0.47, 0.074),
		Vector3(-0.068, 0.36, 0.110),
		Vector3(-0.042, 0.23, 0.106),
		Vector3(-0.026, 0.11, 0.094),
	], [0.055, 0.068, 0.054, 0.032], 0.018)
	var lapel_r: ArrayMesh = _make_curved_cloth_mesh("anime_lapel_r", [
		Vector3(0.078, 0.47, 0.074),
		Vector3(0.068, 0.36, 0.110),
		Vector3(0.042, 0.23, 0.106),
		Vector3(0.026, 0.11, 0.094),
	], [0.055, 0.068, 0.054, 0.032], 0.018)
	_add_mesh(torso, lapel_l, coat_mat)
	_add_mesh(torso, lapel_r, coat_mat)

	# Double-row antique brass/silver buttons along front placket
	for by: float in [0.12, 0.20, 0.28, 0.35]:
		_add_box(torso, Vector3(-0.044, by, 0.114), Vector3(0.014, 0.014, 0.010), brass_mat)
		_add_box(torso, Vector3(0.044, by, 0.114), Vector3(0.014, 0.014, 0.010), brass_mat)

	# High upturned stand collar + layered leather shoulder mantle/capelet
	var collar_mesh: ArrayMesh = _make_lofted_body_mesh("anime_collar_solid", [
		[0.44, 0.120, 0.096, -0.008],
		[0.54, 0.130, 0.104, -0.012],
		[0.54, 0.068, 0.064, -0.004],
	], 18)
	_add_mesh(torso, collar_mesh, scarf_mat)

	# Draped dark shoulder mantle / short gothic half-cape (Wuthering Waves / Bloodborne silhouette)
	if archetype != "lise":
		var mantle_mesh: ArrayMesh = _make_lofted_body_mesh("anime_shoulder_mantle", [
			[0.24, 0.215, 0.145, -0.024],
			[0.37, 0.198, 0.132, -0.014],
			[0.46, 0.155, 0.102, -0.008],
		], 18)
		_add_mesh(torso, mantle_mesh, scarf_mat if archetype == "cassian" else leather_mat, Vector3(0.0, 0.01, -0.01), Vector3(4.0, 0.0, -4.0 if archetype == "rook" else 0.0))

	# Cross-chest leather baldric strap with antique brass buckle
	_add_box(torso, Vector3(0.0, 0.27, 0.108), Vector3(0.036, 0.42, 0.018), leather_mat, Vector3(0.0, 0.0, 32.0))
	_add_box(torso, Vector3(-0.02, 0.25, 0.120), Vector3(0.048, 0.040, 0.016), brass_mat, Vector3(0.0, 0.0, 32.0))

	# Tailored waist belt + angled buckle + side leather pouch
	var belt_mesh: ArrayMesh = _make_lofted_body_mesh("anime_belt", [
		[-0.01, 0.132, 0.095, 0.0],
		[ 0.055, 0.124, 0.090, 0.0],
	], 18)
	_add_mesh(torso, belt_mesh, leather_mat, Vector3(0.0, 0.01, 0.0), Vector3(0.0, 0.0, -4.0))
	_add_box(torso, Vector3(0.0, 0.03, 0.102), Vector3(0.052, 0.042, 0.020), brass_mat)
	_add_box(torso, Vector3(0.145, -0.02, 0.02), Vector3(0.058, 0.105, 0.088), leather_mat, Vector3(0.0, 0.0, -8.0))

	# Understated Ember / Crest brooch at collar & back belt clip
	_add_spike(torso, Vector3(0.0, 0.40, 0.108), Vector3(0.032, 0.052, 0.018), gem_mat)
	_add_spike(torso, Vector3(0.09, 0.02, -0.115), Vector3(0.040, 0.068, 0.022), gem_mat, Vector3(12, 0, -18))

	# Heavy Draped Scarf Tail (muted wool, natural S-curve fall)
	var scarf_tail := Node3D.new()
	scarf_tail.name = "ScarfTail"
	scarf_tail.position = Vector3(-0.08, 0.46, -0.10)
	torso.add_child(scarf_tail)
	var scarf_mesh: ArrayMesh = _make_curved_cloth_mesh("anime_scarf_ribbon", [
		Vector3(0.0, 0.0, -0.01),
		Vector3(-0.04, -0.16, -0.09),
		Vector3(-0.08, -0.36, -0.16),
		Vector3(-0.11, -0.56, -0.22),
		Vector3(-0.13, -0.72, -0.26),
	], [0.10, 0.125, 0.13, 0.105, 0.04], 0.022)
	_add_mesh(scarf_tail, scarf_mesh, scarf_mat)

	# Long Draped Split Trench Coattails (graceful mid-calf dark-fantasy coat silhouette!)
	var coat_tails := Node3D.new()
	coat_tails.name = "CoatTails"
	coat_tails.position = Vector3(0.0, -0.03, -0.015)
	torso.add_child(coat_tails)
	var tail_l_mesh: ArrayMesh = _make_curved_cloth_mesh("anime_coattail_l", [
		Vector3(-0.105, 0.0, 0.02),
		Vector3(-0.145, -0.22, -0.03),
		Vector3(-0.180, -0.46, -0.08),
		Vector3(-0.200, -0.68, -0.12),
	], [0.17, 0.21, 0.24, 0.15], 0.020)
	var tail_r_mesh: ArrayMesh = _make_curved_cloth_mesh("anime_coattail_r", [
		Vector3(0.105, 0.0, 0.02),
		Vector3(0.145, -0.22, -0.03),
		Vector3(0.180, -0.44, -0.08),
		Vector3(0.195, -0.62, -0.11),
	], [0.17, 0.20, 0.23, 0.14], 0.020)
	var tail_back_mesh: ArrayMesh = _make_curved_cloth_mesh("anime_coattail_back", [
		Vector3(0.0, 0.0, -0.075),
		Vector3(0.0, -0.25, -0.12),
		Vector3(0.0, -0.52, -0.16),
		Vector3(0.0, -0.74, -0.20),
	], [0.25, 0.31, 0.34, 0.22], 0.020)
	_add_mesh(coat_tails, tail_l_mesh, coat_mat)
	_add_mesh(coat_tails, tail_r_mesh, coat_mat)
	_add_mesh(coat_tails, tail_back_mesh, coat_mat)

	# Shoulder Armor / Epaulettes
	if bool(cfg.get("armored", false)):
		_add_box(torso, Vector3(-0.20, 0.43, 0.0), Vector3(0.12, 0.06, 0.14), armor_mat, Vector3(0, 0, 20))
		_add_box(torso, Vector3(0.20, 0.43, 0.0), Vector3(0.12, 0.06, 0.14), armor_mat, Vector3(0, 0, -20))
	else:
		_add_box(torso, Vector3(-0.18, 0.44, 0.0), Vector3(0.11, 0.032, 0.095), brass_mat, Vector3(0, 0, 14))
		_add_box(torso, Vector3(0.18, 0.44, 0.0), Vector3(0.11, 0.032, 0.095), brass_mat, Vector3(0, 0, -14))

	if crest_tex != null:
		_add_decal_quad(torso, Vector3(-0.075, 0.31, 0.116), Vector2(0.075, 0.075), crest_tex, Vector3.ZERO, 0.30)

	# --- SCULPTED ANIME HEAD + NECK + EARS + DENSE LAYERED SILKY HAIR ---
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.64, 0.008)
	torso.add_child(head)

	var neck_mesh: ArrayMesh = _make_lofted_body_mesh("anime_neck", [
		[-0.17, 0.056, 0.054, 0.0],
		[-0.08, 0.044, 0.044, 0.002],
	], 14)
	_add_mesh(head, neck_mesh, skin_mat)
	_add_mesh(head, _get_sculpted_anime_head_mesh(), face_mat)
	# Subtle anime ears
	_add_spike(head, Vector3(-0.108, -0.005, -0.01), Vector3(0.024, 0.058, 0.032), skin_mat, Vector3(-12, 0, 24))
	_add_spike(head, Vector3(0.108, -0.005, -0.01), Vector3(0.024, 0.058, 0.032), skin_mat, Vector3(-12, 0, -24))

	if bool(cfg.get("helmet", false)):
		var helm_mesh: ArrayMesh = _make_lofted_body_mesh("anime_helm", [
			[0.02, 0.122, 0.124, -0.005],
			[0.08, 0.125, 0.128, -0.005],
			[0.14, 0.098, 0.104, -0.005],
			[0.17, 0.045, 0.050, -0.005],
		], 18)
		_add_mesh(head, helm_mesh, armor_mat)
		_add_spike(head, Vector3(0.0, 0.21, -0.02), Vector3(0.07, 0.16, 0.24), trim_mat, Vector3(-16, 0, 0))
	else:
		_build_sculpted_anime_hair(head, archetype, hair_mat, hair_tip_mat, trim_mat)

	# --- SCULPTED ANIME ARMS + GAUNTLETS + GLOVED HANDS ---
	var arm_upper_mesh: ArrayMesh = _make_lofted_body_mesh("anime_arm_upper", [
		[-0.24, 0.042, 0.042, 0.0],
		[-0.12, 0.045, 0.045, 0.0],
		[ 0.02, 0.056, 0.052, 0.0],
	], 12)
	var arm_lower_mesh: ArrayMesh = _make_lofted_body_mesh("anime_arm_lower", [
		[-0.45, 0.036, 0.036, 0.0],
		[-0.36, 0.048, 0.048, 0.0],
		[-0.23, 0.044, 0.044, 0.0],
	], 12)
	var hand_mesh: ArrayMesh = _make_lofted_body_mesh("anime_hand", [
		[-0.56, 0.018, 0.012, 0.012],
		[-0.50, 0.034, 0.024, 0.005],
		[-0.45, 0.032, 0.028, 0.0],
	], 10)

	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.185, 0.41, 0.0)
	torso.add_child(arm_l)
	_add_mesh(arm_l, arm_upper_mesh, coat_mat)
	_add_mesh(arm_l, arm_lower_mesh, glove_mat)
	_add_mesh(arm_l, hand_mesh, glove_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.185, 0.41, 0.0)
	torso.add_child(arm_r)
	_add_mesh(arm_r, arm_upper_mesh, coat_mat)
	_add_mesh(arm_r, arm_lower_mesh, glove_mat)
	_add_mesh(arm_r, hand_mesh, glove_mat)

	# --- SCULPTED ANIME LEGS + KNEE-HIGH BOOTS ---
	var thigh_mesh: ArrayMesh = _make_lofted_body_mesh("anime_thigh", [
		[-0.44, 0.052, 0.052, 0.0],
		[-0.24, 0.068, 0.068, 0.004],
		[ 0.00, 0.078, 0.075, 0.0],
	], 14)
	var boot_mesh: ArrayMesh = _make_lofted_body_mesh("anime_boot", [
		[-0.92, 0.048, 0.058, 0.018],
		[-0.84, 0.050, 0.054, 0.004],
		[-0.64, 0.062, 0.064, -0.004], # Calf curve
		[-0.43, 0.066, 0.066, 0.004],  # Folded boot cuff
	], 14)
	var shoe_mesh: ArrayMesh = _make_lofted_body_mesh("anime_shoe", [
		[-0.95, 0.048, 0.098, 0.048],
		[-0.90, 0.052, 0.092, 0.042],
		[-0.85, 0.045, 0.060, 0.018],
	], 12)

	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.088, 0.94, 0.0)
	rig_root.add_child(leg_l)
	_add_mesh(leg_l, thigh_mesh, trousers_mat)
	_add_mesh(leg_l, boot_mesh, boot_mat)
	_add_mesh(leg_l, shoe_mesh, boot_mat)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.088, 0.94, 0.0)
	rig_root.add_child(leg_r)
	_add_mesh(leg_r, thigh_mesh, trousers_mat)
	_add_mesh(leg_r, boot_mesh, boot_mat)
	_add_mesh(leg_r, shoe_mesh, boot_mat)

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


static func _build_sculpted_anime_hair(head: Node3D, archetype: String, hair_mat: Material, tip_mat: Material, accent_mat: Material) -> void:
	var hair_root := Node3D.new()
	hair_root.name = "AnimeHair"
	head.add_child(hair_root)

	# Full-coverage inner hair volume hugging scalp snugly from nape to forehead hairline (no bald gaps!)
	var cap_mesh: ArrayMesh = _make_lofted_body_mesh("anime_hair_cap_solid_v2", [
		[-0.07, 0.096, 0.088, -0.036],
		[-0.01, 0.114, 0.104, -0.024],
		[ 0.05, 0.120, 0.112, -0.018],
		[ 0.10, 0.114, 0.110, -0.012],
		[ 0.14, 0.088, 0.092, -0.008],
		[ 0.165, 0.032, 0.036, -0.006],
	], 22)
	_add_mesh(hair_root, cap_mesh, hair_mat)

	# Natural parted forehead bangs: 7 staggered overlapping curved ribbons hugging brow ridge
	var bang_specs: Array = [
		[-0.088, 0.120, 0.068, -0.106, 0.048, 0.102, 0.046, 0.016],
		[-0.062, 0.132, 0.084, -0.078, 0.050, 0.116, 0.044, 0.016],
		[-0.036, 0.138, 0.092, -0.048, 0.042, 0.122, 0.042, 0.015],
		[-0.008, 0.142, 0.096, -0.016, 0.046, 0.125, 0.038, 0.015],
		[ 0.018, 0.142, 0.096,  0.028, 0.054, 0.124, 0.040, 0.015],
		[ 0.048, 0.135, 0.090,  0.064, 0.046, 0.118, 0.044, 0.016],
		[ 0.076, 0.125, 0.074,  0.098, 0.044, 0.106, 0.046, 0.016],
	]
	for b_idx: int in range(bang_specs.size()):
		var sp: Array = bang_specs[b_idx]
		var rx0: float = float(sp[0]); var ry0: float = float(sp[1]); var rz0: float = float(sp[2])
		var rx1: float = float(sp[3]); var ry1: float = float(sp[4]); var rz1: float = float(sp[5])
		var bw: float = float(sp[6]); var bt: float = float(sp[7])
		var b_mid := Vector3(lerpf(rx0, rx1, 0.52), lerpf(ry0, ry1, 0.44) + 0.008, maxf(rz0, rz1) + 0.008)
		var b_tip := Vector3(rx1 + (0.008 if rx1 >= 0.0 else -0.006), ry1 - 0.024, rz1 - 0.008)
		var lock: ArrayMesh = _make_hair_lock_mesh([
			Vector3(rx0, ry0, rz0),
			b_mid,
			Vector3(rx1, ry1, rz1),
			b_tip,
		], [bw * 0.85, bw, bw * 0.65, 0.006], [bt, bt * 0.95, bt * 0.6, 0.004])
		var use_tip: bool = (archetype == "rook" and b_idx == 2)
		_add_mesh(hair_root, lock, tip_mat if use_tip else hair_mat)

	# Sleek temple & jawline-framing layered side locks (2 tiers per side for rich anime volume)
	for s_sign: int in [-1, 1]:
		var s: float = float(s_sign)
		var inner_side: ArrayMesh = _make_hair_lock_mesh([
			Vector3(s * 0.098, 0.118, 0.042),
			Vector3(s * 0.120, 0.048, 0.068),
			Vector3(s * 0.112, -0.040, 0.072),
			Vector3(s * 0.088, -0.118, 0.060),
		], [0.056, 0.062, 0.042, 0.007], [0.024, 0.026, 0.018, 0.005])
		var outer_side: ArrayMesh = _make_hair_lock_mesh([
			Vector3(s * 0.106, 0.112, 0.006),
			Vector3(s * 0.130, 0.032, 0.018),
			Vector3(s * 0.126, -0.058, 0.022),
			Vector3(s * 0.106, -0.145, 0.012),
		], [0.066, 0.072, 0.050, 0.008], [0.028, 0.030, 0.020, 0.006])
		_add_mesh(hair_root, inner_side, hair_mat)
		_add_mesh(hair_root, outer_side, hair_mat)

	# Dense two-tier layered back & crown hair (12 overlapping ribbons sweeping cleanly over nape!)
	var upper_angles: Array[float] = [-1.30, -0.88, -0.44, 0.0, 0.44, 0.88, 1.30]
	for ang_u: float in upper_angles:
		var sx: float = sin(ang_u)
		var cz: float = -cos(ang_u)
		var crown_lock: ArrayMesh = _make_hair_lock_mesh([
			Vector3(sx * 0.045, 0.148, cz * 0.038 - 0.008),
			Vector3(sx * 0.112, 0.082, cz * 0.112 - 0.012),
			Vector3(sx * 0.128, -0.012, cz * 0.132 - 0.014),
			Vector3(sx * 0.116, -0.108, cz * 0.126 - 0.018),
		], [0.072, 0.086, 0.068, 0.010], [0.026, 0.028, 0.020, 0.006])
		_add_mesh(hair_root, crown_lock, hair_mat)

	var lower_angles: Array[float] = [-1.05, -0.62, -0.22, 0.22, 0.62, 1.05]
	for ang_l: float in lower_angles:
		var sxl: float = sin(ang_l)
		var czl: float = -cos(ang_l)
		var drop: float = -0.178 if archetype != "lise" else -0.215
		var nape_lock: ArrayMesh = _make_hair_lock_mesh([
			Vector3(sxl * 0.085, 0.065, czl * 0.095 - 0.016),
			Vector3(sxl * 0.118, -0.018, czl * 0.122 - 0.022),
			Vector3(sxl * 0.122, -0.102, czl * 0.132 - 0.028),
			Vector3(sxl * 0.104, drop, czl * 0.122 - 0.036),
		], [0.078, 0.086, 0.066, 0.010], [0.024, 0.026, 0.018, 0.006])
		_add_mesh(hair_root, nape_lock, hair_mat)

	# Character-specific mature hairstyle accents (no goofy cartoon ahoge!)
	if archetype == "lise":
		for side: int in [-1, 1]:
			var s_f: float = float(side)
			_add_cyl(hair_root, Vector3(s_f * 0.105, -0.02, -0.088), 0.018, 0.018, 0.028, accent_mat, Vector3(0, 0, s_f * 20.0))
			var braid: ArrayMesh = _make_hair_lock_mesh([
				Vector3(s_f * 0.105, -0.02, -0.088),
				Vector3(s_f * 0.122, -0.11, -0.096),
				Vector3(s_f * 0.118, -0.22, -0.088),
				Vector3(s_f * 0.102, -0.32, -0.072),
			], [0.044, 0.050, 0.042, 0.008], [0.038, 0.042, 0.034, 0.008])
			_add_mesh(hair_root, braid, hair_mat)
	elif archetype == "cassian":
		# Refined low aristocratic nape ponytail with silver clasp
		_add_cyl(hair_root, Vector3(0.0, -0.045, -0.128), 0.024, 0.022, 0.032, accent_mat)
		var ponytail: ArrayMesh = _make_hair_lock_mesh([
			Vector3(0.0, -0.048, -0.130),
			Vector3(0.0, -0.145, -0.172),
			Vector3(0.01, -0.285, -0.188),
			Vector3(0.02, -0.435, -0.175),
		], [0.052, 0.076, 0.068, 0.012], [0.034, 0.046, 0.038, 0.008])
		_add_mesh(hair_root, ponytail, hair_mat)
	elif archetype == "sable":
		# Dark leather forehead tie/band + sharp short swept tail
		_add_cyl(hair_root, Vector3(0.0, 0.095, -0.008), 0.118, 0.122, 0.028, accent_mat)
		var tail: ArrayMesh = _make_hair_lock_mesh([
			Vector3(0.0, -0.015, -0.126),
			Vector3(0.0, -0.095, -0.168),
			Vector3(0.01, -0.205, -0.182),
		], [0.052, 0.064, 0.012], [0.028, 0.034, 0.008])
		_add_mesh(hair_root, tail, hair_mat)
	elif archetype == "isolde":
		# Aristocratic long swept silver-lilac layered back locks + silver circlet band
		_add_cyl(hair_root, Vector3(0.0, 0.098, -0.006), 0.117, 0.121, 0.016, accent_mat)
		for ang_iso: float in [-0.72, -0.36, 0.0, 0.36, 0.72]:
			var s_iso: float = sin(ang_iso)
			var c_iso: float = -cos(ang_iso)
			var long_lock: ArrayMesh = _make_hair_lock_mesh([
				Vector3(s_iso * 0.088, 0.042, c_iso * 0.104 - 0.014),
				Vector3(s_iso * 0.124, -0.095, c_iso * 0.146 - 0.022),
				Vector3(s_iso * 0.138, -0.265, c_iso * 0.162 - 0.034),
				Vector3(s_iso * 0.122, -0.455, c_iso * 0.150 - 0.046),
			], [0.072, 0.086, 0.074, 0.014], [0.022, 0.026, 0.020, 0.006])
			_add_mesh(hair_root, long_lock, hair_mat)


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
	var guard_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/spade_gold_guard.png"), Color(0.32, 0.22, 0.10, 1.0), Color(1.0, 0.88, 0.45, 1.0), false, null, Color(1.0, 0.72, 0.22, 1.0), 0.26)
	var spade_blade_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/spade_blade_mourner.png"), Color(0.20, 0.22, 0.30, 1.0), Color(1.0, 0.82, 0.35, 1.0), false, null, Color(1.0, 0.68, 0.18, 1.0), 0.22)
	var estoc_blade_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/estoc_blade_froststeel.png"), Color(0.18, 0.24, 0.38, 1.0), Color(0.65, 0.88, 1.0, 1.0), false, null, Color(0.45, 0.75, 1.0, 1.0), 0.28)
	var halberd_blade_mat: ShaderMaterial = _make_cel_mat(Color(1.0, 1.0, 1.0, 1.0), _load_tex_safe("res://assets/textures/weapons/halberd_blade_harrow.png"), Color(0.24, 0.12, 0.14, 1.0), Color(1.0, 0.45, 0.38, 1.0))
	var crimson_mat: ShaderMaterial = _make_cel_mat(Color(0.76, 0.18, 0.20, 1.0), _load_tex_safe("res://assets/textures/outfits/harrow_brigandine_red.png"), Color(0.28, 0.06, 0.08, 1.0))

	if weapon_kind == "spade":
		_add_cyl(w_root, Vector3(0.0, 0.05, 0.0), 0.026, 0.028, 1.38, wood_mat)
		_add_cyl(w_root, Vector3(0.0, 0.74, 0.0), 0.024, 0.024, 0.24, guard_mat, Vector3(0, 0, 90))
		_add_cyl(w_root, Vector3(0.0, -0.58, 0.0), 0.048, 0.052, 0.18, guard_mat)
		_add_box(w_root, Vector3(0.0, -0.84, 0.0), Vector3(0.30, 0.40, 0.028), spade_blade_mat)
		_add_spike(w_root, Vector3(0.0, -1.10, 0.0), Vector3(0.28, 0.18, 0.026), guard_mat, Vector3(180, 0, 0))
	elif weapon_kind == "halberd":
		_add_cyl(w_root, Vector3(0.0, 0.0, 0.0), 0.026, 0.026, 1.95, wood_mat)
		_add_spike(w_root, Vector3(0.0, 1.12, 0.0), Vector3(0.09, 0.36, 0.032), halberd_blade_mat)
		_add_box(w_root, Vector3(0.15, 0.88, 0.0), Vector3(0.28, 0.30, 0.024), halberd_blade_mat, Vector3(0, 0, 12))
		_add_cyl(w_root, Vector3(0.0, 0.72, 0.0), 0.055, 0.065, 0.14, crimson_mat)
	elif weapon_kind == "estoc":
		_add_cyl(w_root, Vector3(0.0, -0.25, 0.0), 0.022, 0.024, 0.30, wood_mat)
		_add_box(w_root, Vector3(0.0, -0.09, 0.0), Vector3(0.28, 0.04, 0.055), guard_mat)
		_add_box(w_root, Vector3(0.0, 0.58, 0.0), Vector3(0.048, 1.32, 0.018), estoc_blade_mat)
		_add_spike(w_root, Vector3(0.0, 1.30, 0.0), Vector3(0.048, 0.16, 0.018), estoc_blade_mat)

	return w_root


static func create_slash_arc(parent: Node3D, tex_path: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 16
	var r_inner: float = 0.78
	var r_outer: float = 1.92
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
	var bob: float = absf(cos(time_sec * 8.2)) * 0.036 * clampf(move_ratio, 0.0, 1.0) + sin(time_sec * 2.6) * 0.012
	torso.position.y = lerpf(torso.position.y, 0.96 + bob, minf(1.0, delta * 14.0))
	torso.rotation.x = lerpf(torso.rotation.x, 0.14 * move_ratio, minf(1.0, delta * 10.0))

	leg_l.rotation.x = lerpf(leg_l.rotation.x, stride * 0.68, minf(1.0, delta * 14.0))
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -stride * 0.68, minf(1.0, delta * 14.0))

	var wind_flutter: float = sin(time_sec * 6.4) * (0.05 + 0.10 * move_ratio)
	if coat:
		coat.rotation.x = lerpf(coat.rotation.x, -0.24 * move_ratio + wind_flutter * 0.6, minf(1.0, delta * 11.0))
	if scarf:
		scarf.rotation.x = lerpf(scarf.rotation.x, 0.34 * move_ratio + wind_flutter, minf(1.0, delta * 12.0))
		scarf.rotation.z = lerpf(scarf.rotation.z, cos(time_sec * 4.8) * 0.08, minf(1.0, delta * 10.0))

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
				"skin": Color.html("#fbd1b1"),
				"trousers": Color(0.16, 0.16, 0.22, 1.0),
				"rim": Color(1.0, 0.82, 0.36, 1.0),
			}
		"cassian":
			return {
				"scale": 1.04,
				"face_tex": "res://assets/textures/faces/cassian_face.png",
				"hair_tex": "res://assets/textures/hair/hair_cassian_silver_blue.png",
				"coat_tex": "res://assets/textures/outfits/cassian_coat_navy_gold.png",
				"inner_tex": "res://assets/textures/outfits/cassian_cape_filigree.png",
				"trim_tex": "res://assets/textures/outfits/cassian_sash_royal.png",
				"scarf_tex": "res://assets/textures/outfits/cassian_cape_filigree.png",
				"armor_tex": "res://assets/textures/outfits/cassian_pauldron_silver.png",
				"crest_tex": "res://assets/textures/eyes_decals/house_harrow_crest.png",
				"skin": Color.html("#f7e7da"),
				"trousers": Color(0.12, 0.14, 0.24, 1.0),
				"armored": true,
				"rim": Color(0.56, 0.84, 1.0, 1.0),
			}
		"harrow_captain":
			return {
				"scale": 1.10,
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
				"scale": 0.84,
				"face_tex": "res://assets/textures/faces/lise_face.png",
				"hair_tex": "res://assets/textures/hair/hair_lise_chestnut_warm.png",
				"coat_tex": "res://assets/textures/outfits/lise_dress_plaid.png",
				"inner_tex": "res://assets/textures/outfits/cloth_weave_ivory.png",
				"trim_tex": "res://assets/textures/outfits/lise_ribbon_gold.png",
				"scarf_tex": "res://assets/textures/outfits/lise_ribbon_gold.png",
				"crest_tex": "res://assets/textures/eyes_decals/ember_gold_crest.png",
				"skin": Color.html("#fbd7c1"),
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
				"skin": Color.html("#f3c19f"),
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
				"skin": Color.html("#dda984"),
				"trousers": Color(0.16, 0.14, 0.13, 1.0),
				"rim": Color(0.95, 0.78, 0.46, 1.0),
			}
		"thomas":
			return {
				"scale": 1.04,
				"face_tex": "res://assets/textures/faces/bram_face.png",
				"hair_tex": "res://assets/textures/hair/hair_lise_chestnut_warm.png",
				"coat_tex": "res://assets/textures/outfits/cloth_weave_dark.png",
				"inner_tex": "res://assets/textures/outfits/leather_worn_straps.png",
				"trim_tex": "res://assets/textures/outfits/rook_belt_tech_straps.png",
				"scarf_tex": "res://assets/textures/outfits/cloth_weave_dark.png",
				"crest_tex": "res://assets/textures/eyes_decals/unwritten_spade_sigil.png",
				"skin": Color.html("#d7a685"),
				"trousers": Color(0.14, 0.12, 0.11, 1.0),
				"rim": Color(0.88, 0.72, 0.44, 1.0),
			}
		"isolde":
			return {
				"scale": 0.96,
				"face_tex": "res://assets/textures/faces/isolde_face.png",
				"hair_tex": "res://assets/textures/hair/hair_isolde_silver_lilac.png",
				"coat_tex": "res://assets/textures/outfits/isolde_coat_silver_plum.png",
				"inner_tex": "res://assets/textures/outfits/cloth_weave_ivory.png",
				"trim_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"scarf_tex": "res://assets/textures/outfits/cassian_cape_filigree.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color.html("#f1d6cc"),
				"trousers": Color(0.16, 0.14, 0.22, 1.0),
				"armored": false,
				"rim": Color(0.86, 0.78, 0.98, 1.0),
			}
		"herald":
			return {
				"scale": 1.02,
				"face_tex": "res://assets/textures/faces/bram_face.png",
				"hair_tex": "res://assets/textures/hair/hair_bram_ash_grey.png",
				"coat_tex": "res://assets/textures/outfits/cassian_coat_navy_gold.png",
				"inner_tex": "res://assets/textures/outfits/cloth_weave_ivory.png",
				"trim_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"scarf_tex": "res://assets/textures/outfits/cassian_sash_royal.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color.html("#dda984"),
				"trousers": Color(0.12, 0.12, 0.18, 1.0),
				"rim": Color(0.95, 0.80, 0.45, 1.0),
			}
		"garrick":
			return {
				"scale": 1.08,
				"face_tex": "res://assets/textures/faces/harrow_face.png",
				"coat_tex": "res://assets/textures/outfits/aldric_surcoat_ash.png",
				"inner_tex": "res://assets/textures/outfits/cloth_weave_dark.png",
				"trim_tex": "res://assets/textures/outfits/metal_forged_iron.png",
				"scarf_tex": "res://assets/textures/outfits/harrow_cloak_tatter.png",
				"armor_tex": "res://assets/textures/outfits/harrow_pauldron_iron.png",
				"crest_tex": "res://assets/textures/eyes_decals/unwritten_spade_sigil.png",
				"skin": Color(0.88, 0.78, 0.72, 1.0),
				"trousers": Color(0.12, 0.12, 0.15, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.76, 0.78, 0.88, 1.0),
			}
		"corin":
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
				"trousers": Color(0.14, 0.12, 0.16, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(1.0, 0.42, 0.32, 1.0),
			}
		"vaunt_guard":
			return {
				"scale": 1.06,
				"face_tex": "res://assets/textures/faces/inquisitor_face.png",
				"coat_tex": "res://assets/textures/outfits/cassian_coat_navy_gold.png",
				"inner_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"trim_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"scarf_tex": "res://assets/textures/outfits/cassian_cape_filigree.png",
				"armor_tex": "res://assets/textures/outfits/cassian_pauldron_silver.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color(0.92, 0.84, 0.80, 1.0),
				"trousers": Color(0.12, 0.14, 0.22, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.76, 0.88, 1.0, 1.0),
			}
		"high_inquisitor":
			return {
				"scale": 1.12,
				"face_tex": "res://assets/textures/faces/inquisitor_face.png",
				"coat_tex": "res://assets/textures/outfits/inquisitor_robe_obsidian.png",
				"inner_tex": "res://assets/textures/outfits/isolde_coat_silver_plum.png",
				"trim_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"scarf_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"armor_tex": "res://assets/textures/outfits/inquisitor_trim_silver.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color(0.94, 0.86, 0.84, 1.0),
				"trousers": Color(0.08, 0.08, 0.14, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.86, 0.72, 1.0, 1.0),
			}
		"executor":
			return {
				"scale": 1.14,
				"face_tex": "res://assets/textures/faces/inquisitor_face.png",
				"coat_tex": "res://assets/textures/outfits/cloth_weave_dark.png",
				"inner_tex": "res://assets/textures/outfits/aldric_surcoat_ash.png",
				"trim_tex": "res://assets/textures/outfits/metal_forged_iron.png",
				"scarf_tex": "res://assets/textures/outfits/harrow_cloak_tatter.png",
				"armor_tex": "res://assets/textures/outfits/metal_forged_iron.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color(0.88, 0.80, 0.78, 1.0),
				"trousers": Color(0.09, 0.09, 0.12, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(0.68, 0.86, 0.92, 1.0),
			}
		"king_aldric":
			return {
				"scale": 1.10,
				"face_tex": "res://assets/textures/faces/bram_face.png",
				"hair_tex": "res://assets/textures/hair/hair_bram_ash_grey.png",
				"coat_tex": "res://assets/textures/outfits/isolde_royal_cloak.png",
				"inner_tex": "res://assets/textures/outfits/cloth_weave_ivory.png",
				"trim_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"scarf_tex": "res://assets/textures/outfits/cassian_sash_royal.png",
				"armor_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color(0.92, 0.82, 0.74, 1.0),
				"trousers": Color(0.14, 0.12, 0.20, 1.0),
				"armored": true,
				"rim": Color(1.0, 0.86, 0.44, 1.0),
			}
		"regent_varek":
			return {
				"scale": 1.16,
				"face_tex": "res://assets/textures/faces/harrow_face.png",
				"coat_tex": "res://assets/textures/outfits/inquisitor_robe_obsidian.png",
				"inner_tex": "res://assets/textures/outfits/harrow_brigandine_red.png",
				"trim_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"scarf_tex": "res://assets/textures/outfits/isolde_royal_cloak.png",
				"armor_tex": "res://assets/textures/outfits/metal_brushed_gold.png",
				"crest_tex": "res://assets/textures/eyes_decals/royal_register_seal.png",
				"skin": Color(0.90, 0.78, 0.74, 1.0),
				"trousers": Color(0.10, 0.08, 0.12, 1.0),
				"armored": true,
				"helmet": true,
				"rim": Color(1.0, 0.56, 0.24, 1.0),
			}
		_:
			return {
				"scale": 1.02,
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
