extends CharacterBody3D

signal stats_changed(hp: int, max_hp: int, posture: float, max_posture: float, ember: float, max_ember: float, stance_label: String)
signal enemy_locked(target: Node3D)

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
var dodge_speed: float = 10.5
var input_buffer_sec: float = 0.15
var parry_window_sec: float = 0.22

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _buffered_action: String = ""
var _buffer_timer: float = 0.0
var _parry_elapsed: float = -1.0
var _is_blocking: bool = false
var _is_dodging: bool = false
var _dodge_timer: float = 0.0
var _attack_timer: float = 0.0
var _combo_step: int = 0
var _locked_target: Node3D = null
var _touch_move_vec: Vector2 = Vector2.ZERO
var _face_materials: Array[ShaderMaterial] = []


func _ready() -> void:
	_data = DataRegistry.get_character("rook_halden")
	var stats: Dictionary = _data.get("stats", {})
	max_hp = int(stats.get("max_hp", 120))
	hp = max_hp
	max_posture = float(stats.get("max_posture", 100.0))
	max_ember = float(stats.get("max_ember", 100.0))
	ember = max_ember
	move_speed = float(stats.get("move_speed", 4.6))
	sprint_speed = float(stats.get("sprint_speed", 7.2))
	dodge_speed = float(stats.get("dodge_speed", 10.5))
	input_buffer_sec = float(stats.get("input_buffer_sec", 0.15))
	parry_window_sec = float(stats.get("parry_window_sec", 0.22))

	_try_load_vrm_or_spade()
	var impact := get_node_or_null(impact_controller_path)
	if impact != null and impact.has_method("register_camera"):
		impact.register_camera(camera)
	_emit_stats()


func _try_load_vrm_or_spade() -> void:
	var visual_cfg: Dictionary = _data.get("visual", {})
	var vrm_path := String(visual_cfg.get("vrm_path", ""))
	if vrm_path != "" and ResourceLoader.exists(vrm_path):
		var packed := load(vrm_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			visual_root.add_child(inst)
			if fallback_mesh:
				fallback_mesh.visible = false
			_collect_face_materials(inst)

	var weapon_path := String(_data.get("weapon", {}).get("asset_path", ""))
	if weapon_path != "" and ResourceLoader.exists(weapon_path):
		var w_packed := load(weapon_path) as PackedScene
		if w_packed != null:
			var w_inst := w_packed.instantiate()
			spade_pivot.add_child(w_inst)
			var fb_spade := spade_pivot.get_node_or_null("FallbackSpade")
			if fb_spade:
				fb_spade.visible = false


func _collect_face_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var mat := mi.get_surface_override_material(i)
			if mat is ShaderMaterial:
				_face_materials.append(mat as ShaderMaterial)
	for child in node.get_children():
		_collect_face_materials(child)


func set_touch_move(vec: Vector2) -> void:
	_touch_move_vec = vec


func rotate_camera_by(delta_look: Vector2) -> void:
	if camera_pivot == null:
		return
	camera_pivot.rotate_y(-delta_look.x * 0.0046)
	spring_arm.rotation.x = clampf(spring_arm.rotation.x - delta_look.y * 0.0036, -0.75, 0.45)


func queue_action(action_name: String) -> void:
	_buffered_action = action_name
	_buffer_timer = input_buffer_sec


func set_blocking(active: bool) -> void:
	if active and not _is_blocking:
		_parry_elapsed = 0.0
	_is_blocking = active
	if not active:
		_parry_elapsed = -1.0


func toggle_lock_on() -> void:
	if _locked_target != null:
		_locked_target = null
	else:
		_locked_target = get_node_or_null(target_enemy_path) as Node3D
	emit_signal("enemy_locked", _locked_target)


func cycle_stance() -> String:
	_stance_idx = (_stance_idx + 1) % _stances_order.size()
	_emit_stats()
	return get_active_stance_id()


func get_active_stance_id() -> String:
	return _stances_order[_stance_idx]


func get_active_stance_data() -> Dictionary:
	var stances: Dictionary = _data.get("stances", {})
	return stances.get(get_active_stance_id(), {})


func _unhandled_input(event: InputEvent) -> void:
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

	if _parry_elapsed >= 0.0:
		_parry_elapsed += delta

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

	# Consume buffered actions when free
	if _buffered_action != "" and _attack_timer <= 0.05 and not _is_dodging:
		var act := _buffered_action
		_buffered_action = ""
		_buffer_timer = 0.0
		_execute_action(act)

	# Movement
	if not _is_dodging:
		var input_dir := Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
		)
		if _touch_move_vec.length() > 0.05:
			input_dir = _touch_move_vec

		var speed := sprint_speed if input_dir.length() > 0.82 else move_speed
		if _is_blocking:
			speed *= 0.48

		if input_dir.length() > 0.05:
			var cam_basis := camera_pivot.global_transform.basis
			var dir := (cam_basis.x * input_dir.x + cam_basis.z * input_dir.y).normalized()
			dir.y = 0.0
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
			var target_angle := atan2(dir.x, dir.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_angle, minf(1.0, delta * 12.0))
		else:
			velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

	if _locked_target != null and is_instance_valid(_locked_target):
		var to_target := _locked_target.global_position - global_position
		to_target.y = 0.0
		if to_target.length() > 0.2:
			var lock_yaw := atan2(-to_target.x, -to_target.z)
			camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, lock_yaw, minf(1.0, delta * 7.5))

	# Regenerate ember slowly outside Overburn lock
	if ember < max_ember:
		ember = minf(max_ember, ember + 4.5 * delta)
	if posture > 0.0 and not _is_blocking:
		posture = maxf(0.0, posture - 9.0 * delta)

	_sync_head_shader_vectors()
	move_and_slide()


func _sync_head_shader_vectors() -> void:
	if _face_materials.is_empty():
		return
	var fwd := visual_root.global_transform.basis.z
	var rgt := visual_root.global_transform.basis.x
	for mat in _face_materials:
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
			_perform_echo_step()


func _face_target_if_close() -> void:
	var target: Node3D = _locked_target
	if target == null or not is_instance_valid(target):
		var candidate: Node3D = get_node_or_null(target_enemy_path) as Node3D
		if candidate != null and is_instance_valid(candidate):
			if global_position.distance_to(candidate.global_position) <= 4.5:
				target = candidate
	if target != null and is_instance_valid(target):
		var to_enemy: Vector3 = target.global_position - global_position
		to_enemy.y = 0.0
		if to_enemy.length() > 0.1:
			visual_root.rotation.y = atan2(to_enemy.x, to_enemy.z)


func _collect_melee_targets(max_range: float) -> Array[Node]:
	var hits: Array[Node] = []
	for body: Node in attack_hitbox.get_overlapping_bodies():
		if body.has_method("receive_rook_hit") and not hits.has(body):
			hits.append(body)
	var candidate: Node3D = get_node_or_null(target_enemy_path) as Node3D
	if candidate != null and is_instance_valid(candidate) and candidate.has_method("receive_rook_hit") and not hits.has(candidate):
		var to_target: Vector3 = candidate.global_position - global_position
		to_target.y = 0.0
		var dist: float = to_target.length()
		if dist <= max_range:
			var fwd: Vector3 = visual_root.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			if dist < 0.35 or fwd.dot(to_target.normalized()) >= 0.25:
				hits.append(candidate)
	return hits


func _perform_spade_attack(is_heavy: bool) -> void:
	_face_target_if_close()
	_attack_timer = 0.52 if is_heavy else 0.34
	_combo_step = (_combo_step + 1) % 3
	spade_pivot.rotation_degrees.y = -55.0 if _combo_step % 2 == 0 else 55.0
	var stance_data := get_active_stance_data()
	var base_dmg := 26.0 if is_heavy else 16.0
	var base_pos := 28.0 if is_heavy else 15.0

	for body: Node in _collect_melee_targets(2.7):
		var is_finisher := bool(body.get("is_posture_broken"))
		var dmg := CombatMath.compute_attack_damage(base_dmg, stance_data, is_heavy, is_finisher)
		var pos_dmg := CombatMath.compute_posture_damage(base_pos, stance_data, is_heavy)
		body.receive_rook_hit(dmg, pos_dmg, is_finisher)
		if is_finisher:
			var impact := get_node_or_null(impact_controller_path)
			if impact != null and impact.has_method("trigger_finisher_cutin"):
				impact.trigger_finisher_cutin("MOURNER — GRAVE SPLIT", camera)


func _perform_dodge() -> void:
	_is_dodging = true
	_dodge_timer = 0.28
	var fwd := visual_root.global_transform.basis.z.normalized()
	velocity.x = fwd.x * dodge_speed
	velocity.z = fwd.z * dodge_speed


func _perform_echo_step() -> void:
	var skills: Array = _data.get("gravefire_skills", [])
	if skills.is_empty():
		return
	var skill: Dictionary = skills[0]
	var cost := float(skill.get("ember_cost", 22))
	if ember < cost:
		return

	_face_target_if_close()
	ember -= cost
	var new_ob := CombatMath.compute_overburn_after_cast(GameState.overburn, skill, get_active_stance_id())
	GameState.overburn = new_ob
	GameState.adjust_meters(0, 0, 10)
	_perform_dodge()
	_attack_timer = 0.38

	if gravefire_vfx:
		gravefire_vfx.visible = true
		get_tree().create_timer(0.45).timeout.connect(func():
			if is_instance_valid(gravefire_vfx):
				gravefire_vfx.visible = false
		)

	for body: Node in _collect_melee_targets(3.1):
		body.receive_rook_hit(int(skill.get("damage", 32)), float(skill.get("posture_damage", 28)), false)

	var impact := get_node_or_null(impact_controller_path)
	if impact != null and impact.has_method("trigger_finisher_cutin"):
		impact.trigger_finisher_cutin("GRAVEFIRE — ECHO STEP", camera)
	_emit_stats()


func receive_enemy_attack(damage: int, posture_dmg: float, attacker: Node3D) -> void:
	if _is_dodging:
		return
	var outcome := CombatMath.evaluate_defend(
		_parry_elapsed,
		parry_window_sec,
		_is_blocking,
		damage,
		posture_dmg,
		get_active_stance_data()
	)
	var result := String(outcome["result"])
	if result == "parry":
		var impact := get_node_or_null(impact_controller_path)
		if impact != null and impact.has_method("trigger_parry_impact"):
			impact.trigger_parry_impact(camera)
		if attacker != null and attacker.has_method("receive_parry_recoil"):
			attacker.receive_parry_recoil(float(outcome["attacker_posture"]))
	else:
		hp = maxi(0, hp - int(outcome["hp_damage"]))
		posture = minf(max_posture, posture + float(outcome["self_posture"]))
		if hp == 0:
			hp = max_hp # Keep Step 1 benchmark playable without hard lockout
			GameState.set_objective("Rook recovered. Press Parry on the Bailiff's glowing swing.")
	_emit_stats()


func _emit_stats() -> void:
	var stance_label := String(get_active_stance_data().get("label", "Digger"))
	emit_signal("stats_changed", hp, max_hp, posture, max_posture, ember, max_ember, stance_label)
