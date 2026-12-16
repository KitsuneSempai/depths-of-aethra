extends SceneTree

const TEST_SAVE_PATH := "user://test_run_autosave.cfg"
const TEST_BUFFER_PATH := "user://test_pending_results.cfg"
const TEST_CACHE_PATH := "user://test_leaderboard_cache.cfg"

var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	var summary := run_suite()
	print("========================================")
	print("Итог тестов PersistenceAndSave: пройдено %d, упало %d" % [summary["passed"], summary["failed"]])
	print("========================================")
	quit(1 if summary["failed"] > 0 else 0)

func run_suite() -> Dictionary:
	passed = 0
	failed = 0

	_test_run_save_and_resume()
	_test_run_save_cleared_on_game_over()
	_test_result_buffer_enqueue_and_remove()
	_test_leaderboard_cache_save_and_load()

	return {"passed": passed, "failed": failed}

func _assert_true(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s" % message)

func _cleanup_files() -> void:
	for p in [TEST_SAVE_PATH, TEST_BUFFER_PATH, TEST_CACHE_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _make_hero(id: String, name: String, hp: int = 100) -> Hero:
	var h := Hero.new()
	if "id" in h:
		h.id = id
	if "display_name" in h:
		h.display_name = name
	if "max_hp" in h:
		h.max_hp = hp
	if "hp" in h:
		h.hp = hp
	if h.has_method("_sync_status"):
		h._sync_status()
	return h

func _test_run_save_and_resume() -> void:
	_cleanup_files()
	var prev_save_path := RunSaveService.save_path
	RunSaveService.save_path = TEST_SAVE_PATH

	var rc := RunController.new()
	var party: Array[Hero] = [_make_hero("h1", "Рыцарь", 100)]
	rc.start_run(party, 1, 4242)
	rc._on_exit_reached(1)

	var has_save := RunSaveService.has_active_save()
	var resumed_rc := RunController.new()
	var resumed := resumed_rc.resume_saved_run()

	RunSaveService.save_path = prev_save_path
	_cleanup_files()

	_assert_true(has_save, "После перехода на следующий этаж должно появиться активное автосохранение")
	_assert_true(resumed, "resume_saved_run должен успешно восстановить сохранённый забег")
	_assert_true(resumed_rc.current_depth == 2, "Восстановленный забег должен быть на 2 этаже")
	_assert_true(resumed_rc.party.size() == 1, "Состав отряда должен восстановиться")

func _test_run_save_cleared_on_game_over() -> void:
	_cleanup_files()
	var prev_save_path := RunSaveService.save_path
	RunSaveService.save_path = TEST_SAVE_PATH

	var rc := RunController.new()
	var h := _make_hero("h1", "Маг", 10)
	rc.start_run([h], 1, 100)
	h.take_damage(50)
	rc._check_party_alive("Поражение")

	var cleared := not RunSaveService.has_active_save()

	RunSaveService.save_path = prev_save_path
	_cleanup_files()

	_assert_true(cleared, "При гибели отряда (GAME_OVER) автосохранение должно очищаться")

func _test_result_buffer_enqueue_and_remove() -> void:
	_cleanup_files()
	var prev_buf_path := ResultBuffer.buffer_path
	ResultBuffer.buffer_path = TEST_BUFFER_PATH

	ResultBuffer.enqueue({
		"guid": "guid-1",
		"nickname": "Тестер",
		"score": 1950,
		"depth": 2,
		"time_seconds": 50,
	})
	var items := ResultBuffer.load_all()
	var ok := items.size() == 1 and int(items[0].get("score", 0)) == 1950
	if ok:
		ResultBuffer.remove_section(str(items[0].get("_section", "")))
		ok = ResultBuffer.count() == 0

	ResultBuffer.buffer_path = prev_buf_path
	_cleanup_files()

	_assert_true(ok, "ResultBuffer должен сохранять результат в очередь и удалять после отправки")

func _test_leaderboard_cache_save_and_load() -> void:
	_cleanup_files()
	var prev_cache_path := LeaderboardCache.cache_path
	LeaderboardCache.cache_path = TEST_CACHE_PATH

	var sample := [{"guid": "g1", "nickname": "Лидер", "score": 3000, "depth": 3, "time_seconds": 0}]
	LeaderboardCache.save_leaderboard(sample, 1)
	var loaded := LeaderboardCache.load_leaderboard()
	var ok := int(loaded.get("rank", -1)) == 1 and (loaded.get("entries", []) as Array).size() == 1

	LeaderboardCache.cache_path = prev_cache_path
	_cleanup_files()

	_assert_true(ok, "LeaderboardCache должен сохранять и возвращать кэшированный топ и позицию игрока")
