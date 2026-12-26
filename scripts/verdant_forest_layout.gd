@tool
class_name VerdantForestLayout
extends Node2D


















const TILE: = 56
const MAP_W: = 50
const MAP_H: = 50
const TRAIL_SCALE: = 2

@export var ground_layer_path: NodePath
@export var water_layer_path: NodePath
@export var trail_layer_path: NodePath
@export var objects_parent_path: NodePath
@export var ground_source_id: = 0
@export var grass_tile: = Vector2i(0, 0)
@export var water_terrain_set: = 0
@export var water_terrain: = 0
@export var water_cell_scale: = 1
@export var trail_terrain_set: = 0
@export var trail_terrain: = 0
@export var scene_paths: = {}
@export var use_placeholders: = true
@export var seed_value: = 150
@export_range(0.0, 1.0) var decor_density: = 0.4
@export var rebuild: = false: set = _set_rebuild




const RIVER: = Rect2i(12, 3, 4, 47)


const BRIDGES: = [
	["bridge_north", Rect2i(11, 11, 6, 2)], 
	["bridge_center", Rect2i(11, 24, 6, 2)], 
	["bridge_south", Rect2i(11, 37, 6, 2)], 
]


const PORTALS: = [
	["portal_north", "Ashdune Wastes LV6-10", Rect2i(24, 3, 2, 2)], 
	["portal_east", "Ashdune Wastes LV6-10", Rect2i(46, 24, 2, 2)], 
	["portal_west", "Emberfall", Rect2i(2, 24, 2, 2)], 
	["portal_south", "Emberfall", Rect2i(24, 46, 2, 2)], 
]


const TRAILS: Array[Rect2i] = [
	Rect2i(24, 5, 2, 41), 
	Rect2i(4, 24, 7, 2), 
	Rect2i(17, 24, 29, 2), 
	Rect2i(5, 11, 2, 29), 
	Rect2i(7, 11, 4, 2), 
	Rect2i(7, 37, 4, 2), 
	Rect2i(17, 11, 7, 2), 
	Rect2i(17, 37, 7, 2), 
]


const ZONES: = [
	{"id": "west_north", "species": "venom_slime", "lv": Vector2i(1, 2), "rect": Rect2i(2, 5, 9, 17), "count": 6}, 
	{"id": "west_south", "species": "thornshroom", "lv": Vector2i(1, 3), "rect": Rect2i(2, 28, 9, 18), "count": 6}, 
	{"id": "north_a", "species": "thornshroom", "lv": Vector2i(2, 3), "rect": Rect2i(17, 5, 14, 17), "count": 6}, 
	{"id": "north_b", "species": "gloomrat", "lv": Vector2i(3, 4), "rect": Rect2i(31, 5, 16, 17), "count": 7}, 
	{"id": "center", "species": "ember_hellhound", "lv": Vector2i(2, 3), "rect": Rect2i(17, 22, 14, 6), "count": 4}, 
	{"id": "east_gate", "species": "briarboar", "lv": Vector2i(4, 5), "rect": Rect2i(31, 22, 16, 6), "count": 4}, 
	{"id": "south_a", "species": "ember_wolf", "lv": Vector2i(3, 5), "rect": Rect2i(17, 28, 14, 18), "count": 6}, 
	{"id": "south_b", "species": "ember_hellhound", "lv": Vector2i(3, 5), "rect": Rect2i(31, 28, 16, 18), "count": 7}, 
]

const MIN_SPAWN_GAP: = 3.5



func _set_rebuild(v: bool) -> void :
	rebuild = false
	if v and is_inside_tree():
		build()


func build() -> void :
	var ground: = get_node_or_null(ground_layer_path) as TileMapLayer
	var water: = get_node_or_null(water_layer_path) as TileMapLayer
	var trail: = get_node_or_null(trail_layer_path) as TileMapLayer
	var parent: = get_node_or_null(objects_parent_path) as Node2D
	if ground == null or water == null or trail == null or parent == null:
		push_error("VerdantForestLayout: path layer/parent belum diisi.")
		return
	_clear_generated(parent)
	_paint_ground(ground)
	_paint_rects(water, [RIVER], water_cell_scale, water_terrain_set, water_terrain)
	_paint_rects(trail, TRAILS, TRAIL_SCALE, trail_terrain_set, trail_terrain)
	for b in BRIDGES:
		_spawn_rect(parent, b[0], "bridge", b[1], "")
	for p in PORTALS:
		_spawn_rect(parent, p[0], "portal", p[2], p[1])
	var spawns: = _spawn_monsters(parent)
	_spawn_decor(parent, spawns)
	validate()
	print("VerdantForestLayout: selesai, %d titik spawn." % spawns.size())


func _clear_generated(parent: Node) -> void :
	for c in parent.get_children():
		if c.has_meta("forest_generated"):
			parent.remove_child(c)
			c.queue_free()


func _paint_ground(layer: TileMapLayer) -> void :
	layer.clear()
	for y in MAP_H:
		for x in MAP_W:
			layer.set_cell(Vector2i(x, y), ground_source_id, grass_tile)


func _paint_rects(layer: TileMapLayer, rects: Array, scale: int, tset: int, terrain: int) -> void :
	layer.clear()
	var seen: = {}
	var cells: Array[Vector2i] = []
	for r: Rect2i in rects:
		for y in range(r.position.y * scale, r.end.y * scale):
			for x in range(r.position.x * scale, r.end.x * scale):
				var c: = Vector2i(x, y)
				if not seen.has(c):
					seen[c] = true
					cells.append(c)
	layer.set_cells_terrain_connect(cells, tset, terrain)



func _spawn_monsters(parent: Node2D) -> Array[Vector2]:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value
	var taken: Array[Vector2] = []
	var holder: = Node2D.new()
	holder.name = "MonsterSpawns"
	holder.set_meta("forest_generated", true)
	parent.add_child(holder)
	for z in ZONES:
		var r: Rect2i = z["rect"]
		var cands: Array[Vector2] = []
		for y in range(r.position.y, r.end.y, 4):
			for x in range(r.position.x, r.end.x, 4):
				var p: = Vector2(x + rng.randf_range(0.5, 3.5), y + rng.randf_range(0.5, 3.5))
				if Rect2(r).has_point(p) and not _blocked(p, 5.0, 1.5, 1.0):
					cands.append(p)
		for i in range(cands.size() - 1, 0, -1):
			var j: = rng.randi_range(0, i)
			var tmp: = cands[i]
			cands[i] = cands[j]
			cands[j] = tmp
		var got: = 0
		for p in cands:
			if got >= int(z["count"]):
				break
			if _too_close(p, taken, MIN_SPAWN_GAP):
				continue
			taken.append(p)
			got += 1
			var m: = Marker2D.new()
			m.name = "%s_%d" % [z["id"], got]
			m.position = p * TILE
			m.add_to_group("monster_spawn", true)
			m.set_meta("zone", z["id"])
			m.set_meta("species", z["species"])
			m.set_meta("level_min", (z["lv"] as Vector2i).x)
			m.set_meta("level_max", (z["lv"] as Vector2i).y)
			holder.add_child(m)
		if got < int(z["count"]):
			push_warning("Zona %s: hanya %d dari %d spawn muat." % [z["id"], got, z["count"]])
	_own(holder)
	return taken



func _spawn_decor(parent: Node2D, spawns: Array[Vector2]) -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	for y in range(0, MAP_H, 3):
		for x in range(0, MAP_W, 3):
			var p: = Vector2(x + rng.randf_range(0.5, 2.5), y + rng.randf_range(0.5, 2.5))
			var edge: = p.x < 3.0 or p.x > MAP_W - 3.0 or p.y < 3.0 or p.y > MAP_H - 2.0
			if rng.randf() > (1.0 if edge else decor_density):
				continue
			if _blocked(p, 3.0, 0.3, 0.5) or _too_close(p, spawns, 2.5):
				continue
			var roll: = rng.randf()
			var type: = "pine"
			if roll >= 0.5 and roll < 0.72:
				type = "apple_tree"
			elif roll >= 0.72 and roll < 0.92:
				type = "rock"
			elif roll >= 0.92:
				type = "bush"
			_spawn_node(parent, "%s_%d_%d" % [type, x, y], type, p * TILE, Vector2.ONE, "")



func _near(r: Rect2i, p: Vector2, pad: float) -> bool:
	var pd: = Vector2(pad, pad)
	return Rect2(Vector2(r.position) - pd, Vector2(r.size) + pd * 2.0).has_point(p)


func _blocked(p: Vector2, portal_pad: float, river_pad: float, trail_pad: float) -> bool:
	if _near(RIVER, p, river_pad):
		return true
	for b in BRIDGES:
		if _near(b[1], p, 2.0):
			return true
	for pt in PORTALS:
		if _near(pt[2], p, portal_pad):
			return true
	for t in TRAILS:
		if _near(t, p, trail_pad):
			return true
	return false


func _too_close(p: Vector2, others: Array[Vector2], gap: float) -> bool:
	for o in others:
		if p.distance_to(o) < gap:
			return true
	return false


func _spawn_rect(parent: Node2D, id: String, type: String, r: Rect2i, dest: String) -> void :

	var feet: = Vector2((r.position.x + r.size.x * 0.5) * TILE, r.end.y * TILE)
	_spawn_node(parent, id, type, feet, Vector2(r.size), dest)


func _spawn_node(parent: Node2D, id: String, type: String, feet: Vector2, size_tiles: Vector2, dest: String) -> void :
	var node: Node2D = null
	var path: String = scene_paths.get(type, "")
	if path != "" and ResourceLoader.exists(path):
		node = (load(path) as PackedScene).instantiate() as Node2D
	elif use_placeholders:
		node = _placeholder(id, type, size_tiles)
	if node == null:
		return
	node.name = id
	node.position = feet
	node.set_meta("forest_generated", true)
	if dest != "":
		node.set_meta("destination", dest)
	parent.add_child(node)
	_own(node)


func _placeholder(id: String, type: String, size_tiles: Vector2) -> Node2D:
	var n: = Node2D.new()
	var poly: = Polygon2D.new()
	var w: = size_tiles.x * TILE
	var h: = size_tiles.y * TILE
	poly.polygon = PackedVector2Array([
		Vector2( - w * 0.5, - h), Vector2(w * 0.5, - h), Vector2(w * 0.5, 0), Vector2( - w * 0.5, 0)])
	poly.color = Color.from_hsv(float(hash(type) % 100) / 100.0, 0.5, 0.85, 0.65)
	n.add_child(poly)
	if size_tiles.x > 1.0:
		var label: = Label.new()
		label.text = id
		label.position = Vector2( - w * 0.5, - h)
		n.add_child(label)
	return n


func _own(node: Node) -> void :
	if Engine.is_editor_hint() and get_tree().edited_scene_root:
		_set_owner_rec(node, get_tree().edited_scene_root)


func _set_owner_rec(node: Node, root: Node) -> void :
	node.owner = root
	for c in node.get_children():
		_set_owner_rec(c, root)



func validate() -> void :
	var bounds: = Rect2i(0, 0, MAP_W, MAP_H)
	for b in BRIDGES:
		var r: Rect2i = b[1]
		if r.position.x >= RIVER.position.x or r.end.x <= RIVER.end.x:
			push_warning("%s tidak menutup lebar sungai." % b[0])
	for pt in PORTALS:
		if not bounds.encloses(pt[2]):
			push_warning("%s di luar peta." % pt[0])

	var rects: Array[Rect2i] = TRAILS.duplicate()
	for b in BRIDGES:
		rects.append(b[1])
	for pt in PORTALS:
		rects.append(pt[2])
	var tiles: = {}
	for r in rects:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				tiles[Vector2i(x, y)] = true
	var seen: = {}
	var stack: Array[Vector2i] = [Vector2i(25, 25)]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		if seen.has(c) or not tiles.has(c):
			continue
		seen[c] = true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			stack.append(c + d)
	if seen.size() != tiles.size():
		push_warning("Jaringan jalur terputus: %d tile tidak tersambung." % (tiles.size() - seen.size()))
