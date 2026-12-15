extends SceneTree

const ResourceSystemScript := preload("res://Scripts/core/ResourceSystem.gd")

var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	run_suite()
	print("========================================")
	print("Итог тестов ResourceSystem: пройдено %d, упало %d" % [passed, failed])
	print("========================================")
	quit(1 if failed > 0 else 0)

func run_suite() -> Dictionary:
	passed = 0
	failed = 0

	test_initial_values_and_clamping()
	test_vision_radius_thresholds()
	test_consume_step_and_light_depleted()
	test_starvation_damage_and_supplies_depleted()
	test_restore_light_and_supplies_capped()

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

func _make_actor(hp: int, max_hp: int = 50, name: String = "Unit") -> Actor:
	var a := Actor.new(name, name, max_hp, 0, 10, 0)
	a.hp = hp
	a._sync_status()
	return a

func test_initial_values_and_clamping() -> void:
	var rs := ResourceSystemScript.new(80, 60)
	_assert_eq(rs.max_light, 80, "max_light должен быть 80")
	_assert_eq(rs.light, 80, "Начальный light должен равняться max_light")
	_assert_eq(rs.max_supplies, 60, "max_supplies должен быть 60")
	_assert_eq(rs.supplies, 60, "Начальный supplies должен равняться max_supplies")

	var clamped := ResourceSystemScript.new(0, -10)
	_assert_eq(clamped.max_light, 1, "Некорректный max_light должен приводиться к 1")
	_assert_eq(clamped.max_supplies, 1, "Некорректный max_supplies должен приводиться к 1")

func test_vision_radius_thresholds() -> void:
	var rs := ResourceSystemScript.new(100, 100)
	rs.light = 61
	_assert_eq(rs.get_vision_radius(), 4, "При light > 60 радиус обзора должен быть 4")

	rs.light = 60
	_assert_eq(rs.get_vision_radius(), 3, "При light = 60 радиус обзора должен быть 3")

	rs.light = 26
	_assert_eq(rs.get_vision_radius(), 3, "При light = 26 радиус обзора должен быть 3")

	rs.light = 25
	_assert_eq(rs.get_vision_radius(), 2, "При light = 25 радиус обзора должен быть 2")

	rs.light = 0
	_assert_eq(rs.get_vision_radius(), 2, "При light = 0 радиус обзора должен быть 2")

func test_consume_step_and_light_depleted() -> void:
	var rs := ResourceSystemScript.new(100, 100)
	rs.light = 1
	rs.supplies = 10

	var light_depleted_hits: Array[int] = []
	rs.light_depleted.connect(func() -> void:
		light_depleted_hits.append(1)
	)

	rs.consume_step([])
	_assert_eq(rs.light, 0, "После шага с light=1 свет должен стать 0")
	_assert_eq(rs.supplies, 9, "После шага провизия должна уменьшиться на 1")
	_assert_eq(light_depleted_hits.size(), 1, "Сигнал light_depleted должен сработать при переходе в 0")

	rs.consume_step([])
	_assert_eq(rs.light, 0, "Свет не должен уходить ниже 0")
	_assert_eq(light_depleted_hits.size(), 1, "Сигнал light_depleted не должен повторяться, если свет уже был 0")

func test_starvation_damage_and_supplies_depleted() -> void:
	var rs := ResourceSystemScript.new(100, 100)
	rs.supplies = 1
	var alive_hero := _make_actor(20, 50, "Alive")
	var dead_hero := _make_actor(0, 50, "Dead")

	var depleted_damages: Array[int] = []
	rs.supplies_depleted.connect(func(dmg: int) -> void:
		depleted_damages.append(dmg)
	)

	rs.consume_step([alive_hero, dead_hero])
	_assert_eq(rs.supplies, 0, "Провизия должна стать 0")
	_assert_eq(depleted_damages.size(), 1, "Сигнал supplies_depleted должен сработать при обнулении провизии")
	_assert_eq(depleted_damages[0], 4, "Урон от голода должен быть равен STARVATION_DAMAGE (4)")
	_assert_eq(alive_hero.hp, 16, "Живой участник должен получить 4 урона от голода")
	_assert_eq(dead_hero.hp, 0, "Мёртвый участник не должен менять HP от голода")

func test_restore_light_and_supplies_capped() -> void:
	var rs := ResourceSystemScript.new(100, 100)
	rs.light = 90
	rs.supplies = 95

	rs.restore_light(25)
	rs.restore_supplies(25)
	_assert_eq(rs.light, 100, "restore_light не должен превышать max_light")
	_assert_eq(rs.supplies, 100, "restore_supplies не должен превышать max_supplies")

	rs.restore_light(-10)
	rs.restore_supplies(0)
	_assert_eq(rs.light, 100, "Отрицательное восстановление света должно игнорироваться")
	_assert_eq(rs.supplies, 100, "Нулевое восстановление провизии должно игнорироваться")
