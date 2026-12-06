class_name Floor
extends RefCounted

enum TileType {
	WALL,
	FLOOR,
	CORRIDOR,
	EXIT
}

enum ObjectType {
	NONE,
	CHEST,
	TRAP
}

var depth: int = 1
var width: int = 21
var height: int = 21

var tiles: Array = []
var explored: Array = []
var objects: Dictionary = {} # Vector2i -> ObjectType
var enemies: Dictionary = {} # Vector2i -> Enemy
var rooms: Array[Rect2i] = []
var start_pos: Vector2i = Vector2i(1, 1)
var exit_pos: Vector2i = Vector2i(19, 19)

func _init(p_depth: int = 1, p_width: int = 21, p_height: int = 21) -> void:
	depth = maxi(1, p_depth)
	width = p_width
	height = p_height
	_init_grids()

func _init_grids() -> void:
	tiles.clear()
	explored.clear()
	for y in range(height):
		var row_tiles: Array = []
		var row_exp: Array = []
		for x in range(width):
			row_tiles.append(TileType.WALL)
			row_exp.append(false)
		tiles.append(row_tiles)
		explored.append(row_exp)

func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < width and pos.y >= 0 and pos.y < height

func get_tile(pos: Vector2i) -> TileType:
	if not in_bounds(pos):
		return TileType.WALL
	return tiles[pos.y][pos.x]

func set_tile(pos: Vector2i, tile_type: TileType) -> void:
	if in_bounds(pos):
		tiles[pos.y][pos.x] = tile_type

func is_walkable(pos: Vector2i) -> bool:
	var t := get_tile(pos)
	return t == TileType.FLOOR or t == TileType.CORRIDOR or t == TileType.EXIT

func is_explored(pos: Vector2i) -> bool:
	if not in_bounds(pos):
		return false
	return explored[pos.y][pos.x]

func reveal_around(center: Vector2i, radius: int) -> void:
	var r := maxi(1, radius)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var p := Vector2i(center.x + dx, center.y + dy)
			if in_bounds(p) and (abs(dx) + abs(dy) <= r + 1):
				explored[p.y][p.x] = true
