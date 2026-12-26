@tool
class_name EmberfallLayout
extends Node2D















const TILE: = 56
const MAP_W: = 50
const MAP_H: = 50
const ROAD_SCALE: = 2

@export var ground_layer_path: NodePath
@export var road_layer_path: NodePath
@export var buildings_parent_path: NodePath
@export var ground_source_id: = 0

@export var ground_tiles: = {
	"base": Vector2i(0, 0), 
	"plaza": Vector2i(1, 0), 
	"market": Vector2i(2, 0), 
	"garden": Vector2i(3, 0), 
	"farm": Vector2i(4, 0), 
	"training": Vector2i(5, 0), 
}
@export var road_terrain_set: = 0
@export var road_terrain: = 0



@export var scene_paths: = {}
@export var use_placeholders: = true
@export var rebuild: = false: set = _set_rebuild



const ROADS: Array[Rect2i] = [
	Rect2i(22, 3, 6, 43), 
	Rect2i(1, 23, 48, 4), 
	Rect2i(3, 10, 19, 2), 
	Rect2i(28, 10, 19, 2), 
	Rect2i(19, 41, 3, 2), 
	Rect2i(28, 41, 5, 2), 
]


const GROUND_ZONES: = [
	[Rect2i(19, 19, 12, 12), "plaza"], 
	[Rect2i(3, 16, 13, 7), "market"], 
	[Rect2i(3, 27, 13, 7), "market"], 
	[Rect2i(33, 16, 14, 7), "garden"], 
	[Rect2i(2, 34, 7, 12), "farm"], 
	[Rect2i(10, 34, 9, 12), "farm"], 
	[Rect2i(33, 36, 14, 11), "training"], 
]


const BUILDINGS: = [
	["gate_north", "gate_north", Rect2i(22, 0, 6, 3)], 
	["gate_south", "gate_south", Rect2i(22, 46, 6, 4)], 
	["portal", "portal", Rect2i(24, 47, 2, 2)], 
	["griffin_statue", "statue", Rect2i(23, 23, 4, 4)], 
	["guild", "guild", Rect2i(28, 14, 5, 5)], 
	["potion_shop", "potion", Rect2i(17, 14, 5, 5)], 
	["forge", "forge", Rect2i(33, 27, 5, 5)], 
	["bakery", "bakery", Rect2i(18, 34, 4, 4)], 
	["church_south", "chapel", Rect2i(28, 34, 4, 4)], 
	["merchant_cassian", "merchant", Rect2i(18, 43, 4, 3)], 
	["quest_board", "board", Rect2i(9, 21, 2, 2)], 
	["garden_pond", "pond", Rect2i(40, 18, 4, 3)], 
	["stall_n1", "stall", Rect2i(4, 18, 3, 3)], 
	["stall_n2", "stall", Rect2i(8, 17, 3, 3)], 
	["stall_n3", "stall", Rect2i(12, 18, 3, 3)], 
	["stall_s1", "stall", Rect2i(4, 29, 3, 3)], 
	["stall_s2", "stall", Rect2i(8, 30, 3, 3)], 
	["stall_s3", "stall", Rect2i(12, 29, 3, 3)], 
]


const HOUSE_ROW_Y: = 4
const HOUSE_W: = 4
const HOUSE_H: = 5
const HOUSE_X_WEST: = [3, 8, 13, 18]
const HOUSE_X_EAST: = [28, 33, 38, 43]


const NPC_SPAWNS: = {
	"north_residential": Vector2i(25, 9), 
	"plaza": Vector2i(25, 28), 
	"west_market": Vector2i(9, 25), 
	"east_garden": Vector2i(40, 21), 
	"farm": Vector2i(12, 40), 
	"training": Vector2i(40, 41), 
	"south_gate": Vector2i(25, 44), 
}



func _set_rebuild(v: bool) -> void :
	rebuild = false
	if v and is_inside_tree():
		build()


func build() -> void :
	var ground: = get_node_or_null(ground_layer_path) as TileMapLayer
	var road: = get_node_or_null(road_layer_path) as TileMapLayer
	var parent: = get_node_or_null(buildings_parent_path) as Node2D
	if ground == null or road == null or parent == null:
		push_error("EmberfallLayout: ground/road/buildings path belum diisi.")
		return
	_clear_generated(parent)
	_paint_ground(ground)
	_paint_roads(road)
	_spawn_all(parent)
	_spawn_markers(parent)
	validate()
	print("EmberfallLayout: selesai (%d x %d tile)." % [MAP_W, MAP_H])


func _clear_generated(parent: Node) -> void :
	for c in parent.get_children():
		if c.has_meta("emberfall_generated"):
			parent.remove_child(c)
			c.queue_free()


func _paint_ground(layer: TileMapLayer) -> void :
	layer.clear()
	for y in MAP_H:
		for x in MAP_W:
			layer.set_cell(Vector2i(x, y), ground_source_id, ground_tiles["base"])
	for z in GROUND_ZONES:
		var r: Rect2i = z[0]
		var atlas: Vector2i = ground_tiles.get(z[1], ground_tiles["base"])
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				layer.set_cell(Vector2i(x, y), ground_source_id, atlas)


func _paint_roads(layer: TileMapLayer) -> void :
	layer.clear()
	var cells: Array[Vector2i] = []
	for r in ROADS:
		for y in range(r.position.y * ROAD_SCALE, r.end.y * ROAD_SCALE):
			for x in range(r.position.x * ROAD_SCALE, r.end.x * ROAD_SCALE):
				var c: = Vector2i(x, y)
				if not cells.has(c):
					cells.append(c)

	var p: Rect2i = GROUND_ZONES[0][0]
	for y in range(p.position.y * ROAD_SCALE, p.end.y * ROAD_SCALE):
		for x in range(p.position.x * ROAD_SCALE, p.end.x * ROAD_SCALE):
			var c2: = Vector2i(x, y)
			if not cells.has(c2):
				cells.append(c2)
	layer.set_cells_terrain_connect(cells, road_terrain_set, road_terrain)


func _spawn_all(parent: Node2D) -> void :
	for b in BUILDINGS:
		_spawn(parent, b[0], b[1], b[2])
	for i in HOUSE_X_WEST.size():
		var t: = "chapel" if i == 0 else "house"
		_spawn(parent, "house_w%d" % i, t, Rect2i(HOUSE_X_WEST[i], HOUSE_ROW_Y, HOUSE_W, HOUSE_H))
	for i in HOUSE_X_EAST.size():
		var t2: = "chapel" if i == HOUSE_X_EAST.size() - 1 else "house"
		_spawn(parent, "house_e%d" % i, t2, Rect2i(HOUSE_X_EAST[i], HOUSE_ROW_Y, HOUSE_W, HOUSE_H))


func _spawn(parent: Node2D, id: String, type: String, r: Rect2i) -> void :
	var node: Node2D = null
	var path: String = scene_paths.get(type, "")
	if path != "" and ResourceLoader.exists(path):
		node = (load(path) as PackedScene).instantiate() as Node2D
	elif use_placeholders:
		node = _placeholder(id, type, r)
	if node == null:
		return
	node.name = id

	node.position = Vector2((r.position.x + r.size.x * 0.5) * TILE, r.end.y * TILE)
	node.set_meta("emberfall_generated", true)
	parent.add_child(node)
	_own(node)


func _placeholder(id: String, type: String, r: Rect2i) -> Node2D:
	var n: = Node2D.new()
	var poly: = Polygon2D.new()
	var w: = r.size.x * TILE
	var h: = r.size.y * TILE
	poly.polygon = PackedVector2Array([
		Vector2( - w * 0.5, - h), Vector2(w * 0.5, - h), Vector2(w * 0.5, 0), Vector2( - w * 0.5, 0)])
	poly.color = Color.from_hsv(float(hash(type) % 100) / 100.0, 0.5, 0.85, 0.65)
	n.add_child(poly)
	var label: = Label.new()
	label.text = id
	label.position = Vector2( - w * 0.5, - h)
	n.add_child(label)
	return n


func _spawn_markers(parent: Node2D) -> void :
	var holder: = Node2D.new()
	holder.name = "NpcSpawns"
	holder.set_meta("emberfall_generated", true)
	parent.add_child(holder)
	for zone in NPC_SPAWNS:
		var m: = Marker2D.new()
		m.name = "spawn_" + zone
		m.position = Vector2(NPC_SPAWNS[zone]) * TILE + Vector2(TILE, TILE) * 0.5
		m.add_to_group("npc_spawn_" + zone, true)
		holder.add_child(m)
	_own(holder)


func _own(node: Node) -> void :
	if Engine.is_editor_hint() and get_tree().edited_scene_root:
		_set_owner_rec(node, get_tree().edited_scene_root)


func _set_owner_rec(node: Node, root: Node) -> void :
	node.owner = root
	for c in node.get_children():
		_set_owner_rec(c, root)



func validate() -> void :
	var skip: = ["gate_north", "gate_south", "portal", "statue", "pond"]
	var rects: Array = []
	for b in BUILDINGS:
		rects.append([b[0], b[1], b[2]])
	for i in HOUSE_X_WEST.size():
		rects.append(["house_w%d" % i, "house", Rect2i(HOUSE_X_WEST[i], HOUSE_ROW_Y, HOUSE_W, HOUSE_H)])
	for i in HOUSE_X_EAST.size():
		rects.append(["house_e%d" % i, "house", Rect2i(HOUSE_X_EAST[i], HOUSE_ROW_Y, HOUSE_W, HOUSE_H)])
	_check_road_connectivity()
	var bounds: = Rect2i(0, 0, MAP_W, MAP_H)
	for a in rects:
		var ra: Rect2i = a[2]
		if not bounds.encloses(ra):
			push_warning("Di luar peta: %s" % a[0])
		if a[1] not in skip:
			for road in ROADS:
				if ra.intersects(road):
					push_warning("%s menimpa jalan %s" % [a[0], road])
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var ri: Rect2i = rects[i][2]
			var rj: Rect2i = rects[j][2]
			if ri.intersects(rj):
				push_warning("Tumpang tindih: %s dan %s" % [rects[i][0], rects[j][0]])



func _check_road_connectivity() -> void :
	var rects: Array[Rect2i] = ROADS.duplicate()
	rects.append(GROUND_ZONES[0][0])
	var tiles: = {}
	for r in rects:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				tiles[Vector2i(x, y)] = true
	var seen: = {}
	var stack: Array[Vector2i] = [Vector2i(25, 10)]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		if seen.has(c) or not tiles.has(c):
			continue
		seen[c] = true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			stack.append(c + d)
	if seen.size() != tiles.size():
		push_warning("Jalan terputus: %d tile tidak tersambung ke poros." % (tiles.size() - seen.size()))
