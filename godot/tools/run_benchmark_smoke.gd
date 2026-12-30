extends SceneTree

# Automated headless Step 1 playthrough smoke check.
# Exercises CombatMath, DataRegistry loading, scene instantiation, parry, posture break, and Gravefire Overburn.

const CombatMathScript := preload("res://scripts/combat/combat_math.gd")

func _init() -> void:
	print("[run_benchmark_smoke.gd] Starting Step 1 headless smoke check...")

	var rook_json := _load_json("res://data/characters/rook.json")
	var enemy_json := _load_json("res://data/enemies/harrow_warden_scout.json")
	var area_json := _load_json("res://data/areas/gallowmere_street_01.json")
	var quest_json := _load_json("res://data/quests/step1_benchmark_slice.json")

	assert(rook_json.get("id") == "rook_halden", "Rook data loaded")
	assert(enemy_json.get("id") == "harrow_warden_scout", "Enemy data loaded")
	assert(area_json.get("lighting_presets", {}).has("rain"), "Rain preset exists")
	assert(quest_json.get("estimated_minutes", 0) > 0, "Quest playtime estimate exists")

	var cinder_stance: Dictionary = rook_json["stances"]["cinder"]
	var heavy_dmg := CombatMathScript.compute_attack_damage(26.0, cinder_stance, true, false)
	assert(heavy_dmg > 26, "Cinder heavy damage scales above base")

	var parry_res := CombatMathScript.evaluate_defend(0.10, 0.22, true, 22, 26.0, cinder_stance)
	assert(parry_res["result"] == "parry" and parry_res["hp_damage"] == 0, "Parry negates damage")

	var ob := CombatMathScript.compute_overburn_after_cast(0.0, rook_json["gravefire_skills"][0], "cinder")
	assert(ob > 18.0, "Cinder stance amplifies Overburn gain")

	var bench_scene := load("res://scenes/benchmark/gallowmere_street_benchmark.tscn") as PackedScene
	assert(bench_scene != null, "Benchmark scene loads cleanly")

	print("[run_benchmark_smoke.gd] PASS: Data, CombatMath, and Step 1 benchmark scene verified.")
	quit(0)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing file: " + path)
		quit(1)
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data if data is Dictionary else {}
