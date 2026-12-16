extends SceneTree

const SUITES := [
	{"name": "LeaderboardSystem", "path": "res://Scripts/tests/LeaderboardLogicTest.gd"},
	{"name": "ProfileManager", "path": "res://Scripts/tests/ProfileManagerTest.gd"},
	{"name": "RunController", "path": "res://Scripts/tests/RunControllerTest.gd"},
	{"name": "DungeonGenerator", "path": "res://Scripts/tests/DungeonGeneratorTest.gd"},
	{"name": "ResourceSystem", "path": "res://Scripts/tests/ResourceSystemTest.gd"},
	{"name": "CombatSystem", "path": "res://Scripts/tests/CombatSystemTest.gd"},
	{"name": "PersistenceAndSaveTest", "path": "res://Scripts/tests/PersistenceAndSaveTest.gd"},
]

func _initialize() -> void:
	var total_passed := 0
	var total_failed := 0

	print("========================================")
	print("ЗАПУСК ВСЕХ UNIT-ТЕСТОВ DEPTHS OF AETHRA")
	print("========================================")

	for suite_info in SUITES:
		var suite_name: String = suite_info["name"]
		var script_path: String = suite_info["path"]

		if not ResourceLoader.exists(script_path):
			printerr("[ERROR] Не найден файл теста: %s" % script_path)
			total_failed += 1
			continue

		var suite_script: GDScript = load(script_path)
		var suite_instance: Object = suite_script.new()
		if not suite_instance.has_method("run_suite"):
			printerr("[ERROR] В %s отсутствует метод run_suite()" % script_path)
			total_failed += 1
			continue

		var result: Dictionary = suite_instance.run_suite()
		var p: int = int(result.get("passed", 0))
		var f: int = int(result.get("failed", 0))
		total_passed += p
		total_failed += f
		print("[%s] пройдено: %d | упало: %d" % [suite_name, p, f])

	print("========================================")
	print("ОБЩИЙ ИТОГ UNIT-ТЕСТОВ: пройдено %d, упало %d" % [total_passed, total_failed])
	print("========================================")
	quit(1 if total_failed > 0 else 0)
