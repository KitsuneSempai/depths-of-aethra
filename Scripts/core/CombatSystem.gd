class_name CombatSystem
extends RefCounted

signal combat_started(heroes: Array, enemies: Array)
signal turn_changed(actor: Actor, index: int)
signal action_executed(summary: String)
signal combat_ended(victory: bool, reason: String)

var heroes: Array[Hero] = []
var enemies: Array[Enemy] = []
var turn_order: Array[Actor] = []
var current_turn_index: int = 0
var is_active: bool = false

func start_combat(p_heroes: Array, p_enemies: Array) -> void:
	heroes.clear()
	enemies.clear()
	turn_order.clear()
	current_turn_index = 0

	for h in p_heroes:
		if h is Hero and h.is_alive():
			h.is_defending = false
			heroes.append(h)
			turn_order.append(h)

	for e in p_enemies:
		if e is Enemy and e.is_alive():
			e.is_defending = false
			enemies.append(e)
			turn_order.append(e)

	is_active = not heroes.is_empty() and not enemies.is_empty()
	if not is_active:
		combat_ended.emit(not heroes.is_empty(), "Бой не может начаться: пустая сторона")
		return

	combat_started.emit(heroes.duplicate(), enemies.duplicate())
	_emit_current_turn()

func get_current_actor() -> Actor:
	if not is_active or turn_order.is_empty():
		return null
	return turn_order[current_turn_index % turn_order.size()]

func perform_basic_attack(target: Actor) -> bool:
	var actor := get_current_actor()
	if not is_active or not (actor is Hero) or not actor.is_alive():
		return false
	if not (target is Actor) or not target.is_alive():
		return false

	var dealt := target.take_damage(actor.attack_power)
	action_executed.emit("%s атакует %s на %d урона" % [actor.display_name, target.display_name, dealt])
	_after_action()
	return true

func perform_defend() -> bool:
	var actor := get_current_actor()
	if not is_active or not (actor is Hero) or not actor.is_alive():
		return false

	actor.defend()
	action_executed.emit("%s занимает оборону" % actor.display_name)
	_after_action()
	return true

func perform_skill(skill: Skill, target: Actor) -> bool:
	var actor := get_current_actor()
	if not is_active or not (actor is Hero) or not actor.is_alive() or skill == null:
		return false

	var res: Dictionary = actor.use_skill(skill, target)
	if not bool(res.get("ok", false)):
		action_executed.emit("%s: %s" % [actor.display_name, str(res.get("reason", "Ошибка умения"))])
		return false

	action_executed.emit("%s применяет '%s'" % [actor.display_name, skill.skill_name])
	_after_action()
	return true

func perform_use_item(target: Actor) -> bool:
	var actor := get_current_actor()
	if not is_active or not (actor is Hero) or not actor.is_alive():
		return false

	var res: Dictionary = actor.use_item(target)
	if not bool(res.get("ok", false)):
		action_executed.emit("%s: %s" % [actor.display_name, str(res.get("reason", "Ошибка предмета"))])
		return false

	var item_name: String = actor.item_slot.item_name if actor.item_slot != null else "предмет"
	action_executed.emit("%s использует %s" % [actor.display_name, item_name])
	_after_action()
	return true

func process_enemy_turn_if_needed() -> void:
	while is_active:
		var actor := get_current_actor()
		if not (actor is Enemy):
			break
		if not actor.is_alive():
			_advance_turn()
			continue

		var alive_heroes: Array[Actor] = []
		for h in heroes:
			if h.is_alive():
				alive_heroes.append(h)

		var decision: Dictionary = actor.choose_action({"targets": alive_heroes})
		var target: Actor = decision.get("target", null)
		var dmg: int = int(decision.get("damage", actor.attack_power))

		if target != null and target.is_alive():
			var dealt := target.take_damage(dmg)
			action_executed.emit("%s бьёт %s на %d урона" % [actor.display_name, target.display_name, dealt])
		else:
			action_executed.emit("%s пропускает ход" % actor.display_name)

		if _check_combat_end():
			return
		_advance_turn()

func _after_action() -> void:
	if _check_combat_end():
		return
	_advance_turn()
	process_enemy_turn_if_needed()

func _advance_turn() -> void:
	if turn_order.is_empty():
		return
	for _i in range(turn_order.size()):
		current_turn_index = (current_turn_index + 1) % turn_order.size()
		var candidate := turn_order[current_turn_index]
		if candidate != null and candidate.is_alive():
			_emit_current_turn()
			return

func _emit_current_turn() -> void:
	var actor := get_current_actor()
	if actor == null:
		return
	var dot_logs := actor.tick_dots()
	for line in dot_logs:
		action_executed.emit(line)
	if _check_combat_end():
		return
	turn_changed.emit(actor, current_turn_index)

func _check_combat_end() -> bool:
	var any_hero_alive := false
	for h in heroes:
		if h.is_alive():
			any_hero_alive = true
			break

	var any_enemy_alive := false
	for e in enemies:
		if e.is_alive():
			any_enemy_alive = true
			break

	if not any_enemy_alive:
		is_active = false
		combat_ended.emit(true, "Враги повержены")
		return true

	if not any_hero_alive:
		is_active = false
		combat_ended.emit(false, "Отряд пал в бою")
		return true

	return false
