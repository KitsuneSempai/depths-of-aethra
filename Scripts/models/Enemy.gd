class_name Enemy
extends Actor

var enemy_type: EnemyType = EnemyType.TYPE_1

func _init(
	p_id: String = "",
	p_name: String = "",
	p_enemy_type: EnemyType = EnemyType.TYPE_1,
	p_max_hp: int = 80,
	p_attack: int = 12,
	p_defense: int = 2
) -> void:
	super._init(p_id, p_name, p_max_hp, 0, p_attack, p_defense)
	enemy_type = p_enemy_type

func choose_action(context: Dictionary) -> Dictionary:
	var targets: Array = context.get("targets", [])
	var alive_targets: Array[Actor] = []
	for t in targets:
		if t is Actor and t.is_alive():
			alive_targets.append(t)

	if alive_targets.is_empty():
		return {"type": "NONE", "target": null, "damage": 0}

	var chosen_target: Actor = alive_targets[0]
	for candidate in alive_targets:
		if candidate.hp < chosen_target.hp:
			chosen_target = candidate

	var mult := 1.5 if enemy_type == EnemyType.BOSS else 1.0
	var dmg := int(round(attack_power * mult))
	return {"type": "ATTACK", "target": chosen_target, "damage": dmg}
