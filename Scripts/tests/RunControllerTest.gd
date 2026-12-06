extends SceneTree

const RunControllerScript := preload("res://Scripts/core/RunController.gd")

var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	run_suite()
	print("========================================")
	print("Итог тестов RunController: пройдено %d, упало %d" % [passed, failed])
	print("========================================")
	quit(1 if failed > 0 else 0)

func run_suite() -> Dictionary:
	passed = 0
	failed = 0

	test_initial_state()
	test_move_ignored_outside_exploring()
	test_exit_reached_advances_depth_and_restores_resources()
	test_chest_restores_resources_and_heals_alive_heroes()
	test_trap_triggers_game_over_when_party_falls()
	test_combat_victory_returns_to_exploring()
	test_combat_defeat_sets_game_over_and_calculates_score()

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

func _make_hero(hp: int = 50, max_hp: int = 50, name: String = "Hero") -> Hero:
	var h := Hero.new()
	if "display_name" in h:
		h.display_name = name
	if "max_hp" in h:
		h.max_hp = max_hp
	if "hp" in h:
		h.hp = hp
	return h

func test_initial_state() -> void:
	var rc := RunControllerScript.new()
	_assert_eq(rc.current_depth, 1, "Начальный этаж по умолчанию должен быть 1")
	_assert_eq(rc.phase, RunControllerScript.RunPhase.IDLE, "Начальная фаза должна быть IDLE")
	_assert_eq(rc.last_score, 0, "Начальный last_score должен быть 0")

func test_move_ignored_outside_exploring() -> void:
	var rc := RunControllerScript.new()
	rc._set_phase(RunControllerScript.RunPhase.IDLE)
	var before_light: int = rc.resources.light
	var before_supplies: int = rc.resources.supplies

	rc.move(Vector2i.RIGHT)

	_assert_eq(rc.resources.light, before_light, "В фазе IDLE move не должен тратить свет")
	_assert_eq(rc.resources.supplies, before_supplies, "В фазе IDLE move не должен тратить провизию")

func test_exit_reached_advances_depth_and_restores_resources() -> void:
	var rc := RunControllerScript.new()
	rc.current_depth = 2
	rc.resources.light = 30
	rc.resources.supplies = 20

	rc._on_exit_reached(2)

	_assert_eq(rc.current_depth, 3, "Переход с 2 этажа должен переводить на 3")
	_assert_true(rc.resources.light >= 45, "При спуске свет должен восстанавливаться (+15)")
	_assert_true(rc.resources.supplies >= 30, "При спуске провизия должна восстанавливаться (+10)")

func test_chest_restores_resources_and_heals_alive_heroes() -> void:
	var rc := RunControllerScript.new()
	var alive_hero := _make_hero(20, 50, "Alive")
	var dead_hero := _make_hero(0, 50, "Dead")
	rc.party = [alive_hero, dead_hero]
	rc.resources.light = 10
	rc.resources.supplies = 10

	rc._on_object_interacted(Floor.ObjectType.CHEST, Vector2i(1, 1))

	_assert_true(rc.resources.light >= 30, "Сундук должен восстанавливать +20 света")
	_assert_true(rc.resources.supplies >= 30, "Сундук должен восстанавливать +20 провизии")
	if alive_hero.has_method("is_alive") and alive_hero.is_alive():
		_assert_true(alive_hero.hp > 20, "Живой герой должен получить лечение от сундука")
	if dead_hero.has_method("is_alive") and not dead_hero.is_alive():
		_assert_eq(dead_hero.hp, 0, "Мёртвый герой не должен оживать от сундука")

func test_trap_triggers_game_over_when_party_falls() -> void:
	var rc := RunControllerScript.new()
	var h := _make_hero(5, 50, "Scout")
	rc.party = [h]
	rc.current_depth = 2
	rc._set_phase(RunControllerScript.RunPhase.EXPLORING)
	rc._run_start_msec = Time.get_ticks_msec()

	var finished_calls: Array = []
	rc.run_finished.connect(func(victory: bool, reason: String) -> void:
		finished_calls.append({"victory": victory, "reason": reason})
	)

	rc._on_object_interacted(Floor.ObjectType.TRAP, Vector2i(2, 2))

	_assert_eq(rc.phase, RunControllerScript.RunPhase.GAME_OVER, "Гибель всего отряда на ловушке должна переводить в GAME_OVER")
	_assert_eq(finished_calls.size(), 1, "Сигнал run_finished должен сработать ровно один раз")
	_assert_true(rc.last_score > 0, "При завершении забега на 2 этаже счёт должен быть рассчитан")

func test_combat_victory_returns_to_exploring() -> void:
	var rc := RunControllerScript.new()
	rc._set_phase(RunControllerScript.RunPhase.COMBAT)
	rc._pending_enemy_pos = Vector2i(3, 3)

	rc._on_combat_ended(true, "Enemies defeated")

	_assert_eq(rc.phase, RunControllerScript.RunPhase.EXPLORING, "Победа в бою должна возвращать фазу EXPLORING")
	_assert_eq(rc._pending_enemy_pos, Vector2i(-1, -1), "После боя _pending_enemy_pos должен сбрасываться")

func test_combat_defeat_sets_game_over_and_calculates_score() -> void:
	var rc := RunControllerScript.new()
	rc.current_depth = 3
	rc._run_start_msec = Time.get_ticks_msec()
	rc._set_phase(RunControllerScript.RunPhase.COMBAT)

	rc._on_combat_ended(false, "Party wiped")

	_assert_eq(rc.phase, RunControllerScript.RunPhase.GAME_OVER, "Поражение в бою должно переводить в GAME_OVER")
	_assert_true(rc.last_score > 0, "При поражении должен посчитаться итоговый счёт")
