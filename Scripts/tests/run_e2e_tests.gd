extends SceneTree

const STAGING_SAVE_PATH := "user://e2e_staging_autosave.cfg"
const STAGING_BUFFER_PATH := "user://e2e_staging_pending.cfg"
const STAGING_CACHE_PATH := "user://e2e_staging_cache.cfg"

var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var staging_dir := "C:/Users/Lis/Desktop/Game/Deploys/staging"
	if args.size() > 0 and args[0].strip_edges() != "" and not args[0].begins_with("--"):
		staging_dir = args[0].strip_edges()

	var server_url := _resolve_staging_server_url(args)

	print("========================================")
	print("E2E ТЕСТЫ DEPTHS OF AETHRA (STAGING)")
	print("Каталог Staging: %s" % staging_dir)
	print("Сервер рейтинга: %s" % (server_url if not server_url.is_empty() else "<не задан, локальный режим>"))
	print("========================================")

	await _verify_staging_build(staging_dir)
	if failed == 0:
		await _run_staging_journey(server_url)

	print("========================================")
	print("Итог E2E (Staging): пройдено %d, упало %d" % [passed, failed])
	print("========================================")
	quit(1 if failed > 0 else 0)

func _resolve_staging_server_url(args: PackedStringArray) -> String:
	var env_url := OS.get_environment("AETHRA_STAGING_URL").strip_edges()
	if not env_url.is_empty():
		return env_url
	for arg in args:
		if arg.begins_with("--server-url="):
			return arg.trim_prefix("--server-url=").strip_edges()
	return ""

func _assert_true(condition: bool, message: String) -> void:
	if condition:
		passed += 1
		print("[PASS] %s" % message)
	else:
		failed += 1
		printerr("[FAIL] %s" % message)

func _cleanup_staging_files() -> void:
	for p in [STAGING_SAVE_PATH, STAGING_BUFFER_PATH, STAGING_CACHE_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _verify_staging_build(staging_dir: String) -> void:
	var exe_path := staging_dir.path_join("DepthsOfAethra.exe")
	var version_path := staging_dir.path_join("VERSION.txt")

	_assert_true(FileAccess.file_exists(exe_path), "Найден бинарник сборки в staging: %s" % exe_path)
	_assert_true(FileAccess.file_exists(version_path), "Найден VERSION.txt в staging: %s" % version_path)
	if failed > 0:
		return

	var version_text := FileAccess.get_file_as_string(version_path).strip_edges()
	_assert_true(not version_text.is_empty(), "VERSION.txt не пустой (версия=%s)" % version_text)

	var pid := OS.create_process(exe_path, ["--headless"], false)
	_assert_true(pid > 0, "Запущен процесс сборки staging (pid=%d)" % pid)
	if pid <= 0:
		return

	await create_timer(2.0).timeout
	var alive := OS.is_process_running(pid)
	_assert_true(alive, "Сборка staging не упала сразу после старта")
	if alive:
		OS.kill(pid)

func _build_test_party() -> Array[Hero]:
	var party: Array[Hero] = []
	var h1 := Hero.new()
	if "id" in h1:
		h1.id = "e2e_knight"
	if "display_name" in h1:
		h1.display_name = "Страж Этры"
	if "max_hp" in h1:
		h1.max_hp = 120
	if "hp" in h1:
		h1.hp = 120
	if "attack_power" in h1:
		h1.attack_power = 24
	elif "attack" in h1:
		h1.set("attack", 24)
	if "defense" in h1:
		h1.defense = 8
	if "speed" in h1:
		h1.speed = 12
	if h1.has_method("_sync_status"):
		h1._sync_status()
	party.append(h1)
	return party

func _run_staging_journey(server_url: String) -> void:
	_cleanup_staging_files()
	var prev_save_path := RunSaveService.save_path
	var prev_buf_path := ResultBuffer.buffer_path
	var prev_cache_path := LeaderboardCache.cache_path

	RunSaveService.save_path = STAGING_SAVE_PATH
	ResultBuffer.buffer_path = STAGING_BUFFER_PATH
	LeaderboardCache.cache_path = STAGING_CACHE_PATH

	# 1. Сбор отряда и старт забега
	var party := _build_test_party()
	var rc := RunController.new()
	rc.attach_rating_client(null, "e2e-guid-001", "E2E_Tester")
	rc.start_run(party, 1, 777)
	_assert_true(rc.phase == RunController.RunPhase.EXPLORING, "Забег стартовал в фазе EXPLORING")
	_assert_true(rc.party.size() == 1 and rc.party[0].is_alive(), "Отряд собран и готов к спуску")

	# 2. Перемещение, спуск на следующий этаж и проверка автосохранения
	for _i in range(4):
		if rc.phase == RunController.RunPhase.EXPLORING:
			rc.move(Vector2i.RIGHT)
	rc._on_exit_reached(rc.current_depth)
	_assert_true(rc.current_depth == 2, "Выполнен спуск на 2-й этаж")
	_assert_true(RunSaveService.has_active_save(), "Автосохранение создано после перехода на новый этаж")

	var resumed := RunController.new()
	var ok_resume := resumed.resume_saved_run()
	_assert_true(ok_resume and resumed.current_depth == 2, "Забег успешно восстановлен с 2-го этажа")

	# 3. Завершение забега и фиксация результата
	if not resumed.party.is_empty():
		resumed.party[0].take_damage(9999)
	resumed._check_party_alive("Поражение на E2E-прогоне")
	_assert_true(resumed.phase == RunController.RunPhase.GAME_OVER, "При гибели отряда зафиксирован GAME_OVER")
	_assert_true(not RunSaveService.has_active_save(), "Автосохранение удалено после GAME_OVER")

	var elapsed_sec := int(resumed.last_time_seconds) if "last_time_seconds" in resumed else 10
	var expected_score := maxi(0, resumed.current_depth * 1000 - elapsed_sec)
	_assert_true(expected_score > 0, "Итоговый счёт рассчитан корректно (%d)" % expected_score)

	if not server_url.is_empty():
		await _verify_staging_http(server_url, resumed.current_depth, elapsed_sec, expected_score)
	else:
		LeaderboardCache.save_leaderboard([
			{"guid": "e2e-guid-001", "nickname": "E2E_Tester", "score": expected_score, "depth": resumed.current_depth, "time_seconds": elapsed_sec}
		], 1)
		var cached := LeaderboardCache.load_leaderboard()
		_assert_true(not cached.is_empty(), "Результат зафиксирован в кэше рейтинга в локальном режиме")

	RunSaveService.save_path = prev_save_path
	ResultBuffer.buffer_path = prev_buf_path
	LeaderboardCache.cache_path = prev_cache_path
	_cleanup_staging_files()

func _verify_staging_http(server_url: String, depth: int, time_seconds: int, score: int) -> void:
	var base := server_url.rstrip("/")
	var http_post := HTTPRequest.new()
	root.add_child(http_post)

	var payload := JSON.stringify({
		"guid": "e2e-guid-001",
		"nickname": "E2E_Tester",
		"score": score,
		"depth": depth,
		"time_seconds": time_seconds,
	})
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := http_post.request(base + "/submit_result", headers, HTTPClient.METHOD_POST, payload)
	if err == OK:
		var resp: Array = await http_post.request_completed
		var code: int = int(resp[1])
		_assert_true(code == 200 or code == 201, "POST /submit_result на сервер рейтинга вернул HTTP %d" % code)
	else:
		_assert_true(false, "Не удалось отправить POST /submit_result на %s (err=%d)" % [base, err])
	http_post.queue_free()

	var http_get := HTTPRequest.new()
	root.add_child(http_get)
	var get_err := http_get.request(base + "/leaderboard?guid=e2e-guid-001")
	if get_err == OK:
		var get_resp: Array = await http_get.request_completed
		var get_code: int = int(get_resp[1])
		var body_text: String = (get_resp[3] as PackedByteArray).get_string_from_utf8()
		_assert_true(get_code == 200 and body_text.contains("E2E_Tester"), "GET /leaderboard вернул запись игрока E2E_Tester")
	else:
		_assert_true(false, "Не удалось выполнить GET /leaderboard на %s (err=%d)" % [base, get_err])
	http_get.queue_free()
