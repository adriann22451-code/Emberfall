@tool
class_name EmberCalderaLayout
extends Node2D




















const TILE: = 56
const MAP_W: = 50
const MAP_H: = 50
const TRAIL_SCALE: = 2

@export var ground_layer_path: NodePath
@export var lava_layer_path: NodePath
@export var trail_layer_path: NodePath
@export var objects_parent_path: NodePath
@export var ground_source_id: = 0
@export var ash_tile: = Vector2i(0, 0)
@export var ash_alt_tile: = Vector2i(1, 0)
@export var island_tile: = Vector2i(2, 0)
@export var lava_terrain_set: = 0
@export var lava_terrain: = 0
@export var lava_cell_scale: = 1
@export var trail_terrain_set: = 0
@export var trail_terrain: = 0
@export var scene_paths: = {}
@export var use_placeholders: = true
@export var seed_value: = 156
@export_range(0.0, 1.0) var decor_density: = 0.3
@export var rebuild: = false: set = _set_rebuild





const CENTER: = Vector2(25.0, 25.0)
const R_OUT: = 11.5
const R_IN: = 8.0


const BRIDGES: = [
	["bridge_north", Rect2i(24, 12, 2, 7)], 
	["bridge_west", Rect2i(12, 24, 7, 2)], 
	["bridge_east", Rect2i(32, 24, 7, 2)], 
	["bridge_south", Rect2i(24, 32, 2, 7)], 
]


const PORTALS: = [
	["portal_north", "Witchwood Hollow LV36-41", Rect2i(24, 3, 2, 2)], 
	["portal_east", "Witchwood Hollow LV36-41", Rect2i(46, 24, 2, 2)], 
	["portal_west", "Gloomfen Haunted Lake LV26-30", Rect2i(2, 24, 2, 2)], 
	["portal_south", "Gloomfen Haunted Lake LV26-30", Rect2i(24, 46, 2, 2)], 
]


const TRAILS: Array[Rect2i] = [
	Rect2i(24, 5, 2, 7), 
	Rect2i(24, 39, 2, 7), 
	Rect2i(4, 24, 8, 2), 
	Rect2i(39, 24, 7, 2), 
	Rect2i(19, 24, 13, 2), 
	Rect2i(24, 19, 2, 13), 
]


const PILLARS: = [
	Vector2(23.2, 11.9), Vector2(26.8, 11.9), Vector2(23.2, 19.1), Vector2(26.8, 19.1), 
	Vector2(23.2, 31.9), Vector2(26.8, 31.9), Vector2(23.2, 39.1), Vector2(26.8, 39.1), 
	Vector2(11.9, 23.4), Vector2(11.9, 26.8), Vector2(19.1, 23.4), Vector2(19.1, 26.8), 
	Vector2(31.9, 23.4), Vector2(31.9, 26.8), Vector2(39.1, 23.4), Vector2(39.1, 26.8), 
]



const LANDMARKS: = [
	["dragon_roost", "dragon_roost", Rect2i(27, 20, 3, 3)], 
	["obsidian_forge", "obsidian_forge", Rect2i(21, 27, 3, 3)], 
]



const ZONES: = [
	{"id": "west_north", "species": "ash_hound", "lv": Vector2i(31, 32), "rect": Rect2i(2, 5, 10, 16), "count": 5}, 
	{"id": "west_south", "species": "magma_imp", "lv": Vector2i(31, 32), "rect": Rect2i(2, 28, 10, 17), "count": 5}, 
	{"id": "north_a", "species": "obsidian_golem", "lv": Vector2i(32, 32), "rect": Rect2i(12, 5, 12, 7), "count": 3}, 
	{"id": "north_b", "species": "obsidian_golem", "lv": Vector2i(33, 33), "rect": Rect2i(27, 5, 11, 7), "count": 3}, 
	{"id": "east_north", "species": "basalt_brute", "lv": Vector2i(33, 34), "rect": Rect2i(39, 5, 9, 16), "count": 4}, 
	{"id": "east_south", "species": "lava_serpent", "lv": Vector2i(33, 35), "rect": Rect2i(39, 28, 9, 17), "count": 5}, 
	{"id": "south_a", "species": "obsidian_golem", "lv": Vector2i(32, 33), "rect": Rect2i(12, 39, 12, 7), "count": 3}, 
	{"id": "south_b", "species": "basalt_brute", "lv": Vector2i(34, 35), "rect": Rect2i(27, 39, 11, 7), "count": 3}, 
	{"id": "island_roost", "species": "ember_dragon", "lv": Vector2i(34, 34), "rect": Rect2i(19, 19, 13, 13), "count": 2}, 
]


const CLUSTERS: = [
	{"id": "crystal_field_w", "rect": Rect2i(2, 21, 10, 3), "density": 0.8, 
		"mix": {"obsidian_crystal": 0.5, "lava_rock": 0.3, "dead_tree": 0.2}}, 
	{"id": "crystal_field_e", "rect": Rect2i(39, 21, 9, 3), "density": 0.8, 
		"mix": {"obsidian_crystal": 0.5, "lava_rock": 0.3, "dead_tree": 0.2}}, 
]

const SCATTER_MIX: = {"dead_tree": 0.3, "lava_rock": 0.2, "obsidian_crystal": 0.16, 
	"magma_vent": 0.1, "lava_crack": 0.12, "ash_puff": 0.06, "charred_stump": 0.06}
const EDGE_MIX: = {"dead_tree": 0.5, "obsidian_crystal": 0.3, "lava_rock": 0.2}

const MIN_SPAWN_GAP: = 3.5



func _set_rebuild(v: bool) -> void :
	rebuild = false
	if v and is_inside_tree():
		build()


func build() -> void :
	var ground: = get_node_or_null(ground_layer_path) as TileMapLayer
	var lava: = get_node_or_null(lava_layer_path) as TileMapLayer
	var trail: = get_node_or_null(trail_layer_path) as TileMapLayer
	var parent: = get_node_or_null(objects_parent_path) as Node2D
	if ground == null or lava == null or trail == null or parent == null:
		push_error("EmberCalderaLayout: path layer/parent belum diisi.")
		return
	_clear_generated(parent)
	_paint_ground(ground)
	_paint_lava(lava)
	_paint_trails(trail)
	for b in BRIDGES:
		_spawn_rect(parent, b[0], "bridge", b[1], "")
	for p in PORTALS:
		_spawn_rect(parent, p[0], "portal", p[2], p[1])
	for l in LANDMARKS:
		_spawn_rect(parent, l[0], l[1], l[2], "")
	var pillars: = _spawn_pillars(parent)
	var spawns: = _spawn_monsters(parent)
	_spawn_decor(parent, spawns, pillars)
	validate()
	print("EmberCalderaLayout: selesai, %d titik spawn." % spawns.size())


func _clear_generated(parent: Node) -> void :
	for c in parent.get_children():
		if c.has_meta("caldera_generated"):
			parent.remove_child(c)
			c.queue_free()


func _paint_ground(layer: TileMapLayer) -> void :
	layer.clear()
	for y in MAP_H:
		for x in MAP_W:
			var atlas: = ash_alt_tile if (x * 7 + y * 13 + x * y) % 17 == 0 else ash_tile
			if Vector2(x + 0.5, y + 0.5).distance_to(CENTER) < R_IN:
				atlas = island_tile
			layer.set_cell(Vector2i(x, y), ground_source_id, atlas)


func _lava_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in MAP_H:
		for x in MAP_W:
			var d: = Vector2(x + 0.5, y + 0.5).distance_to(CENTER)
			if d >= R_IN and d <= R_OUT:
				out.append(Vector2i(x, y))
	return out


func _paint_lava(layer: TileMapLayer) -> void :
	layer.clear()
	var cells: Array[Vector2i] = []
	for t in _lava_tiles():
		for dy in lava_cell_scale:
			for dx in lava_cell_scale:
				cells.append(t * lava_cell_scale + Vector2i(dx, dy))
	layer.set_cells_terrain_connect(cells, lava_terrain_set, lava_terrain)


func _paint_trails(layer: TileMapLayer) -> void :
	layer.clear()
	var seen: = {}
	var cells: Array[Vector2i] = []
	for r in TRAILS:
		for y in range(r.position.y * TRAIL_SCALE, r.end.y * TRAIL_SCALE):
			for x in range(r.position.x * TRAIL_SCALE, r.end.x * TRAIL_SCALE):
				var c: = Vector2i(x, y)
				if not seen.has(c):
					seen[c] = true
					cells.append(c)
	layer.set_cells_terrain_connect(cells, trail_terrain_set, trail_terrain)


func _spawn_pillars(parent: Node2D) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in PILLARS.size():
		var p: Vector2 = PILLARS[i]
		out.append(p)
		_spawn_node(parent, "pillar_%d" % i, "ember_pillar", p * TILE, Vector2.ONE, "")
	return out



func _spawn_monsters(parent: Node2D) -> Array[Vector2]:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value
	var taken: Array[Vector2] = []
	var holder: = Node2D.new()
	holder.name = "MonsterSpawns"
	holder.set_meta("caldera_generated", true)
	parent.add_child(holder)
	for z in ZONES:
		var r: Rect2i = z["rect"]
		var cands: Array[Vector2] = []
		for y in range(r.position.y, r.end.y, 3):
			for x in range(r.position.x, r.end.x, 3):
				var p: = Vector2(x + rng.randf_range(0.3, 2.7), y + rng.randf_range(0.3, 2.7))
				if Rect2(r).has_point(p) and not _blocked(p, 5.0, 1.0, 1.0, 1.5) and not _in_cluster(p, 0.5):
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



func _spawn_decor(parent: Node2D, spawns: Array[Vector2], pillars: Array[Vector2]) -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	for c in CLUSTERS:
		var r: Rect2i = c["rect"]
		for y in range(r.position.y, r.end.y, 2):
			for x in range(r.position.x, r.end.x, 2):
				if rng.randf() > float(c["density"]):
					continue
				var p: = Vector2(x + rng.randf_range(0.4, 1.6), y + rng.randf_range(0.4, 1.6))
				if _blocked(p, 3.0, 0.5, 0.5, 0.5) or _too_close(p, spawns, 2.5) or _too_close(p, pillars, 1.5):
					continue
				var type: = _pick(c["mix"], rng)
				_spawn_node(parent, "%s_%s_%d_%d" % [c["id"], type, x, y], type, p * TILE, Vector2.ONE, "")
	for y in range(0, MAP_H, 3):
		for x in range(0, MAP_W, 3):
			var p2: = Vector2(x + rng.randf_range(0.5, 2.5), y + rng.randf_range(0.5, 2.5))
			var edge: = p2.x < 2.5 or p2.x > MAP_W - 2.5 or p2.y < 3.0 or p2.y > MAP_H - 1.5
			if rng.randf() > (0.9 if edge else decor_density):
				continue
			if _blocked(p2, 3.0, 0.5, 0.5, 0.5) or _in_cluster(p2, 0.0)\
			or _too_close(p2, spawns, 2.5) or _too_close(p2, pillars, 1.5):
				continue
			var t: = _pick(EDGE_MIX if edge else SCATTER_MIX, rng)
			_spawn_node(parent, "%s_%d_%d" % [t, x, y], t, p2 * TILE, Vector2.ONE, "")


func _pick(mix: Dictionary, rng: RandomNumberGenerator) -> String:
	var total: = 0.0
	for k in mix:
		total += float(mix[k])
	var roll: = rng.randf() * total
	for k in mix:
		roll -= float(mix[k])
		if roll <= 0.0:
			return k
	return mix.keys()[0]



func _near(r: Rect2i, p: Vector2, pad: float) -> bool:
	var pd: = Vector2(pad, pad)
	return Rect2(Vector2(r.position) - pd, Vector2(r.size) + pd * 2.0).has_point(p)


func _in_lava(p: Vector2, pad: float) -> bool:
	var d: = p.distance_to(CENTER)
	return d > R_IN - pad and d < R_OUT + pad


func _blocked(p: Vector2, portal_pad: float, lava_pad: float, trail_pad: float, landmark_pad: float) -> bool:
	if _in_lava(p, lava_pad):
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
	for l in LANDMARKS:
		if _near(l[2], p, landmark_pad):
			return true
	return false


func _in_cluster(p: Vector2, pad: float) -> bool:
	for c in CLUSTERS:
		if _near(c["rect"], p, pad):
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
	node.set_meta("caldera_generated", true)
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
	for pt in PORTALS:
		if not bounds.encloses(pt[2]):
			push_warning("%s di luar peta." % pt[0])

	for b in BRIDGES:
		var r: Rect2i = b[1]
		var horizontal: = r.size.x > r.size.y
		var from_edge: = CENTER.x - R_OUT if horizontal else CENTER.y - R_OUT
		var to_edge: = CENTER.x + R_OUT if horizontal else CENTER.y + R_OUT
		var lo: = float(r.position.x if horizontal else r.position.y)
		var hi: = float(r.end.x if horizontal else r.end.y)
		var covers_near: = lo <= from_edge and hi >= CENTER.x - R_IN
		var covers_far: = lo <= CENTER.x + R_IN and hi >= to_edge
		if not (covers_near or covers_far):
			push_warning("%s tidak menutup lebar cincin lava." % b[0])
	for i in LANDMARKS.size():
		var a: Rect2i = LANDMARKS[i][2]
		if not bounds.encloses(a):
			push_warning("Landmark %s di luar peta." % LANDMARKS[i][0])
		for corner in [Vector2(a.position), Vector2(a.end.x, a.position.y), Vector2(a.position.x, a.end.y), Vector2(a.end)]:
			if corner.distance_to(CENTER) > R_IN - 0.5:
				push_warning("Landmark %s menyentuh lava." % LANDMARKS[i][0])
				break
		for t in TRAILS:
			if a.intersects(t):
				push_warning("Landmark %s menimpa jalur." % LANDMARKS[i][0])
		for j in range(i + 1, LANDMARKS.size()):
			if a.intersects(LANDMARKS[j][2]):
				push_warning("Landmark %s dan %s tumpang tindih." % [LANDMARKS[i][0], LANDMARKS[j][0]])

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
	var stack: Array[Vector2i] = [Vector2i(24, 8)]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		if seen.has(c) or not tiles.has(c):
			continue
		seen[c] = true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			stack.append(c + d)
	if seen.size() != tiles.size():
		push_warning("Jaringan jalur terputus: %d tile tidak tersambung." % (tiles.size() - seen.size()))
