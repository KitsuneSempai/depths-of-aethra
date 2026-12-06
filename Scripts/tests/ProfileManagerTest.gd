extends SceneTree

const ProfileManagerScript := preload("res://Scripts/infrastructure/ProfileManager.gd")
const TEST_PROFILE_PATH := "user://test_profile_logic.cfg"
const TEST_LEADERBOARD_PATH := "user://test_profile_leaderboard.cfg"

var passed: int = 0
var failed: int = 0
var _orig_leaderboard_path: String = ""

func _initialize() -> void:
	run_suite()
	print("========================================")
	print("Итог тестов ProfileManager: пройдено %d, упало %d" % [passed, failed])
	print("========================================")
	quit(1 if failed > 0 else 0)

func run_suite() -> Dictionary:
	passed = 0
	failed = 0
	_orig_leaderboard_path = LeaderboardSystem.leaderboard_path
	LeaderboardSystem.leaderboard_path = TEST_LEADERBOARD_PATH

	test_creates_new_profile_uuid_and_saves()
	test_loads_existing_profile_and_preserves_guid()
	test_set_nickname_trims_and_preserves_on_blank()

	LeaderboardSystem.leaderboard_path = _orig_leaderboard_path
	_cleanup_temp_files()
	return {"passed": passed, "failed": failed}

func _create_isolated_manager() -> Node:
	_cleanup_temp_files()
	var pm := ProfileManagerScript.new()
	pm.profile_path = TEST_PROFILE_PATH
	pm.player_guid = ""
	pm.player_nickname = ""
	pm.is_profile_saved = false
	return pm

func _cleanup_temp_files() -> void:
	for path in [TEST_PROFILE_PATH, TEST_LEADERBOARD_PATH]:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(abs_path)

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

func test_creates_new_profile_uuid_and_saves() -> void:
	var pm := _create_isolated_manager()
	pm.load_or_create_profile()

	_assert_eq(pm.player_guid.length(), 36, "Новый профиль должен получить UUID v4 длиной 36 символов")
	_assert_eq(pm.player_nickname, "Игрок", "Ник нового профиля по умолчанию должен быть 'Игрок'")
	_assert_true(pm.is_profile_saved, "Флаг is_profile_saved должен быть true после успешного сохранения")
	_assert_true(FileAccess.file_exists(TEST_PROFILE_PATH), "Файл тестового профиля должен создаться на диске")
	pm.free()

func test_loads_existing_profile_and_preserves_guid() -> void:
	var pm := _create_isolated_manager()
	pm.load_or_create_profile()
	var saved_guid: String = pm.player_guid
	pm.set_nickname("  AethraBlade  ")
	pm.free()

	# Не вызываем _create_isolated_manager(), чтобы не удалить сохранённый файл
	var pm_reloaded := ProfileManagerScript.new()
	pm_reloaded.profile_path = TEST_PROFILE_PATH
	pm_reloaded.load_or_create_profile()

	_assert_eq(pm_reloaded.player_guid, saved_guid, "При повторной загрузке GUID должен сохраниться")
	_assert_eq(pm_reloaded.player_nickname, "AethraBlade", "При повторной загрузке ник должен восстановиться")
	pm_reloaded.free()
	_cleanup_temp_files()

func test_set_nickname_trims_and_preserves_on_blank() -> void:
	var pm := _create_isolated_manager()
	pm.load_or_create_profile()
	pm.set_nickname("  Vanguard  ")
	_assert_eq(pm.player_nickname, "Vanguard", "Пробелы по краям ника должны обрезаться")

	pm.set_nickname("    ")
	_assert_eq(pm.player_nickname, "Vanguard", "Пустой/пробельный ввод не должен затирать текущий ник")
	pm.free()
