@tool
class_name WitchwoodHollowLayout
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
@export var wood_tile: = Vector2i(0, 0)
@export var wood_alt_tile: = Vector2i(1, 0)
@export var shore_tile: = Vector2i(2, 0)
@export var apron_tile: = Vector2i(3, 0)
@export var water_terrain_set: = 0
@export var water_terrain: = 0
@export var water_cell_scale: = 1
@export var trail_terrain_set: = 0
@export var trail_terrain: = 0
@export var scene_paths: = {}
@export var use_placeholders: = true
@export var seed_value: = 157
@export_range(0.0, 1.0) var decor_density: = 0.32
@export var rebuild: = false: set = _set_rebuild




const HUB_APRON: = Rect2i(21, 21, 8, 8)


const LAKE_WATER: = Rect2i(36, 29, 11, 9)
const LAKE_SHORE: = Rect2i(34, 27, 14, 13)


const PORTALS: = [
	["portal_north", "Aetherion Sky Ruins LV42-48", Rect2i(24, 3, 2, 2)], 
	["portal_east", "Aetherion Sky Ruins LV42-48", Rect2i(46, 24, 2, 2)], 
	["portal_west", "Ember Caldera LV31-35", Rect2i(2, 24, 2, 2)], 
	["portal_south", "Ember Caldera LV31-35", Rect2i(24, 46, 2, 2)], 
]



const TRAILS: Array[Rect2i] = [
	Rect2i(24, 5, 2, 16), 
	Rect2i(24, 29, 2, 17), 
	Rect2i(4, 24, 17, 2), 
	Rect2i(29, 24, 17, 2), 
	Rect2i(14, 13, 2, 12), 
	Rect2i(16, 13, 8, 2), 
	Rect2i(34, 13, 2, 12), 
	Rect2i(26, 13, 8, 2), 
	Rect2i(14, 26, 2, 12), 
	Rect2i(16, 37, 8, 2), 
]


const SPIRIT_FLAMES: = [
	Vector2(21.5, 21.5), Vector2(28.5, 21.5), Vector2(21.5, 28.5), Vector2(28.5, 28.5), 
	Vector2(23.2, 9.5), Vector2(26.8, 9.5), Vector2(23.2, 16.5), Vector2(26.8, 16.5), 
	Vector2(23.2, 33.5), Vector2(26.8, 33.5), Vector2(23.2, 42.0), Vector2(26.8, 42.0), 
	Vector2(8.5, 23.2), Vector2(8.5, 26.8), Vector2(41.5, 23.2), Vector2(41.5, 26.8), 
]



const LANDMARKS: = [
	["gargoyle_statue", "gargoyle_statue", Rect2i(23, 23, 3, 3)], 
	["signpost_crossroads", "signpost_crossroads", Rect2i(19, 22, 2, 2)], 
	["ritual_circle", "ritual_circle", Rect2i(8, 12, 6, 5)], 
	["ruined_wall", "ruined_wall", Rect2i(29, 15, 5, 4)], 
	["leshen_totem", "leshen_totem", Rect2i(40, 8, 4, 4)], 
	["witch_cottage", "witch_cottage", Rect2i(4, 40, 5, 4)], 
]



const ZONES: = [
	{"id": "nw_corner", "species": "headless_horseman", "lv": Vector2i(40, 40), "rect": Rect2i(2, 5, 10, 6), "count": 1}, 
	{"id": "north_a", "species": "cockatrice", "lv": Vector2i(37, 38), "rect": Rect2i(12, 5, 12, 7), "count": 4}, 
	{"id": "north_b", "species": "fallen_knight", "lv": Vector2i(38, 39), "rect": Rect2i(27, 5, 10, 7), "count": 3}, 
	{"id": "ne_corner", "species": "leshen", "lv": Vector2i(39, 40), "rect": Rect2i(38, 5, 9, 7), "count": 3}, 
	{"id": "west_north", "species": "witchwood_banshee", "lv": Vector2i(36, 37), "rect": Rect2i(2, 12, 5, 11), "count": 3}, 
	{"id": "west_mid", "species": "gloomfang_wolf", "lv": Vector2i(36, 37), "rect": Rect2i(2, 26, 11, 11), "count": 4}, 
	{"id": "south_west", "species": "witchwood_banshee", "lv": Vector2i(36, 37), "rect": Rect2i(2, 38, 11, 8), "count": 3}, 
	{"id": "south_a", "species": "gloomfang_wolf", "lv": Vector2i(37, 38), "rect": Rect2i(14, 39, 10, 7), "count": 3}, 
	{"id": "south_b", "species": "cockatrice", "lv": Vector2i(38, 38), "rect": Rect2i(27, 39, 9, 7), "count": 3}, 
	{"id": "se_corner", "species": "leshen", "lv": Vector2i(40, 41), "rect": Rect2i(36, 41, 11, 5), "count": 3}, 
	{"id": "east_north", "species": "fallen_knight", "lv": Vector2i(40, 41), "rect": Rect2i(37, 12, 10, 11), "count": 4}, 
]


const CLUSTERS: = [
	{"id": "grove_nw_inner", "rect": Rect2i(16, 15, 8, 5), "density": 0.7, 
		"mix": {"glow_mushroom": 0.5, "witch_tree": 0.3, "moss_rock": 0.2}}, 
	{"id": "grove_sw_inner", "rect": Rect2i(16, 26, 8, 10), "density": 0.7, 
		"mix": {"witch_tree": 0.4, "glow_mushroom": 0.4, "moss_rock": 0.2}}, 
]

const SCATTER_MIX: = {"glow_mushroom": 0.26, "witch_tree": 0.22, "moss_rock": 0.16, 
	"mushroom_small": 0.1, "hollow_stump": 0.06, "dead_bush": 0.06, "mist": 0.06}
const EDGE_MIX: = {"witch_tree": 0.55, "glow_mushroom": 0.25, "moss_rock": 0.2}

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
		push_error("WitchwoodHollowLayout: path layer/parent belum diisi.")
		return
	_clear_generated(parent)
	_paint_ground(ground)
	_paint_rects(water, [LAKE_WATER], water_cell_scale, water_terrain_set, water_terrain)
	_paint_rects(trail, TRAILS, TRAIL_SCALE, trail_terrain_set, trail_terrain)
	for p in PORTALS:
		_spawn_rect(parent, p[0], "portal", p[2], p[1])
	for l in LANDMARKS:
		_spawn_rect(parent, l[0], l[1], l[2], "")
	var flames: = _spawn_flames(parent)
	var spawns: = _spawn_monsters(parent)
	_spawn_decor(parent, spawns, flames)
	validate()
	print("WitchwoodHollowLayout: selesai, %d titik spawn." % spawns.size())


func _clear_generated(parent: Node) -> void :
	for c in parent.get_children():
		if c.has_meta("witch_generated"):
			parent.remove_child(c)
			c.queue_free()


func _paint_ground(layer: TileMapLayer) -> void :
	layer.clear()
	for y in MAP_H:
		for x in MAP_W:
			var atlas: = wood_alt_tile if (x * 7 + y * 13 + x * y) % 17 == 0 else wood_tile
			var t: = Vector2i(x, y)
			if LAKE_SHORE.has_point(t):
				atlas = shore_tile
			elif HUB_APRON.has_point(t):
				atlas = apron_tile
			layer.set_cell(t, ground_source_id, atlas)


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


func _spawn_flames(parent: Node2D) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in SPIRIT_FLAMES.size():
		var p: Vector2 = SPIRIT_FLAMES[i]
		out.append(p)
		_spawn_node(parent, "flame_%d" % i, "spirit_flame", p * TILE, Vector2.ONE, "")
	return out



func _spawn_monsters(parent: Node2D) -> Array[Vector2]:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value
	var taken: Array[Vector2] = []
	var holder: = Node2D.new()
	holder.name = "MonsterSpawns"
	holder.set_meta("witch_generated", true)
	parent.add_child(holder)
	for z in ZONES:
		var r: Rect2i = z["rect"]
		var cands: Array[Vector2] = []
		for y in range(r.position.y, r.end.y, 3):
			for x in range(r.position.x, r.end.x, 3):
				var p: = Vector2(x + rng.randf_range(0.3, 2.7), y + rng.randf_range(0.3, 2.7))
				if Rect2(r).has_point(p) and not _blocked(p, 5.0, 3.0, 1.0, 1.5) and not _in_cluster(p, 0.5):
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



func _spawn_decor(parent: Node2D, spawns: Array[Vector2], flames: Array[Vector2]) -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	for c in CLUSTERS:
		var r: Rect2i = c["rect"]
		for y in range(r.position.y, r.end.y, 2):
			for x in range(r.position.x, r.end.x, 2):
				if rng.randf() > float(c["density"]):
					continue
				var p: = Vector2(x + rng.randf_range(0.4, 1.6), y + rng.randf_range(0.4, 1.6))
				if _blocked(p, 3.0, 0.5, 0.5, 0.5) or _too_close(p, spawns, 2.5) or _too_close(p, flames, 1.5):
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
			or _too_close(p2, spawns, 2.5) or _too_close(p2, flames, 1.5):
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


func _blocked(p: Vector2, portal_pad: float, hub_pad: float, trail_pad: float, landmark_pad: float) -> bool:
	if _near(HUB_APRON, p, hub_pad) or _near(LAKE_SHORE, p, 1.0):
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
	node.set_meta("witch_generated", true)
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
	for t in TRAILS:
		if t.intersects(LAKE_SHORE):
			push_warning("Jalur %s menimpa danau." % t)
	for i in LANDMARKS.size():
		var a: Rect2i = LANDMARKS[i][2]
		if not bounds.encloses(a):
			push_warning("Landmark %s di luar peta." % LANDMARKS[i][0])
		if a.intersects(LAKE_SHORE):
			push_warning("Landmark %s menimpa danau." % LANDMARKS[i][0])
		if LANDMARKS[i][0] != "gargoyle_statue" and a.intersects(HUB_APRON):
			push_warning("Landmark %s menimpa hub." % LANDMARKS[i][0])
		for t in TRAILS:
			if a.intersects(t):
				push_warning("Landmark %s menimpa jalur." % LANDMARKS[i][0])
		for j in range(i + 1, LANDMARKS.size()):
			if a.intersects(LANDMARKS[j][2]):
				push_warning("Landmark %s dan %s tumpang tindih." % [LANDMARKS[i][0], LANDMARKS[j][0]])

	var rects: Array[Rect2i] = TRAILS.duplicate()
	rects.append(HUB_APRON)
	for pt in PORTALS:
		rects.append(pt[2])
	var tiles: = {}
	for r in rects:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				tiles[Vector2i(x, y)] = true
	var seen: = {}
	var stack: Array[Vector2i] = [Vector2i(22, 22)]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		if seen.has(c) or not tiles.has(c):
			continue
		seen[c] = true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			stack.append(c + d)
	if seen.size() != tiles.size():
		push_warning("Jaringan jalur terputus: %d tile tidak tersambung." % (tiles.size() - seen.size()))
