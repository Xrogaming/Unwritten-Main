class_name CombatMath
extends RefCounted

# Deterministic pure combat math for Unwritten: The Gravedigger's Crown.
# Shared between runtime combat controllers and headless automated tests.


static func compute_attack_damage(base_damage: float, stance_data: Dictionary, is_heavy: bool, is_finisher: bool, skill_damage_bonus: float = 0.0, is_counter: bool = false) -> int:
	var mult: float = float(stance_data.get("damage_mult", 1.0)) + skill_damage_bonus
	var heavy_mult: float = 1.55 if is_heavy else 1.0
	var finisher_mult: float = 2.4 if is_finisher else 1.0
	var counter_mult: float = 1.65 if is_counter else 1.0
	return maxi(1, int(round(base_damage * mult * heavy_mult * finisher_mult * counter_mult)))


static func compute_posture_damage(base_posture: float, stance_data: Dictionary, is_heavy: bool, skill_posture_bonus: float = 0.0, is_counter: bool = false) -> float:
	var mult: float = float(stance_data.get("posture_mult", 1.0)) + skill_posture_bonus
	var heavy_mult: float = 1.6 if is_heavy else 1.0
	var counter_mult: float = 1.45 if is_counter else 1.0
	return base_posture * mult * heavy_mult * counter_mult


static func evaluate_defend(parry_elapsed: float, parry_window: float, is_blocking: bool, incoming_damage: int, incoming_posture: float, stance_data: Dictionary, parryable: bool = true) -> Dictionary:
	if parryable and parry_elapsed >= 0.0 and parry_elapsed <= parry_window:
		return {
			"result": "parry",
			"hp_damage": 0,
			"self_posture": 0.0,
			"attacker_posture": incoming_posture * 1.45,
		}
	if not parryable:
		# Dodge-only attacks pierce static guard and parry attempts!
		return {
			"result": "hit",
			"hp_damage": incoming_damage,
			"self_posture": incoming_posture * 0.95,
			"attacker_posture": 0.0,
		}
	if is_blocking:
		var guard_eff: float = float(stance_data.get("guard_efficiency", 1.0))
		var chip: int = int(round(float(incoming_damage) * clampf(0.32 / maxf(guard_eff, 0.25), 0.08, 0.58)))
		var posture_cost: float = incoming_posture / maxf(guard_eff, 0.4)
		return {
			"result": "block",
			"hp_damage": chip,
			"self_posture": posture_cost,
			"attacker_posture": 0.0,
		}
	return {
		"result": "hit",
		"hp_damage": incoming_damage,
		"self_posture": incoming_posture * 0.65,
		"attacker_posture": 0.0,
	}


static func compute_overburn_after_cast(current_overburn: float, skill_data: Dictionary, stance_id: String, overburn_reduction_mult: float = 0.0) -> float:
	var gain: float = float(skill_data.get("overburn_gain", 15.0))
	if stance_id == "cinder":
		gain *= 1.2
	gain *= clampf(1.0 - overburn_reduction_mult, 0.25, 1.0)
	return clampf(current_overburn + gain, 0.0, 100.0)
