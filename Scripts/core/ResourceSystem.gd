class_name ResourceSystem
extends RefCounted

signal resources_changed(light: int, max_light: int, supplies: int, max_supplies: int)
signal light_depleted()
signal supplies_depleted(starvation_damage: int)

const DEFAULT_MAX_LIGHT := 100
const DEFAULT_MAX_SUPPLIES := 100
const LIGHT_STEP_COST := 1
const SUPPLIES_STEP_COST := 1
const STARVATION_DAMAGE := 4

var max_light: int = DEFAULT_MAX_LIGHT
var light: int = DEFAULT_MAX_LIGHT

var max_supplies: int = DEFAULT_MAX_SUPPLIES
var supplies: int = DEFAULT_MAX_SUPPLIES

func _init(
	p_max_light: int = DEFAULT_MAX_LIGHT,
	p_max_supplies: int = DEFAULT_MAX_SUPPLIES
) -> void:
	max_light = maxi(1, p_max_light)
	light = max_light
	max_supplies = maxi(1, p_max_supplies)
	supplies = max_supplies

func get_vision_radius() -> int:
	if light > 60:
		return 4
	if light > 25:
		return 3
	if light > 0:
		return 2
	return 2

func consume_step(party: Array = []) -> void:
	var prev_light := light
	var prev_supplies := supplies

	light = maxi(0, light - LIGHT_STEP_COST)
	supplies = maxi(0, supplies - SUPPLIES_STEP_COST)

	if light == 0 and prev_light > 0:
		light_depleted.emit()

	if supplies == 0:
		var dmg := STARVATION_DAMAGE
		_apply_starvation(party, dmg)
		if prev_supplies > 0:
			supplies_depleted.emit(dmg)

	resources_changed.emit(light, max_light, supplies, max_supplies)

func restore_light(amount: int) -> void:
	if amount <= 0:
		return
	light = mini(max_light, light + amount)
	resources_changed.emit(light, max_light, supplies, max_supplies)

func restore_supplies(amount: int) -> void:
	if amount <= 0:
		return
	supplies = mini(max_supplies, supplies + amount)
	resources_changed.emit(light, max_light, supplies, max_supplies)

func _apply_starvation(party: Array, damage: int) -> void:
	for member in party:
		if member is Actor and member.is_alive():
			member.take_damage(damage)
