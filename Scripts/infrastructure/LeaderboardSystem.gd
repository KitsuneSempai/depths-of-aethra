class_name LeaderboardSystem
extends RefCounted

const LEADERBOARD_PATH := "user://leaderboard.cfg"
const ENTRY_PREFIX := "entry_"
static var leaderboard_path: String = LEADERBOARD_PATH

static func calculate_score(depth: int, elapsed_seconds: int) -> int:
	var safe_depth: int = maxi(1, depth)
	var safe_time: int = maxi(0, elapsed_seconds)
	return maxi(0, safe_depth * 1000 - safe_time)

static func normalize_nickname(raw_name: String) -> String:
	return raw_name.strip_edges().to_lower()

static func is_nickname_taken(nickname: String, exclude_guid: String = "") -> bool:
	var norm: String = normalize_nickname(nickname)
	if norm.is_empty():
		return false
	var entries: Array[Dictionary] = load_entries()
	for entry in entries:
		var entry_guid: String = str(entry.get("guid", ""))
		if not exclude_guid.is_empty() and entry_guid == exclude_guid:
			continue
		if normalize_nickname(str(entry.get("nickname", ""))) == norm:
			return true
	return false

static func make_unique_nickname(base_name: String, exclude_guid: String = "") -> String:
	var cleaned: String = base_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Игрок"
	if not is_nickname_taken(cleaned, exclude_guid):
		return cleaned
	var suffix: int = 2
	while true:
		var candidate: String = "%s_%d" % [cleaned, suffix]
		if not is_nickname_taken(candidate, exclude_guid):
			return candidate
		suffix += 1
	return cleaned

static func load_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var cfg := ConfigFile.new()
	if cfg.load(leaderboard_path) != OK:
		return result
	for section in cfg.get_sections():
		result.append({
			"id": str(cfg.get_value(section, "id", section)),
			"guid": str(cfg.get_value(section, "guid", "")),
			"nickname": str(cfg.get_value(section, "nickname", "Игрок")),
			"score": int(cfg.get_value(section, "score", 0)),
			"depth": int(cfg.get_value(section, "depth", 1)),
			"time_seconds": int(cfg.get_value(section, "time_seconds", 0))
		})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)
	return result

static func submit_score(guid: String, nickname: String, depth: int, elapsed_seconds: int) -> Dictionary:
	var safe_guid: String = guid.strip_edges()
	if safe_guid.is_empty():
		safe_guid = "anon_%d" % Time.get_ticks_msec()

	var unique_nick: String = make_unique_nickname(nickname, safe_guid)
	var score: int = calculate_score(depth, elapsed_seconds)
	var entry_id: String = "%s_%d" % [safe_guid, Time.get_ticks_msec()]
	var section_name: String = "%s%s" % [ENTRY_PREFIX, entry_id]
	var safe_depth: int = maxi(1, depth)
	var safe_time: int = maxi(0, elapsed_seconds)

	var cfg := ConfigFile.new()
	cfg.load(leaderboard_path)

	var existing_section: String = ""
	for section in cfg.get_sections():
		if str(cfg.get_value(section, "guid", "")) == safe_guid:
			existing_section = section
			break

	if not existing_section.is_empty():
		var old_score: int = int(cfg.get_value(existing_section, "score", 0))
		cfg.set_value(existing_section, "nickname", unique_nick)
		if score > old_score:
			cfg.set_value(existing_section, "score", score)
			cfg.set_value(existing_section, "depth", safe_depth)
			cfg.set_value(existing_section, "time_seconds", safe_time)
	else:
		cfg.set_value(section_name, "id", entry_id)
		cfg.set_value(section_name, "guid", safe_guid)
		cfg.set_value(section_name, "nickname", unique_nick)
		cfg.set_value(section_name, "score", score)
		cfg.set_value(section_name, "depth", safe_depth)
		cfg.set_value(section_name, "time_seconds", safe_time)

	var _err := cfg.save(leaderboard_path)
	return {
		"nickname": unique_nick,
		"score": score,
		"entries": load_entries()
	}
