extends CharacterBody3D

signal enemy_stats_changed(enemy_name: String, hp: int, max_hp: int, posture: float, max_posture: float, broken: bool, hint_text: String)
signal enemy_defeated(enemy_id: String)
signal boss_phase_changed(phase_num: int, cutin_title: String)

@export var enemy_id: String = "harrow_warden_scout"
@export var player_path: NodePath

@onready var visual_root: Node3D = $VisualRoot
@onready var fallback_mesh: MeshInstance3D = $VisualRoot/FallbackBody
@onready var telegraph_glow: MeshInstance3D = $VisualRoot/TelegraphRing
@onready var weapon_pivot: Node3D = $VisualRoot/WeaponPivot

enum State { IDLE, CHASE, GUARDING, WINDUP, ACTIVE, RECOVERY, STAGGERED, RESTRAINED, DEFEATED }

var _data: Dictionary = {}
var _attacks: Array = []
var _attack_idx: int = 0
var _current_attack: Dictionary = {}
var _spawn_pos: Vector3 = Vector3.ZERO

var enemy_name: String = "House Harrow Bailiff"
var hp: int = 260
var max_hp: int = 260
var posture: float = 0.0
var max_posture: float = 120.0
var move_speed: float = 3.6
var aggro_range: float = 15.0
var attack_range: float = 2.5
var guard_chance: float = 0.36
var dodge_chance: float = 0.12

var is_boss: bool = false
var phase: int = 1
var _phase2_hp_ratio: float = 0.55
var _phase2_cutin: String = "HEIR OF HARROW — IRON TEMPER"

var state: State = State.IDLE
var is_posture_broken: bool = false
var is_guarding: bool = false
var combat_engaged: bool = false
var _state_timer: float = 0.0
var _consecutive_hits_taken: int = 0
var _hit_applied_this_swing: bool = false
var _hint_text: String = ""
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _stylized_rig: Dictionary = {}
var _anim_time: float = 0.0
var _slash_arc: MeshInstance3D = null
var _lockon_ring: MeshInstance3D = null
var _slash_timer: float = 0.0


func _ready() -> void:
	_spawn_pos = global_position
	load_enemy_config(enemy_id)


func load_enemy_config(id_str: String) -> void:
	enemy_id = id_str
	_data = DataRegistry.get_enemy(enemy_id)
	enemy_name = String(_data.get("name", "House Harrow Bailiff"))
	var stats: Dictionary = _data.get("stats", {}) as Dictionary
	max_hp = int(stats.get("max_hp", 260))
	hp = max_hp
	max_posture = float(stats.get("max_posture", 120.0))
	posture = 0.0
	move_speed = float(stats.get("move_speed", 3.6))
	aggro_range = float(stats.get("aggro_range", 15.0))
	attack_range = float(stats.get("attack_range", 2.5))
	guard_chance = float(stats.get("guard_chance", 0.36))
	dodge_chance = float(stats.get("dodge_chance", 0.12))
	_attacks = _data.get("attacks", []) as Array
	is_boss = bool(_data.get("is_boss", false))
	phase = 1
	_phase2_hp_ratio = float(_data.get("phase2_hp_ratio", 0.55))
	_phase2_cutin = String(_data.get("phase2_cutin", "HEIR OF HARROW — IRON TEMPER"))
	is_posture_broken = false
	is_guarding = false
	_consecutive_hits_taken = 0
	_hint_text = ""
	state = State.IDLE
	visual_root.rotation_degrees.x = 0.0
	_try_load_vrm()
	if telegraph_glow:
		telegraph_glow.visible = false
	_emit_stats()


func reset_for_checkpoint() -> void:
	global_position = _spawn_pos
	velocity = Vector3.ZERO
	hp = max_hp
	posture = 0.0
	phase = 1
	is_posture_broken = false
	is_guarding = false
	_consecutive_hits_taken = 0
	_attack_idx = 0
	_hint_text = ""
	visual_root.rotation_degrees.x = 0.0
	if telegraph_glow:
		telegraph_glow.visible = false
	if combat_engaged:
		state = State.CHASE
	else:
		state = State.IDLE
	_emit_stats()


func _try_load_vrm() -> void:
	var old_rig: Node = visual_root.get_node_or_null("StylizedRig")
	if old_rig != null:
		old_rig.queue_free()
	var old_w: Node = weapon_pivot.get_node_or_null("StylizedWeapon")
	if old_w != null:
		old_w.queue_free()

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
			vrm_loaded = true

	if not vrm_loaded:
		if fallback_mesh:
			fallback_mesh.visible = false
		var arch: String = "harrow_scout"
		var wkind: String = "halberd"
		if enemy_id == "boss_cassian_veyre" or enemy_id == "boss_cassian_tourney" or enemy_id == "boss_cassian_eclipse":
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
			arch = "garrick"
			wkind = "estoc"
		elif enemy_id == "boss_ser_corin_harrow":
			arch = "corin"
			wkind = "halberd"
		elif enemy_id == "vaunt_gate_captain" or enemy_id == "vaunt_vanguard_warden" or enemy_id == "spire_halberdier":
			arch = "vaunt_guard"
			wkind = "halberd"
		elif enemy_id == "vaunt_jailer_elite":
			arch = "inquisitor"
			wkind = "halberd"
		elif enemy_id == "boss_high_inquisitor":
			arch = "high_inquisitor"
			wkind = "estoc"
		elif enemy_id == "archive_sentinel":
			arch = "executor"
			wkind = "halberd"
		elif enemy_id == "black_ink_assassin":
			arch = "inquisitor"
			wkind = "estoc"
		elif enemy_id == "boss_vault_executor":
			arch = "executor"
			wkind = "halberd"
		elif enemy_id == "boss_king_aldric":
			arch = "king_aldric"
			wkind = "estoc"
		elif enemy_id == "boss_regent_varek":
			arch = "regent_varek"
			wkind = "halberd"
		_stylized_rig = StylizedRigBuilder.build_character_rig(visual_root, arch)
		var fb_halberd: Node = weapon_pivot.get_node_or_null("FallbackHalberd")
		if fb_halberd:
			fb_halberd.visible = false
		StylizedRigBuilder.build_weapon_mesh(weapon_pivot, wkind)

		var slash_tex: String = "res://assets/textures/vfx/slash_arc_gold.png"
		if arch == "cassian" or arch == "vaunt_guard":
			slash_tex = "res://assets/textures/vfx/slash_arc_steel_blue.png"
		elif arch == "inquisitor" or arch == "garrick" or arch == "high_inquisitor" or arch == "executor" or arch == "regent_varek":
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
	_emit_stats()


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
			is_guarding = false
			if dist > attack_range:
				var dir: Vector3 = to_player.normalized()
				var spd: float = move_speed * (1.22 if phase >= 2 else 1.0)
				velocity.x = dir.x * spd
				velocity.z = dir.z * spd
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 9.0))
			else:
				_start_next_attack(to_player)
		State.GUARDING:
			is_guarding = true
			velocity.x = 0.0
			velocity.z = 0.0
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(to_player.x, to_player.z), minf(1.0, delta * 8.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				is_guarding = false
				_hint_text = ""
				_start_next_attack(to_player)
		State.WINDUP:
			velocity.x = 0.0
			velocity.z = 0.0
			weapon_pivot.rotation_degrees.x = lerpf(weapon_pivot.rotation_degrees.x, -78.0, minf(1.0, delta * 10.0))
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
					_slash_timer = 0.22
		State.ACTIVE:
			weapon_pivot.rotation_degrees.x = 38.0
			if not _hit_applied_this_swing and dist <= attack_range + 0.72:
				_hit_applied_this_swing = true
				if player.has_method("receive_enemy_attack"):
					var dmg_mult: float = 1.24 if phase >= 2 else 1.0
					var is_parryable: bool = bool(_current_attack.get("parryable", true))
					player.receive_enemy_attack(
						int(round(float(_current_attack.get("damage", 24)) * dmg_mult)),
						float(_current_attack.get("posture_damage", 26.0)),
						self,
						is_parryable
					)
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVERY
				_hint_text = ""
				_state_timer = float(_current_attack.get("recovery_sec", 0.5)) * (0.82 if phase >= 2 else 1.0)
				_emit_stats()
		State.RECOVERY:
			weapon_pivot.rotation_degrees.x = lerpf(weapon_pivot.rotation_degrees.x, 0.0, minf(1.0, delta * 8.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.CHASE
		State.STAGGERED:
			is_guarding = false
			velocity.x = 0.0
			velocity.z = 0.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				is_posture_broken = false
				posture = 0.0
				_hint_text = ""
				state = State.CHASE
				_emit_stats()
		State.RESTRAINED:
			is_guarding = false
			velocity.x = 0.0
			velocity.z = 0.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				if telegraph_glow:
					telegraph_glow.visible = false
				_hint_text = ""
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
		is_guarding,
		_anim_time,
		delta
	)
	move_and_slide()


func _start_next_attack(to_player: Vector3) -> void:
	if _attacks.is_empty():
		return
	_current_attack = _attacks[_attack_idx] as Dictionary
	_attack_idx = (_attack_idx + 1) % _attacks.size()
	visual_root.rotation.y = atan2(to_player.x, to_player.z)
	velocity.x = 0.0
	velocity.z = 0.0
	state = State.WINDUP
	var windup: float = float(_current_attack.get("windup_sec", 0.5))
	if phase >= 2:
		windup *= 0.85
	_state_timer = windup
	var is_parryable: bool = bool(_current_attack.get("parryable", true))
	_hint_text = "PARRY!" if is_parryable else "DODGE! (Unblockable)"
	if telegraph_glow:
		telegraph_glow.visible = true
		if is_parryable:
			telegraph_glow.scale = Vector3(1.0, 1.0, 1.0)
		else:
			telegraph_glow.scale = Vector3(1.55, 1.55, 1.0)
	_emit_stats()


func apply_buried_hands_restrain(duration_sec: float = 2.2) -> void:
	if state == State.DEFEATED:
		return
	is_guarding = false
	state = State.RESTRAINED
	_state_timer = duration_sec
	_hint_text = "RESTRAINED"
	if telegraph_glow:
		telegraph_glow.visible = true
	_emit_stats()


func apply_hollow_bell_break(posture_damage: float) -> void:
	if state == State.DEFEATED:
		return
	is_guarding = false
	posture = minf(max_posture, posture + posture_damage)
	_consecutive_hits_taken = 0
	if posture >= max_posture:
		_trigger_posture_break()
	else:
		state = State.RECOVERY
		_state_timer = 0.9
		_hint_text = "GUARD SHATTERED"
	_emit_stats()


func receive_parry_recoil(posture_damage: float) -> void:
	if state == State.DEFEATED:
		return
	is_guarding = false
	_consecutive_hits_taken = 0
	posture = minf(max_posture, posture + posture_damage)
	if posture >= max_posture:
		_trigger_posture_break()
	else:
		state = State.RECOVERY
		_state_timer = 0.95
		_hint_text = "COUNTER!"
	_emit_stats()


func receive_rook_hit(damage: int, posture_damage: float, is_finisher: bool, bypass_guard: bool = false) -> void:
	if state == State.DEFEATED:
		return

	# Punish light-attack mashing: enemies guard or side-step after consecutive hits
	if not is_finisher and not bypass_guard and state != State.STAGGERED and state != State.RESTRAINED:
		if is_guarding:
			var reduced: int = maxi(1, int(round(float(damage) * 0.25)))
			hp = maxi(0, hp - reduced)
			posture = minf(max_posture, posture + posture_damage * 0.65)
			_hint_text = "GUARDED! Use Heavy / Parry / Bell"
			AudioManager.play_sfx("guard")
			AudioManager.vibrate(25)
			if posture >= max_posture:
				_trigger_posture_break()
			elif hp > 0:
				state = State.GUARDING
				_state_timer = 0.45
			_emit_stats()
			return
		_consecutive_hits_taken += 1
		if _consecutive_hits_taken >= 2 and randf() < dodge_chance:
			_consecutive_hits_taken = 0
			var side_dir: Vector3 = visual_root.global_transform.basis.x * (1.0 if randf() > 0.5 else -1.0)
			velocity.x = side_dir.x * 7.5
			velocity.z = side_dir.z * 7.5
			state = State.RECOVERY
			_state_timer = 0.25
			_hint_text = "SIDESTEPPED!"
			AudioManager.play_sfx("dodge")
			_emit_stats()
			return
		if _consecutive_hits_taken >= 2 and randf() < guard_chance:
			_consecutive_hits_taken = 0
			is_guarding = true
			state = State.GUARDING
			_state_timer = 0.72
			_hint_text = "GUARDING — Counter or Bell!"
			AudioManager.play_sfx("guard")
			AudioManager.vibrate(20)
			_emit_stats()
			return

	hp = maxi(0, hp - damage)
	posture = minf(max_posture, posture + posture_damage)
	if is_finisher:
		is_posture_broken = false
		posture = 0.0
		_consecutive_hits_taken = 0
		_hint_text = ""
	elif posture >= max_posture:
		_trigger_posture_break()

	if is_boss and phase == 1 and hp > 0 and hp <= int(float(max_hp) * _phase2_hp_ratio):
		phase = 2
		if enemy_id == "boss_cassian_veyre" or enemy_id == "boss_cassian_tourney" or enemy_id == "boss_cassian_eclipse":
			StylizedRigBuilder.set_face_texture(_stylized_rig, "res://assets/textures/faces/cassian_face_phase2.png")
		emit_signal("boss_phase_changed", 2, _phase2_cutin)

	if hp == 0:
		state = State.DEFEATED
		combat_engaged = false
		is_guarding = false
		_hint_text = ""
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
	is_guarding = false
	state = State.STAGGERED
	_state_timer = 2.6
	_hint_text = "BROKEN — FINISH!"
	if telegraph_glow:
		telegraph_glow.visible = false


func _emit_stats() -> void:
	emit_signal("enemy_stats_changed", enemy_name, hp, max_hp, posture, max_posture, is_posture_broken, _hint_text)
