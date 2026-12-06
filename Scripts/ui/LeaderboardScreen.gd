extends Control

const MAIN_MENU_SCENE_PATH := "res://scenes/ui/MainMenuScreen.tscn"
const LeaderboardSystemScript: GDScript = preload("res://Scripts/infrastructure/LeaderboardSystem.gd")

@onready var leaderboard_text: RichTextLabel = $MarginContainer/VBoxContainer/ScrollContainer/LeaderboardText
@onready var refresh_button: Button = $MarginContainer/VBoxContainer/ButtonsHBox/RefreshButton
@onready var back_button: Button = $MarginContainer/VBoxContainer/ButtonsHBox/BackButton

func _ready() -> void:
	refresh_button.focus_mode = Control.FOCUS_NONE
	back_button.focus_mode = Control.FOCUS_NONE

	refresh_button.pressed.connect(_render_leaderboard)
	back_button.pressed.connect(_on_back_pressed)

	_render_leaderboard()

func _render_leaderboard() -> void:
	var entries: Array[Dictionary] = LeaderboardSystemScript.load_entries()
	if entries.is_empty():
		leaderboard_text.text = "Записей пока нет. Сыграйте первый забег, чтобы попасть в рейтинг!"
		return

	var current_guid: String = str(ProfileManager.player_guid) if "player_guid" in ProfileManager else ""
	var lines: PackedStringArray = []
	lines.append("[code]№  | Ник                  | Очки    | Этаж | Время  | ID[/code]")
	lines.append("[code]---+----------------------+---------+------+--------+----------[/code]")

	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		var rank := i + 1
		var nick := str(entry.get("nickname", "Игрок"))
		var score := int(entry.get("score", 0))
		var depth := int(entry.get("depth", 1))
		var time_sec := int(entry.get("time_seconds", 0))
		var guid := str(entry.get("guid", ""))
		var short_id := guid.substr(0, 8) if guid.length() >= 8 else guid
		var you_mark := " ◀ ВЫ" if (not current_guid.is_empty() and guid == current_guid) else ""

		var row := "[code]%2d | %-20s | %7d | %4d | %4d с | %s[/code]%s" % [
			rank,
			nick.substr(0, 20),
			score,
			depth,
			time_sec,
			short_id,
			you_mark
		]
		lines.append(row)

	leaderboard_text.text = "\n".join(lines)

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
