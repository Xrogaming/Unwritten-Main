extends Node3D

# Orchestrates Step 1 Visual Benchmark:
# - Loads Gallowmere intro dialogue & Step 1 quest slice
# - Connects lighting preset switcher (Noon / Rain / Candlelight) and Quality switcher
# - Dynamically mounts Medieval Village MegaKit assets if present in res://assets/environments/gallowmere_village/

@onready var env_ctrl: Node = $BenchmarkEnvironment
@onready var hud: CanvasLayer = $TouchHUD
@onready var rook: CharacterBody3D = $Rook
@onready var bailiff: CharacterBody3D = $HarrowBailiff
@onready var village_mount: Node3D = $GallowmereStreet/OptionalMegaKitMount

var _dialogue_lines: Array = []
var _dialogue_idx: int = 0
var _quality_idx: int = 1


func _ready() -> void:
	hud.lighting_cycle_requested.connect(_on_cycle_lighting)
	hud.quality_cycle_requested.connect(_on_cycle_quality)
	hud.dialogue_advance_requested.connect(_on_advance_dialogue)
	bailiff.enemy_defeated.connect(_on_bailiff_defeated)

	_mount_optional_village_kit()
	_start_intro_dialogue()


func _start_intro_dialogue() -> void:
	var dlg: Dictionary = DataRegistry.get_dialogue("gallowmere_intro")
	_dialogue_lines = dlg.get("lines", [])
	_dialogue_idx = 0
	if not _dialogue_lines.is_empty():
		var line: Dictionary = _dialogue_lines[0]
		hud.show_dialogue_line(String(line.get("speaker", "")), String(line.get("text", "")))
		GameState.set_objective("Confront the House Harrow Bailiff on Old Parish Row.")
	else:
		hud.hide_dialogue()
		bailiff.begin_duel()


func _on_advance_dialogue() -> void:
	_dialogue_idx += 1
	if _dialogue_idx < _dialogue_lines.size():
		var line: Dictionary = _dialogue_lines[_dialogue_idx]
		hud.show_dialogue_line(String(line.get("speaker", "")), String(line.get("text", "")))
	else:
		hud.hide_dialogue()
		GameState.set_objective("Duel: Parry the Bailiff's iron strikes & break posture with Mourner or Echo Step.")
		bailiff.begin_duel()


func _on_bailiff_defeated(_enemy_id: String = "") -> void:
	var rewards: Dictionary = DataRegistry.get_enemy("harrow_warden_scout").get("rewards", {})
	GameState.adjust_meters(
		int(rewards.get("station_delta", -5)),
		int(rewards.get("legend_delta", 15)),
		0
	)
	GameState.set_objective("Step 1 Duel Complete! Test Noon / Rain / Candlelight lighting & report FPS.")


func _on_cycle_lighting() -> void:
	if env_ctrl and env_ctrl.has_method("cycle_preset"):
		env_ctrl.cycle_preset()


func _on_cycle_quality() -> void:
	_quality_idx = (_quality_idx + 1) % 3
	GameState.apply_quality_preset(_quality_idx)


func _mount_optional_village_kit() -> void:
	var dir_path: String = "res://assets/environments/gallowmere_village"
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var offset_x: float = -10.0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and (fname.ends_with(".glb") or fname.ends_with(".gltf") or fname.ends_with(".tscn")):
			var res: Resource = load(dir_path.path_join(fname))
			if res is PackedScene:
				var inst: Node3D = (res as PackedScene).instantiate() as Node3D
				if inst != null:
					inst.position = Vector3(offset_x, 0.0, -4.0)
					village_mount.add_child(inst)
					offset_x += 7.5
		fname = dir.get_next()
	dir.list_dir_end()
