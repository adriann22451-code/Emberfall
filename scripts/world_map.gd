extends Control
## World Map: MapView (gambar peta) + panel wilayah/DETAIL/TRAVEL.
## Dipindah dari main.gd 27 Des 2026 (Langkah 2) tanpa ubah tampilan,
## lalu dirombak di file ini. State permainan tetap di main (main_ref).




var main_ref
var tab: = -1
var zoom: = 1.0
var pan: = Vector2.ZERO
var _dragging: = false
var _drag_moved: = 0.0
var _last_drag_pos: = Vector2.ZERO
var _touches: = {}
var _pinch_dist: = 0.0
var icon_hits: Array = []
var selected_icon: = ""
var selected_pos: = Vector2.ZERO
var scroll_box: ScrollContainer
var tex: = {
	"city_guild": preload("res://assets/city/city_guild.png"), 
	"city_blacksmith": preload("res://assets/city/city_blacksmith.png"), 
	"city_itemshop": preload("res://assets/city/city_itemshop.png"), 
	"city_griffin": preload("res://assets/city/city_griffin.png"), 
	"city_house_blue": preload("res://assets/city/city_house_blue.png"), 
	"city_house_red": preload("res://assets/city/city_house_red.png"), 
	"city_house_teal": preload("res://assets/city/city_house_teal.png"), 
	"city_house_purple": preload("res://assets/city/city_house_purple.png"), 
	"city_townhall": preload("res://assets/city/city_townhall.png"), 
	"city_questhall": preload("res://assets/city/city_questhall.png"), 
	"city_bakery": preload("res://assets/city/city_bakery.png"), 
	"city_chapel": preload("res://assets/city/city_chapel.png"), 
	"city_markethall": preload("res://assets/city/city_markethall.png"), 
	"tree": preload("res://assets/zones/verdant/props/env_tree.png"), 
	"pine": preload("res://assets/zones/verdant/props/env_pine.png"), 
	"pond": preload("res://assets/world/scenery/env_pond.png"), 
	"wolf": preload("res://assets/zones/verdant/monsters/wolf/mon_wolf_down_walk0.png"), 
}
func _pt(pos: Vector2, origin: Vector2, span: Vector2) -> Vector2:
	return (pos - origin) / span * size * zoom + pan
func _wr(r: Rect2, origin: Vector2, span: Vector2) -> Rect2:
	return Rect2(_pt(r.position, origin, span), r.size / span * size * zoom)
func _clamp_pan() -> void :
	pan.x = clampf(pan.x, size.x - size.x * zoom, 0.0)
	pan.y = clampf(pan.y, size.y - size.y * zoom, 0.0)
func _set_zoom(z: float, around: Vector2) -> void :
	var old: = zoom
	zoom = clampf(z, 1.0, 3.0)
	if zoom == old:
		return
	pan = around - (around - pan) * (zoom / old)
	_clamp_pan()
	queue_redraw()
func _tap_icon(at: Vector2) -> void :
	var best: = 30.0
	selected_icon = ""
	for hit in icon_hits:
		var d: float = at.distance_to(hit.pos)
		if d < best:
			best = d
			selected_icon = str(hit.name)
			selected_pos = hit.pos
	queue_redraw()
func _gui_input(event: InputEvent) -> void :
	if event is InputEventMouseButton:
		var mb: = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_set_zoom(zoom * 1.15, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_set_zoom(zoom / 1.15, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = 0.0
				_last_drag_pos = mb.position
			else:
				if _dragging and _drag_moved < 6.0:
					_tap_icon(mb.position)
				_dragging = false
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm: = event as InputEventMouseMotion
		_drag_moved += mm.position.distance_to(_last_drag_pos)
		pan += mm.position - _last_drag_pos
		_last_drag_pos = mm.position
		_clamp_pan()
		queue_redraw()
		accept_event()
	elif event is InputEventScreenTouch:
		var st: = event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			_drag_moved = 0.0
			_last_drag_pos = st.position
		else:
			if _touches.size() == 1 and _drag_moved < 6.0:
				_tap_icon(st.position)
			_touches.erase(st.index)
			_pinch_dist = 0.0
		accept_event()
	elif event is InputEventScreenDrag:
		var sd: = event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var d: float = (pts[0] as Vector2).distance_to(pts[1])
			if _pinch_dist > 0.0:
				_set_zoom(zoom * d / _pinch_dist, (pts[0] + pts[1]) / 2.0)
			_pinch_dist = d
			_drag_moved = 99.0
		else:
			_drag_moved += sd.relative.length()
			pan += sd.relative
			_clamp_pan()
			queue_redraw()
		accept_event()
	elif event is InputEventMagnifyGesture:
		var mg: = event as InputEventMagnifyGesture
		_set_zoom(zoom * mg.factor, mg.position)
		accept_event()
func _pill(c: Vector2, w: float, h: float, col: Color) -> void :
	var r: = Rect2(c - Vector2(w / 2, h / 2), Vector2(w, h))
	draw_rect(r, col)
	draw_rect(r, Color(0.85, 0.7, 0.4, 0.9), false, 1.4)
func _spr(key: String, center: Vector2, w: float, tint: = Color.WHITE) -> void :

	if main_ref: main_ref._ensure_mon_tex_key(key)
	var t: Texture2D = main_ref.textures.get(key, tex.get(key)) if main_ref else tex.get(key)
	if not t: return
	w *= zoom
	var h: = w * float(t.get_height()) / float(t.get_width())
	draw_texture_rect(t, Rect2(center - Vector2(w / 2, h / 2), Vector2(w, h)), false, tint)
func _txt(text: String, pos: Vector2, px: int, col: Color, 
		width: = 120.0, align: = HORIZONTAL_ALIGNMENT_CENTER) -> void :
	draw_string(ThemeDB.fallback_font, pos + Vector2(1, 1), text, 
		align, width, px, Color(0, 0, 0, 0.75))
	draw_string(ThemeDB.fallback_font, pos, text, align, width, px, col)
func _banner(text: String, c: Vector2, w: = 150.0, px: = 13) -> void :

	var r: = Rect2(c - Vector2(w / 2, 11), Vector2(w, 22))
	draw_rect(r, Color(0.93, 0.85, 0.66, 0.96))
	draw_rect(r, Color(0.62, 0.46, 0.22), false, 2.0)
	draw_string(ThemeDB.fallback_font, c + Vector2( - w / 2, 5), 
		text, HORIZONTAL_ALIGNMENT_CENTER, w, px, 
		Color(0.3, 0.2, 0.1))
func _portal_mark(c: Vector2, label: String, dy: float, dx: = 0.0) -> void :
	draw_circle(c, 11.0, Color(0.45, 0.9, 1.0, 0.35))
	draw_circle(c, 6.0, Color(0.65, 0.95, 1.0, 0.9))
	draw_circle(c, 2.8, Color.WHITE)


	var tw: = clampf(float(label.length()) * 6.4 + 14.0, 54.0, 150.0)
	var tc: = c + Vector2(dx, dy)
	tc.x = clampf(tc.x, tw / 2 + 2.0, size.x - tw / 2 - 2.0)
	tc.y = clampf(tc.y, 10.0, size.y - 10.0)
	_pill(tc, tw, 17.0, Color(0.04, 0.08, 0.18, 0.82))
	_txt(label, tc + Vector2( - tw / 2, 4), 10, Color(0.8, 0.96, 1), tw)
func _player_mark(c: Vector2) -> void :
	draw_circle(c, 8.0, Color(1, 1, 1, 0.35))
	draw_circle(c, 4.5, Color.WHITE)
	_txt(str(main_ref.hero_name) if main_ref else "ZYX", c + Vector2(-25, -12), 11, Color.WHITE, 50)
func _cobble(r: Rect2, base: Color) -> void :
	draw_rect(r, base)
	var step: = 11.0 * zoom
	var row: = 0
	var y: = r.position.y + step * 0.5
	while y < r.end.y:
		var x: = r.position.x + step * (0.5 if row % 2 == 0 else 1.0)
		while x < r.end.x:
			draw_arc(Vector2(x, y), step * 0.42, 0, TAU, 10, base.darkened(0.22), 1.0)
			draw_circle(Vector2(x - step * 0.12, y - step * 0.12), step * 0.1, base.lightened(0.16))
			x += step
		y += step * 0.82
		row += 1
func _garden(r: Rect2, base: Color) -> void :
	draw_rect(r, base)
	var n: = int(r.size.x * r.size.y / 260.0)
	for i in range(clampi(n, 8, 90)):
		var fx: = r.position.x + fmod(i * 37.7, maxf(r.size.x - 4.0, 1.0)) + 2.0
		var fy: = r.position.y + fmod(i * 53.3, maxf(r.size.y - 4.0, 1.0)) + 2.0
		if i % 5 == 0:
			draw_circle(Vector2(fx, fy), 1.8, [Color(1, 0.55, 0.6), Color(1, 0.85, 0.4), Color(0.95, 0.95, 1)][i % 3])
		else:
			draw_line(Vector2(fx, fy), Vector2(fx + 1.5, fy - 3.5), base.darkened(0.25), 1.0)
func _water(r: Rect2) -> void :
	draw_rect(r, Color(0.25, 0.55, 0.8))
	var y: = r.position.y + 5.0
	while y < r.end.y - 2.0:
		var pts: = PackedVector2Array()
		var x: = r.position.x + 3.0
		while x < r.end.x - 3.0:
			pts.append(Vector2(x, y + sin(x * 0.35 + y) * 1.6))
			x += 7.0
		if pts.size() > 1:
			draw_polyline(pts, Color(0.65, 0.85, 1.0, 0.75), 1.3)
		y += 9.0
func _icon_mark(c: Vector2, glyph: String, name: String) -> void :
	icon_hits.append({"pos": c, "name": name})
	draw_circle(c + Vector2(0, 14.0 * zoom), 11.0, Color(0.05, 0.1, 0.2, 0.88))
	draw_arc(c + Vector2(0, 14.0 * zoom), 11.0, 0, TAU, 24, Color(0.95, 0.78, 0.4), 1.8)
	_txt(glyph, c + Vector2(-11, 18.0 * zoom), 12, Color(1, 0.92, 0.7), 22)
func _layout_draw(layout: Dictionary, rd: Dictionary, 
		origin: Vector2, span: Vector2, wmul: float) -> void :


	for path in layout.paths:
		var pp: = PackedVector2Array()
		for pt in path:
			pp.append(_pt(pt, origin, span))
		draw_polyline(pp, Color(rd.path2, 0.9), 3.5 * wmul, true)
	var hz_col: Color = rd.stream[1]
	var hz_hi: Color = rd.stream[3]
	match str(rd.biome):
		"frost": hz_col = Color(0.62, 0.82, 0.95);hz_hi = Color(0.95, 0.99, 1.0)
		"volcano": hz_col = Color(0.85, 0.3, 0.06);hz_hi = Color(1.0, 0.72, 0.2)
		"storm": hz_col = Color(0.34, 0.24, 0.66);hz_hi = Color(0.45, 0.9, 1.0)
		"grave": hz_col = Color(0.55, 0.57, 0.52);hz_hi = Color(0.4, 0.95, 0.85)
	for hz in layout.hazards:
		if str(hz.kind) == "ribbon":
			var rp: = PackedVector2Array()
			for pt2 in hz.points:
				rp.append(_pt(pt2, origin, span))
			draw_polyline(rp, Color(hz_col, 0.95), 
				maxf(3.0, float(hz.half) * 2.0 / span.x * size.x) * wmul, true)
			draw_polyline(rp, Color(hz_hi, 0.95), 2.2 * wmul, true)
		elif str(hz.kind) == "ellipse":
			var ep: = PackedVector2Array()
			for i in range(36):
				var a: = TAU * float(i) / 36.0
				ep.append(_pt(hz.center + Vector2(cos(a) * hz.radii.x, 
					sin(a) * hz.radii.y), origin, span))
			draw_colored_polygon(ep, Color(hz_col, 0.92))
			draw_polyline(ep + PackedVector2Array([ep[0]]), 
				Color(hz_hi, 0.9), 1.8 * wmul, true)
		elif str(hz.kind) == "ring":
			var cp: = _pt(hz.center, origin, span)
			var rr: float = float(hz.radius) / span.x * size.x
			draw_arc(cp, rr, 0, TAU, 48, Color(hz_col, 0.95), 
				maxf(3.0, float(hz.half) * 2.0 / span.x * size.x) * wmul, true)
			draw_arc(cp, rr, 0, TAU, 48, Color(hz_hi, 0.9), 
				1.8 * wmul, true)
	for cr in layout.crossings:
		draw_line(_pt(cr[0], origin, span), _pt(cr[1], origin, span), 
			Color(0.72, 0.55, 0.34, 0.95), 3.0 * wmul, true)
func _draw() -> void :
	icon_hits.clear()
	if tab < 0:
		# dasar taman/perkamen bertekstur, bukan abu polos
		_garden(Rect2(Vector2.ZERO, size), Color(0.45, 0.62, 0.36))
		for bi in range(26):
			var bx: = fmod(bi * 61.7, size.x)
			var by: = fmod(bi * 83.3, size.y)
			draw_circle(Vector2(bx, by), 17.0, Color(0.5, 0.68, 0.4, 0.5))
		var origin: = Vector2(-800, -760)
		var span: = Vector2(2900, 3100)
		for hp3 in main_ref.CITY_HOUSES:
			_garden(_wr(Rect2(hp3.x - 118, hp3.y - 252, 236, 292), origin, span), Color(0.55, 0.7, 0.42))
		for blk3 in main_ref.CITY_BLOCKS:
			_cobble(_wr(blk3, origin, span), Color(0.78, 0.74, 0.66))
			draw_rect(_wr(blk3, origin, span), Color(0.55, 0.48, 0.36), false, 1.4)
		for r in main_ref.CITY_MAIN_ROADS:
			draw_rect(_wr(r.grow(16), origin, span), Color(0.5, 0.44, 0.34))
			_cobble(_wr(r, origin, span), Color(0.86, 0.82, 0.74))
		# plaza griffin: terrace batu melingkar megah
		var plaza_c: = _pt(Vector2(650, 750), origin, span)
		draw_circle(plaza_c, 64.0 * zoom, Color(0.62, 0.55, 0.42))
		draw_circle(plaza_c, 57.0 * zoom, Color(0.85, 0.8, 0.68))
		draw_arc(plaza_c, 57.0 * zoom, 0, TAU, 48, Color(0.95, 0.78, 0.4), 2.2)
		draw_arc(plaza_c, 34.0 * zoom, 0, TAU, 40, Color(0.7, 0.62, 0.46), 1.6)
		_cobble(_wr(main_ref.STAIR_RECT, origin, span), Color(0.76, 0.72, 0.64))


		var types: = ["city_house_blue", "city_house_red", "city_house_teal", "city_house_purple", "city_townhall", "city_bakery", "city_chapel", "city_house_red"]
		_cobble(_wr(Rect2(-582, 246, 728, 448), origin, span), Color(0.82, 0.72, 0.52))
		_cobble(_wr(Rect2(-582, 862, 728, 392), origin, span), Color(0.82, 0.72, 0.52))
		_garden(_wr(Rect2(1098, 246, 784, 448), origin, span), Color(0.4, 0.66, 0.36))
		_garden(_wr(Rect2(-638, 1254, 952, 672), origin, span), Color(0.58, 0.72, 0.4))
		_cobble(_wr(Rect2(1098, 1366, 784, 616), origin, span), Color(0.8, 0.72, 0.54))
		_water(_wr(Rect2(1330, 300, 560, 330), origin, span))
		var houses: Array = main_ref.CITY_HOUSES.duplicate()
		var hi: = 0
		for hp in houses:
			_spr(types[(hi * 3 + (hi / 6)) % types.size()], 
				_pt(hp + Vector2(0, -62), origin, span), 36)
			hi += 1

		_spr("pond", _pt(Vector2(1602, 442), origin, span), 68)
		_spr("city_griffin", plaza_c + Vector2(0, -10.0 * zoom), 128)
		_icon_mark(plaza_c, "G", "Griffin Plaza")
		_spr("big_tree", _pt(main_ref.LANDMARK_TREE_POS + Vector2(0, -110), 
			origin, span), 62)
		for tp2 in [Vector2(1180, 320), Vector2(1760, 640), Vector2(-420, 1400), Vector2(240, 1780), Vector2(1560, 1560), Vector2(-500, 420)]:
			_spr("tree", _pt(tp2, origin, span), 40)
		var en_map: bool = main_ref != null and main_ref.language == "en"
		for b in [[Vector2(336, 246), "city_itemshop", "Mira - Shop", "$"], 
				[Vector2(964, 246), "city_guild", "Guild", "G"], 
				[Vector2(1238, 1142), "city_blacksmith", "Gareth - Forge", "F"], 
				[Vector2(338, 1478), "city_bakery", "Oswald - Bakery", "B"], 
				[Vector2(962, 1478), "city_chapel", "Aldous - Chapel", "C"], 
				[Vector2(426, 1926), "city_markethall", "Cassian - Market", "M"], 
				[Vector2(-190, 638), "city_questhall", "Lala - Quests", "!"]]:
			var bp: = _pt(b[0] + Vector2(0, -62), origin, span)
			_spr(b[1], bp, 74)
			_icon_mark(bp, b[3], b[2])



		draw_circle(Vector2(24, 24), 20.0, Color(0.04, 0.08, 0.18, 0.85))
		draw_arc(Vector2(24, 24), 20.0, 0, TAU, 36, Color(0.88, 0.72, 0.4), 1.8)
		_txt("N", Vector2(14, 16), 12, Color(1, 0.9, 0.55), 20)
		_txt("W", Vector2(6, 29), 9, Color(1, 0.94, 0.78), 16)
		_txt("E", Vector2(27, 29), 9, Color(1, 0.94, 0.78), 16)
		_txt("S", Vector2(15, 41), 9, Color(1, 0.94, 0.78), 18)

		for nd in main_ref.npcs:
			var np: = _pt(nd.pos, origin, span)
			draw_circle(np, 4.5, Color(1, 0.85, 0.3))
			draw_circle(np, 2.2, Color(0.55, 0.38, 0.05))
		var tw: = _wr(Rect2(-750, -650, 2800, 2820), origin, span)
		draw_rect(tw, Color(0.95, 0.8, 0.45), false, 2.6)
		_portal_mark(_pt(Vector2(650, -712), origin, span), "PORTAL", 22)
		_portal_mark(_pt(Vector2(650, 2038), origin, span), "PORTAL", 22)
		_portal_mark(_pt(Vector2(-814, 750), origin, span), 
			"WEST PORTAL", 22, 40)
		_portal_mark(_pt(Vector2(2114, 750), origin, span), 
			"EAST PORTAL", 22, -40)
		_pill(Vector2(52, size.y - 14), 96.0, 19.0, Color(0.04, 0.08, 0.18, 0.82))
		draw_circle(Vector2(16, size.y - 14), 4.5, Color(1, 0.85, 0.3))
		_txt("NPC", Vector2(24, size.y - 10), 10, Color(1, 0.94, 0.78), 
			60, HORIZONTAL_ALIGNMENT_LEFT)
		if main_ref.zone == "town":
			_player_mark(_pt(main_ref.player_pos, origin, span))
	else:
		var rd: Dictionary = main_ref.REGIONS[tab]
		draw_rect(Rect2(Vector2.ZERO, size), Color(rd.ground, 0.98))
		var origin2: = Vector2(1240, -650)
		var span2: = Vector2(2800, 2820)
		for i in range(70):
			var px: = 1300.0 + fmod(i * 173.0, 2680.0)
			var py: = -600.0 + fmod(i * 239.0, 2720.0)
			draw_circle(_pt(Vector2(px, py), origin2, span2), 15.0, 
				Color(rd.patch1 if i % 3 else rd.patch2, 0.8))


		var layout: Dictionary = main_ref._layout_for(tab)
		_layout_draw(layout, rd, origin2, span2, 2.6)

		var tree_props: Array = rd.props.tree
		for ci in range(layout.clusters.size()):
			for k in range(16):
				var tp: Vector2 = layout.clusters[ci] + Vector2(
					sin(ci * 19.0 + k * 2.39) * (70.0 + (k % 5) * 46.0), 
					cos(ci * 13.0 + k * 1.71) * (54.0 + (k % 4) * 42.0))
				if tp.distance_to(layout.boss) < 220.0:
					continue
				_spr(str(tree_props[(ci * 16 + k) % tree_props.size()]), 
					_pt(tp, origin2, span2), 30.0, Color(1, 1, 1, 0.96))

		var prev_nm: String = "Emberfall" if tab == 0 else main_ref._region_name(tab - 1)
		var next_nm: String = "Emberfall" if tab >= main_ref.REGIONS.size() - 1 else main_ref._region_name(tab + 1)
		var rp_w151: = {}
		for rp151 in main_ref._region_portals(tab):
			rp_w151[str(rp151.side)] = rp151.pos
		_portal_mark(_pt(rp_w151.west, origin2, span2), "< " + prev_nm, -18, 34)
		_portal_mark(_pt(rp_w151.east, origin2, span2), next_nm + " >", -18, -34)
		_portal_mark(_pt(rp_w151.north, origin2, span2), "^ " + next_nm, 24)
		_portal_mark(_pt(rp_w151.south, origin2, span2), "v " + prev_nm, -18)
		for i5 in range(42):
			var cl: Vector2 = layout.clusters[i5 % layout.clusters.size()]
			var mp: = cl + Vector2(sin(i5 * 2.71) * 260.0, 
				cos(i5 * 1.93) * 210.0)
			draw_circle(_pt(mp, origin2, span2), 3.6, Color(1, 0.38, 0.32, 0.95))
		var boss_p: = _pt(layout.boss, origin2, span2)
		draw_circle(boss_p, 24.0, Color(1, 0.82, 0.25, 0.3))
		_spr("mon_%s_down_walk0" % str(rd.boss_tex), boss_p, 62, Color.WHITE)
		var boss_lbl: = ("ELITE %s" if bool(rd.get("elite", false)) else "BOSS %s") % rd.boss_name
		var blw: = clampf(float(boss_lbl.length()) * 7.6 + 18.0, 90.0, 190.0)
		var blc: = Vector2(clampf(boss_p.x, blw / 2 + 2.0, size.x - blw / 2 - 2.0), 
			clampf(boss_p.y - 34.0, 12.0, size.y - 12.0))
		_pill(blc, blw, 20.0, Color(0.1, 0.05, 0.02, 0.88))
		_txt(boss_lbl, blc + Vector2( - blw / 2, 5), 12, Color(1, 0.9, 0.45), blw)
		var head_lbl: = "%s - LV%d-%d - %s" % [main_ref._region_name(tab), int(rd.lv[0]), int(rd.lv[1]), main_ref._region_element(tab)]
		var hw: = clampf(float(head_lbl.length()) * 7.4 + 20.0, 150.0, size.x - 8.0)
		_pill(Vector2(hw / 2 + 4.0, 16), hw, 22.0, Color(0.04, 0.08, 0.18, 0.85))
		_txt(head_lbl, Vector2(14, 21), 13, Color(1, 0.94, 0.78), hw - 12.0, HORIZONTAL_ALIGNMENT_LEFT)
		_pill(Vector2(112, size.y - 14), 216.0, 19.0, Color(0.04, 0.08, 0.18, 0.82))
		_txt("monster   elite/boss   portal", Vector2(12, size.y - 10), 
			10, Color(1, 0.96, 0.88), 210, HORIZONTAL_ALIGNMENT_LEFT)
		if main_ref.zone == "forest" and main_ref.region_idx == tab:
			_player_mark(_pt(main_ref.player_pos, origin2, span2))
	if selected_icon != "":
		var sw: = clampf(float(selected_icon.length()) * 7.4 + 22.0, 90.0, 210.0)
		var sc: = Vector2(clampf(selected_pos.x, sw / 2 + 3.0, size.x - sw / 2 - 3.0), clampf(selected_pos.y - 34.0, 14.0, size.y - 14.0))
		_pill(sc, sw, 24.0, Color(0.05, 0.09, 0.18, 0.94))
		_txt(selected_icon, sc + Vector2(-sw / 2, 5), 13, Color(1, 0.92, 0.7), sw)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.7, 0.4), false, 2.5)

var panel: PanelContainer
var ui_items: Array = []
var tab_btns: Array = []
var info_label: Label
var prog_label: Label
var prog_fg: ColorRect
var travel_btn: Button

func build_panel(ui: CanvasLayer) -> void :




	panel = main_ref._panel(Vector2(6, 4), Vector2(832, 382), ui)

	ui_items = [panel]
	for cp in [Vector2(13, 11), Vector2(820, 11), Vector2(13, 371), Vector2(820, 371)]:
		var dia: = ColorRect.new()
		dia.position = cp
		dia.size = Vector2(11, 11)
		dia.pivot_offset = Vector2(5.5, 5.5)
		dia.rotation = PI / 4.0
		dia.color = Color(0.92, 0.76, 0.44)
		main_ref.ui_root27.add_child(dia)
		ui_items.append(dia)
	var title= main_ref._label("WORLD MAP - REGIONS & LEVEL TIERS", Vector2(122, 7), 20, 
		Color(0.97, 0.89, 0.66), ui)
	title.size = Vector2(600, 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_items.append(title)
	var rule: = ColorRect.new()
	rule.position = Vector2(18, 36)
	rule.size = Vector2(808, 2)
	rule.color = Color(0.88, 0.7, 0.38, 0.9)
	main_ref.ui_root27.add_child(rule)
	ui_items.append(rule)


	scroll_box = ScrollContainer.new()
	scroll_box.position = Vector2(14, 44)
	scroll_box.size = Vector2(298, 334)
	scroll_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_ref.ui_root27.add_child(scroll_box)
	ui_items.append(scroll_box)
	var card_list: = VBoxContainer.new()
	card_list.add_theme_constant_override("separation", 6)
	scroll_box.add_child(card_list)
	for i in range(main_ref.REGIONS.size() + 1):
		var col: = Color(0.13, 0.42, 0.25, 0.98) if i == 0 else Color(main_ref.REGIONS[i - 1].color).darkened(0.34)
		var tb= main_ref._btn("", Vector2.ZERO, Vector2(284, 54), col, ui)
		tb.custom_minimum_size = Vector2(284, 54)
		tb.clip_text = true
		tb.size = Vector2(284, 54)
		tb.add_theme_font_size_override("font_size", 13)
		for state in ["normal", "pressed", "hover", "disabled", "focus"]:

			var tsb: = tb.get_theme_stylebox(state).duplicate() as StyleBox
			if tsb is StyleBoxFlat:
				(tsb as StyleBoxFlat).set_corner_radius_all(9)
				(tsb as StyleBoxFlat).set_border_width_all(2)
			tsb.content_margin_left = 3
			tsb.content_margin_right = 3
			tsb.content_margin_top = 0
			tsb.content_margin_bottom = 0
			tb.add_theme_stylebox_override(state, tsb)
		var idx: = i - 1


		var tlab: = Label.new()
		tlab.name = "TabLabel"
		tlab.position = Vector2(2, 1)
		tlab.size = Vector2(280, 52)
		tlab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tlab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tlab.add_theme_font_size_override("font_size", 13)
		tlab.add_theme_constant_override("line_spacing", -2)
		tlab.add_theme_color_override("font_color", Color(0.97, 0.95, 0.9))
		tlab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tlab.clip_text = true
		tb.add_child(tlab)
		tb.pressed.connect( func() -> void : set_tab(idx))
		if tb.get_parent():
			tb.get_parent().remove_child(tb)
		card_list.add_child(tb)
		tab_btns.append(tb)

	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = Vector2(322, 44)
	size = Vector2(280, 336)
	main_ref.ui_root27.add_child(self)
	ui_items.append(self)

	var detail= main_ref._panel(Vector2(610, 44), Vector2(216, 282), ui)
	detail.add_theme_stylebox_override("panel", 
		main_ref._fantasy_frame29(Vector2(216, 282), Color.WHITE))
	ui_items.append(detail)
	var detail_title= main_ref._label("DETAIL", Vector2(656, 50), 15, Color(1, 0.88, 0.62), ui)
	detail_title.size = Vector2(124, 20)
	detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_items.append(detail_title)
	var drule: = ColorRect.new()
	drule.position = Vector2(626, 73)
	drule.size = Vector2(184, 2)
	drule.color = Color(0.85, 0.68, 0.36, 0.8)
	main_ref.ui_root27.add_child(drule)
	ui_items.append(drule)
	info_label = main_ref._label("", Vector2(622, 79), 10, Color(0.96, 0.93, 0.86), ui)
	info_label.size = Vector2(192, 214)
	info_label.custom_minimum_size = Vector2(192, 214)
	info_label.clip_text = true
	info_label.add_theme_constant_override("line_spacing", 0)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui_items.append(info_label)

	prog_label = main_ref._label("", Vector2(622, 294), 10, Color(1, 0.88, 0.62), ui)
	prog_label.size = Vector2(192, 16)
	ui_items.append(prog_label)
	var prog_bg: = ColorRect.new()
	prog_bg.position = Vector2(622, 311)
	prog_bg.size = Vector2(192, 9)
	prog_bg.color = Color(0.35, 0.27, 0.16, 0.9)
	main_ref.ui_root27.add_child(prog_bg)
	ui_items.append(prog_bg)
	prog_fg = ColorRect.new()
	prog_fg.position = Vector2(623, 312)
	prog_fg.size = Vector2(10, 7)
	prog_fg.color = Color(0.3, 0.72, 0.38)
	main_ref.ui_root27.add_child(prog_fg)
	ui_items.append(prog_fg)
	travel_btn = main_ref._btn("TRAVEL", Vector2(610, 334), Vector2(104, 44), 
		Color(0.15, 0.5, 0.28, 0.98), ui)
	travel_btn.add_theme_font_size_override("font_size", 15)
	travel_btn.pressed.connect(travel)
	ui_items.append(travel_btn)
	var close= main_ref._btn("CLOSE", Vector2(722, 334), Vector2(104, 44), 
		Color(0.64, 0.2, 0.2, 0.98), ui)
	close.add_theme_font_size_override("font_size", 15)
	close.pressed.connect( func() -> void : toggle(false))
	ui_items.append(close)
	for c in ui_items:
		c.visible = false

func travel() -> void :

	if main_ref.map_tab < 0:
		toggle(false)
		main_ref.zone = "town"
		main_ref.in_town = true
		main_ref.dungeon_active = false
		main_ref.cave_active = false
		main_ref.player_pos = Vector2(650, 1088)
		main_ref.player_vel = Vector2.ZERO
		main_ref._apply_zone()
		main_ref._snap_camera()
		main_ref._toast("Pindah map: Emberfall", "Moved to: Emberfall")
		main_ref._save_game()
		return
	toggle(false)
	main_ref.pending_portal = {"dest": Vector2(1540, 1070)}
	main_ref._choose_region(main_ref.map_tab)


func toggle(force = null) -> void :
	var open: bool = ( not panel.visible) if force == null else bool(force)
	if open:
		main_ref._close_dialog()
		main_ref._set_shop(false)
		main_ref._toggle_bag(false)
		main_ref._toggle_bot_panel(false)
		main_ref._toggle_equip_panel(false)
		main_ref._toggle_more_panel(false)
		main_ref._toggle_class_panel(false)
		main_ref._toggle_skill_panel(false)
		main_ref._toggle_settings_panel(false)
		main_ref.map_tab = main_ref.region_idx if main_ref.zone == "forest" else -1
		set_tab(main_ref.map_tab)
	for c in ui_items:
		c.visible = open
	if open:
		zoom = 1.0
		pan = Vector2.ZERO
		selected_icon = ""

func short_name(idx: int) -> String:

	if idx < 0:
		return "Emberfall"
	return ["Verdant", "Ashdune", "Wyvern", "Cursed", "Frostpeak", 
		"Gloomfen", "Ember", "Witchwood", "Aetherion", "Drakemourn", 
		"Thornspire", "Vhaldorn", "Ashkar", "Noctharne", "Morgath", 
		"Sablemere", "Thalorion", "Vaelthrone", "Xalvorn", 
		"Eryndal"][idx]

func set_tab(idx: int) -> void :
	main_ref.map_tab = idx
	tab = idx
	queue_redraw()
	for i in range(tab_btns.size()):
		var b: Button = tab_btns[i]
		b.add_theme_font_size_override("font_size", 13)
		b.clip_text = true
		var active: bool = i - 1 == idx

		b.modulate = Color(1.18, 1.18, 1.05) if active else Color(0.88, 0.88, 0.92)
		for state in ["normal", "pressed", "hover"]:
			var tsb: = b.get_theme_stylebox(state).duplicate() as StyleBox
			if tsb is StyleBoxFlat:
				(tsb as StyleBoxFlat).border_color = Color(1.0, 0.84, 0.38) if active else Color(0.75, 0.62, 0.38, 0.75)
				(tsb as StyleBoxFlat).set_border_width_all(3 if active else 2)
			b.add_theme_stylebox_override(state, tsb)
		var tlab2: Label = b.get_node_or_null("TabLabel")
		if i == 0:
			tlab2.text = "Emberfall - %s\n%s" % [
				main_ref._tr("Kota Aman", "Safe Town"), 
				main_ref._tr("* Kamu di sini", "* You are here") if main_ref.zone == "town"
				else main_ref._tr("Terbuka", "Open")]
		else:
			var rd: Dictionary = main_ref.REGIONS[i - 1]
			var here: = " *" if main_ref.zone == "forest" and main_ref.region_idx == i - 1 else ""
			var kind: = "Elite" if bool(rd.get("elite", false)) else "Boss"
			tlab2.text = "%s%s  LV%d-%d\n%s - %s %s" % [short_name(i - 1), here, 
				int(rd.lv[0]), int(rd.lv[1]), 
				main_ref._tr("Terbuka", "Open"), kind, 
				str(rd.boss_name).replace("Elder Leshen", "Leshen").replace("Emperor Vaelthrone", "Vaelthrone").replace("King Thalorion", "Thalorion").replace("Queen Sableth", "Sableth").replace("Archon Xalvorn", "Xalvorn").replace("Seraphon Eryndal", "Eryndal")]
		b.custom_minimum_size = Vector2(284, 54)
		b.size = Vector2(284, 54)
	if scroll_box and idx + 1 < tab_btns.size():
		scroll_box.ensure_control_visible(tab_btns[idx + 1])
	if travel_btn:
		travel_btn.text = main_ref._tr("PERGI", "TRAVEL")
	var pct= main_ref._exploration_pct()
	if prog_label:
		prog_label.text = main_ref._tr("Eksplorasi: %d%%", "Exploration: %d%%") % pct
	if prog_fg:
		prog_fg.size.x = maxf(2.0, 190.0 * float(pct) / 100.0)
	if idx < 0:
		info_label.text = main_ref._tr("EMBERFALL\nKota medieval aman\nPlaza griffin, pasar,\ntaman + distrik.\n\nNPC & LAYANAN:\n- Mira Shop, Gareth Forge\n- Lala Quest, Nara Pet\n- Dorian Guild\n- Rania Player Market\n- Tobias/Greta Farm\n- Cassian/Oswald\n- Aldous Elder\n- Aldric Arena", 
			"EMBERFALL\nSafe medieval city\nGriffin plaza, market,\ngarden + districts.\n\nNPCs & SERVICES:\n- Mira Shop, Gareth Forge\n- Lala Quest, Nara Pet\n- Dorian Guild\n- Rania Player Market\n- Tobias/Greta Farm\n- Cassian/Oswald\n- Aldous Elder\n- Aldric Arena")
	else:
		var rd2: Dictionary = main_ref.REGIONS[idx]
		var danger2= main_ref.lv < int(rd2.lv[0])
		var prev_nm2: String = "Emberfall" if idx == 0 else short_name(idx - 1)
		var next_nm2: String = "Emberfall" if idx >= main_ref.REGIONS.size() - 1 else short_name(idx + 1)
		var kind2: = "Elite" if bool(rd2.get("elite", false)) else "Boss"
		var kind_note= main_ref._tr("(muncul berkala)", "(spawns periodically)") if kind2 == "Elite" else ""
		info_label.text = main_ref._tr("%s\nLV %d-%d - %s\n%s\n\nMonster:\n%s\n\n%s: %s %s\nDrop gear + card langka\nPortal: %s / %s\n%s", 
			"%s\nLV %d-%d - %s\n%s\n\nMonsters:\n%s\n\n%s: %s %s\nRare gear + card drops\nPortals: %s / %s\n%s") % [
			main_ref._region_name(idx).to_upper(), int(rd2.lv[0]), int(rd2.lv[1]), 
			main_ref._region_element(idx), main_ref._region_desc(idx).replace("\n", ", "), 
			", ".join(rd2.mons.map( func(sp): return str(sp.name))), 
			kind2, rd2.boss_name, kind_note, next_nm2, prev_nm2, 
			main_ref._tr("! TERBUKA - sangat berbahaya!", "! OPEN - very dangerous!") if danger2 else main_ref._tr("OK Terbuka", "OK Open")]
