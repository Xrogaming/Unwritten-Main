extends CharacterBody3D

signal enemy_stats_changed(enemy_name: String, hp: int, max_hp: int, posture: float, max_posture: float, broken: bool)
signal enemy_defeated(enemy_id: String)
signal boss_phase_changed(phase_num: int, cutin_title: String)

@export var enemy_id: String = "harrow_warden_scout"
@export var player_path: NodePath

@onready var visual_root: Node3D = $VisualRoot
@onready var fallback_mesh: MeshInstance3D = $VisualRoot/FallbackBody
@onready var telegraph_glow: MeshInstance3D = $VisualRoot/TelegraphRing
@onready var weapon_pivot: Node3D = $VisualRoot/WeaponPivot

enum State { IDLE, CHASE, WINDUP, ACTIVE, RECOVERY, STAGGERED, RESTRAINED, DEFEATED }

var _data: Dictionary = {}
var _attacks: Array = []
var _attack_idx: int = 0
var _current_attack: Dictionary = {}

var enemy_name: String = "House Harrow Bailiff"
var hp: int = 180
var max_hp: int = 180
var posture: float = 0.0
var max_posture: float = 90.0
var move_speed: float = 3.4
var aggro_range: float = 14.0
var attack_range: float = 2.4

var is_boss: bool = false
var phase: int = 1
var _phase2_hp_ratio: float = 0.55
var _phase2_cutin: String = "HEIR OF HARROW — IRON TEMPER"

var state: State = State.IDLE
var is_posture_broken: bool = false
var combat_engaged: bool = false
var _state_timer: float = 0.0
var _hit_applied_this_swing: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _stylized_rig: Dictionary = {}
var _anim_time: float = 0.0
var _slash_arc: MeshInstance3D = null
var _lockon_ring: MeshInstance3D = null
var _slash_timer: float = 0.0


func _ready() -> void:
	load_enemy_config(enemy_id)


func load_enemy_config(id_str: String) -> void:
	enemy_id = id_str
	_data = DataRegistry.get_enemy(enemy_id)
	enemy_name = String(_data.get("name", "House Harrow Bailiff"))
	var stats: Dictionary = _data.get("stats", {})
	max_hp = int(stats.get("max_hp", 180))
	hp = max_hp
	max_posture = float(stats.get("max_posture", 90.0))
	posture = 0.0
	move_speed = float(stats.get("move_speed", 3.4))
	aggro_range = float(stats.get("aggro_range", 14.0))
	attack_range = float(stats.get("attack_range", 2.4))
	_attacks = _data.get("attacks", [])
	is_boss = bool(_data.get("is_boss", false))
	phase = 1
	_phase2_hp_ratio = float(_data.get("phase2_hp_ratio", 0.55))
	_phase2_cutin = String(_data.get("phase2_cutin", "HEIR OF HARROW — IRON TEMPER"))
	is_posture_broken = false
	state = State.IDLE
	_try_load_vrm()
	if telegraph_glow:
		telegraph_glow.visible = false
	_emit_stats()


func _try_load_vrm() -> void:
	var old_rig: Node = visual_root.get_node_or_null("StylizedRig")
	if old_rig != null:
		old_rig.queue_free()
	var old_w: Node = weapon_pivot.get_node_or_null("StylizedWeapon")
	if old_w != null:
		old_w.queue_free()

	var vrm_loaded: bool = false
	var visual_cfg: Dictionary = _data.get("visual", {})
	var vrm_path: String = String(visual_cfg.get("vrm_path", ""))
	if vrm_path != "" and ResourceLoader.exists(vrm_path):
		var packed: PackedScene = load(vrm_path) as PackedScene
		if packed != null:
			var inst: Node = packed.instantiate()
			visual_root.add_child(inst)
			if fallback_mesh:
				fallback_mesh.visible = false
			vrm_loaded = true

	if not vrm_loaded:
		if fallback_mesh:
			fallback_mesh.visible = false
		var arch: String = "harrow_scout"
		var wkind: String = "halberd"
		if enemy_id == "boss_cassian_veyre":
			arch = "cassian"
			wkind = "estoc"
		elif enemy_id == "harrow_warden_captain":
			arch = "harrow_captain"
		elif enemy_id == "tithe_inquisitor":
			arch = "inquisitor"
		elif enemy_id == "tourney_halberdier":
			arch = "corin"
			wkind = "halberd"
		elif enemy_id == "hedge_knight_ash":
			arch = "aldric"
			wkind = "estoc"
		elif enemy_id == "boss_ser_corin_harrow":
			arch = "corin"
			wkind = "halberd"
		elif enemy_id == "boss_isolde_vael":
			arch = "isolde"
			wkind = "estoc"
		_stylized_rig = StylizedRigBuilder.build_character_rig(visual_root, arch)
		var fb_halberd: Node = weapon_pivot.get_node_or_null("FallbackHalberd")
		if fb_halberd:
			fb_halberd.visible = false
		StylizedRigBuilder.build_weapon_mesh(weapon_pivot, wkind)

		var slash_tex: String = "res://assets/textures/vfx/slash_arc_gold.png"
		if arch == "cassian" or arch == "isolde":
			slash_tex = "res://assets/textures/vfx/slash_arc_steel_blue.png"
		elif arch == "inquisitor" or arch == "aldric":
			slash_tex = "res://assets/textures/vfx/slash_arc_black_ember.png"
		if _slash_arc != null:
			_slash_arc.queue_free()
		_slash_arc = StylizedRigBuilder.create_slash_arc(visual_root, slash_tex)
		if _lockon_ring != null:
			_lockon_ring.queue_free()
		_lockon_ring = StylizedRigBuilder.create_lockon_ring(visual_root)


func begin_duel() -> void:
	combat_engaged = true
	if state == State.IDLE:
		state = State.CHASE


func set_locked(locked: bool) -> void:
	if _lockon_ring != null:
		_lockon_ring.visible = locked and hp > 0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if state == State.DEFEATED:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var player: Node3D = get_node_or_null(player_path) as Node3D
	if player == null or not combat_engaged:
		move_and_slide()
		return

	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	var dist: float = to_player.length()

	match state:
		State.IDLE:
			if dist <= aggro_range:
				state = State.CHASE
		State.CHASE:
			if dist > attack_range:
				var dir: Vector3 = to_player.normalized()
				var spd: float = move_speed * (1.22 if phase >= 2 else 1.0)
				velocity.x = dir.x * spd
				velocity.z = dir.z * spd
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 9.0))
			else:
				_start_next_attack(to_player)
		State.WINDUP:
			velocity.x = 0.0
			velocity.z = 0.0
			weapon_pivot.rotation_degrees.x = lerpf(weapon_pivot.rotation_degrees.x, -75.0, minf(1.0, delta * 10.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.ACTIVE
				_state_timer = float(_current_attack.get("active_sec", 0.18))
				_hit_applied_this_swing = false
				if telegraph_glow:
					telegraph_glow.visible = false
				if _slash_arc != null:
					_slash_arc.rotation_degrees = Vector3(0.0, 0.0, -24.0 if (_attack_idx % 2 == 0) else 24.0)
					_slash_arc.visible = true
					_slash_timer = 0.20
		State.ACTIVE:
			weapon_pivot.rotation_degrees.x = 35.0
			if not _hit_applied_this_swing and dist <= attack_range + 0.65:
				_hit_applied_this_swing = true
				if player.has_method("receive_enemy_attack"):
					var dmg_mult: float = 1.2 if phase >= 2 else 1.0
					player.receive_enemy_attack(
						int(round(float(_current_attack.get("damage", 18)) * dmg_mult)),
						float(_current_attack.get("posture_damage", 20.0)),
						self
					)
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVERY
				_state_timer = float(_current_attack.get("recovery_sec", 0.5)) * (0.8 if phase >= 2 else 1.0)
		State.RECOVERY:
			weapon_pivot.rotation_degrees.x = lerpf(weapon_pivot.rotation_degrees.x, 0.0, minf(1.0, delta * 8.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.CHASE
		State.STAGGERED:
			velocity.x = 0.0
			velocity.z = 0.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				is_posture_broken = false
				posture = 0.0
				state = State.CHASE
				_emit_stats()
		State.RESTRAINED:
			velocity.x = 0.0
			velocity.z = 0.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				if telegraph_glow:
					telegraph_glow.visible = false
				state = State.CHASE

	if _slash_timer > 0.0:
		_slash_timer -= delta
		if _slash_timer <= 0.0 and _slash_arc != null:
			_slash_arc.visible = false

	_anim_time += delta
	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	StylizedRigBuilder.animate_rig(
		_stylized_rig,
		clampf(h_spd / maxf(1.0, move_speed), 0.0, 1.0),
		state == State.WINDUP or state == State.ACTIVE,
		false,
		_anim_time,
		delta
	)
	move_and_slide()


func _start_next_attack(to_player: Vector3) -> void:
	if _attacks.is_empty():
		return
	_current_attack = _attacks[_attack_idx]
	_attack_idx = (_attack_idx + 1) % _attacks.size()
	visual_root.rotation.y = atan2(to_player.x, to_player.z)
	velocity.x = 0.0
	velocity.z = 0.0
	state = State.WINDUP
	var windup: float = float(_current_attack.get("windup_sec", 0.5))
	if phase >= 2:
		windup *= 0.84
	_state_timer = windup
	if telegraph_glow:
		telegraph_glow.visible = true


func apply_buried_hands_restrain(duration_sec: float = 2.0) -> void:
	if state == State.DEFEATED:
		return
	state = State.RESTRAINED
	_state_timer = duration_sec
	if telegraph_glow:
		telegraph_glow.visible = true


func receive_parry_recoil(posture_damage: float) -> void:
	if state == State.DEFEATED:
		return
	posture = minf(max_posture, posture + posture_damage)
	if posture >= max_posture:
		_trigger_posture_break()
	else:
		state = State.RECOVERY
		_state_timer = 0.75
	_emit_stats()


func receive_rook_hit(damage: int, posture_damage: float, is_finisher: bool) -> void:
	if state == State.DEFEATED:
		return
	hp = maxi(0, hp - damage)
	posture = minf(max_posture, posture + posture_damage)
	if is_finisher:
		is_posture_broken = false
		posture = 0.0
	elif posture >= max_posture:
		_trigger_posture_break()

	if is_boss and phase == 1 and hp > 0 and hp <= int(float(max_hp) * _phase2_hp_ratio):
		phase = 2
		if enemy_id == "boss_cassian_veyre":
			StylizedRigBuilder.set_face_texture(_stylized_rig, "res://assets/textures/faces/cassian_face_phase2.png")
		emit_signal("boss_phase_changed", 2, _phase2_cutin)

	if hp == 0:
		state = State.DEFEATED
		combat_engaged = false
		if telegraph_glow:
			telegraph_glow.visible = false
		if _lockon_ring != null:
			_lockon_ring.visible = false
		if _slash_arc != null:
			_slash_arc.visible = false
		visual_root.rotation_degrees.x = -80.0
		emit_signal("enemy_defeated", enemy_id)
	_emit_stats()


func _trigger_posture_break() -> void:
	is_posture_broken = true
	state = State.STAGGERED
	_state_timer = 2.6
	if telegraph_glow:
		telegraph_glow.visible = false


func _emit_stats() -> void:
	emit_signal("enemy_stats_changed", enemy_name, hp, max_hp, posture, max_posture, is_posture_broken)
