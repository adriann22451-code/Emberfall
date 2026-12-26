@tool
class_name CursedMoorsLayout
extends Node2D



















const TILE: = 56
const MAP_W: = 50
const MAP_H: = 50
const TRAIL_SCALE: = 2

@export var ground_layer_path: NodePath
@export var trail_layer_path: NodePath
@export var objects_parent_path: NodePath
@export var ground_source_id: = 0
@export var moor_tile: = Vector2i(0, 0)
@export var moor_alt_tile: = Vector2i(1, 0)
@export var apron_tile: = Vector2i(2, 0)
@export var trail_terrain_set: = 0
@export var trail_terrain: = 0
@export var scene_paths: = {}
@export var use_placeholders: = true
@export var seed_value: = 153
@export_range(0.0, 1.0) var decor_density: = 0.32
@export var rebuild: = false: set = _set_rebuild




const HUB_APRON: = Rect2i(21, 21, 8, 8)
const HUB_ALTAR: = Rect2i(23, 23, 4, 4)


const PORTALS: = [
	["portal_north", "Frostpeak Mountains LV21-25", Rect2i(24, 3, 2, 2)], 
	["portal_east", "Frostpeak Mountains LV21-25", Rect2i(46, 24, 2, 2)], 
	["portal_west", "Wyvern Steppe LV11-15", Rect2i(2, 24, 2, 2)], 
	["portal_south", "Wyvern Steppe LV11-15", Rect2i(24, 46, 2, 2)], 
]


const TRAILS: Array[Rect2i] = [
	Rect2i(24, 5, 2, 16), 
	Rect2i(24, 29, 2, 17), 
	Rect2i(4, 24, 17, 2), 
	Rect2i(29, 24, 17, 2), 
	Rect2i(11, 11, 28, 2), 
	Rect2i(11, 37, 28, 2), 
	Rect2i(11, 11, 2, 28), 
	Rect2i(37, 11, 2, 28), 
]



const LANDMARKS: = [
	["cursed_altar", "cursed_altar", Rect2i(23, 23, 4, 4)], 
	["graveyard_giant", "graveyard_giant", Rect2i(14, 13, 8, 5)], 
	["gargoyle_statue", "gargoyle_statue", Rect2i(5, 17, 3, 3)], 
	["ruined_chapel", "ruined_chapel", Rect2i(4, 33, 5, 4)], 
	["sword_pyre", "sword_pyre", Rect2i(30, 15, 4, 3)], 
	["fallen_knight", "fallen_knight", Rect2i(31, 31, 4, 2)], 
	["sword_pyre_east", "sword_pyre", Rect2i(41, 29, 4, 3)], 
	["demon_tree_lair", "demon_tree_lair", Rect2i(38, 3, 8, 8)], 
]



const ZONES: = [
	{"id": "west_north", "species": "undead_boar", "lv": Vector2i(16, 17), "rect": Rect2i(2, 5, 8, 17), "count": 5}, 
	{"id": "west_south", "species": "hellhound", "lv": Vector2i(16, 17), "rect": Rect2i(2, 28, 8, 18), "count": 5}, 
	{"id": "nw_inner", "species": "undead_boar", "lv": Vector2i(17, 18), "rect": Rect2i(13, 18, 11, 3), "count": 2}, 
	{"id": "sw_inner", "species": "moor_wraith", "lv": Vector2i(17, 17), "rect": Rect2i(13, 30, 11, 7), "count": 4}, 
	{"id": "south_bottom_w", "species": "moor_wraith", "lv": Vector2i(17, 18), "rect": Rect2i(13, 39, 11, 7), "count": 4}, 
	{"id": "ne_inner", "species": "manticore", "lv": Vector2i(18, 19), "rect": Rect2i(26, 13, 11, 8), "count": 4}, 
	{"id": "lair_guard", "species": "chimera", "lv": Vector2i(18, 19), "rect": Rect2i(34, 3, 12, 9), "count": 4}, 
	{"id": "ne_outer", "species": "manticore", "lv": Vector2i(19, 19), "rect": Rect2i(40, 13, 7, 9), "count": 3}, 
	{"id": "se_inner", "species": "cursed_ogre", "lv": Vector2i(19, 20), "rect": Rect2i(26, 30, 11, 7), "count": 4}, 
	{"id": "se_outer", "species": "chimera", "lv": Vector2i(20, 20), "rect": Rect2i(40, 33, 7, 13), "count": 4}, 
	{"id": "south_bottom_e", "species": "cursed_ogre", "lv": Vector2i(20, 20), "rect": Rect2i(26, 39, 11, 7), "count": 3}, 
]


const CLUSTERS: = [
	{"id": "graveyard_north", "rect": Rect2i(13, 5, 10, 6), "density": 0.7, 
		"mix": {"tombstone": 0.6, "dead_tree": 0.2, "moss_rock": 0.2}}, 
	{"id": "thicket_north", "rect": Rect2i(27, 5, 9, 6), "density": 0.7, 
		"mix": {"thorn_vine": 0.6, "dead_tree": 0.4}}, 
]

const SCATTER_MIX: = {"dead_tree": 0.3, "tombstone": 0.22, "moss_rock": 0.2, 
	"thorn_vine": 0.1, "chain_tree": 0.06, "mist": 0.06, "dead_tree_small": 0.06}
const EDGE_MIX: = {"dead_tree": 0.5, "tombstone": 0.2, "moss_rock": 0.3}

const MIN_SPAWN_GAP: = 3.5



func _set_rebuild(v: bool) -> void :
	rebuild = false
	if v and is_inside_tree():
		build()


func build() -> void :
	var ground: = get_node_or_null(ground_layer_path) as TileMapLayer
	var trail: = get_node_or_null(trail_layer_path) as TileMapLayer
	var parent: = get_node_or_null(objects_parent_path) as Node2D
	if ground == null or trail == null or parent == null:
		push_error("CursedMoorsLayout: path layer/parent belum diisi.")
		return
	_clear_generated(parent)
	_paint_ground(ground)
	_paint_trails(trail)
	for p in PORTALS:
		_spawn_rect(parent, p[0], "portal", p[2], p[1])
	for l in LANDMARKS:
		_spawn_rect(parent, l[0], l[1], l[2], "")
	var spawns: = _spawn_monsters(parent)
	_spawn_decor(parent, spawns)
	validate()
	print("CursedMoorsLayout: selesai, %d titik spawn." % spawns.size())


func _clear_generated(parent: Node) -> void :
	for c in parent.get_children():
		if c.has_meta("moors_generated"):
			parent.remove_child(c)
			c.queue_free()


func _paint_ground(layer: TileMapLayer) -> void :
	layer.clear()
	for y in MAP_H:
		for x in MAP_W:
			var atlas: = moor_alt_tile if (x * 7 + y * 13 + x * y) % 17 == 0 else moor_tile
			if HUB_APRON.has_point(Vector2i(x, y)):
				atlas = apron_tile
			layer.set_cell(Vector2i(x, y), ground_source_id, atlas)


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



func _spawn_monsters(parent: Node2D) -> Array[Vector2]:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value
	var taken: Array[Vector2] = []
	var holder: = Node2D.new()
	holder.name = "MonsterSpawns"
	holder.set_meta("moors_generated", true)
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



func _spawn_decor(parent: Node2D, spawns: Array[Vector2]) -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	for c in CLUSTERS:
		var r: Rect2i = c["rect"]
		for y in range(r.position.y, r.end.y, 2):
			for x in range(r.position.x, r.end.x, 2):
				if rng.randf() > float(c["density"]):
					continue
				var p: = Vector2(x + rng.randf_range(0.4, 1.6), y + rng.randf_range(0.4, 1.6))
				if _blocked(p, 3.0, 0.5, 0.5, 0.5) or _too_close(p, spawns, 2.5):
					continue
				var type: = _pick(c["mix"], rng)
				_spawn_node(parent, "%s_%s_%d_%d" % [c["id"], type, x, y], type, p * TILE, Vector2.ONE, "")
	for y in range(0, MAP_H, 3):
		for x in range(0, MAP_W, 3):
			var p2: = Vector2(x + rng.randf_range(0.5, 2.5), y + rng.randf_range(0.5, 2.5))
			var edge: = p2.x < 2.5 or p2.x > MAP_W - 2.5 or p2.y < 3.0 or p2.y > MAP_H - 1.5
			if rng.randf() > (0.9 if edge else decor_density):
				continue
			if _blocked(p2, 3.0, 0.5, 0.5, 0.5) or _in_cluster(p2, 0.0) or _too_close(p2, spawns, 2.5):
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
	if _near(HUB_APRON, p, hub_pad):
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
	node.set_meta("moors_generated", true)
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
	for i in LANDMARKS.size():
		var a: Rect2i = LANDMARKS[i][2]
		if not bounds.encloses(a):
			push_warning("Landmark %s di luar peta." % LANDMARKS[i][0])
		for t in TRAILS:
			if a.intersects(t):
				push_warning("Landmark %s menimpa jalur." % LANDMARKS[i][0])
		if LANDMARKS[i][0] != "cursed_altar" and a.intersects(HUB_APRON):
			push_warning("Landmark %s menimpa hub." % LANDMARKS[i][0])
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
				if not HUB_ALTAR.has_point(Vector2i(x, y)):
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
