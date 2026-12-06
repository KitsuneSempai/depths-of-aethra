class_name PartyBuilder
extends RefCounted

const REQUIRED_PARTY_SIZE := 4

var selected_heroes: Array[Hero] = []

func add_hero_by_class(class_id: Actor.ClassId, custom_name: String = "") -> bool:
	if is_full():
		return false
	var slot_index := selected_heroes.size() + 1
	var hero := create_hero(class_id, slot_index, custom_name)
	selected_heroes.append(hero)
	return true

func remove_hero_at(index: int) -> bool:
	if index < 0 or index >= selected_heroes.size():
		return false
	selected_heroes.remove_at(index)
	_relabel_slots()
	return true

func clear_party() -> void:
	selected_heroes.clear()

func is_full() -> bool:
	return selected_heroes.size() >= REQUIRED_PARTY_SIZE

func can_confirm() -> bool:
	return selected_heroes.size() == REQUIRED_PARTY_SIZE

func get_party() -> Array[Hero]:
	return selected_heroes.duplicate()

func _relabel_slots() -> void:
	for i in range(selected_heroes.size()):
		var hero := selected_heroes[i]
		hero.display_name = "%s #%d" % [get_class_label(hero.class_id), i + 1]

static func get_class_label(class_id: Actor.ClassId) -> String:
	match class_id:
		Actor.ClassId.TANK:
			return "Танк"
		Actor.ClassId.DPS:
			return "DPS"
		Actor.ClassId.HEALER:
			return "Хилер"
		Actor.ClassId.MAGE:
			return "Маг"
		_:
			return "Герой"

static func create_hero(class_id: Actor.ClassId, slot_index: int, custom_name: String = "") -> Hero:
	var label := get_class_label(class_id)
	var hero_name := custom_name if not custom_name.is_empty() else "%s #%d" % [label, slot_index]
	var hero_id := "hero_%d_%s" % [slot_index, label.to_lower()]

	match class_id:
		Actor.ClassId.TANK:
			return Hero.new(hero_id, hero_name, class_id, 150, 35, 13, 6)
		Actor.ClassId.DPS:
			return Hero.new(hero_id, hero_name, class_id, 105, 40, 20, 2)
		Actor.ClassId.HEALER:
			return Hero.new(hero_id, hero_name, class_id, 110, 55, 11, 3)
		Actor.ClassId.MAGE:
			return Hero.new(hero_id, hero_name, class_id, 95, 65, 22, 1)
		_:
			return Hero.new(hero_id, hero_name, Actor.ClassId.TANK, 100, 30, 10, 2)
