class_name Effect
extends RefCounted

var damage: int = 0
var heal_amount: int = 0
var status_override: Variant = null
var dot_damage: int = 0
var dot_turns: int = 0

func _init(
	p_damage: int = 0,
	p_heal: int = 0,
	p_status_override: Variant = null,
	p_dot_damage: int = 0,
	p_dot_turns: int = 0
) -> void:
	damage = maxi(0, p_damage)
	heal_amount = maxi(0, p_heal)
	status_override = p_status_override
	dot_damage = maxi(0, p_dot_damage)
	dot_turns = maxi(0, p_dot_turns)

func apply(target: Actor) -> Dictionary:
	var result := {
		"damage_dealt": 0,
		"healed": 0,
		"status_changed": false,
		"dot_applied": false
	}
	if target == null:
		return result

	if heal_amount > 0 and target.is_alive():
		result["healed"] = target.heal(heal_amount)

	if damage > 0 and target.is_alive():
		result["damage_dealt"] = target.take_damage(damage)

	if dot_damage > 0 and dot_turns > 0 and target.is_alive():
		target.apply_dot("poison", "Отравление", dot_damage, dot_turns)
		result["dot_applied"] = true

	if status_override != null and status_override is int:
		if target.status != status_override:
			target.status = status_override
			if target.status == Actor.ActorStatus.DEAD:
				target.hp = 0
			result["status_changed"] = true

	return result

	if heal_amount > 0 and target.is_alive():
		result["healed"] = target.heal(heal_amount)

	if damage > 0 and target.is_alive():
		result["damage_dealt"] = target.take_damage(damage)

	if status_override != null and status_override is int:
		if target.status != status_override:
			target.status = status_override
			if target.status == Actor.ActorStatus.DEAD:
				target.hp = 0
			result["status_changed"] = true

	return result
