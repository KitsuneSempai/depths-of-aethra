class_name ResultBuffer
extends RefCounted

const BUFFER_PATH := "user://pending_results.cfg"
static var buffer_path: String = BUFFER_PATH

static func enqueue(payload: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(buffer_path)
	var section := "item_%d_%d" % [Time.get_ticks_usec(), cfg.get_sections().size()]
	for key in payload.keys():
		cfg.set_value(section, str(key), payload[key])
	cfg.save(buffer_path)

static func load_all() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var cfg := ConfigFile.new()
	if cfg.load(buffer_path) != OK:
		return items
	for section in cfg.get_sections():
		items.append({
			"_section": section,
			"guid": str(cfg.get_value(section, "guid", "")),
			"nickname": str(cfg.get_value(section, "nickname", "Игрок")),
			"score": int(cfg.get_value(section, "score", 0)),
			"depth": int(cfg.get_value(section, "depth", 1)),
			"time_seconds": int(cfg.get_value(section, "time_seconds", 0))
		})
	return items

static func remove_section(section: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(buffer_path) != OK:
		return
	if cfg.has_section(section):
		cfg.erase_section(section)
		cfg.save(buffer_path)

static func count() -> int:
	return load_all().size()
