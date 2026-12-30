extends CharacterBody3D

signal stats_changed(hp: int, max_hp: int, posture: float, max_posture: float, ember: float, max_ember: float, stance_label: String)
signal enemy_locked(target: Node3D)
signal interact_requested
signal player_defeated

@export var impact_controller_path: NodePath
@export var target_enemy_path: NodePath

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var visual_root: Node3D = $VisualRoot
@onready var fallback_mesh: MeshInstance3D = $VisualRoot/FallbackBody
@onready var spade_pivot: Node3D = $VisualRoot/SpadePivot
@onready var gravefire_vfx: MeshInstance3D = $VisualRoot/GravefireBurst
@onready var attack_hitbox: Area3D = $VisualRoot/AttackHitbox

var _data: Dictionary = {}
var _stances_order: Array[String] = ["digger", "knight", "cinder"]
var _stance_idx: int = 0

var hp: int = 120
var max_hp: int = 120
var posture: float = 0.0
var max_posture: float = 100.0
var ember: float = 100.0
var max_ember: float = 100.0

var move_speed: float = 4.6
var sprint_speed: float = 7.2
var dodge_speed: float = 10.8
var input_buffer_sec: float = 0.15
var parry_window_sec: float = 0.22
var movement_frozen: bool = false
var is_defeated: bool = false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _buffered_action: String = ""
var _buffer_timer: float = 0.0
var _parry_elapsed: float = -1.0
var _is_blocking: bool = false
var _is_dodging: bool = false
var _dodge_timer: float = 0.0
var _counter_window_timer: float = 0.0
var _attack_timer: float = 0.0
var _combo_step: int = 0
var _locked_target: Node3D = null
var _touch_move_vec: Vector2 = Vector2.ZERO
var _face_materials: Array[ShaderMaterial] = []
var _stylized_rig: Dictionary = {}
var _anim_time: float = 0.0
var _slash_arc_gold: MeshInstance3D = null
var _slash_arc_ember: MeshInstance3D = null
var _slash_hide_timer: float = 0.0


func _ready() -> void:
	_data = DataRegistry.get_character("rook_halden")
	var stats: Dictionary = _data.get("stats", {}) as Dictionary
	max_hp = int(stats.get("max_hp", 120))
	hp = max_hp
	max_posture = float(stats.get("max_posture", 100.0))
	move_speed = float(stats.get("move_speed", 4.6))
	sprint_speed = float(stats.get("sprint_speed", 7.2))
	dodge_speed = float(stats.get("dodge_speed", 10.8))
	input_buffer_sec = float(stats.get("input_buffer_sec", 0.15))
	_refresh_skill_derived_stats()
	ember = max_ember

	GameState.skills_changed.connect(_refresh_skill_derived_stats)
	GameState.settings_changed.connect(_refresh_skill_derived_stats)
	GameState.story_flags_changed.connect(_on_story_flags_changed)
	_try_load_vrm_or_spade()
	var impact: Node = get_node_or_null(impact_controller_path)
	if impact != null and impact.has_method("register_camera"):
		impact.register_camera(camera)
	_emit_stats()


func _on_story_flags_changed() -> void:
	if not GameState.has_magic_awakened() and get_active_stance_id() == "cinder":
		_stance_idx = 0
	_emit_stats()


func _refresh_skill_derived_stats() -> void:
	var stats: Dictionary = _data.get("stats", {}) as Dictionary
	parry_window_sec = float(stats.get("parry_window_sec", 0.22)) + GameState.get_skill_bonus("bonus_parry_window", 0.0) + GameState.parry_window_bonus
	max_ember = float(stats.get("max_ember", 100.0)) + GameState.get_skill_bonus("bonus_max_ember", 0.0)
	ember = minf(ember, max_ember)
	_emit_stats()


func _try_load_vrm_or_spade() -> void:
	var vrm_loaded: bool = false
	var visual_cfg: Dictionary = _data.get("visual", {}) as Dictionary
	var vrm_path: String = String(visual_cfg.get("vrm_path", ""))
	if vrm_path != "" and ResourceLoader.exists(vrm_path):
		var packed: PackedScene = load(vrm_path) as PackedScene
		if packed != null:
			var inst: Node = packed.instantiate()
			visual_root.add_child(inst)
			if fallback_mesh:
				fallback_mesh.visible = false
			_collect_face_materials(inst)
			vrm_loaded = true

	if not vrm_loaded:
		if fallback_mesh:
			fallback_mesh.visible = false
		_stylized_rig = StylizedRigBuilder.build_character_rig(visual_root, "rook")
		var f_mats: Array = _stylized_rig.get("face_materials", []) as Array
		for fm: Variant in f_mats:
			if fm is ShaderMaterial:
				_face_materials.append(fm as ShaderMaterial)

	var weapon_loaded: bool = false
	var w_dict: Dictionary = _data.get("weapon", {}) as Dictionary
	var weapon_path: String = String(w_dict.get("asset_path", ""))
	if weapon_path != "" and ResourceLoader.exists(weapon_path):
		var w_packed: PackedScene = load(weapon_path) as PackedScene
		if w_packed != null:
			var w_inst: Node = w_packed.instantiate()
			spade_pivot.add_child(w_inst)
			var fb_spade: Node = spade_pivot.get_node_or_null("FallbackSpade")
			if fb_spade:
				fb_spade.visible = false
			weapon_loaded = true

	if not weapon_loaded:
		var fb_spade: Node = spade_pivot.get_node_or_null("FallbackSpade")
		if fb_spade:
			fb_spade.visible = false
		StylizedRigBuilder.build_weapon_mesh(spade_pivot, "spade")

	_slash_arc_gold = StylizedRigBuilder.create_slash_arc(visual_root, "res://assets/textures/vfx/slash_arc_gold.png")
	_slash_arc_ember = StylizedRigBuilder.create_slash_arc(visual_root, "res://assets/textures/vfx/slash_arc_black_ember.png")


func _collect_face_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		for i: int in range(mi.get_surface_override_material_count()):
			var mat: Material = mi.get_surface_override_material(i)
			if mat is ShaderMaterial:
				_face_materials.append(mat as ShaderMaterial)
	for child: Node in node.get_children():
		_collect_face_materials(child)


func set_target_enemy(enemy_node: Node3D) -> void:
	if enemy_node == null:
		target_enemy_path = NodePath("")
		if _locked_target != null:
			_locked_target = null
			emit_signal("enemy_locked", null)
		return
	target_enemy_path = get_path_to(enemy_node)
	if _locked_target != null and not is_instance_valid(_locked_target):
		_locked_target = null
		emit_signal("enemy_locked", null)


func set_touch_move(vec: Vector2) -> void:
	_touch_move_vec = vec


func rotate_camera_by(delta_look: Vector2) -> void:
	if camera_pivot == null:
		return
	camera_pivot.rotate_y(-delta_look.x * 0.0046)
	spring_arm.rotation.x = clampf(spring_arm.rotation.x - delta_look.y * 0.0036, -0.75, 0.45)


func queue_action(action_name: String) -> void:
	if movement_frozen or is_defeated:
		return
	_buffered_action = action_name
	_buffer_timer = input_buffer_sec


func set_blocking(active: bool) -> void:
	if is_defeated:
		_is_blocking = false
		return
	if active and not _is_blocking:
		_parry_elapsed = 0.0
	_is_blocking = active
	if not active:
		_parry_elapsed = -1.0


func toggle_lock_on() -> void:
	if _locked_target != null:
		if is_instance_valid(_locked_target) and _locked_target.has_method("set_locked"):
			_locked_target.set_locked(false)
		_locked_target = null
	else:
		var cand: Node3D = _find_nearest_active_enemy(18.0)
		if cand == null:
			cand = get_node_or_null(target_enemy_path) as Node3D
		_locked_target = cand
		if _locked_target != null and _locked_target.has_method("set_locked"):
			_locked_target.set_locked(true)
	emit_signal("enemy_locked", _locked_target)


func cycle_stance() -> String:
	var max_n: int = _stances_order.size() if GameState.has_magic_awakened() else 2
	_stance_idx = (_stance_idx + 1) % max_n
	AudioManager.play_sfx("ui")
	_emit_stats()
	return get_active_stance_id()


func get_active_stance_id() -> String:
	return _stances_order[_stance_idx]


func get_active_stance_data() -> Dictionary:
	var stances: Dictionary = _data.get("stances", {}) as Dictionary
	return stances.get(get_active_stance_id(), {}) as Dictionary


func cool_overburn_at_shrine() -> void:
	GameState.cool_overburn(100.0)
	hp = max_hp
	ember = max_ember
	posture = 0.0
	is_defeated = false
	movement_frozen = false
	visual_root.rotation_degrees.x = 0.0
	_emit_stats()


func reset_after_defeat(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	hp = max_hp
	ember = max_ember
	posture = 0.0
	is_defeated = false
	movement_frozen = false
	_is_blocking = false
	_is_dodging = false
	_attack_timer = 0.0
	_counter_window_timer = 0.0
	visual_root.rotation_degrees.x = 0.0
	_emit_stats()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("echo_sight"):
		emit_signal("interact_requested")
	if movement_frozen or is_defeated:
		return
	if event.is_action_pressed("attack_light"):
		queue_action("attack_light")
	elif event.is_action_pressed("attack_heavy"):
		queue_action("attack_heavy")
	elif event.is_action_pressed("dodge"):
		queue_action("dodge")
	elif event.is_action_pressed("gravefire_1"):
		queue_action("gravefire_1")
	elif event.is_action_pressed("stance_next"):
		cycle_stance()
	elif event.is_action_pressed("lock_on"):
		toggle_lock_on()
	elif event.is_action_pressed("parry"):
		set_blocking(true)
	elif event.is_action_released("parry"):
		set_blocking(false)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if movement_frozen or is_defeated:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if _parry_elapsed >= 0.0:
		_parry_elapsed += delta

	if _counter_window_timer > 0.0:
		_counter_window_timer -= delta

	if _buffer_timer > 0.0:
		_buffer_timer -= delta
		if _buffer_timer <= 0.0:
			_buffered_action = ""

	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		if _dodge_timer <= 0.0:
			_is_dodging = false

	if _attack_timer > 0.0:
		_attack_timer -= delta
		spade_pivot.rotation_degrees.x = lerpf(spade_pivot.rotation_degrees.x, -45.0, minf(1.0, delta * 18.0))
	else:
		spade_pivot.rotation_degrees.x = lerpf(spade_pivot.rotation_degrees.x, 15.0, minf(1.0, delta * 12.0))

	if _buffered_action != "" and _attack_timer <= 0.05 and not _is_dodging:
		var act: String = _buffered_action
		_buffered_action = ""
		_buffer_timer = 0.0
		_execute_action(act)

	if not _is_dodging:
		var input_dir: Vector2 = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
		)
		if _touch_move_vec.length() > 0.05:
			input_dir = _touch_move_vec

		var speed: float = sprint_speed if input_dir.length() > 0.82 else move_speed
		if _is_blocking:
			speed *= 0.48

		if input_dir.length() > 0.05:
			var cam_basis: Basis = camera_pivot.global_transform.basis
			var dir: Vector3 = (cam_basis.x * input_dir.x + cam_basis.z * input_dir.y).normalized()
			dir.y = 0.0
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
			var target_angle: float = atan2(dir.x, dir.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_angle, minf(1.0, delta * 12.0))
		else:
			velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

	if _locked_target != null:
		if not is_instance_valid(_locked_target) or int(_locked_target.get("hp")) <= 0:
			_locked_target = null
			emit_signal("enemy_locked", null)
		else:
			var to_target: Vector3 = _locked_target.global_position - global_position
			to_target.y = 0.0
			if to_target.length() > 0.2:
				var lock_yaw: float = atan2(-to_target.x, -to_target.z)
				camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, lock_yaw, minf(1.0, delta * 7.5))

	if ember < max_ember and GameState.has_magic_awakened():
		var regen: float = 4.5 + (2.0 if GameState.has_skill("gravefire_ember_well") else 0.0)
		ember = minf(max_ember, ember + regen * delta)
	if posture > 0.0 and not _is_blocking:
		posture = maxf(0.0, posture - 9.0 * delta)

	if _slash_hide_timer > 0.0:
		_slash_hide_timer -= delta
		if _slash_hide_timer <= 0.0:
			if _slash_arc_gold != null:
				_slash_arc_gold.visible = false
			if _slash_arc_ember != null:
				_slash_arc_ember.visible = false

	_anim_time += delta
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	StylizedRigBuilder.animate_rig(
		_stylized_rig,
		clampf(horiz_speed / maxf(1.0, sprint_speed), 0.0, 1.0),
		_attack_timer > 0.0,
		_is_blocking,
		_anim_time,
		delta
	)
	_update_rook_face_expression()

	_sync_head_shader_vectors()
	move_and_slide()


func _sync_head_shader_vectors() -> void:
	if _face_materials.is_empty():
		return
	var fwd: Vector3 = visual_root.global_transform.basis.z
	var rgt: Vector3 = visual_root.global_transform.basis.x
	for mat: ShaderMaterial in _face_materials:
		mat.set_shader_parameter("head_forward", fwd)
		mat.set_shader_parameter("head_right", rgt)


func _execute_action(action_name: String) -> void:
	match action_name:
		"attack_light":
			_perform_spade_attack(false)
		"attack_heavy":
			_perform_spade_attack(true)
		"dodge":
			_perform_dodge()
		"gravefire_1":
			if GameState.has_magic_awakened():
				_perform_gravefire_skill(0, false)
		"gravefire_2":
			if GameState.has_magic_awakened() and GameState.has_skill("gravefire_buried_hands"):
				_perform_gravefire_skill(1, true)
		"gravefire_3":
			if GameState.has_magic_awakened() and GameState.has_skill("gravefire_hollow_bell"):
				_perform_hollow_bell()


func _find_nearest_active_enemy(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d: float = max_dist
	for node: Node in get_tree().get_nodes_in_group("harrow_enemies"):
		if node is Node3D and is_instance_valid(node) and int(node.get("hp")) > 0 and bool(node.get("combat_engaged")):
			var d: float = global_position.distance_to((node as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = node as Node3D
	if best != null:
		return best
	var fallback: Node3D = get_node_or_null(target_enemy_path) as Node3D
	if fallback != null and is_instance_valid(fallback) and int(fallback.get("hp")) > 0 and bool(fallback.get("combat_engaged")):
		if global_position.distance_to(fallback.global_position) <= max_dist:
			return fallback
	return null


func _face_target_if_close() -> void:
	var target: Node3D = _locked_target
	if target == null or not is_instance_valid(target) or int(target.get("hp")) <= 0:
		target = _find_nearest_active_enemy(4.8)
	if target != null and is_instance_valid(target):
		var to_enemy: Vector3 = target.global_position - global_position
		to_enemy.y = 0.0
		if to_enemy.length() > 0.1:
			visual_root.rotation.y = atan2(to_enemy.x, to_enemy.z)


func _collect_melee_targets(max_range: float) -> Array[Node]:
	var hits: Array[Node] = []
	for body: Node in attack_hitbox.get_overlapping_bodies():
		if body.has_method("receive_rook_hit") and int(body.get("hp")) > 0 and bool(body.get("combat_engaged")) and not hits.has(body):
			hits.append(body)
	var candidate: Node3D = _find_nearest_active_enemy(max_range)
	if candidate != null and candidate.has_method("receive_rook_hit") and not hits.has(candidate):
		var to_target: Vector3 = candidate.global_position - global_position
		to_target.y = 0.0
		var dist: float = to_target.length()
		var fwd: Vector3 = visual_root.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		if dist < 0.35 or fwd.dot(to_target.normalized()) >= 0.25:
			hits.append(candidate)
	return hits


func _perform_spade_attack(is_heavy: bool) -> void:
	_face_target_if_close()
	_attack_timer = 0.56 if is_heavy else 0.38
	_combo_step = (_combo_step + 1) % 3
	spade_pivot.rotation_degrees.y = -55.0 if _combo_step % 2 == 0 else 55.0
	_flash_slash_arc(GameState.has_magic_awakened() and (is_heavy or get_active_stance_id() == "cinder"))
	AudioManager.play_sfx("swing")

	var stance_data: Dictionary = get_active_stance_data()
	var base_dmg: float = 28.0 if is_heavy else 15.0
	var base_pos: float = 34.0 if is_heavy else 14.0
	var bonus_dmg: float = GameState.get_skill_bonus("bonus_damage_mult", 0.0)
	var bonus_pos: float = GameState.get_skill_bonus("bonus_posture_mult", 0.0)
	var is_counter: bool = _counter_window_timer > 0.0
	if is_counter:
		_counter_window_timer = 0.0

	for body: Node in _collect_melee_targets(2.8):
		var is_finisher: bool = bool(body.get("is_posture_broken"))
		var dmg: int = CombatMath.compute_attack_damage(base_dmg, stance_data, is_heavy, is_finisher, bonus_dmg, is_counter)
		var pos_dmg: float = CombatMath.compute_posture_damage(base_pos, stance_data, is_heavy, bonus_pos, is_counter)
		body.receive_rook_hit(dmg, pos_dmg, is_finisher, is_heavy or is_counter)
		AudioManager.play_sfx("hit")
		AudioManager.vibrate(40 if (is_heavy or is_finisher or is_counter) else 18)
		if is_finisher:
			var impact: Node = get_node_or_null(impact_controller_path)
			if impact != null and impact.has_method("trigger_finisher_cutin"):
				impact.trigger_finisher_cutin("MOURNER — GRAVE SPLIT", camera)


func _flash_slash_arc(use_ember: bool) -> void:
	var arc: MeshInstance3D = _slash_arc_ember if use_ember else _slash_arc_gold
	var other: MeshInstance3D = _slash_arc_gold if use_ember else _slash_arc_ember
	if other != null:
		other.visible = false
	if arc != null:
		var roll_angles: Array[float] = [-26.0, 28.0, 8.0]
		arc.rotation_degrees = Vector3(0.0, 0.0, roll_angles[_combo_step % 3])
		arc.scale = Vector3(1.18, 1.0, 1.18) if use_ember else Vector3(1.0, 1.0, 1.0)
		arc.visible = true
		_slash_hide_timer = 0.22


func _update_rook_face_expression() -> void:
	if _stylized_rig.is_empty():
		return
	var face_path: String = "res://assets/textures/faces/rook_face.png"
	if GameState.has_magic_awakened() and (GameState.overburn >= 50.0 or get_active_stance_id() == "cinder"):
		face_path = "res://assets/textures/faces/rook_face_overburn.png"
	elif _attack_timer > 0.0 or _is_blocking:
		face_path = "res://assets/textures/faces/rook_face_fierce.png"
	StylizedRigBuilder.set_face_texture(_stylized_rig, face_path)


func _perform_dodge() -> void:
	_is_dodging = true
	_dodge_timer = 0.30
	_counter_window_timer = 1.05
	var fwd: Vector3 = visual_root.global_transform.basis.z.normalized()
	velocity.x = fwd.x * dodge_speed
	velocity.z = fwd.z * dodge_speed
	AudioManager.play_sfx("dodge")
	AudioManager.vibrate(14)


func _perform_gravefire_skill(skill_index: int, is_restrain: bool) -> void:
	if not GameState.has_magic_awakened():
		return
	var skills: Array = _data.get("gravefire_skills", []) as Array
	if skill_index < 0 or skill_index >= skills.size():
		return
	var skill: Dictionary = skills[skill_index] as Dictionary
	var cost: float = float(skill.get("ember_cost", 22))
	if ember < cost:
		return

	_face_target_if_close()
	ember -= cost
	var ob_red: float = GameState.get_skill_bonus("overburn_reduction_mult", 0.0)
	var new_ob: float = CombatMath.compute_overburn_after_cast(GameState.overburn, skill, get_active_stance_id(), ob_red)
	GameState.overburn = new_ob
	GameState.adjust_meters(0, 0, 14 if is_restrain else 10)
	if not is_restrain:
		_perform_dodge()
	_attack_timer = 0.42
	_flash_slash_arc(true)
	AudioManager.play_sfx("gravefire")
	AudioManager.vibrate(45)

	if gravefire_vfx:
		gravefire_vfx.visible = true
		get_tree().create_timer(0.55).timeout.connect(func():
			if is_instance_valid(gravefire_vfx):
				gravefire_vfx.visible = false
		)

	var range_m: float = 4.2 if is_restrain else 3.2
	for body: Node in _collect_melee_targets(range_m):
		body.receive_rook_hit(int(skill.get("damage", 28)), float(skill.get("posture_damage", 28)), false, true)
		if is_restrain and body.has_method("apply_buried_hands_restrain"):
			body.apply_buried_hands_restrain(2.2)

	var impact: Node = get_node_or_null(impact_controller_path)
	if impact != null and impact.has_method("trigger_finisher_cutin"):
		var label: String = "GRAVEFIRE — BURIED HANDS" if is_restrain else "GRAVEFIRE — ECHO STEP"
		impact.trigger_finisher_cutin(label, camera)
	_emit_stats()


func _perform_hollow_bell() -> void:
	if not GameState.has_magic_awakened() or not GameState.has_skill("gravefire_hollow_bell"):
		return
	var skills: Array = _data.get("gravefire_skills", []) as Array
	var skill: Dictionary = {}
	for s_v: Variant in skills:
		var sd: Dictionary = s_v as Dictionary
		if String(sd.get("id", "")) == "hollow_bell":
			skill = sd
			break
	if skill.is_empty():
		return
	var cost: float = float(skill.get("ember_cost", 34))
	if ember < cost:
		return

	_face_target_if_close()
	ember -= cost
	var ob_red: float = GameState.get_skill_bonus("overburn_reduction_mult", 0.0)
	GameState.overburn = CombatMath.compute_overburn_after_cast(GameState.overburn, skill, get_active_stance_id(), ob_red)
	GameState.adjust_meters(0, 0, 16)
	_attack_timer = 0.50
	_flash_slash_arc(true)
	AudioManager.play_sfx("hollow_bell")
	AudioManager.vibrate(75)

	if gravefire_vfx:
		gravefire_vfx.visible = true
		get_tree().create_timer(0.65).timeout.connect(func():
			if is_instance_valid(gravefire_vfx):
				gravefire_vfx.visible = false
		)

	# AoE shockwave breaks guards & deals heavy posture damage within 5.0m
	var dmg: int = int(skill.get("damage", 38))
	var pos_dmg: float = float(skill.get("posture_damage", 62.0))
	for node: Node in get_tree().get_nodes_in_group("harrow_enemies"):
		if node is Node3D and is_instance_valid(node) and int(node.get("hp")) > 0 and bool(node.get("combat_engaged")):
			if global_position.distance_to((node as Node3D).global_position) <= 5.0:
				node.receive_rook_hit(dmg, pos_dmg, false, true)
				if node.has_method("apply_hollow_bell_break"):
					node.apply_hollow_bell_break(pos_dmg * 0.65)

	var impact: Node = get_node_or_null(impact_controller_path)
	if impact != null and impact.has_method("trigger_finisher_cutin"):
		impact.trigger_finisher_cutin("GRAVEFIRE — HOLLOW BELL", camera)
	_emit_stats()


func receive_enemy_attack(damage: int, posture_dmg: float, attacker: Node3D, parryable: bool = true) -> void:
	if is_defeated:
		return
	if _is_dodging:
		_counter_window_timer = 1.4
		AudioManager.play_sfx("dodge")
		return
	var outcome: Dictionary = CombatMath.evaluate_defend(
		_parry_elapsed,
		parry_window_sec,
		_is_blocking,
		damage,
		posture_dmg,
		get_active_stance_data(),
		parryable
	)
	var result: String = String(outcome["result"])
	if result == "parry":
		_counter_window_timer = 1.65
		AudioManager.play_sfx("parry")
		AudioManager.vibrate(55)
		var impact: Node = get_node_or_null(impact_controller_path)
		if impact != null and impact.has_method("trigger_parry_impact"):
			impact.trigger_parry_impact(camera)
		if attacker != null and attacker.has_method("receive_parry_recoil"):
			attacker.receive_parry_recoil(float(outcome["attacker_posture"]))
	elif result == "block":
		AudioManager.play_sfx("guard")
		AudioManager.vibrate(24)
		hp = maxi(0, hp - int(outcome["hp_damage"]))
		posture = minf(max_posture, posture + float(outcome["self_posture"]))
	else:
		AudioManager.play_sfx("hit")
		AudioManager.vibrate(65)
		hp = maxi(0, hp - int(outcome["hp_damage"]))
		posture = minf(max_posture, posture + float(outcome["self_posture"]))

	if hp == 0 and not is_defeated:
		is_defeated = true
		movement_frozen = true
		_is_blocking = false
		visual_root.rotation_degrees.x = -80.0
		AudioManager.play_sfx("defeat")
		AudioManager.vibrate(140)
		emit_signal("player_defeated")
	_emit_stats()


func _emit_stats() -> void:
	var stance_label: String = String(get_active_stance_data().get("label", "Digger"))
	emit_signal("stats_changed", hp, max_hp, posture, max_posture, ember, max_ember, stance_label)
