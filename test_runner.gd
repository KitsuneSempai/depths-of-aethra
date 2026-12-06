extends Node

const LeaderboardLogicTestScript := preload("res://Scripts/tests/LeaderboardLogicTest.gd")

func _ready() -> void:
	var suite := LeaderboardLogicTestScript.new()
	suite.run_suite()
	print("[TestRunner] Готово: пройдено %d, упало %d" % [suite.passed, suite.failed])
