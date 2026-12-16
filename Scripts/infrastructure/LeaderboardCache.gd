class_name LeaderboardCache
extends RefCounted

const CACHE_PATH := "user://leaderboard_cache.cfg"
static var cache_path: String = CACHE_PATH

static func save_leaderboard(entries: Array, player_rank: int = -1) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("Meta", "rank", player_rank)
	cfg.set_value("Meta", "updated_at_msec", Time.get_ticks_msec())
	cfg.set_value("Data", "entries", entries)
	cfg.save(cache_path)

static func load_leaderboard() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(cache_path) != OK:
		return {"rank": -1, "entries": []}
	return {
		"rank": int(cfg.get_value("Meta", "rank", -1)),
		"entries": cfg.get_value("Data", "entries", [])
	}
