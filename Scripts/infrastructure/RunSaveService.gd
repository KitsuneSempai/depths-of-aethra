class_name RunSaveService
extends RefCounted

const SAVE_PATH := "user://run_autosave.cfg"
static var save_path: String = SAVE_PATH

static func has_active_save() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return false
	return bool(cfg.get_value("Run", "active", false))

static func save_run_state(controller: RunController) -> bool:
	if controller == null:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("Run", "active", true)
	cfg.set_value("Run", "depth", maxi(1, controller.current_depth))
	var elapsed: int = controller.get_elapsed_seconds() if controller.has_method("get_elapsed_seconds") else controller.last_time_seconds
	cfg.set_value("Run", "elapsed_seconds", elapsed)
	var seed_val: int = controller.generator.seed_value if (controller.generator != null and "seed_value" in controller.generator) else 0
	cfg.set_value("Run", "seed", seed_val)
	cfg.set_value("Run", "light", controller.resources.light if controller.resources != null else 100)
	cfg.set_value("Run", "supplies", controller.resources.supplies if controller.resources != null else 100)

	var serialized_party: Array[Dictionary] = []
	for h in controller.party:
		if h == null:
			continue
		var item_data := {}
		if "item_slot" in h and h.item_slot != null:
			var it = h.item_slot
			var heal_val: int = it.effect.heal_amount if (it.effect != null and "heal_amount" in it.effect) else 25
			var dmg_val: int = it.effect.damage_amount if (it.effect != null and "damage_amount" in it.effect) else 0
			item_data = {
				"id": it.id if "id" in it else "heal_potion",
				"name": it.display_name if "display_name" in it else (it.item_name if "item_name" in it else "Зелье лечения"),
				"charges": it.charges if "charges" in it else 2,
				"heal": heal_val,
				"dmg": dmg_val
			}
		var class_val: int = int(h.get("class_id")) if "class_id" in h else (int(h.get("hero_class")) if "hero_class" in h else 0)
		serialized_party.append({
			"id": h.id if "id" in h else "hero",
			"name": h.display_name if "display_name" in h else "Герой",
			"class_id": class_val,
			"hp": h.hp if "hp" in h else 100,
			"max_hp": h.max_hp if "max_hp" in h else 100,
			"attack_power": h.attack_power if "attack_power" in h else (h.attack if "attack" in h else 15),
			"defense": h.defense if "defense" in h else 5,
			"speed": h.speed if "speed" in h else 10,
			"item": item_data
		})
	cfg.set_value("Party", "members", serialized_party)
	return cfg.save(save_path) == OK

static func load_run_state() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return {}
	if not bool(cfg.get_value("Run", "active", false)):
		return {}

	var raw_party: Variant = cfg.get_value("Party", "members", [])
	var restored_party: Array[Hero] = []
	if raw_party is Array:
		for entry in raw_party:
			if not (entry is Dictionary):
				continue
			var d: Dictionary = entry
			var h := Hero.new()
			if "id" in h:
				h.id = str(d.get("id", "hero"))
			if "display_name" in h:
				h.display_name = str(d.get("name", "Герой"))
			if "class_id" in h:
				h.set("class_id", int(d.get("class_id", 0)))
			elif "hero_class" in h:
				h.set("hero_class", int(d.get("class_id", 0)))
			if "max_hp" in h:
				h.max_hp = int(d.get("max_hp", 100))
			if "hp" in h:
				h.hp = clampi(int(d.get("hp", h.max_hp)), 0, h.max_hp)
			if "attack_power" in h:
				h.attack_power = int(d.get("attack_power", 15))
			elif "attack" in h:
				h.set("attack", int(d.get("attack_power", 15)))
			if "defense" in h:
				h.defense = int(d.get("defense", 5))
			if "speed" in h:
				h.speed = int(d.get("speed", 10))
			if h.has_method("_sync_status"):
				h._sync_status()

			var item_dict: Variant = d.get("item", {})
			if item_dict is Dictionary and not (item_dict as Dictionary).is_empty() and "item_slot" in h:
				var it: Dictionary = item_dict
				h.item_slot = Item.new(
					str(it.get("id", "heal_potion")),
					str(it.get("name", "Зелье лечения")),
					int(it.get("charges", 2)),
					Effect.new(int(it.get("dmg", 0)), int(it.get("heal", 25)))
				)
			restored_party.append(h)

	return {
		"depth": maxi(1, int(cfg.get_value("Run", "depth", 1))),
		"elapsed_seconds": maxi(0, int(cfg.get_value("Run", "elapsed_seconds", 0))),
		"seed": int(cfg.get_value("Run", "seed", 0)),
		"light": maxi(0, int(cfg.get_value("Run", "light", 100))),
		"supplies": maxi(0, int(cfg.get_value("Run", "supplies", 100))),
		"party": restored_party
	}

static func clear_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
