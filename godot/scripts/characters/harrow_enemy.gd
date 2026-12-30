extends CharacterBody3D

signal enemy_stats_changed(enemy_name: String, hp: int, max_hp: int, posture: float, max_posture: float, broken: bool)
signal enemy_defeated

@export var player_path: NodePath

@onready var visual_root: Node3D = $VisualRoot
@onready var fallback_mesh: MeshInstance3D = $VisualRoot/FallbackBody
@onready var telegraph_glow: MeshInstance3D = $VisualRoot/TelegraphRing
@onready var weapon_pivot: Node3D = $VisualRoot/WeaponPivot

enum State { IDLE, CHASE, WINDUP, ACTIVE, RECOVERY, STAGGERED, DEFEATED }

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

var state: State = State.IDLE
var is_posture_broken: bool = false
var combat_engaged: bool = false
var _state_timer: float = 0.0
var _hit_applied_this_swing: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	_data = DataRegistry.get_enemy("harrow_warden_scout")
	enemy_name = String(_data.get("name", "House Harrow Bailiff"))
	var stats: Dictionary = _data.get("stats", {})
	max_hp = int(stats.get("max_hp", 180))
	hp = max_hp
	max_posture = float(stats.get("max_posture", 90.0))
	move_speed = float(stats.get("move_speed", 3.4))
	aggro_range = float(stats.get("aggro_range", 14.0))
	attack_range = float(stats.get("attack_range", 2.4))
	_attacks = _data.get("attacks", [])
	_try_load_vrm()
	if telegraph_glow:
		telegraph_glow.visible = false
	_emit_stats()


func _try_load_vrm() -> void:
	var vrm_path := String(_data.get("visual", {}).get("vrm_path", ""))
	if vrm_path != "" and ResourceLoader.exists(vrm_path):
		var packed := load(vrm_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			visual_root.add_child(inst)
			if fallback_mesh:
				fallback_mesh.visible = false


func begin_duel() -> void:
	combat_engaged = true
	if state == State.IDLE:
		state = State.CHASE


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if state == State.DEFEATED:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var player := get_node_or_null(player_path) as Node3D
	if player == null or not combat_engaged:
		move_and_slide()
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	match state:
		State.IDLE:
			if dist <= aggro_range:
				state = State.CHASE
		State.CHASE:
			if dist > attack_range:
				var dir := to_player.normalized()
				velocity.x = dir.x * move_speed
				velocity.z = dir.z * move_speed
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
		State.ACTIVE:
			weapon_pivot.rotation_degrees.x = 35.0
			if not _hit_applied_this_swing and dist <= attack_range + 0.65:
				_hit_applied_this_swing = true
				if player.has_method("receive_enemy_attack"):
					player.receive_enemy_attack(
						int(_current_attack.get("damage", 18)),
						float(_current_attack.get("posture_damage", 20.0)),
						self
					)
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVERY
				_state_timer = float(_current_attack.get("recovery_sec", 0.5))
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
	_state_timer = float(_current_attack.get("windup_sec", 0.5))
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

	if hp == 0:
		state = State.DEFEATED
		if telegraph_glow:
			telegraph_glow.visible = false
		visual_root.rotation_degrees.x = -80.0
		emit_signal("enemy_defeated")
	_emit_stats()


func _trigger_posture_break() -> void:
	is_posture_broken = true
	state = State.STAGGERED
	_state_timer = 2.6
	if telegraph_glow:
		telegraph_glow.visible = false


func _emit_stats() -> void:
	emit_signal("enemy_stats_changed", enemy_name, hp, max_hp, posture, max_posture, is_posture_broken)
