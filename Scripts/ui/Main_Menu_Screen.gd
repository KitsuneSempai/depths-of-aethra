extends Control

const PARTY_BUILDER_SCENE_PATH := "res://scenes/ui/PartyBuilderScreen.tscn"
const LEADERBOARD_SCENE_PATH := "res://scenes/ui/LeaderboardScreen.tscn"

@onready var profile_status_label: Label = $CenterContainer/MenuBox/ProfileStatusLabel
@onready var nickname_input: LineEdit = $CenterContainer/MenuBox/NicknameInput

var _nickname_hint: String = ""

func _ready() -> void:
	ProfileManager.profile_error.connect(_on_profile_error)

	if nickname_input != null:
		nickname_input.text_submitted.connect(_on_nickname_submitted)
		nickname_input.focus_exited.connect(_on_nickname_focus_exited)
		if "player_nickname" in ProfileManager:
			nickname_input.text = str(ProfileManager.player_nickname)

	_update_profile_label()

func _apply_nickname_from_input() -> void:
	if nickname_input == null:
		return
	if not ("player_nickname" in ProfileManager) or not ProfileManager.has_method("set_nickname"):
		return

	var raw: String = nickname_input.text.strip_edges()
	var saved_nick: String = str(ProfileManager.set_nickname(raw))
	nickname_input.text = saved_nick

	if not raw.is_empty() and raw.to_lower() != saved_nick.to_lower():
		_nickname_hint = "Ник занят, выбран: %s" % saved_nick
	else:
		_nickname_hint = ""

	_update_profile_label()

func _on_nickname_submitted(_new_text: String) -> void:
	_apply_nickname_from_input()

func _on_nickname_focus_exited() -> void:
	_apply_nickname_from_input()

func _update_profile_label() -> void:
	if ProfileManager.is_profile_saved:
		var short_guid: String = ProfileManager.player_guid.substr(0, 8)
		var base_text: String = "ID: %s... | Ник: %s" % [short_guid, str(ProfileManager.player_nickname)]
		if not _nickname_hint.is_empty():
			base_text += " (%s)" % _nickname_hint
		profile_status_label.text = base_text
	else:
		profile_status_label.text = "Режим без сохранения профиля (ошибка записи)"

func _on_profile_error(message: String) -> void:
	profile_status_label.text = message

func _on_new_run_button_pressed() -> void:
	_apply_nickname_from_input()
	print("[MainMenu] Новый забег. GUID: ", ProfileManager.player_guid, " | Ник: ", ProfileManager.player_nickname)
	get_tree().change_scene_to_file(PARTY_BUILDER_SCENE_PATH)

func _on_leaderboard_button_pressed() -> void:
	_apply_nickname_from_input()
	print("[MainMenu] Открытие рейтинга")
	get_tree().change_scene_to_file(LEADERBOARD_SCENE_PATH)

func _on_quit_button_pressed() -> void:
	get_tree().quit()
