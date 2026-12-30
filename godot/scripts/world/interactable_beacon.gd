extends Node3D

@export var interact_id: String = ""
@export var prompt_label: String = "TALK"
@export var interact_radius: float = 3.4
@export var active_beacon: bool = true
@export var npc_archetype: String = ""

@onready var marker_mesh: MeshInstance3D = get_node_or_null("BeaconMesh") as MeshInstance3D


func _ready() -> void:
	if npc_archetype != "":
		StylizedRigBuilder.build_character_rig(self, npc_archetype)
		if interact_id == "npc_bram_sable":
			var sable_anchor := Node3D.new()
			sable_anchor.name = "SableCompanion"
			sable_anchor.position = Vector3(1.15, 0.0, 0.25)
			sable_anchor.rotation_degrees = Vector3(0.0, -24.0, 0.0)
			add_child(sable_anchor)
			StylizedRigBuilder.build_character_rig(sable_anchor, "sable")


func set_beacon_active(enabled: bool) -> void:
	active_beacon = enabled
	if marker_mesh != null:
		marker_mesh.visible = enabled
	visible = enabled or npc_archetype != ""


func is_player_in_range(player_pos: Vector3) -> bool:
	if not active_beacon:
		return false
	var a: Vector2 = Vector2(global_position.x, global_position.z)
	var b: Vector2 = Vector2(player_pos.x, player_pos.z)
	return a.distance_to(b) <= interact_radius
