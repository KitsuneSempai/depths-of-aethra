class_name Hero
extends Actor

var class_id: ClassId = ClassId.TANK
var skills: Array[Skill] = []
var item_slot: Item = null

func _init(
	p_id: String = "",
	p_name: String = "",
	p_class_id: ClassId = ClassId.TANK,
	p_max_hp: int = 120,
	p_max_mana: int = 40,
	p_attack: int = 14,
	p_defense: int = 5
) -> void:
	super._init(p_id, p_name, p_max_hp, p_max_mana, p_attack, p_defense)
	class_id = p_class_id
	_setup_default_skills()

func _setup_default_skills() -> void:
	skills.clear()
	match class_id:
		ClassId.TANK:
			skills.append(Skill.new("tank_strike", "Удар щитом", 10, Effect.new(18, 0)))
			skills.append(Skill.new("tank_fortify", "Стойкость", 15, Effect.new(0, 20)))
		ClassId.DPS:
			skills.append(Skill.new("dps_slash", "Точный выпад", 10, Effect.new(26, 0)))
			skills.append(Skill.new("dps_flurry", "Серия ударов", 20, Effect.new(26, 0, null, 7, 2)))
		ClassId.HEALER:
			skills.append(Skill.new("heal_light", "Свет исцеления", 12, Effect.new(0, 30)))
			skills.append(Skill.new("heal_smite", "Кара света", 15, Effect.new(16, 10)))
		ClassId.MAGE:
			skills.append(Skill.new("mage_bolt", "Разряд маны", 12, Effect.new(28, 0)))
			skills.append(Skill.new("mage_nova", "Вспышка пустоты", 22, Effect.new(40, 0)))

func defend() -> void:
	if is_alive():
		is_defending = true

func use_skill(skill: Skill, target: Actor) -> Dictionary:
	if not is_alive() or skill == null:
		return {"ok": false, "reason": "Недоступно"}
	if not spend_mana(skill.mana_cost):
		return {"ok": false, "reason": "Недостаточно маны"}
	var eff_result := skill.effect.apply(target) if skill.effect != null else {}
	return {"ok": true, "effect": eff_result}

func use_item(target: Actor) -> Dictionary:
	if not is_alive() or item_slot == null:
		return {"ok": false, "reason": "Предмет отсутствует"}
	if not item_slot.consume_charge():
		return {"ok": false, "reason": "Заряды предмета закончились"}
	var eff_result := item_slot.effect.apply(target) if item_slot.effect != null else {}
	return {"ok": true, "effect": eff_result}
