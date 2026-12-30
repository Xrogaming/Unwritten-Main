extends Node3D

@export var interact_id: String = ""
@export var prompt_label: String = "TALK"
@export var interact_radius: float = 3.4
@export var active_beacon: bool = true
@export var npc_archetype: String = ""

@onready var marker_mesh: MeshInstance3D = get_node_or_null("BeaconMesh") as MeshInstance3D

var _npc_removed: bool = false
var _npc_fallen: bool = false
var _rig_root: Node3D = null


func _ready() -> void:
	if npc_archetype != "":
		var rig_dict: Dictionary = StylizedRigBuilder.build_character_rig(self, npc_archetype)
		_rig_root = rig_dict.get("root", null) as Node3D
		if interact_id == "npc_bram_sable":
			var sable_anchor := Node3D.new()
			sable_anchor.name = "SableCompanion"
			sable_anchor.position = Vector3(1.15, 0.0, 0.25)
			sable_anchor.rotation_degrees = Vector3(0.0, -24.0, 0.0)
			add_child(sable_anchor)
			StylizedRigBuilder.build_character_rig(sable_anchor, "sable")
	if marker_mesh != null:
		# Keep quest marker compact and above character heads so it never obscures faces/bodies.
		marker_mesh.position = Vector3(0.0, 2.35 if npc_archetype != "" else 0.72, 0.0)
		marker_mesh.scale = Vector3(0.55, 0.45, 0.55)
	_apply_visibility_state()


func set_beacon_active(enabled: bool) -> void:
	active_beacon = enabled and not _npc_removed
	_apply_visibility_state()


func set_npc_fallen(fallen: bool) -> void:
	_npc_fallen = fallen
	if _rig_root != null:
		_rig_root.rotation_degrees.x = -82.0 if fallen else 0.0
		_rig_root.position.y = 0.22 if fallen else 0.0
	else:
		var rig: Node3D = get_node_or_null("StylizedRig") as Node3D
		if rig != null:
			rig.rotation_degrees.x = -82.0 if fallen else 0.0
			rig.position.y = 0.22 if fallen else 0.0


func set_npc_removed(removed: bool) -> void:
	_npc_removed = removed
	if removed:
		active_beacon = false
	_apply_visibility_state()


func _apply_visibility_state() -> void:
	if _npc_removed:
		visible = false
		if marker_mesh != null:
			marker_mesh.visible = false
		return
	if marker_mesh != null:
		marker_mesh.visible = active_beacon
	visible = active_beacon or npc_archetype != ""


func is_player_in_range(player_pos: Vector3) -> bool:
	if not active_beacon or _npc_removed:
		return false
	var a: Vector2 = Vector2(global_position.x, global_position.z)
	var b: Vector2 = Vector2(player_pos.x, player_pos.z)
	return a.distance_to(b) <= interact_radius
