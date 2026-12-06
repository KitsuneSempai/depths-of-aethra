extends Node

signal profile_error(message: String)

const PROFILE_PATH := "user://profile.cfg"
const SECTION_NAME := "Player"
const KEY_GUID := "guid"
const KEY_NICKNAME := "nickname"
static var profile_path: String = PROFILE_PATH

var player_guid: String = ""
var player_nickname: String = ""
var is_profile_saved: bool = false

func _ready() -> void:
	load_or_create_profile()

func load_or_create_profile() -> void:
	var config := ConfigFile.new()
	var err := config.load(profile_path)

	if err == OK and config.has_section_key(SECTION_NAME, KEY_GUID):
		var saved_guid := str(config.get_value(SECTION_NAME, KEY_GUID, ""))
		if not saved_guid.is_empty():
			player_guid = saved_guid
			var raw_nick := str(config.get_value(SECTION_NAME, KEY_NICKNAME, "Игрок"))
			player_nickname = LeaderboardSystem.make_unique_nickname(raw_nick, player_guid)
			is_profile_saved = true
			print("[ProfileManager] Профиль загружен. GUID: ", player_guid, " | Ник: ", player_nickname)
			return

	_create_and_save_profile(config)

func set_nickname(new_name: String) -> String:
	if player_guid.is_empty():
		player_guid = _generate_uuid_v4()

	var cleaned := new_name.strip_edges()
	if cleaned.is_empty():
		cleaned = player_nickname if not player_nickname.is_empty() else "Игрок"

	player_nickname = LeaderboardSystem.make_unique_nickname(cleaned, player_guid)

	var config := ConfigFile.new()
	config.load(profile_path)
	config.set_value(SECTION_NAME, KEY_GUID, player_guid)
	config.set_value(SECTION_NAME, KEY_NICKNAME, player_nickname)

	var err := config.save(profile_path)
	if err != OK:
		err = config.save(profile_path)

	if err == OK:
		is_profile_saved = true
	else:
		is_profile_saved = false
		var msg := "Не удалось сохранить ник в profile.cfg."
		printerr("[ProfileManager] ", msg)
		profile_error.emit(msg)

	return player_nickname

func _create_and_save_profile(config: ConfigFile) -> void:
	player_guid = _generate_uuid_v4()
	player_nickname = LeaderboardSystem.make_unique_nickname("Игрок", player_guid)

	config.set_value(SECTION_NAME, KEY_GUID, player_guid)
	config.set_value(SECTION_NAME, KEY_NICKNAME, player_nickname)

	# Первая попытка записи
	var err := config.save(profile_path)
	if err != OK:
		# Повторная попытка при ошибке записи в user:// (исключение E1)
		err = config.save(profile_path)

	if err == OK:
		is_profile_saved = true
		print("[ProfileManager] Создан новый профиль. GUID: ", player_guid, " | Ник: ", player_nickname)
	else:
		is_profile_saved = false
		var msg := "Не удалось сохранить profile.cfg. Работа в режиме без сохранения профиля."
		printerr("[ProfileManager] ", msg)
		profile_error.emit(msg)

func _generate_uuid_v4() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var bytes := PackedByteArray()
	bytes.resize(16)
	for i in range(16):
		bytes[i] = rng.randi_range(0, 255)

	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80

	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8),
		hex.substr(8, 4),
		hex.substr(12, 4),
		hex.substr(16, 4),
		hex.substr(20, 12)
	]
