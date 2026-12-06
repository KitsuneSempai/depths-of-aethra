class_name ExplorationSystem
extends RefCounted

signal moved(new_pos: Vector2i)
signal encounter_started(enemy: Enemy, pos: Vector2i)
signal object_interacted(obj_type: Floor.ObjectType, pos: Vector2i)
signal exit_reached(depth: int)
signal action_blocked(reason: String)

var current_floor: Floor = null
var player_pos: Vector2i = Vector2i.ZERO
var vision_radius: int = 2
var resource_system: ResourceSystem = null
var party_ref: Array = []

func attach_party(p_party: Array) -> void:
	party_ref = p_party
func attach_resource_system(p_resource_system: ResourceSystem) -> void:
	resource_system = p_resource_system
	if resource_system != null:
		set_vision_radius(resource_system.get_vision_radius())
func start_floor(floor_data: Floor, p_vision_radius: int = 2) -> void:
	current_floor = floor_data
	vision_radius = maxi(1, p_vision_radius)
	player_pos = current_floor.start_pos
	current_floor.reveal_around(player_pos, vision_radius)

func set_vision_radius(radius: int) -> void:
	vision_radius = maxi(1, radius)
	if current_floor != null:
		current_floor.reveal_around(player_pos, vision_radius)

func move_step(dir: Vector2i) -> bool:
	if current_floor == null:
		action_blocked.emit("Этаж не загружен")
		return false

	var target := player_pos + dir
	if not current_floor.is_walkable(target):
		action_blocked.emit("Путь заблокирован")
		return false

	player_pos = target
	if resource_system != null:
		resource_system.consume_step(party_ref)
		set_vision_radius(resource_system.get_vision_radius())
	current_floor.reveal_around(player_pos, vision_radius)
	moved.emit(player_pos)

	if current_floor.enemies.has(player_pos):
		var enemy: Enemy = current_floor.enemies[player_pos]
		if enemy != null and enemy.is_alive():
			encounter_started.emit(enemy, player_pos)
			return true

	if current_floor.objects.has(player_pos):
		var obj: Floor.ObjectType = current_floor.objects[player_pos]
		current_floor.objects.erase(player_pos)
		object_interacted.emit(obj, player_pos)

	if player_pos == current_floor.exit_pos:
		if current_floor.depth % 10 == 0 and _has_boss_alive():
			action_blocked.emit("Сначала победите босса этажа!")
			return true
		exit_reached.emit(current_floor.depth)

	return true

func clear_enemy_at(pos: Vector2i) -> void:
	if current_floor != null and current_floor.enemies.has(pos):
		current_floor.enemies.erase(pos)

func _has_boss_alive() -> bool:
	if current_floor == null:
		return false
	for enemy in current_floor.enemies.values():
		if enemy is Enemy and enemy.enemy_type == Actor.EnemyType.BOSS and enemy.is_alive():
			return true
	return false
