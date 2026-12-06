class_name Item
extends RefCounted

var item_id: String = ""
var item_name: String = ""
var charges: int = 1
var effect: Effect = null

func _init(
	p_id: String = "",
	p_name: String = "",
	p_charges: int = 1,
	p_effect: Effect = null
) -> void:
	item_id = p_id
	item_name = p_name
	charges = maxi(0, p_charges)
	effect = p_effect if p_effect != null else Effect.new()

func has_charges() -> bool:
	return charges > 0

func consume_charge() -> bool:
	if charges <= 0:
		return false
	charges -= 1
	return true
