extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var staging_dir := "C:/Users/Lis/Desktop/Game/Deploys/staging"
	if args.size() > 0 and args[0].strip_edges() != "":
		staging_dir = args[0].strip_edges()

	var exe_path := staging_dir.path_join("DepthsOfAethra.exe")
	var version_path := staging_dir.path_join("VERSION.txt")

	if not FileAccess.file_exists(exe_path):
		printerr("E2E FAIL: executable not found at ", exe_path)
		quit(1)
		return

	if not FileAccess.file_exists(version_path):
		printerr("E2E FAIL: VERSION.txt not found at ", version_path)
		quit(1)
		return

	var version_text := FileAccess.get_file_as_string(version_path).strip_edges()
	if version_text.is_empty():
		printerr("E2E FAIL: VERSION.txt is empty")
		quit(1)
		return

	print("E2E CHECK: starting ", exe_path, " (version=", version_text, ")")
	var pid := OS.create_process(exe_path, ["--headless"], false)
	if pid <= 0:
		printerr("E2E FAIL: failed to launch process")
		quit(1)
		return

	# Даём сборке 2 секунды на инициализацию и проверяем, что она не упала сразу
	await create_timer(2.0).timeout

	if not OS.is_process_running(pid):
		printerr("E2E FAIL: process ", pid, " exited prematurely")
		quit(1)
		return

	# Завершаем тестовый экземпляр сборки после успешной проверки старта
	OS.kill(pid)
	print("E2E PASS: staging build verified (pid=", pid, ", version=", version_text, ")")
	quit(0)
