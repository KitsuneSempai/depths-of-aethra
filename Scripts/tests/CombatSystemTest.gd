extends SceneTree

const CombatSystemScript := preload("res://Scripts/core/CombatSystem.gd")

var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	run_suite()
	print("========================================")
	print("Итог тестов CombatSystem: пройдено %d, упало %d" % [passed, failed])
	print("========================================")
	quit(1 if failed > 0 else 0)

func run_suite() -> Dictionary:
	passed = 0
	failed = 0

	test_start_combat_rejects_empty_sides()
	test_basic_attack_and_enemy_turn_cycle()
	test_combat_victory_emits_ended_and_deactivates()
	test_defend_and_item_if_supported()

	return {"passed": passed, "failed": failed}

func _assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s | ожидалось: %s, получено: %s" % [message, str(expected), str(actual)])

func _assert_true(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s" % message)

func _make_hero(name: String = "Knight", hp: int = 100, atk: int = 20, defense: int = 2) -> Hero:
	var h := Hero.new()
	if "id" in h:
		h.id = name.to_lower()
	if "display_name" in h:
		h.display_name = name
	if "max_hp" in h:
		h.max_hp = hp
	if "hp" in h:
		h.hp = hp
	if "attack_power" in h:
		h.attack_power = atk
	if "defense" in h:
		h.defense = defense
	if h.has_method("_sync_status"):
		h._sync_status()
	return h

func _make_enemy(name: String = "Goblin", hp: int = 60, atk: int = 10, defense: int = 1) -> Enemy:
	return Enemy.new("e_1", name, Actor.EnemyType.TYPE_1, hp, atk, defense)

func test_start_combat_rejects_empty_sides() -> void:
	var cs := CombatSystemScript.new()
	var ended_calls: Array = []
	cs.combat_ended.connect(func(victory: bool, reason: String) -> void:
		ended_calls.append({"victory": victory, "reason": reason})
	)

	cs.start_combat([], [_make_enemy()])
	_assert_true(not cs.is_active, "Бой не должен запускаться при пустом отряде героев")
	_assert_eq(ended_calls.size(), 1, "При пустой стороне должен сработать combat_ended")
	_assert_eq(ended_calls[0]["victory"], false, "При пустом отряде героев victory должен быть false")

func test_basic_attack_and_enemy_turn_cycle() -> void:
	var cs := CombatSystemScript.new()
	var hero := _make_hero("Vanguard", 100, 20, 2)
	var enemy := _make_enemy("Cultist", 80, 12, 0)

	cs.start_combat([hero], [enemy])
	_assert_true(cs.is_active, "Бой должен быть активен")
	_assert_eq(cs.get_current_actor(), hero, "Первым должен ходить герой")

	var ok := cs.perform_basic_attack(enemy)
	_assert_true(ok, "Базовая атака героя должна пройти успешно")
	_assert_eq(enemy.hp, 60, "Враг без защиты должен получить 20 урона (80 -> 60)")
	_assert_true(hero.hp < 100, "После хода героя должен сработать ход врага и нанести урон герою")

func test_combat_victory_emits_ended_and_deactivates() -> void:
	var cs := CombatSystemScript.new()
	var hero := _make_hero("Duelist", 100, 50, 0)
	var enemy := _make_enemy("Slime", 30, 5, 0)

	var ended_calls: Array = []
	cs.combat_ended.connect(func(victory: bool, reason: String) -> void:
		ended_calls.append({"victory": victory, "reason": reason})
	)

	cs.start_combat([hero], [enemy])
	var ok := cs.perform_basic_attack(enemy)
	_assert_true(ok, "Удар по врагу должен пройти")
	_assert_true(not cs.is_active, "После победы бой должен завершиться (is_active == false)")
	_assert_eq(ended_calls.size(), 1, "Сигнал combat_ended должен сработать один раз")
	_assert_eq(ended_calls[0]["victory"], true, "При гибели всех врагов victory должен быть true")

func test_defend_and_item_if_supported() -> void:
	var cs := CombatSystemScript.new()
	var hero := _make_hero("Paladin", 100, 15, 0)
	if "item_slot" in hero:
		hero.item_slot = Item.new("heal_potion", "Зелье лечения", 1, Effect.new(0, 20))
	var enemy := _make_enemy("Brute", 100, 10, 0)

	cs.start_combat([hero], [enemy])
	if hero.has_method("defend"):
		var def_ok := cs.perform_defend()
		_assert_true(def_ok, "perform_defend должен возвращать true для активного героя")

	if hero.has_method("use_item") and "item_slot" in hero and hero.item_slot != null:
		hero.hp = 60
		if hero.has_method("_sync_status"):
			hero._sync_status()
		cs.current_turn_index = 0
		var item_ok := cs.perform_use_item(hero)
		_assert_true(item_ok, "perform_use_item должен возвращать true при наличии предмета")
		_assert_true(hero.hp > 60, "Использование лечащего предмета должно восстановить HP")
