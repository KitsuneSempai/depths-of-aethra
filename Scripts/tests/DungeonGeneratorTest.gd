extends SceneTree

const DungeonGeneratorScript := preload("res://Scripts/core/DungeonGenerator.gd")

var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	run_suite()
	print("========================================")
	print("Итог тестов DungeonGenerator: пройдено %d, упало %d" % [passed, failed])
	print("========================================")
	quit(1 if failed > 0 else 0)

func run_suite() -> Dictionary:
	passed = 0
	failed = 0

	test_generate_floor_basic_structure_and_reachability()
	test_depth_clamping_and_start_vision()
	test_deterministic_generation_with_same_seed()
	test_normal_enemy_scaling_by_depth()
	test_boss_spawns_every_10_floors_and_scales()
	test_objects_placed_on_walkable_non_blocked_tiles()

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

func _count_bosses(floor_data: Floor) -> int:
	var count := 0
	for enemy_val in floor_data.enemies.values():
		if enemy_val is Enemy and enemy_val.enemy_type == Actor.EnemyType.BOSS:
			count += 1
	return count

func test_generate_floor_basic_structure_and_reachability() -> void:
	var gen := DungeonGeneratorScript.new(1001)
	var f := gen.generate_floor(1)

	_assert_true(f != null, "generate_floor(1) должен вернуть Floor")
	_assert_eq(f.width, 21, "Ширина этажа должна быть 21")
	_assert_eq(f.height, 21, "Высота этажа должна быть 21")
	_assert_true(f.rooms.size() >= 1 and f.rooms.size() <= 6, "Количество комнат должно быть в диапазоне 1..6")
	_assert_eq(f.get_tile(f.exit_pos), Floor.TileType.EXIT, "В exit_pos должен быть тайл EXIT")
	_assert_true(gen._is_reachable(f), "Выход должен быть достижим от start_pos")

func test_depth_clamping_and_start_vision() -> void:
	var gen := DungeonGeneratorScript.new(2002)
	var f := gen.generate_floor(-3)

	_assert_eq(f.depth, 1, "Отрицательная/нулевая глубина должна приводиться к 1")
	_assert_true(f.is_explored(f.start_pos), "Стартовая клетка должна быть разведана")
	_assert_true(f.is_explored(f.start_pos + Vector2i(1, 0)), "Соседняя клетка старта должна быть разведана")

func test_deterministic_generation_with_same_seed() -> void:
	var gen_a := DungeonGeneratorScript.new(55555)
	var gen_b := DungeonGeneratorScript.new(55555)

	var f_a := gen_a.generate_floor(4)
	var f_b := gen_b.generate_floor(4)

	_assert_eq(f_a.rooms.size(), f_b.rooms.size(), "При одинаковом seed число комнат совпадает")
	_assert_eq(f_a.start_pos, f_b.start_pos, "При одинаковом seed start_pos совпадает")
	_assert_eq(f_a.exit_pos, f_b.exit_pos, "При одинаковом seed exit_pos совпадает")
	_assert_eq(f_a.enemies.size(), f_b.enemies.size(), "При одинаковом seed число врагов совпадает")
	_assert_eq(f_a.objects.size(), f_b.objects.size(), "При одинаковом seed число объектов совпадает")

func test_normal_enemy_scaling_by_depth() -> void:
	var gen := DungeonGeneratorScript.new(7777)
	var f1 := gen.generate_floor(1)
	var f5 := gen.generate_floor(5)

	_assert_true(f1.enemies.size() > 0, "На 1 этаже должны появляться обычные враги")
	for enemy_val in f1.enemies.values():
		if enemy_val is Enemy and enemy_val.enemy_type != Actor.EnemyType.BOSS:
			_assert_eq(enemy_val.max_hp, 77, "HP обычного врага на 1 этаже: 65 + 1*12 = 77")
			_assert_eq(enemy_val.attack_power, 12, "attack_power обычного врага на 1 этаже: 10 + 1*2 = 12")
			break

	for enemy_val in f5.enemies.values():
		if enemy_val is Enemy and enemy_val.enemy_type != Actor.EnemyType.BOSS:
			_assert_eq(enemy_val.max_hp, 125, "HP обычного врага на 5 этаже: 65 + 5*12 = 125")
			_assert_eq(enemy_val.attack_power, 20, "attack_power обычного врага на 5 этаже: 10 + 5*2 = 20")
			break

func test_boss_spawns_every_10_floors_and_scales() -> void:
	var gen := DungeonGeneratorScript.new(9090)
	var f9 := gen.generate_floor(9)
	var f10 := gen.generate_floor(10)
	var f20 := gen.generate_floor(20)

	_assert_eq(_count_bosses(f9), 0, "На 9 этаже босса быть не должно")
	_assert_eq(_count_bosses(f10), 1, "На 10 этаже должен появиться 1 босс")
	_assert_eq(_count_bosses(f20), 1, "На 20 этаже должен появиться 1 босс")

	for enemy_val in f10.enemies.values():
		if enemy_val is Enemy and enemy_val.enemy_type == Actor.EnemyType.BOSS:
			_assert_eq(enemy_val.max_hp, 220, "HP босса на 10 этаже должен быть 220")
			_assert_eq(enemy_val.attack_power, 24, "attack_power босса на 10 этаже должен быть 24")
			_assert_eq(enemy_val.defense, 6, "defense босса на 10 этаже должен быть 6")

	for enemy_val in f20.enemies.values():
		if enemy_val is Enemy and enemy_val.enemy_type == Actor.EnemyType.BOSS:
			_assert_eq(enemy_val.max_hp, 470, "HP босса на 20 этаже: 220 + 10*25 = 470")
			_assert_eq(enemy_val.attack_power, 54, "attack_power босса на 20 этаже: 24 + 10*3 = 54")
			_assert_eq(enemy_val.defense, 9, "defense босса на 20 этаже: 6 + 10/3 = 9")

func test_objects_placed_on_walkable_non_blocked_tiles() -> void:
	var gen := DungeonGeneratorScript.new(31415)
	var f := gen.generate_floor(3)

	for pos in f.objects.keys():
		_assert_true(f.is_walkable(pos), "Объект должен стоять на проходимой клетке")
		_assert_true(pos != f.start_pos and pos != f.exit_pos, "Объект не должен стоять на старте или выходе")
		_assert_true(not f.enemies.has(pos), "Объект не должен перекрывать врага")
