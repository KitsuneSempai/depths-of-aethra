extends SceneTree

const TEST_LEADERBOARD_PATH := "user://test_leaderboard_logic.cfg"

var _passed: int = 0
var _failed: int = 0

func _initialize() -> void:
	var summary := run_suite()
	print("========================================")
	print("Итог тестов: пройдено %d, упало %d" % [summary["passed"], summary["failed"]])
	print("========================================")
	quit(1 if summary["failed"] > 0 else 0)

func run_suite() -> Dictionary:
	_passed = 0
	_failed = 0
	_run_all_tests()
	_cleanup_temp_file()
	return {"passed": _passed, "failed": _failed}

func _run_all_tests() -> void:
	_reset_leaderboard_file()
	test_empty_file_returns_empty_array()
	test_calculate_score_normal_and_clamped()
	test_nickname_normalization_default_and_suffix_chain()
	test_submit_score_keeps_best_updates_on_better_and_sorts()
	test_submit_score_anon_guid_when_empty()

func _reset_leaderboard_file() -> void:
	LeaderboardSystem.leaderboard_path = TEST_LEADERBOARD_PATH
	_cleanup_temp_file()

func _cleanup_temp_file() -> void:
	var abs_path: String = ProjectSettings.globalize_path(TEST_LEADERBOARD_PATH)
	if FileAccess.file_exists(TEST_LEADERBOARD_PATH):
		DirAccess.remove_absolute(abs_path)

func _assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s | ожидалось: %s, получено: %s" % [message, str(expected), str(actual)])

func _assert_true(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s" % message)

func test_empty_file_returns_empty_array() -> void:
	_reset_leaderboard_file()
	var entries: Array[Dictionary] = LeaderboardSystem.load_entries()
	_assert_eq(entries.size(), 0, "При отсутствии файла рейтинга должен возвращаться пустой массив")

func test_calculate_score_normal_and_clamped() -> void:
	_reset_leaderboard_file()
	_assert_eq(LeaderboardSystem.calculate_score(1, 0), 1000, "1 этаж, 0 сек -> 1000 очков")
	_assert_eq(LeaderboardSystem.calculate_score(3, 125), 2875, "3 этаж, 125 сек -> 2875 очков")
	_assert_eq(LeaderboardSystem.calculate_score(1, 5000), 0, "Очки не должны уходить в минус")
	_assert_eq(LeaderboardSystem.calculate_score(0, 10), 990, "Этаж меньше 1 приводится к 1")
	_assert_eq(LeaderboardSystem.calculate_score(2, -15), 2000, "Отрицательное время приводится к 0 сек")

func test_nickname_normalization_default_and_suffix_chain() -> void:
	_reset_leaderboard_file()
	_assert_eq(
		LeaderboardSystem.normalize_nickname("  AlEx_99  "),
		"alex_99",
		"Нормализация убирает пробелы по краям и приводит к нижнему регистру"
	)
	_assert_eq(
		LeaderboardSystem.make_unique_nickname("   ", "guid-1"),
		"Игрок",
		"Пустой или пробельный ник заменяется на 'Игрок'"
	)

	LeaderboardSystem.submit_score("guid-1", "Aethra", 2, 50)
	LeaderboardSystem.submit_score("guid-2", "Aethra_2", 2, 60)

	_assert_true(
		LeaderboardSystem.is_nickname_taken("  aethra ", "guid-3"),
		"Ник должен проверяться без учёта регистра и пробелов для другого GUID"
	)
	_assert_true(
		not LeaderboardSystem.is_nickname_taken("aethra", "guid-1"),
		"Свой же ник для того же GUID не считается занятым"
	)
	_assert_eq(
		LeaderboardSystem.make_unique_nickname("Aethra", "guid-3"),
		"Aethra_3",
		"Если заняты базовый ник и _2, должен выбраться _3"
	)

func test_submit_score_keeps_best_updates_on_better_and_sorts() -> void:
	_reset_leaderboard_file()
	LeaderboardSystem.submit_score("guid-a", "Scout", 2, 100) # 1900
	LeaderboardSystem.submit_score("guid-b", "Vanguard", 4, 200) # 3800

	# Худший результат guid-b (1500) не должен затереть 3800
	var after_worse: Dictionary = LeaderboardSystem.submit_score("guid-b", "Vanguard", 2, 500)
	var entries_worse: Array[Dictionary] = after_worse.get("entries", [])
	_assert_eq(entries_worse.size(), 2, "Должно остаться 2 записи для 2 разных GUID")
	_assert_eq(entries_worse[0].get("score", 0), 3800, "Лучший счёт guid-b (3800) должен сохраниться")

	# Более высокий результат guid-a (5 этажей, 100 сек -> 4900) должен поднять guid-a на 1 место
	var after_better: Dictionary = LeaderboardSystem.submit_score("guid-a", "Scout", 5, 100)
	var entries_better: Array[Dictionary] = after_better.get("entries", [])
	_assert_eq(entries_better[0].get("guid", ""), "guid-a", "После улучшения рекорда guid-a должен выйти на 1 место")
	_assert_eq(entries_better[0].get("score", 0), 4900, "Новый лучший счёт guid-a должен быть 4900")
	_assert_eq(entries_better[0].get("depth", 0), 5, "Этаж лучшего забега должен обновиться на 5")
	_assert_eq(entries_better[0].get("time_seconds", 0), 100, "Время лучшего забега должно обновиться на 100")

func test_submit_score_anon_guid_when_empty() -> void:
	_reset_leaderboard_file()
	var res: Dictionary = LeaderboardSystem.submit_score("   ", "Tester", 1, 10)
	var entries: Array[Dictionary] = res.get("entries", [])
	_assert_eq(entries.size(), 1, "Запись с пустым GUID должна сохраниться")
	_assert_true(
		str(entries[0].get("guid", "")).begins_with("anon_"),
		"При пустом GUID должен сгенерироваться временный анонимный идентификатор"
	)
