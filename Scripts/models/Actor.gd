class_name Actor
extends RefCounted

enum ActorStatus {
	ALIVE,
	WOUNDED,
	DEAD
}

enum ClassId {
	TANK,
	DPS,
	HEALER,
	MAGE
}

enum EnemyType {
	TYPE_1,
	TYPE_2,
	TYPE_3,
	TYPE_4,
	BOSS
}

var id: String = ""
var display_name: String = ""
var hp: int = 100
var max_hp: int = 100
var mana: int = 0
var max_mana: int = 0
var attack_power: int = 10
var defense: int = 0
var is_defending: bool = false
var status: ActorStatus = ActorStatus.ALIVE

func _init(
	p_id: String = "",
	p_name: String = "",
	p_max_hp: int = 100,
	p_max_mana: int = 0,
	p_attack: int = 10,
	p_defense: int = 0
) -> void:
	id = p_id
	display_name = p_name
	max_hp = maxi(1, p_max_hp)
	hp = max_hp
	max_mana = maxi(0, p_max_mana)
	mana = max_mana
	attack_power = maxi(0, p_attack)
	defense = maxi(0, p_defense)
	_sync_status()

func is_alive() -> bool:
	return status != ActorStatus.DEAD and hp > 0

func take_damage(amount: int) -> int:
	if status == ActorStatus.DEAD:
		return 0
	var raw_damage := maxi(0, amount - defense)
	if is_defending:
		raw_damage = int(floor(raw_damage * 0.5))
		is_defending = false
	hp = maxi(0, hp - raw_damage)
	_sync_status()
	return raw_damage

func heal(amount: int) -> int:
	if status == ActorStatus.DEAD or amount <= 0:
		return 0
	var old_hp := hp
	hp = mini(max_hp, hp + amount)
	_sync_status()
	return hp - old_hp

func spend_mana(cost: int) -> bool:
	if cost <= 0:
		return true
	if mana < cost:
		return false
	mana -= cost
	return true
var active_dots: Dictionary = {} # dot_id -> {"name": String, "damage": int, "turns": int}

func apply_dot(dot_id: String, dot_name: String, dot_dmg: int, turns: int) -> void:
	if not is_alive() or dot_dmg <= 0 or turns <= 0:
		return
	active_dots[dot_id] = {
		"name": dot_name,
		"damage": dot_dmg,
		"turns": turns
	}

func tick_dots() -> Array[String]:
	var logs: Array[String] = []
	if not is_alive() or active_dots.is_empty():
		return logs

	var keys := active_dots.keys()
	for key in keys:
		if not is_alive():
			break
		var entry: Dictionary = active_dots[key]
		var dmg: int = int(entry.get("damage", 0))
		var turns: int = int(entry.get("turns", 0))
		var dot_name: String = str(entry.get("name", "Эффект"))
		if dmg > 0 and turns > 0:
			var dealt := take_damage(dmg)
			logs.append("%s получает %d урона от '%s'" % [display_name, dealt, dot_name])
			turns -= 1
		if turns <= 0 or not is_alive():
			active_dots.erase(key)
		else:
			entry["turns"] = turns
			active_dots[key] = entry

	return logs
func _sync_status() -> void:
	if hp <= 0:
		hp = 0
		status = ActorStatus.DEAD
	elif hp < max_hp:
		status = ActorStatus.WOUNDED
	else:
		status = ActorStatus.ALIVE
