class_name DungeonGenerator
extends RefCounted

const MAX_FLOORS := 10
const MAX_REGEN_ATTEMPTS := 15

var _rng := RandomNumberGenerator.new()

func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()

func generate_floor(depth: int) -> Floor:
	var valid_depth := maxi(1, depth)
	for _attempt in range(MAX_REGEN_ATTEMPTS):
		var candidate := _build_floor(valid_depth)
		if _is_reachable(candidate):
			return candidate
	return _build_floor(valid_depth)

func _build_floor(depth: int) -> Floor:
	var floor_data := Floor.new(depth, 21, 21)
	var desired_rooms := 6

	for _i in range(40):
		if floor_data.rooms.size() >= desired_rooms:
			break
		var rw := _rng.randi_range(3, 5)
		var rh := _rng.randi_range(3, 5)
		var rx := _rng.randi_range(1, floor_data.width - rw - 2)
		var ry := _rng.randi_range(1, floor_data.height - rh - 2)
		var padded := Rect2i(rx, ry, rw, rh).grow(1)

		var overlaps := false
		for existing in floor_data.rooms:
			if existing.grow(1).intersects(padded):
				overlaps = true
				break

		if not overlaps:
			var room := Rect2i(rx, ry, rw, rh)
			floor_data.rooms.append(room)
			_carve_room(floor_data, room, Floor.TileType.FLOOR)

	if floor_data.rooms.is_empty():
		var fallback := Rect2i(2, 2, 5, 5)
		floor_data.rooms.append(fallback)
		_carve_room(floor_data, fallback, Floor.TileType.FLOOR)

	for i in range(1, floor_data.rooms.size()):
		var prev_center := _room_center(floor_data.rooms[i - 1])
		var curr_center := _room_center(floor_data.rooms[i])
		_carve_corridor(floor_data, prev_center, curr_center)

	floor_data.start_pos = _room_center(floor_data.rooms[0])
	var last_room := floor_data.rooms[floor_data.rooms.size() - 1]
	floor_data.exit_pos = _room_center(last_room)
	floor_data.set_tile(floor_data.exit_pos, Floor.TileType.EXIT)
	floor_data.reveal_around(floor_data.start_pos, 2)

	_place_enemies(floor_data, depth)
	_place_objects(floor_data)
	return floor_data

func _carve_room(floor_data: Floor, room: Rect2i, tile_type: Floor.TileType) -> void:
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			floor_data.set_tile(Vector2i(x, y), tile_type)

func _carve_corridor(floor_data: Floor, a: Vector2i, b: Vector2i) -> void:
	var curr := a
	while curr.x != b.x:
		if floor_data.get_tile(curr) == Floor.TileType.WALL:
			floor_data.set_tile(curr, Floor.TileType.CORRIDOR)
		curr.x += 1 if b.x > curr.x else -1
	while curr.y != b.y:
		if floor_data.get_tile(curr) == Floor.TileType.WALL:
			floor_data.set_tile(curr, Floor.TileType.CORRIDOR)
		curr.y += 1 if b.y > curr.y else -1

func _room_center(room: Rect2i) -> Vector2i:
	return Vector2i(room.position.x + room.size.x / 2, room.position.y + room.size.y / 2)

func _place_enemies(floor_data: Floor, depth: int) -> void:
	floor_data.enemies.clear()
	var normal_types: Array[Actor.EnemyType] = [
		Actor.EnemyType.TYPE_1,
		Actor.EnemyType.TYPE_2,
		Actor.EnemyType.TYPE_3,
		Actor.EnemyType.TYPE_4
	]

	for i in range(1, floor_data.rooms.size()):
		var pos := _room_center(floor_data.rooms[i])
		if pos == floor_data.start_pos or pos == floor_data.exit_pos:
			continue
		var idx := _rng.randi_range(0, normal_types.size() - 1)
		var e_type: Actor.EnemyType = normal_types[idx]
		var hp := 65 + depth * 12
		var atk := 10 + depth * 2
		floor_data.enemies[pos] = Enemy.new(
			"enemy_%d_%d" % [depth, i],
			"Враг %d" % (int(e_type) + 1),
			e_type,
			hp,
			atk,
			2
		)

	if depth % 10 == 0:
		var boss_pos := _find_boss_pos(floor_data)
		var boss_hp := 220 + maxi(0, depth - 10) * 25
		var boss_atk := 24 + maxi(0, depth - 10) * 3
		var boss_def := 6 + maxi(0, depth - 10) / 3
		floor_data.enemies[boss_pos] = Enemy.new(
			"boss_%d" % depth,
			"Страж Глубин (%d эт.)" % depth,
			Actor.EnemyType.BOSS,
			boss_hp,
			boss_atk,
			boss_def
		)

func _find_boss_pos(floor_data: Floor) -> Vector2i:
	var candidates: Array[Vector2i] = [
		Vector2i(floor_data.exit_pos.x - 1, floor_data.exit_pos.y),
		Vector2i(floor_data.exit_pos.x + 1, floor_data.exit_pos.y),
		Vector2i(floor_data.exit_pos.x, floor_data.exit_pos.y - 1),
		Vector2i(floor_data.exit_pos.x, floor_data.exit_pos.y + 1)
	]
	for c in candidates:
		if floor_data.is_walkable(c) and c != floor_data.start_pos and c != floor_data.exit_pos:
			return c

	for y in range(1, floor_data.height - 1):
		for x in range(1, floor_data.width - 1):
			var p := Vector2i(x, y)
			if floor_data.is_walkable(p) and p != floor_data.start_pos and p != floor_data.exit_pos:
				return p

	return floor_data.exit_pos
func _place_objects(floor_data: Floor) -> void:
	floor_data.objects.clear()
	for i in range(1, floor_data.rooms.size()):
		var room := floor_data.rooms[i]
		var candidate := Vector2i(room.position.x, room.position.y)
		if not floor_data.is_walkable(candidate):
			continue
		if candidate == floor_data.start_pos or candidate == floor_data.exit_pos:
			continue
		if floor_data.enemies.has(candidate):
			continue
		if _rng.randf() < 0.5:
			floor_data.objects[candidate] = Floor.ObjectType.CHEST
		else:
			floor_data.objects[candidate] = Floor.ObjectType.TRAP

func _is_reachable(floor_data: Floor) -> bool:
	var visited := {}
	var queue: Array[Vector2i] = [floor_data.start_pos]
	visited[floor_data.start_pos] = true

	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front()
		if curr == floor_data.exit_pos:
			return true
		for d in dirs:
			var nxt: Vector2i = curr + d
			if not visited.has(nxt) and floor_data.is_walkable(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return false
