class_name Skill
extends RefCounted

var skill_id: String = ""
var skill_name: String = ""
var mana_cost: int = 0
var effect: Effect = null

func _init(
	p_id: String = "",
	p_name: String = "",
	p_mana_cost: int = 0,
	p_effect: Effect = null
) -> void:
	skill_id = p_id
	skill_name = p_name
	mana_cost = maxi(0, p_mana_cost)
	effect = p_effect if p_effect != null else Effect.new()
