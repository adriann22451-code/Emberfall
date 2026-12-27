extends Control
## World Map: MapView (gambar peta) + panel wilayah/DETAIL/TRAVEL.
## Dipindah dari main.gd 27 Des 2026 (Langkah 2) tanpa ubah tampilan,
## lalu dirombak di file ini. State permainan tetap di main (main_ref).




const AssetPathsWM = preload("res://scripts/asset_paths.gd")
const MenuScreen = preload("res://scripts/menu_screen.gd")
## Denah wilayah dibaca dari data layout asli game (*_layout.gd):
## posisi oasis/altar/danau/cincin lava/landmark/cluster tidak disalin
## antarwilayah; template hanya gaya (portal, label, legenda).
const AshduneLayoutWM = preload("res://scripts/ashdune_wastes_layout.gd")
const CursedLayoutWM = preload("res://scripts/cursed_moors_layout.gd")
const FrostLayoutWM = preload("res://scripts/frostpeak_mountains_layout.gd")
const EmberLayoutWM = preload("res://scripts/ember_caldera_layout.gd")
const WyvernLayoutWM = preload("res://scripts/wyvern_steppe_layout.gd")
const GloomfenLayoutWM = preload("res://scripts/gloomfen_haunted_lake_layout.gd")
const WitchwoodLayoutWM = preload("res://scripts/witchwood_hollow_layout.gd")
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
var detail_scroll: ScrollContainer
var _avoid_reserved: = false
# Batch 4 declutter (semua wilayah template): hiasan + landmark
# sekunder digambar kecil/redup/desaturasi; hanya 1 landmark utama
# per wilayah yang penuh, supaya portal/elite/monster paling menonjol.
var _dim_sprites: = false
var _dim_scale: = 0.85
var _label_rects: Array = []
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
	"portal": preload("res://assets/world/scenery/portal_gate.png"), 
	"bridge_wood": preload("res://assets/world/scenery/bridge_wood.png"), 
	"bridge_stone": preload("res://assets/world/scenery/bridge_stone.png"), 
	"bush": preload("res://assets/zones/verdant/props/env_bush.png"), 
	"rock": preload("res://assets/zones/verdant/props/env_rock.png"), 
	"big_tree": preload("res://assets/world/scenery/big_tree.png"), 
}
func _pt(pos: Vector2, origin: Vector2, span: Vector2) -> Vector2:
	return (pos - origin) / span * size * zoom + pan
func _wr(r: Rect2, origin: Vector2, span: Vector2) -> Rect2:
	return Rect2(_pt(r.position, origin, span), r.size / span * size * zoom)
func _smooth_world_pts(pts_w: Array, origin: Vector2,
		span: Vector2) -> PackedVector2Array:
	# Lengkungan Catmull-Rom lewat titik-titik dunia asli:
	# kanal/garis tidak lagi patah-patah antar titik.
	var out: = PackedVector2Array()
	if pts_w.size() < 3:
		for pw in pts_w:
			out.append(_pt(pw, origin, span))
		return out
	for i in range(pts_w.size() - 1):
		var p0: Vector2 = pts_w[maxi(i - 1, 0)]
		var p1: Vector2 = pts_w[i]
		var p2: Vector2 = pts_w[i + 1]
		var p3: Vector2 = pts_w[mini(i + 2, pts_w.size() - 1)]
		for k in range(12):
			var u: = float(k) / 12.0
			var u2: = u * u
			var u3: = u2 * u
			out.append(_pt(0.5 * ((2.0 * p1) + (-p0 + p2) * u
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3),
				origin, span))
	out.append(_pt(pts_w[pts_w.size() - 1], origin, span))
	return out
func _curved_world_pts(pts_w: Array, origin: Vector2,
		span: Vector2, amp_w: float) -> PackedVector2Array:
	# Titik decor asli kanal Sablemere/garis Thalorion hampir
	# segaris (deviasi maks ~109/~53 unit dunia = ~9/~4 px peta,
	# lebih kecil dari lebar garisnya) sehingga lengkungan
	# Catmull-Rom polos tidak terbaca. Di peta saja garisnya
	# dibengkokkan S tegak lurus arahnya (nol di kedua ujung dan
	# di tengah, jadi tetap lewat fitur tengah); data decor di
	# main.gd (gambar tanah + jarak hiasan, bukan hazard/jalur
	# gameplay) tidak diubah.
	var smooth: = _smooth_world_pts(pts_w, origin, span)
	var out: = PackedVector2Array()
	var n: = smooth.size()
	for i in range(n):
		var t: = float(i) / float(maxi(n - 1, 1))
		var a: Vector2 = smooth[maxi(i - 1, 0)]
		var b: Vector2 = smooth[mini(i + 1, n - 1)]
		var dir: = (b - a).normalized()
		var perp: = Vector2(-dir.y, dir.x)
		var off: = sin(TAU * t) * amp_w / span.x * size.x * zoom
		out.append(smooth[i] + perp * off)
	return out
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
	if not t and AssetPathsWM.PATHS.has(key):
		t = load(str(AssetPathsWM.PATHS[key]))
		if main_ref: main_ref.textures[key] = t
	if not t: return
	if _dim_sprites:
		w *= _dim_scale
		var g: = (tint.r + tint.g + tint.b) / 3.0
		tint = Color(lerpf(tint.r, g, 0.45) * 0.88,
			lerpf(tint.g, g, 0.45) * 0.88,
			lerpf(tint.b, g, 0.45) * 0.88, tint.a * 0.72)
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
func _portal_label_rect(c: Vector2, label: String, dy: float,
		dx: float, clamp_in: bool) -> Rect2:
	if clamp_in:
		c.x = clampf(c.x, 21.0, size.x - 21.0)
		c.y = clampf(c.y, 21.0, size.y - 21.0)
	var tw: = clampf(float(label.length()) * 6.4 + 14.0, 54.0, 150.0)
	var tc: = c + Vector2(dx, dy)
	tc.x = clampf(tc.x, tw / 2 + 2.0, size.x - tw / 2 - 2.0)
	tc.y = clampf(tc.y, 10.0, size.y - 10.0)
	if _avoid_reserved:
		# Label portal tidak boleh menimpa judul (kiri-atas) / legenda
		# (kiri-bawah) di wilayah template mana pun.
		var lr: = Rect2(tc - Vector2(tw / 2, 8.5), Vector2(tw, 17.0))
		if lr.intersects(Rect2(4, 4, 204, 23)):
			tc.y = 38.0
		lr = Rect2(tc - Vector2(tw / 2, 8.5), Vector2(tw, 17.0))
		if lr.intersects(Rect2(4, size.y - 24.0, 196, 20)):
			tc.x = clampf(202.0 + tw / 2, tw / 2 + 2.0,
				size.x - tw / 2 - 2.0)
			tc.y = size.y - 12.0
	return Rect2(tc - Vector2(tw / 2, 8.5), Vector2(tw, 17.0))
func _portal_mark(c: Vector2, label: String, dy: float, dx: = 0.0, clamp_in: bool = false) -> void :
	if clamp_in:
		c.x = clampf(c.x, 21.0, size.x - 21.0)
		c.y = clampf(c.y, 21.0, size.y - 21.0)
	draw_circle(c, 17.0, Color(0.45, 0.9, 1.0, 0.28))
	_spr("portal", c, 34.0)
	draw_arc(c, 17.0, 0, TAU, 28, Color(0.65, 0.95, 1.0, 0.85), 1.6)
	var lr2: = _portal_label_rect(c, label, dy, dx, clamp_in)
	var tc: = lr2.get_center()
	_pill(tc, lr2.size.x, 17.0, Color(0.04, 0.08, 0.18, 0.82))
	_txt(label, tc + Vector2( - lr2.size.x / 2, 4), 10,
		Color(0.8, 0.96, 1), lr2.size.x)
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
func _icon_mark(c: Vector2, glyph: String, name: String,
		main_lm: bool = true) -> void :
	var ic: = c + Vector2(25.0, 24.0) * zoom
	icon_hits.append({"pos": ic, "name": name})
	var ir: = 7.5 if main_lm else 6.0
	draw_circle(ic, ir, Color(0.05, 0.1, 0.2, 0.9 if main_lm else 0.72))
	draw_arc(ic, ir, 0, TAU, 24,
		Color(0.95, 0.78, 0.4, 1.0 if main_lm else 0.65), 1.4)
	_txt(glyph, ic + Vector2(-8, 3.5), 9,
		Color(1, 0.92, 0.7, 1.0 if main_lm else 0.8), 16)
## --- Template peta wilayah (Verdant dulu, 27 Des 2026) ---
## Wilayah lain tinggal: tambah biome ke REGION_TEMPLATE_ENABLED +
## satu entri tema di REGION_MAP_THEMES (warna jalan, kepadatan,
## ukuran pohon, hiasan). Render-nya sama untuk semua wilayah.
const REGION_TEMPLATE_ENABLED: = ["verdant", "desert", "moors", "frost", "volcano",
	"steppe", "haunted", "witchwood", "storm", "grave",
	"thorn", "cath", "bastion", "noctharne", "morgath",
	"sablemere", "thalorion", "vaelthrone", "xalvorn", "eryndal"]
const REGION_THEME_DEFAULT: = {
	"density": 0.5, "grid": 190.0, "max_decor": 130, 
	"tree_min": 20.0, "tree_max": 42.0, 
	"bush_w": 0.18, "rock_w": 0.14, 
	"path_edge": null, "path_fill": null, 
	"accents": [], "extra_trees": [], "marks": "", 
	"bush_min": 12.0, "bush_max": 21.0, 
	"rock_min": 11.0, "rock_max": 19.0, "accent_count": 90, 
	"tints": [Color(1, 1, 1), Color(0.93, 1.0, 0.92), 
		Color(1.04, 1.0, 0.94), Color(0.88, 0.96, 0.88)], 
	"monster_dots": 18, 
}
const REGION_MAP_THEMES: = {
	"verdant": {
		"density": 0.6, "grid": 185.0, "max_decor": 150, 
		"tree_min": 19.0, "tree_max": 47.0, 
		"bush_w": 0.2, "rock_w": 0.15, 
		"path_edge": Color(0.42, 0.32, 0.18), 
		"path_fill": Color(0.78, 0.64, 0.42), 
		"accents": [Color(1, 0.6, 0.65), Color(1, 0.87, 0.45), 
			Color(0.96, 0.96, 1)], 
		"extra_trees": ["big_tree"], 
	}, 
	# Batch 1 (27 Des 2026): gurun, rawa, salju, lava.
	# Tiap biome hiasan khas: marks prosedural + sprite props khasnya.
	"desert": {
		"density": 0.34, "grid": 210.0, "max_decor": 95, 
		"tree_min": 22.0, "tree_max": 46.0, 
		"bush_w": 0.22, "rock_w": 0.2, 
		"bush_min": 13.0, "bush_max": 24.0, 
		"rock_min": 13.0, "rock_max": 24.0, 
		"path_edge": Color(0.55, 0.42, 0.24), 
		"path_fill": Color(0.9, 0.76, 0.52), 
		"accents": [Color(1, 0.92, 0.7), Color(0.98, 0.8, 0.5)], 
		"accent_count": 60, "marks": "dunes", "curve_amp": 48.0, 
		"extra_trees": ["ashdune_dead_tree", "ashdune_ruin_arch"], 
		"tints": [Color(1, 1, 1), Color(1.05, 0.98, 0.88), 
			Color(0.96, 0.92, 0.84)], 
	}, 
	"moors": {
		"density": 0.52, "grid": 195.0, "max_decor": 140, 
		"tree_min": 22.0, "tree_max": 48.0, 
		"bush_w": 0.3, "rock_w": 0.12, 
		"bush_min": 14.0, "bush_max": 26.0, 
		"path_edge": Color(0.24, 0.2, 0.13), 
		"path_fill": Color(0.52, 0.45, 0.31), 
		"accents": [Color(0.65, 1, 0.7), Color(0.85, 0.95, 0.6)], 
		"accent_count": 46, "marks": "mist", "curve_amp": 34.0, 
		"extra_trees": ["moor_dead_tree_small", "moor_cursed_altar"], 
		"tints": [Color(0.92, 0.98, 0.92), Color(0.85, 0.92, 0.88), 
			Color(1, 1, 0.94)], 
	}, 
	"frost": {
		"density": 0.5, "grid": 200.0, "max_decor": 135, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.16, "rock_w": 0.18, 
		"rock_min": 13.0, "rock_max": 25.0, 
		"path_edge": Color(0.45, 0.58, 0.72), 
		"path_fill": Color(0.88, 0.92, 0.97), 
		"accents": [Color(1, 1, 1), Color(0.75, 0.92, 1)], 
		"accent_count": 70, "marks": "snow", "curve_amp": 10.0, "path_width": 0.72, 
		"extra_trees": ["frost_ice_obelisk", "frost_yeti_cave"], 
		"tints": [Color(1, 1, 1), Color(0.94, 0.98, 1.05), 
			Color(0.9, 0.95, 1.0)], 
	}, 
	"volcano": {
		"density": 0.4, "grid": 205.0, "max_decor": 115, 
		"tree_min": 22.0, "tree_max": 46.0, 
		"bush_w": 0.14, "rock_w": 0.26, 
		"rock_min": 14.0, "rock_max": 27.0, 
		"path_edge": Color(0.16, 0.12, 0.11), 
		"path_fill": Color(0.55, 0.44, 0.36), 
		"accents": [Color(1, 0.55, 0.2), Color(1, 0.78, 0.3)], 
		"accent_count": 64, "marks": "lava", "curve_amp": 18.0, 
		"extra_trees": ["ember_charred_stump", "ember_obsidian_forge"], 
		"tints": [Color(1, 0.96, 0.92), Color(0.94, 0.9, 0.9), 
			Color(1.05, 0.92, 0.85)], 
	}, 
	# Batch 2 (27 Des 2026): savana, danau angker, witchwood,
	# reruntuhan langit, kuburan naga. Denah dari layout asli.
	"steppe": {
		"density": 0.42, "grid": 205.0, "max_decor": 115, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.2, "rock_w": 0.16, 
		"path_edge": Color(0.52, 0.42, 0.24), 
		"path_fill": Color(0.88, 0.74, 0.48), 
		"accents": [Color(0.98, 0.85, 0.45), Color(0.85, 0.72, 0.35)], 
		"accent_count": 80, "marks": "grass", "curve_amp": 36.0, 
		"extra_trees": ["steppe_dead_tree", "steppe_bone_pile"], 
		"tints": [Color(1, 1, 1), Color(1.04, 0.99, 0.9), 
			Color(0.95, 0.97, 0.88)], 
	}, 
	"haunted": {
		"density": 0.5, "grid": 195.0, "max_decor": 135, 
		"tree_min": 22.0, "tree_max": 46.0, 
		"bush_w": 0.3, "rock_w": 0.14, 
		"bush_min": 14.0, "bush_max": 26.0, 
		"path_edge": Color(0.2, 0.24, 0.2), 
		"path_fill": Color(0.58, 0.56, 0.44), 
		"accents": [Color(0.65, 1, 0.78), Color(0.8, 0.95, 0.85)], 
		"accent_count": 52, "marks": "fen", "curve_amp": 22.0, 
		"extra_trees": ["fen_toadstool_big", "env_haunted_lantern"], 
		"tints": [Color(0.94, 1.0, 0.96), Color(0.88, 0.96, 0.94), 
			Color(1, 1, 0.96)], 
	}, 
	"witchwood": {
		"density": 0.54, "grid": 190.0, "max_decor": 145, 
		"tree_min": 22.0, "tree_max": 48.0, 
		"bush_w": 0.28, "rock_w": 0.12, 
		"bush_min": 13.0, "bush_max": 24.0, 
		"path_edge": Color(0.3, 0.22, 0.3), 
		"path_fill": Color(0.66, 0.56, 0.5), 
		"accents": [Color(0.72, 0.5, 1), Color(0.5, 0.92, 1)], 
		"accent_count": 60, "marks": "spirit", "curve_amp": 30.0, 
		"extra_trees": ["env_witch_stump", "env_witch_graves"], 
		"tints": [Color(0.96, 0.94, 1.0), Color(0.9, 0.96, 1.0), 
			Color(1, 0.96, 0.98)], 
	}, 
	"storm": {
		"density": 0.46, "grid": 200.0, "max_decor": 125, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.14, "rock_w": 0.24, 
		"rock_min": 14.0, "rock_max": 27.0, 
		"path_edge": Color(0.3, 0.28, 0.48), 
		"path_fill": Color(0.72, 0.7, 0.86), 
		"accents": [Color(0.55, 0.92, 1), Color(0.85, 0.8, 1)], 
		"accent_count": 56, "marks": "cloud", "curve_amp": 0.0, 
		"extra_trees": ["sky_island_1", "sky_arch_1"], 
		"tints": [Color(1, 1, 1), Color(0.94, 0.96, 1.05), 
			Color(1.02, 0.98, 1.0)], 
	}, 
	"grave": {
		"density": 0.48, "grid": 200.0, "max_decor": 130, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.14, "rock_w": 0.26, 
		"rock_min": 14.0, "rock_max": 27.0, 
		"path_edge": Color(0.32, 0.3, 0.26), 
		"path_fill": Color(0.74, 0.7, 0.6), 
		"accents": [Color(0.9, 0.92, 0.85), Color(0.5, 0.95, 0.85)], 
		"accent_count": 48, "marks": "bones", "curve_amp": 0.0, 
		"extra_trees": ["env_grave_ribarch", "env_grave_skull"], 
		"tints": [Color(1, 1, 0.98), Color(0.94, 0.96, 0.94), 
			Color(1.02, 1.0, 0.94)], 
	}, 
	# Batch 3 (27 Des 2026): dataran duri, katedral, benteng besi,
	# istana kerajaan, alam blight. Terbuka tanpa jalan sesuai data
	# (noctharne karpet prosesi, morgath jantung pohon + spora).
	"thorn": {
		"density": 0.5, "grid": 195.0, "max_decor": 140, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.24, "rock_w": 0.18, 
		"path_edge": Color(0.3, 0.24, 0.26), 
		"path_fill": Color(0.62, 0.52, 0.48), 
		"accents": [Color(0.95, 0.4, 0.42), Color(0.85, 0.7, 0.55)], 
		"accent_count": 52, "marks": "thorn", "curve_amp": 0.0, 
		"extra_trees": ["env_thorn_tower", "env_thorn_statue"], 
		"tints": [Color(1, 1, 1), Color(0.96, 0.94, 1.0), 
			Color(1.02, 0.96, 0.94)], 
	}, 
	"cath": {
		"density": 0.48, "grid": 198.0, "max_decor": 135, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.2, "rock_w": 0.2, 
		"path_edge": Color(0.3, 0.26, 0.4), 
		"path_fill": Color(0.68, 0.62, 0.74), 
		"accents": [Color(0.95, 0.78, 0.4), Color(0.72, 0.55, 1)], 
		"accent_count": 56, "marks": "cath", "curve_amp": 0.0, 
		"extra_trees": ["env_cath_arch", "env_cath_window"], 
		"tints": [Color(1, 1, 1), Color(0.95, 0.96, 1.04), 
			Color(1.02, 0.98, 0.94)], 
	}, 
	"bastion": {
		"density": 0.48, "grid": 198.0, "max_decor": 135, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.18, "rock_w": 0.24, 
		"rock_min": 13.0, "rock_max": 25.0, 
		"path_edge": Color(0.28, 0.22, 0.2), 
		"path_fill": Color(0.66, 0.56, 0.48), 
		"accents": [Color(1, 0.58, 0.22), Color(0.95, 0.8, 0.5)], 
		"accent_count": 52, "marks": "bastion", "curve_amp": 0.0, 
		"extra_trees": ["env_bast_gate", "env_bast_tower"], 
		"tints": [Color(1, 1, 1), Color(1.03, 0.97, 0.92), 
			Color(0.95, 0.95, 0.96)], 
	}, 
	"noctharne": {
		"density": 0.44, "grid": 205.0, "max_decor": 120, 
		"tree_min": 24.0, "tree_max": 50.0, 
		"bush_w": 0.22, "rock_w": 0.16, 
		"path_edge": Color(0.3, 0.24, 0.46), 
		"path_fill": Color(0.7, 0.62, 0.86), 
		"accents": [Color(0.4, 0.95, 0.85), Color(0.85, 0.75, 1)], 
		"accent_count": 50, "marks": "noct", "curve_amp": 0.0, 
		"extra_trees": ["noct166_pillar", "noct166_moongate"], 
		"tints": [Color(1, 1, 1), Color(0.94, 0.96, 1.05), 
			Color(1.02, 0.98, 1.0)], 
	}, 
	"morgath": {
		"density": 0.54, "grid": 190.0, "max_decor": 145, 
		"tree_min": 24.0, "tree_max": 52.0, 
		"bush_w": 0.3, "rock_w": 0.16, 
		"bush_min": 14.0, "bush_max": 26.0, 
		"path_edge": Color(0.16, 0.28, 0.16), 
		"path_fill": Color(0.5, 0.64, 0.4), 
		"accents": [Color(0.45, 0.98, 0.55), Color(0.8, 0.95, 0.5)], 
		"accent_count": 60, "marks": "morgath", "curve_amp": 0.0, 
		"extra_trees": ["morg167_petrifiedtree", "morg167_rootarch"], 
		"tints": [Color(1, 1, 1), Color(0.92, 1.02, 0.92), 
			Color(0.96, 1.0, 0.88)], 
	},
	# Batch 4 (27 Des 2026): 5 wilayah terakhir. Semua terbuka tanpa
	# jalan/air hazard di MAP_LAYOUTS; fitur tengah dari pattern
	# decor asli (tidal_rotunda/starfall_crater/ashen_crown/
	# abyssal_rift/celestial_sanctum), boss tengah (2640,760).
	# decor_trees = props kecil saja; props.tree wilayah ini adalah
	# landmark besar, tidak diulang sebagai hiasan.
	"sablemere": {
		"density": 0.46, "grid": 200.0, "max_decor": 118,
		"tree_min": 20.0, "tree_max": 40.0,
		"bush_w": 0.3, "rock_w": 0.18,
		"path_edge": Color(0.1, 0.32, 0.34),
		"path_fill": Color(0.3, 0.58, 0.55),
		"accents": [Color(0.45, 0.98, 0.92), Color(0.85, 0.95, 0.9)],
		"accent_count": 48, "marks": "tide", "curve_amp": 0.0,
		"decor_trees": ["sable168_kelp", "sable168_coral",
			"sable168_pillarstump", "sable168_anemone"],
		"extra_trees": [],
		"tints": [Color(1, 1, 1), Color(0.92, 1.02, 1.0),
			Color(0.96, 0.98, 0.94)],
	},
	"thalorion": {
		"density": 0.44, "grid": 202.0, "max_decor": 112,
		"tree_min": 20.0, "tree_max": 42.0,
		"bush_w": 0.24, "rock_w": 0.22,
		"path_edge": Color(0.3, 0.22, 0.48),
		"path_fill": Color(0.52, 0.4, 0.74),
		"accents": [Color(0.95, 0.8, 0.4), Color(0.72, 0.55, 1)],
		"accent_count": 46, "marks": "star", "curve_amp": 0.0,
		"decor_trees": ["thal175_violetcrystal",
			"thal175_orangecrystal", "thal175_shardpile",
			"thal175_ashmound"],
		"extra_trees": [],
		"tints": [Color(1, 1, 1), Color(0.96, 0.94, 1.04),
			Color(1.02, 0.98, 0.94)],
	},
	"vaelthrone": {
		"density": 0.44, "grid": 202.0, "max_decor": 112,
		"tree_min": 20.0, "tree_max": 42.0,
		"bush_w": 0.22, "rock_w": 0.24,
		"path_edge": Color(0.42, 0.22, 0.16),
		"path_fill": Color(0.64, 0.36, 0.22),
		"accents": [Color(1, 0.58, 0.22), Color(0.95, 0.8, 0.5)],
		"accent_count": 44, "marks": "ash", "curve_amp": 0.0,
		"decor_trees": ["vael176_embercrystal", "vael176_ashmound",
			"vael176_deadshrub", "vael176_spikes"],
		"extra_trees": [],
		"tints": [Color(1, 1, 1), Color(1.03, 0.97, 0.92),
			Color(0.95, 0.94, 0.96)],
	},
	"xalvorn": {
		"density": 0.44, "grid": 202.0, "max_decor": 112,
		"tree_min": 20.0, "tree_max": 42.0,
		"bush_w": 0.22, "rock_w": 0.24,
		"path_edge": Color(0.24, 0.2, 0.52),
		"path_fill": Color(0.38, 0.32, 0.74),
		"accents": [Color(0.45, 0.9, 1), Color(0.65, 0.55, 1)],
		"accent_count": 44, "marks": "void", "curve_amp": 0.0,
		"decor_trees": ["xal177_voidcrystal", "xal177_shards",
			"xal177_mound", "xal177_deadshrub"],
		"extra_trees": [],
		"tints": [Color(1, 1, 1), Color(0.94, 0.96, 1.05),
			Color(1.0, 0.98, 1.0)],
	},
	"eryndal": {
		"density": 0.42, "grid": 205.0, "max_decor": 108,
		"tree_min": 20.0, "tree_max": 42.0,
		"bush_w": 0.24, "rock_w": 0.18,
		"path_edge": Color(0.66, 0.54, 0.34),
		"path_fill": Color(0.8, 0.66, 0.4),
		"accents": [Color(1, 0.86, 0.45), Color(1, 0.96, 0.85)],
		"accent_count": 44, "marks": "dawn", "curve_amp": 0.0,
		"decor_trees": ["ery178_crystal", "ery178_cloudmound",
			"ery178_shrub", "ery178_shards"],
		"extra_trees": [],
		"tints": [Color(1, 1, 1), Color(1.02, 1.0, 0.94),
			Color(0.97, 0.98, 1.0)],
	},
}

func _region_theme(rd: Dictionary) -> Dictionary:
	var theme: Dictionary = REGION_THEME_DEFAULT.duplicate()
	var over: Dictionary = REGION_MAP_THEMES.get(str(rd.biome), {})
	for k in over:
		theme[k] = over[k]
	return theme
func _hash01(n: int) -> float:
	var x: = sin(float(n) * 127.1 + 311.7) * 43758.5453
	return x - floor(x)
func _seg_dist_w(pos: Vector2, a: Vector2, b: Vector2) -> float:
	var seg: = b - a
	if seg.length_squared() < 0.01:
		return pos.distance_to(a)
	var u: = clampf((pos - a).dot(seg) / seg.length_squared(), 0.0, 1.0)
	return pos.distance_to(a + seg * u)
func _paths_dist_w(pos: Vector2, layout: Dictionary) -> float:
	var best: = INF
	for path in layout.paths:
		for i in range(path.size() - 1):
			best = minf(best, _seg_dist_w(pos, path[i], path[i + 1]))
	for cr in layout.crossings:
		best = minf(best, _seg_dist_w(pos, cr[0], cr[1]))
	return best
func _hazard_clear_w(pos: Vector2, layout: Dictionary, margin: float) -> bool:
	for hz in layout.hazards:
		if str(hz.kind) == "ribbon":
			for i in range(hz.points.size() - 1):
				if _seg_dist_w(pos, hz.points[i], hz.points[i + 1]) < float(hz.half) + margin:
					return false
		elif str(hz.kind) == "ellipse":
			var rel: Vector2 = pos - hz.center
			var q: = pow(rel.x / (hz.radii.x + margin), 2.0) \
				+ pow(rel.y / (hz.radii.y + margin), 2.0)
			if q < 1.0:
				return false
		elif str(hz.kind) == "ring":
			if absf(pos.distance_to(hz.center) - float(hz.radius)) < float(hz.half) + margin:
				return false
	return true
func _curved_pts(pts: Array, amp: float, phase: float) -> Array:
	# Jalan agak berkelok: subdivisi + offset tegak lurus sinus,
	# meruncing ke nol di kedua ujung supaya sambungan tetap persis.
	if amp <= 0.0 or pts.size() < 2:
		return pts
	var total: = 0.0
	for i in range(pts.size() - 1):
		total += (pts[i + 1] as Vector2).distance_to(pts[i])
	if total < 240.0:
		return pts
	var out: Array = []
	var done: = 0.0
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg_len: = a.distance_to(b)
		var steps: = maxi(1, int(seg_len / 95.0))
		var perp: = Vector2(-(b - a).y, (b - a).x).normalized()
		for k in range(steps):
			var u: = float(k) / float(steps)
			var at: = (done + seg_len * u) / total
			var taper: = sin(PI * clampf(at, 0.0, 1.0))
			out.append(a.lerp(b, u) + perp * sin(at * total * 0.0038 + phase) * amp * taper)
		done += seg_len
	out.append(pts[pts.size() - 1])
	return out
func _dirt_path(pts: Array, theme: Dictionary, rd: Dictionary, 
		origin: Vector2, span: Vector2, curve_amp: = 30.0, 
		width_scale: = 1.0) -> void :
	var phase: = float(int((pts[0] as Vector2).x) % 628) * 0.01 \
		+ float(int((pts[0] as Vector2).y) % 628) * 0.017
	var pp: = PackedVector2Array()
	for pt in _curved_pts(pts, curve_amp, phase):
		pp.append(_pt(pt, origin, span))
	if pp.size() < 2:
		return
	var edge: Color = theme.path_edge if theme.path_edge != null \
		else Color(rd.path1).darkened(0.18)
	var fill: Color = theme.path_fill if theme.path_fill != null \
		else Color(rd.path2).lightened(0.22)
	var w_out: = 13.5 * zoom * width_scale
	var w_in: = 9.5 * zoom * width_scale
	draw_polyline(pp, edge, w_out, true)
	for p in pp:
		draw_circle(p, w_out / 2.0, edge)
	draw_polyline(pp, fill, w_in, true)
	for p in pp:
		draw_circle(p, w_in / 2.0, fill)
	# jejak roda/aus di tengah + kerikil tepi
	draw_polyline(pp, fill.darkened(0.13), 2.2 * zoom, true)
	for i in range(pp.size() - 1):
		var seg: = pp[i + 1] - pp[i]
		var steps: = int(seg.length() / (14.0 * zoom))
		for k in range(steps):
			var gp: = pp[i] + seg * (float(k) + 0.5) / maxf(float(steps), 1.0)
			var side: = Vector2(-seg.y, seg.x).normalized() \
				* (3.4 * zoom if k % 2 == 0 else -3.4 * zoom)
			draw_circle(gp + side, 1.25 * zoom, edge.lightened(0.12))
func _template_paths_draw(layout: Dictionary, rd: Dictionary, 
		theme: Dictionary, origin: Vector2, span: Vector2, 
		portal_positions: Array) -> void :
	for path in layout.paths:
		_dirt_path(path, theme, rd, origin, span,
			float(theme.get("curve_amp", 30.0)),
			float(theme.get("path_width", 1.0)))
	# jalan diteruskan melintasi sungai di bawah jembatan (lurus)
	for cr in layout.crossings:
		_dirt_path([cr[0], cr[1]], theme, rd, origin, span, 0.0)
	# jalan diteruskan sampai tiap portal
	for pp2 in portal_positions:
		var best_p: Vector2 = pp2
		var best_d: = INF
		for path in layout.paths:
			for i in range(path.size() - 1):
				var seg: Vector2 = path[i + 1] - path[i]
				var u: = clampf((pp2 - path[i]).dot(seg) \
					/ maxf(seg.length_squared(), 0.01), 0.0, 1.0)
				var cand: Vector2 = path[i] + seg * u
				var d: float = pp2.distance_to(cand)
				if d < best_d:
					best_d = d
					best_p = cand
		if best_d < 30.0 or best_d > 700.0:
			continue
		var crosses_hazard: = false
		for s in range(1, 12):
			var sp: Vector2 = pp2.lerp(best_p, float(s) / 12.0)
			if not _hazard_clear_w(sp, layout, -20.0) \
					and _paths_dist_w(sp, layout) > 120.0:
				crosses_hazard = true
				break
		if not crosses_hazard:
			_dirt_path([pp2, best_p], theme, rd, origin, span, 16.0)
func _template_elite_branch(layout: Dictionary, rd: Dictionary, 
		theme: Dictionary, origin: Vector2, span: Vector2) -> void :
	# Cabang jalan ke area Elite/Boss dari titik jalan terdekat.
	var boss: Vector2 = layout.boss
	var best_p: Vector2 = boss
	var best_d: = INF
	for path in layout.paths:
		for i in range(path.size() - 1):
			var seg: Vector2 = path[i + 1] - path[i]
			var u: = clampf((boss - path[i]).dot(seg) \
				/ maxf(seg.length_squared(), 0.01), 0.0, 1.0)
			var cand: Vector2 = path[i] + seg * u
			var d: float = boss.distance_to(cand)
			if d < best_d:
				best_d = d
				best_p = cand
	if best_d < 210.0 or best_d > 1100.0:
		return
	for s2 in range(1, 14):
		var sp: Vector2 = best_p.lerp(boss, float(s2) / 14.0)
		if not _hazard_clear_w(sp, layout, -30.0) \
				and _paths_dist_w(sp, layout) > 130.0:
			return
	var stop: Vector2 = boss + (best_p - boss).normalized() * 150.0
	_dirt_path([best_p, stop], theme, rd, origin, span, 22.0, 0.74)
	var bp: = _pt(boss, origin, span)
	draw_arc(bp, 31.0 * zoom, 0, TAU, 40, Color(1, 0.82, 0.35, 0.55), 2.0)
	draw_arc(bp, 36.0 * zoom, 0, TAU, 40, Color(1, 0.82, 0.35, 0.28), 1.4)
func _template_decor_draw(layout: Dictionary, rd: Dictionary, 
		theme: Dictionary, origin: Vector2, span: Vector2, 
		portal_positions: Array) -> void :
	var seed_i: int = int(layout.get("seed", 150)) * 7919 + tab * 104729
	var tree_pool: Array = theme.get("decor_trees",
		rd.props.tree).duplicate()
	for extra in theme.extra_trees:
		tree_pool.append(extra)
	var bush_pool: Array = rd.props.get("bush", [])
	var rock_pool: Array = rd.props.get("rock", [])
	var items: Array = []
	var lo: Vector2 = origin + Vector2(70, 70)
	var hi: Vector2 = origin + span - Vector2(70, 70)
	var grid: float = theme.grid
	var idx: = 0
	var gy: = lo.y
	while gy < hi.y:
		var gx: = lo.x
		while gx < hi.x:
			idx += 1
			var h1: = _hash01(seed_i + idx * 3)
			# kepadatan bergelombang: rumpun hutan + tanah lapang
			var wave: = 0.55 + 0.45 * sin(gx * 0.0016 + seed_i) \
				* cos(gy * 0.0013 - seed_i * 0.7)
			# declutter batch 4: kepadatan hiasan -35% semua template
			if h1 < float(theme.density) * 0.65 * wave:
				var pos: = Vector2(gx, gy) + Vector2(
					(_hash01(seed_i + idx * 5) - 0.5) * grid * 0.85, 
					(_hash01(seed_i + idx * 7) - 0.5) * grid * 0.85)
				var clear: bool = _paths_dist_w(pos, layout) > 165.0 \
					and _hazard_clear_w(pos, layout, 95.0) \
					and pos.distance_to(layout.boss) > 285.0
				if clear:
					for pp3 in portal_positions:
						if pos.distance_to(pp3) < 245.0:
							clear = false
							break
				if clear:
					var roll: = _hash01(seed_i + idx * 11)
					var kind: = "tree"
					if roll < float(theme.rock_w) and rock_pool.size() > 0:
						kind = "rock"
					elif roll < float(theme.rock_w) + float(theme.bush_w) \
							and bush_pool.size() > 0:
						kind = "bush"
					var pool: Array = tree_pool if kind == "tree" \
						else (bush_pool if kind == "bush" else rock_pool)
					var sz: float
					if kind == "tree":
						sz = lerpf(float(theme.tree_min), 
							float(theme.tree_max), 
							pow(_hash01(seed_i + idx * 13), 1.7))
					elif kind == "bush":
						sz = lerpf(float(theme.bush_min), 
							float(theme.bush_max), _hash01(seed_i + idx * 13))
					else:
						sz = lerpf(float(theme.rock_min), 
							float(theme.rock_max), _hash01(seed_i + idx * 13))
					var tints: Array = theme.tints
					items.append({"pos": pos, 
						"key": str(pool[int(_hash01(seed_i + idx * 17) \
							* pool.size()) % pool.size()]), 
						"size": sz, 
						"tint": tints[int(_hash01(seed_i + idx * 19) \
							* tints.size()) % tints.size()]})
			gx += grid
		gy += grid
	if items.size() > int(float(theme.max_decor) * 0.65):
		items.resize(int(float(theme.max_decor) * 0.65))
	# bunga/hiasan kecil tema di tanah lapang
	_template_marks_draw(layout, theme, origin, span, portal_positions, seed_i)
	var accents: Array = theme.accents
	if accents.size() > 0:
		for i in range(int(float(theme.accent_count) * 0.6)):
			var ap: = Vector2(
				lerpf(lo.x, hi.x, _hash01(seed_i + 5000 + i * 3)), 
				lerpf(lo.y, hi.y, _hash01(seed_i + 6000 + i * 3)))
			if _paths_dist_w(ap, layout) > 80.0 \
					and _hazard_clear_w(ap, layout, 30.0):
				var ac: Color = accents[i % accents.size()]
				draw_circle(_pt(ap, origin, span), 1.4 * zoom,
					Color(ac, 0.55))
	items.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	_dim_sprites = true
	_dim_scale = 0.85
	for it in items:
		_spr(it.key, _pt(it.pos, origin, span), it.size, it.tint)
	_dim_sprites = false

func _template_marks_draw(layout: Dictionary, theme: Dictionary, 
		origin: Vector2, span: Vector2, portal_positions: Array, 
		seed_i: int) -> void :
	# Hiasan khas biome di permukaan tanah (bukan cuma ganti warna):
	# dunes=gurun, mist=rawa, snow=salju, lava=retakan lava.
	var kind: = str(theme.get("marks", ""))
	if kind == "":
		return
	var lo: Vector2 = origin + Vector2(90, 90)
	var hi: Vector2 = origin + span - Vector2(90, 90)
	var sc: float = size.x / span.x * zoom
	for i in range(21):
		var pos: = Vector2(
			lerpf(lo.x, hi.x, _hash01(seed_i + 9100 + i * 3)), 
			lerpf(lo.y, hi.y, _hash01(seed_i + 9700 + i * 3)))
		if _paths_dist_w(pos, layout) < 150.0 \
				or not _hazard_clear_w(pos, layout, 60.0) \
				or pos.distance_to(layout.boss) < 300.0:
			continue
		var near_portal: = false
		for pp4 in portal_positions:
			if pos.distance_to(pp4) < 265.0:
				near_portal = true
				break
		if near_portal:
			continue
		var c: = _pt(pos, origin, span)
		var r: float = lerpf(80.0, 170.0, _hash01(seed_i + 10300 + i * 3)) * sc
		match kind:
			"dunes":
				draw_arc(c, r, PI * 1.08, PI * 1.92, 22, 
					Color(0.62, 0.47, 0.28, 0.403), 2.0)
				draw_arc(c + Vector2(0, 3.0), r * 0.72, PI * 1.12, 
					PI * 1.88, 20, Color(0.97, 0.86, 0.6, 0.496), 1.6)
			"snow":
				var ep: = PackedVector2Array()
				for k in range(20):
					var a: = TAU * float(k) / 20.0
					ep.append(c + Vector2(cos(a) * r, sin(a) * r * 0.42))
				draw_colored_polygon(ep, Color(0.97, 0.99, 1.0, 0.465))
				draw_arc(c, r * 0.8, PI * 1.1, PI * 1.9, 18, 
					Color(0.72, 0.85, 0.97, 0.496), 1.5)
			"mist":
				var ep2: = PackedVector2Array()
				for k in range(20):
					var a2: = TAU * float(k) / 20.0
					ep2.append(c + Vector2(cos(a2) * r * 1.25, 
						sin(a2) * r * 0.4))
				if i % 2 == 0:
					draw_colored_polygon(ep2, Color(0.78, 0.88, 0.82, 0.124))
				else:
					draw_colored_polygon(ep2, Color(0.1, 0.2, 0.18, 0.341))
					draw_arc(c, r * 0.7, PI * 1.15, PI * 1.85, 16, 
						Color(0.45, 0.7, 0.62, 0.434), 1.4)
			"lava":
				var pts: = PackedVector2Array()
				var cur: = c - Vector2(r, 0)
				pts.append(cur)
				for k in range(1, 5):
					cur += Vector2(r * 0.5, 
						(_hash01(seed_i + i * 31 + k) - 0.5) * r * 0.9)
					pts.append(cur)
				draw_polyline(pts, Color(0.08, 0.05, 0.04, 0.558), 3.4, true)
				draw_polyline(pts, Color(1, 0.42, 0.1, 0.589), 1.9, true)
				draw_polyline(pts, Color(1, 0.78, 0.3, 0.589), 0.9, true)
			"grass":
				# rumpun rumput savana kering
				for b in range(7):
					var bx: = c.x + (b - 3) * 3.4 * zoom
					var bh: = (7.0 + _hash01(seed_i + i * 41 + b) * 7.0) * zoom
					draw_line(Vector2(bx, c.y + 4.0 * zoom),
						Vector2(bx + (b - 3) * 1.6 * zoom, c.y + 4.0 * zoom - bh),
						Color(0.85, 0.7, 0.3, 0.558), 1.4)
			"fen":
				# genangan keruh + kunang-kunang hijau danau angker
				var ep3: = PackedVector2Array()
				for k in range(20):
					var a3: = TAU * float(k) / 20.0
					ep3.append(c + Vector2(cos(a3) * r * 1.15,
						sin(a3) * r * 0.38))
				draw_colored_polygon(ep3, Color(0.1, 0.28, 0.26, 0.372))
				for f in range(4):
					draw_circle(c + Vector2(
						(_hash01(seed_i + i * 53 + f) - 0.5) * r * 1.6,
						(_hash01(seed_i + i * 59 + f) - 0.5) * r * 0.5),
						1.6 * zoom, Color(0.7, 1, 0.78, 0.589))
			"spirit":
				# api roh ungu/cyan witchwood
				draw_circle(c, 3.2 * zoom, Color(0.62, 0.42, 1, 0.341))
				draw_circle(c, 1.7 * zoom, Color(0.55, 0.95, 1, 0.589))
				draw_circle(c + Vector2(6.0, -3.0) * zoom, 1.2 * zoom,
					Color(0.85, 0.65, 1, 0.558))
			"cloud":
				# gumpalan awan tidak seragam + kilat kecil
				draw_colored_polygon(_blob_map_pts(c,
					r * lerpf(1.0, 1.55, _hash01(seed_i + i * 67)),
					r * lerpf(0.3, 0.52, _hash01(seed_i + i * 71)),
					float(seed_i + i * 73) * 0.37, 0.42),
					Color(0.88, 0.9, 1.0, 0.248))
				draw_colored_polygon(_blob_map_pts(
					c + Vector2(r * 0.42, -r * 0.22), r * 0.62,
					r * 0.3, float(seed_i + i * 79) * 0.53, 0.46),
					Color(0.94, 0.95, 1.0, 0.211))
				if i % 3 == 0:
					draw_polyline(PackedVector2Array([
						c + Vector2(2, -6) * zoom, c + Vector2(-2, 0) * zoom,
						c + Vector2(2, 0) * zoom, c + Vector2(-2, 7) * zoom]),
						Color(0.55, 0.92, 1, 0.558), 1.5, true)
			"bones":
				# petak tanah tulang tidak seragam + lengkung iga beda ukuran
				draw_colored_polygon(_blob_map_pts(c,
					r * lerpf(0.95, 1.45, _hash01(seed_i + i * 83)),
					r * lerpf(0.34, 0.55, _hash01(seed_i + i * 89)),
					float(seed_i + i * 97) * 0.41, 0.4),
					Color(0.8, 0.78, 0.68, 0.211))
				for rib in range(3):
					var rr2: = r * lerpf(0.34, 0.72,
						_hash01(seed_i + i * 101 + rib * 7))
					draw_arc(c + Vector2((rib - 1) * r * 0.42,
						float(rib % 2) * 3.0), rr2,
						PI * 1.05, PI * 1.95, 18,
						Color(0.92, 0.9, 0.82, 0.558), 2.2)
			"thorn":
				# semak duri: garis menyilang + ujung merah
				for b in range(6):
					var a5: = _hash01(seed_i + i * 103 + b) * TAU
					var tip: = c + Vector2(cos(a5), sin(a5) * 0.55) \
						* r * lerpf(0.4, 0.75, _hash01(seed_i + i * 107 + b))
					draw_line(c, tip, Color(0.42, 0.34, 0.3, 0.558), 1.7, true)
					draw_circle(tip, 1.8 * zoom, Color(0.95, 0.4, 0.42, 0.589))
			"cath":
				# serpihan kaca patri + cahaya lilin
				for b in range(4):
					var gp: = c + Vector2(
						(_hash01(seed_i + i * 109 + b) - 0.5) * r * 1.5,
						(_hash01(seed_i + i * 113 + b) - 0.5) * r * 0.6)
					draw_colored_polygon(PackedVector2Array([
						gp, gp + Vector2(6, 2) * zoom,
						gp + Vector2(2, 7) * zoom]),
						[Color(0.72, 0.55, 1, 0.465),
						Color(0.95, 0.78, 0.4, 0.465),
						Color(0.45, 0.85, 1, 0.465),
						Color(0.95, 0.5, 0.6, 0.465)][b % 4])
				draw_circle(c, 2.4 * zoom, Color(1, 0.82, 0.45, 0.589))
			"bastion":
				# bekas hangus tidak seragam + bara
				draw_colored_polygon(_blob_map_pts(c, r * 0.95,
					r * 0.42, float(seed_i + i * 127) * 0.43, 0.44),
					Color(0.08, 0.06, 0.05, 0.310))
				for b in range(4):
					draw_circle(c + Vector2(
						(_hash01(seed_i + i * 131 + b) - 0.5) * r * 1.2,
						(_hash01(seed_i + i * 137 + b) - 0.5) * r * 0.5),
						1.7 * zoom, Color(1, 0.58, 0.22, 0.589))
			"noct":
				# bulan sabit + bintang istana malam
				draw_arc(c, 6.0 * zoom, PI * 0.35, PI * 1.65, 18,
					Color(0.9, 0.92, 1, 0.589), 2.2, true)
				draw_circle(c + Vector2(10, -5) * zoom, 1.6 * zoom,
					Color(0.4, 0.95, 0.85, 0.589))
				draw_circle(c + Vector2(-9, 4) * zoom, 1.3 * zoom,
					Color(0.85, 0.75, 1, 0.558))
			"morgath":
				# spora melayang + akar menjalar
				for b in range(5):
					draw_circle(c + Vector2(
						(_hash01(seed_i + i * 139 + b) - 0.5) * r * 1.5,
						(_hash01(seed_i + i * 149 + b) - 0.5) * r * 0.65),
						lerpf(1.2, 2.6, _hash01(seed_i + i * 151 + b)) * zoom,
						Color(0.55, 1, 0.6, 0.527))
				draw_arc(c, r * 0.55, PI * 0.15, PI * 0.95, 16,
					Color(0.24, 0.42, 0.22, 0.527), 2.0, true)
			"tide":
				# busa pasang + gelembung istana tenggelam
				draw_arc(c, r * 0.6, PI * 1.1, PI * 1.9, 16,
					Color(0.65, 0.98, 0.94, 0.5), 1.6)
				for b in range(3):
					draw_arc(c + Vector2((b - 1) * 7.0,
						-3.0 - b * 3.0) * zoom,
						(2.0 + b) * zoom, 0, TAU, 12,
						Color(0.85, 1, 0.98, 0.55), 1.1)
			"star":
				# kilau bintang kawah
				draw_line(c + Vector2(-6, 0) * zoom,
					c + Vector2(6, 0) * zoom,
					Color(0.95, 0.85, 0.5, 0.6), 1.4, true)
				draw_line(c + Vector2(0, -6) * zoom,
					c + Vector2(0, 6) * zoom,
					Color(0.85, 0.75, 1, 0.6), 1.4, true)
				draw_circle(c, 1.6 * zoom, Color(1, 0.95, 0.8, 0.7))
			"ash":
				# bara + kepulan abu mahkota
				for b in range(3):
					draw_circle(c + Vector2(
						(_hash01(seed_i + i * 157 + b) - 0.5) * r,
						(_hash01(seed_i + i * 163 + b) - 0.5) * r * 0.5),
						1.6 * zoom, Color(1, 0.58, 0.22, 0.6))
				draw_arc(c, r * 0.55, PI * 1.15, PI * 1.85, 14,
					Color(0.75, 0.68, 0.62, 0.45), 1.6)
			"void":
				# serpihan celah jurang
				draw_polyline(PackedVector2Array([
					c + Vector2(-3, -7) * zoom, c + Vector2(2, -1) * zoom,
					c + Vector2(-2, 3) * zoom, c + Vector2(3, 8) * zoom]),
					Color(0.55, 0.45, 1, 0.65), 1.6, true)
				draw_circle(c + Vector2(7, -4) * zoom, 1.4 * zoom,
					Color(0.45, 0.9, 1, 0.6))
			"dawn":
				# bulu/sinar fajar sanctum
				for b in range(3):
					var fa: = -0.7 + b * 0.7
					draw_line(c, c + Vector2(sin(fa), -cos(fa))
						* 8.0 * zoom, Color(1, 0.88, 0.5, 0.6),
						1.5, true)
				draw_circle(c, 1.7 * zoom, Color(1, 0.95, 0.8, 0.7))
## --- Denah per wilayah dari layout asli game (27 Des 2026) ---
## Kerangka trail salib+cincin memang sama di data game (Ashdune dan
## Cursed paths-nya identik persis); yang membedakan denah adalah
## fitur tengah, air, landmark, dan cluster asli tiap wilayah.
func _tw(tile: Vector2) -> Vector2:
	# tile layout 50x50 (TILE 56) -> koordinat dunia region
	return Vector2(1240, -650) + tile * 56.0
func _rect_center_w(r: Rect2i) -> Vector2:
	return _tw(Vector2(r.position) + Vector2(r.size) * 0.5)
func _ellipse_pts(center_w: Vector2, radii_w: Vector2,
		origin: Vector2, span: Vector2) -> PackedVector2Array:
	var pts: = PackedVector2Array()
	for i in range(40):
		var a: = TAU * float(i) / 40.0
		pts.append(_pt(center_w + Vector2(cos(a) * radii_w.x,
			sin(a) * radii_w.y), origin, span))
	return pts
func _blob_map_pts(c: Vector2, rx: float, ry: float,
		seed_v: float, wobble: = 0.34) -> PackedVector2Array:
	# Bentuk tanah/awan tidak seragam: jari-jari tiap sudut beda.
	var pts: = PackedVector2Array()
	for i in range(14):
		var a: = TAU * float(i) / 14.0
		var f: = 1.0 + wobble * sin(seed_v + float(i) * 2.39) \
			+ wobble * 0.55 * cos(seed_v * 1.7 + float(i) * 4.13)
		pts.append(c + Vector2(cos(a) * rx * f, sin(a) * ry * f))
	return pts
func _wobbly_world_pts(center_w: Vector2, radii_w: Vector2,
		origin: Vector2, span: Vector2, seed_v: float,
		wobble: = 0.17) -> PackedVector2Array:
	var pts: = PackedVector2Array()
	for i in range(36):
		var a: = TAU * float(i) / 36.0
		var f: = 1.0 + wobble * sin(seed_v + float(i) * 1.71) \
			+ wobble * 0.6 * cos(seed_v * 2.3 + float(i) * 3.97)
		pts.append(_pt(center_w + Vector2(cos(a) * radii_w.x * f,
			sin(a) * radii_w.y * f), origin, span))
	return pts
func _soft_rect_world_pts(rect_w: Rect2, origin: Vector2,
		span: Vector2, seed_v: float,
		grow: = 1.0) -> PackedVector2Array:
	# Persegi lembut (superellipse) bertepi sedikit bergelombang:
	# lantai istana terbaca persegi tapi tepinya bukan kotak panel.
	var pts: = PackedVector2Array()
	var c: Vector2 = rect_w.get_center()
	var r: Vector2 = rect_w.size * 0.5 * grow
	for i in range(48):
		var a: = TAU * float(i) / 48.0
		var ca: = cos(a)
		var sa: = sin(a)
		var f: = 1.0 + 0.02 * sin(seed_v + float(i) * 1.71)
		pts.append(_pt(c + Vector2(
			signf(ca) * pow(absf(ca), 0.45) * r.x * f,
			signf(sa) * pow(absf(sa), 0.45) * r.y * f),
			origin, span))
	return pts
func _cluster_landmarks(layout: Dictionary, origin: Vector2,
		span: Vector2, sprs: Array, names: Array,
		w: = 58.0, main_ci: int = 1) -> void :
	# 1 landmark utama penuh; sisanya kecil/redup, ikon ketuk tetap.
	# Cluster di titik boss dilewati supaya elite tidak tertutup.
	for ci in range(layout.clusters.size()):
		var cc: Vector2 = layout.clusters[ci]
		if cc.distance_to(layout.boss) < 60.0:
			continue
		var nm: String = str(names[ci % names.size()])
		var is_main: bool = ci == main_ci
		draw_colored_polygon(_blob_map_pts(_pt(cc, origin, span),
			w * 0.62, w * 0.34, 1.0 + ci * 1.31, 0.36),
			Color(0.92, 0.9, 0.82, 0.26 if is_main else 0.13))
		_dim_sprites = not is_main
		_dim_scale = 0.62
		_spr(str(sprs[ci % sprs.size()]), _pt(cc, origin, span),
			w + float(ci % 3) * 5.0)
		_dim_sprites = false
		_icon_mark(_pt(cc, origin, span), nm.substr(0, 1), nm,
			is_main)
func _denah_ground_draw(layout: Dictionary, rd: Dictionary,
		theme: Dictionary, origin: Vector2, span: Vector2) -> void :
	# Fitur tanah/air asli wilayah, digambar sebelum jalan+dekor.
	match str(rd.biome):
		"desert":
			# Oasis tengah: apron 8x8 tile + air 4x4 tile (data asli
			# kecil; apron+palem digambar penuh supaya terbaca besar).
			var oc: = _rect_center_w(AshduneLayoutWM.OASIS_APRON)
			draw_colored_polygon(_ellipse_pts(oc,
				Vector2(344, 300), origin, span),
				Color(0.62, 0.66, 0.38, 0.85))
			draw_colored_polygon(_ellipse_pts(oc,
				Vector2(276, 238), origin, span),
				Color(0.85, 0.76, 0.52, 0.95))
			draw_colored_polygon(_ellipse_pts(oc,
				Vector2(208, 180), origin, span),
				Color(0.1, 0.62, 0.72, 0.97))
			draw_colored_polygon(_ellipse_pts(oc,
				Vector2(148, 126), origin, span),
				Color(0.35, 0.85, 0.88, 0.97))
			var ocp: = _pt(oc, origin, span)
			for k in range(6):
				draw_arc(ocp + Vector2(sin(k * 2.1) * 15.0,
					cos(k * 1.6) * 10.0) * zoom, 4.5 * zoom,
					0.2, PI - 0.2, 10, Color(0.9, 1, 1, 0.8), 1.4)
			# Bukit pasir besar di kuadran luar cincin trail.
			for dune in [Vector2(6.5, 6.5), Vector2(43.5, 7.5),
					Vector2(6.5, 43.0), Vector2(43.5, 42.5),
					Vector2(25.0, 43.5)]:
				var dc: = _pt(_tw(dune), origin, span)
				for ring in range(3):
					var rr: = (34.0 - ring * 9.0) * zoom
					draw_arc(dc, rr, PI * 1.05, PI * 1.95, 24,
						Color(0.66, 0.5, 0.3, 0.75), 2.2)
					draw_arc(dc + Vector2(0, 3.0), rr * 0.8,
						PI * 1.1, PI * 1.9, 22,
						Color(0.98, 0.88, 0.62, 0.85), 1.7)
		"moors":
			# Hub altar tengah: apron 8x8 tile, altar 4x4 tile.
			var hc: = _rect_center_w(CursedLayoutWM.HUB_APRON)
			draw_colored_polygon(_ellipse_pts(hc,
				Vector2(272, 238), origin, span),
				Color(0.32, 0.34, 0.26, 0.92))
			draw_colored_polygon(_ellipse_pts(hc,
				Vector2(196, 170), origin, span),
				Color(0.42, 0.4, 0.32, 0.95))
			var hcp: = _pt(hc, origin, span)
			draw_arc(hcp, 34.0 * zoom, 0, TAU, 40,
				Color(0.55, 0.95, 0.6, 0.5), 2.0)
			draw_arc(hcp, 25.0 * zoom, 0, TAU, 36,
				Color(0.85, 0.9, 0.7, 0.45), 1.5)
			# Genangan lumpur di dataran rendah barat+selatan.
			for pool in [Vector2(6.0, 30.0), Vector2(8.5, 42.0),
					Vector2(17.0, 44.5), Vector2(44.0, 38.0),
					Vector2(33.0, 44.0), Vector2(5.5, 12.0)]:
				var pc: = _tw(pool)
				draw_colored_polygon(_ellipse_pts(pc,
					Vector2(150, 84), origin, span),
					Color(0.16, 0.26, 0.22, 0.8))
				draw_colored_polygon(_ellipse_pts(pc,
					Vector2(104, 54), origin, span),
					Color(0.3, 0.48, 0.42, 0.75))
			# Cabang jalur lumpur ke landmark asli (kapel, gua pohon
			# iblis, kuburan): trail game salib+cincin, cabang ini
			# ilustrasi peta menuju posisi landmark sebenarnya.
			for branch in [[Vector2(11, 25), Vector2(6.5, 35)],
					[Vector2(37, 12), Vector2(42, 7)],
					[Vector2(18, 11), Vector2(18, 8)],
					[Vector2(25, 37), Vector2(32.5, 32)]]:
				_dirt_path([_tw(branch[0]), _tw(branch[1])],
					theme, rd, origin, span, 26.0, 0.62)
		"frost":
			# Danau beku besar: ellipse hazard asli (pusat 2808,806
			# radii 560x336). Di game danau ini hazard pemblokir dan
			# trail cincin+lengan portal mengelilinginya, jadi jalan
			# tetap digambar tipis; es dibuat terbaca jelas.
			for hz in layout.hazards:
				if str(hz.kind) != "ellipse":
					continue
				var lc: Vector2 = hz.center
				var lr: Vector2 = hz.radii
				draw_colored_polygon(_ellipse_pts(lc,
					lr + Vector2(70, 52), origin, span),
					Color(0.72, 0.84, 0.94, 0.95))
				draw_colored_polygon(_ellipse_pts(lc, lr,
					origin, span), Color(0.55, 0.78, 0.94, 0.98))
				draw_colored_polygon(_ellipse_pts(lc,
					lr * 0.78, origin, span),
					Color(0.78, 0.9, 0.98, 0.98))
				draw_colored_polygon(_ellipse_pts(
					lc + Vector2(-90, -40), lr * 0.5,
					origin, span), Color(0.94, 0.98, 1.0, 0.9))
				# retakan es
				for k in range(7):
					var a0: = _pt(lc + Vector2(
						sin(k * 2.7) * lr.x * 0.55,
						cos(k * 1.9) * lr.y * 0.5), origin, span)
					var pts: = PackedVector2Array([a0])
					var cur: = a0
					for s in range(4):
						cur += Vector2(cos(k * 1.3 + s * 0.9),
							sin(k * 1.3 + s * 0.9)) * 13.0 * zoom
						pts.append(cur)
					draw_polyline(pts, Color(0.45, 0.68, 0.88, 0.8),
						1.4, true)
			# Tebing gunung di tepi utara+timur+barat.
			for cliff in [Vector2(4, 3.2), Vector2(12, 2.6),
					Vector2(20, 3.2), Vector2(30, 2.6),
					Vector2(45.5, 4), Vector2(46.5, 14),
					Vector2(46.5, 36), Vector2(3.5, 14),
					Vector2(3.5, 36), Vector2(10, 46.8),
					Vector2(40, 46.8)]:
				var cc: = _pt(_tw(cliff), origin, span)
				var cw: = 26.0 * zoom
				draw_colored_polygon(PackedVector2Array([
					cc + Vector2(-cw, cw * 0.55),
					cc + Vector2(-cw * 0.35, -cw * 0.7),
					cc + Vector2(cw * 0.3, -cw * 0.95),
					cc + Vector2(cw, cw * 0.55)]),
					Color(0.62, 0.72, 0.85, 0.95))
				draw_colored_polygon(PackedVector2Array([
					cc + Vector2(-cw * 0.35, -cw * 0.7),
					cc + Vector2(cw * 0.3, -cw * 0.95),
					cc + Vector2(cw * 0.55, -cw * 0.2),
					cc + Vector2(-cw * 0.05, -cw * 0.05)]),
					Color(0.96, 0.99, 1.0, 0.95))
		"volcano":
			# Kolam lava di luar cincin (sudut-sudut) + pulau tengah.
			for pool in [Vector2(6.5, 7.0), Vector2(43.5, 7.0),
					Vector2(6.5, 43.0), Vector2(43.5, 43.0)]:
				var pc2: = _tw(pool)
				draw_colored_polygon(_ellipse_pts(pc2,
					Vector2(190, 130), origin, span),
					Color(0.3, 0.12, 0.08, 0.95))
				draw_colored_polygon(_ellipse_pts(pc2,
					Vector2(142, 92), origin, span),
					Color(0.88, 0.36, 0.08, 0.97))
				draw_colored_polygon(_ellipse_pts(pc2,
					Vector2(88, 54), origin, span),
					Color(1.0, 0.66, 0.18, 0.97))
			# Gunung batu di sudut luar cincin lava.
			for mt in [Vector2(4.5, 4.5), Vector2(45.5, 4.5),
					Vector2(4.5, 45.5), Vector2(45.5, 45.5)]:
				var mc: = _pt(_tw(mt), origin, span)
				var mw: = 30.0 * zoom
				draw_colored_polygon(PackedVector2Array([
					mc + Vector2(-mw, mw * 0.6),
					mc + Vector2(-mw * 0.3, -mw * 0.85),
					mc + Vector2(mw * 0.35, -mw),
					mc + Vector2(mw, mw * 0.6)]),
					Color(0.34, 0.28, 0.3, 0.97))
				draw_colored_polygon(PackedVector2Array([
					mc + Vector2(-mw * 0.3, -mw * 0.85),
					mc + Vector2(mw * 0.35, -mw),
					mc + Vector2(mw * 0.5, -mw * 0.25),
					mc + Vector2(0, -mw * 0.1)]),
					Color(0.95, 0.45, 0.15, 0.9))
		"steppe":
			# Sungai barat + 3 jembatan dari hazard/crossings asli;
			# di sini petak savana kering + punggungan batu timur.
			for patch in [Vector2(21, 8), Vector2(38, 18),
					Vector2(22, 32), Vector2(40, 42), Vector2(7, 44)]:
				draw_colored_polygon(_ellipse_pts(_tw(patch),
					Vector2(330, 150), origin, span),
					Color(0.8, 0.68, 0.34, 0.5))
			for ridge in [Vector2(45.5, 10), Vector2(46, 30),
					Vector2(44.5, 45)]:
				_spr("steppe_ridge", _pt(_tw(ridge), origin, span), 54)
		"haunted":
			# Danau angker tengah: shore+water rect asli layout,
			# trail cincin berlampu mengelilinginya (bukan tanpa jalan).
			var sc: = _rect_center_w(GloomfenLayoutWM.LAKE_SHORE)
			draw_colored_polygon(_ellipse_pts(sc,
				Vector2(880, 560), origin, span),
				Color(0.3, 0.42, 0.36, 0.9))
			draw_colored_polygon(_ellipse_pts(sc,
				Vector2(760, 470), origin, span),
				Color(0.14, 0.34, 0.36, 0.97))
			draw_colored_polygon(_ellipse_pts(sc,
				Vector2(560, 330), origin, span),
				Color(0.22, 0.52, 0.52, 0.97))
			var scp: = _pt(sc, origin, span)
			for k in range(8):
				draw_arc(scp + Vector2(sin(k * 2.3) * 42.0,
					cos(k * 1.7) * 24.0) * zoom, 5.0 * zoom,
					0.2, PI - 0.2, 10, Color(0.75, 0.98, 0.88, 0.75), 1.4)
			# Lampu di posisi asli LAMPS sepanjang trail cincin.
			for lamp in GloomfenLayoutWM.LAMPS:
				var lp: = _pt(_tw(lamp), origin, span)
				draw_circle(lp, 4.6 * zoom, Color(0.75, 1, 0.8, 0.4))
				draw_circle(lp, 2.0 * zoom, Color(0.9, 1, 0.9, 0.95))
		"witchwood":
			# Hub lingkaran rune tengah (apron 8x8) + danau teal
			# tenggara (rect asli) + api roh posisi asli.
			var hc2: = _rect_center_w(WitchwoodLayoutWM.HUB_APRON)
			draw_colored_polygon(_ellipse_pts(hc2,
				Vector2(300, 262), origin, span),
				Color(0.36, 0.3, 0.44, 0.92))
			var hcp2: = _pt(hc2, origin, span)
			draw_arc(hcp2, 38.0 * zoom, 0, TAU, 44,
				Color(0.72, 0.5, 1, 0.85), 2.4)
			draw_arc(hcp2, 28.0 * zoom, 0, TAU, 40,
				Color(0.5, 0.92, 1, 0.7), 1.8)
			for k in range(8):
				var ra: = TAU * float(k) / 8.0
				draw_circle(hcp2 + Vector2(cos(ra), sin(ra)) * 33.0 * zoom,
					2.2 * zoom, Color(0.85, 0.7, 1, 0.95))
			var lc5: = _rect_center_w(WitchwoodLayoutWM.LAKE_SHORE)
			# Tepian alami bergelombang, bukan ellipse mulus.
			draw_colored_polygon(_wobbly_world_pts(lc5,
				Vector2(395, 355), origin, span, 3.1, 0.2),
				Color(0.3, 0.44, 0.4, 0.9))
			draw_colored_polygon(_wobbly_world_pts(lc5,
				Vector2(340, 300), origin, span, 5.7, 0.19),
				Color(0.62, 0.6, 0.42, 0.85))
			draw_colored_polygon(_wobbly_world_pts(lc5,
				Vector2(305, 266), origin, span, 8.3, 0.18),
				Color(0.16, 0.62, 0.62, 0.97))
			draw_colored_polygon(_wobbly_world_pts(
				lc5 + Vector2(-35, -25), Vector2(205, 172),
				origin, span, 11.9, 0.2),
				Color(0.4, 0.88, 0.85, 0.97))
			# Riak air + batu/reed di tepian.
			var lcp: = _pt(lc5, origin, span)
			for k in range(9):
				draw_arc(lcp + Vector2(sin(k * 2.4) * 30.0,
					cos(k * 1.8) * 19.0) * zoom,
					(4.0 + float(k % 3) * 2.0) * zoom,
					0.2, PI - 0.2, 10, Color(0.85, 1, 0.98, 0.8), 1.4)
			for k in range(14):
				var sa: = TAU * float(k) / 14.0 + 0.22
				var sp2: = _pt(lc5 + Vector2(cos(sa) * 345.0,
					sin(sa) * 302.0), origin, span)
				if k % 3 == 0:
					draw_circle(sp2, 2.6 * zoom,
						Color(0.55, 0.58, 0.52, 0.95))
				else:
					draw_line(sp2, sp2 + Vector2(sin(k * 3.1) * 2.0,
						-6.0) * zoom, Color(0.35, 0.62, 0.42, 0.95),
						1.5, true)
			for flame in WitchwoodLayoutWM.SPIRIT_FLAMES:
				var fp: = _pt(_tw(flame), origin, span)
				draw_circle(fp, 3.4 * zoom, Color(0.62, 0.42, 1, 0.5))
				draw_circle(fp, 1.7 * zoom, Color(0.6, 0.95, 1, 0.95))
		"storm":
			# Terbuka tanpa jalan/sungai (paths+hazards kosong di
			# data): lempeng reruntuhan + gumpalan awan bentuk bebas
			# beda ukuran di cluster asli, bukan bulatan berulang.
			for ci in range(layout.clusters.size()):
				var cl: Vector2 = layout.clusters[ci]
				draw_colored_polygon(_wobbly_world_pts(cl,
					Vector2(300.0 + float(ci % 3) * 85.0,
						135.0 + float(ci % 4) * 28.0),
					origin, span, 2.0 + ci * 1.37, 0.3),
					Color(0.42, 0.4, 0.62, 0.55))
				draw_colored_polygon(_wobbly_world_pts(
					cl + Vector2(float(ci % 3 - 1) * 90.0, 105),
					Vector2(360.0 + float(ci % 4) * 55.0,
						95.0 + float(ci % 3) * 26.0),
					origin, span, 6.0 + ci * 1.73, 0.38),
					Color(0.88, 0.9, 1.0, 0.35))
		"grave":
			# Kuburan tulang terbuka tanpa jalan/sungai: petak tanah
			# tulang bentuk bebas beda ukuran di cluster asli.
			for ci in range(layout.clusters.size()):
				var cl: Vector2 = layout.clusters[ci]
				draw_colored_polygon(_wobbly_world_pts(cl,
					Vector2(315.0 + float(ci % 4) * 62.0,
						145.0 + float(ci % 3) * 34.0),
					origin, span, 3.0 + ci * 1.53, 0.32),
					Color(0.62, 0.6, 0.52, 0.5))
				draw_colored_polygon(_wobbly_world_pts(
					cl + Vector2(float(ci % 3 - 1) * 70.0, 35),
					Vector2(210.0 + float(ci % 3) * 48.0,
						88.0 + float(ci % 4) * 20.0),
					origin, span, 8.0 + ci * 1.91, 0.36),
					Color(0.78, 0.76, 0.66, 0.45))
		"thorn":
			# Dataran duri terbuka tanpa jalan/air (data kosong):
			# petak tanah tinggi bentuk bebas di cluster asli.
			for ci in range(layout.clusters.size()):
				var cl: Vector2 = layout.clusters[ci]
				draw_colored_polygon(_wobbly_world_pts(cl,
					Vector2(320.0 + float(ci % 3) * 70.0,
						150.0 + float(ci % 4) * 30.0),
					origin, span, 4.0 + ci * 1.61, 0.34),
					Color(0.52, 0.44, 0.5, 0.5))
				draw_colored_polygon(_wobbly_world_pts(
					cl + Vector2(40, 45),
					Vector2(200.0 + float(ci % 4) * 42.0, 92),
					origin, span, 9.0 + ci * 2.03, 0.38),
					Color(0.5, 0.24, 0.28, 0.42))
		"cath":
			# Lantai katedral runtuh: lempeng batu bentuk bebas +
			# serpihan kaca patri di cluster asli, tanpa jalan/air.
			for ci in range(layout.clusters.size()):
				var cl: Vector2 = layout.clusters[ci]
				draw_colored_polygon(_wobbly_world_pts(cl,
					Vector2(330.0 + float(ci % 4) * 58.0,
						152.0 + float(ci % 3) * 32.0),
					origin, span, 5.0 + ci * 1.47, 0.3),
					Color(0.54, 0.48, 0.68, 0.5))
				draw_colored_polygon(_wobbly_world_pts(
					cl + Vector2(-35, 40),
					Vector2(205.0 + float(ci % 3) * 46.0, 90),
					origin, span, 10.0 + ci * 1.83, 0.36),
					Color(0.5, 0.36, 0.72, 0.4))
		"bastion":
			# Pelat besi + bekas hangus bentuk bebas di cluster asli.
			for ci in range(layout.clusters.size()):
				var cl: Vector2 = layout.clusters[ci]
				draw_colored_polygon(_wobbly_world_pts(cl,
					Vector2(335.0 + float(ci % 3) * 66.0,
						155.0 + float(ci % 4) * 28.0),
					origin, span, 6.0 + ci * 1.57, 0.32),
					Color(0.58, 0.5, 0.46, 0.5))
				draw_colored_polygon(_wobbly_world_pts(
					cl + Vector2(45, 42),
					Vector2(195.0 + float(ci % 4) * 44.0, 88),
					origin, span, 11.0 + ci * 1.97, 0.4),
					Color(0.62, 0.34, 0.18, 0.42))
		"noctharne":
			# Istana: 4 sayap (perpustakaan NW, ballroom NE, taman
			# SW, kript SE) + karpet prosesi dari data decor asli:
			# avenues vertikal + barat + timur, takhta di tengah.
			var wing_i: = 0
			for wing in [Rect2(1450, -520, 900, 1280),
					Rect2(2920, -520, 980, 1280),
					Rect2(1450, 1220, 900, 880),
					Rect2(2920, 820, 980, 1280)]:
				# Lantai istana marmer gelap halus: bidang tepi
				# bergelombang berlapis memudar (bukan kotak panel,
				# bukan pola catur), urat tipis kontras rendah,
				# trim emas tipis mengikuti tepinya.
				var wc: Vector2 = (wing as Rect2).get_center()
				var wradii: Vector2 = (wing as Rect2).size * 0.5
				for layer in range(3):
					var grow: = 1.0 + float(2 - layer) * 0.045
					draw_colored_polygon(_soft_rect_world_pts(wing,
						origin, span, 3.0 + wing_i * 2.17, grow),
						Color(0.23, 0.2, 0.38,
						0.34 + float(layer) * 0.24))
				# Urat marmer: lengkung tipis deterministik,
				# alpha rendah supaya tidak menyaingi landmark.
				for v in range(7):
					var vein: = PackedVector2Array()
					var vy: float = wing.position.y + wing.size.y \
						* (0.14 + 0.12 * float(v))
					for k in range(17):
						var u: = float(k) / 16.0
						vein.append(_pt(Vector2(
							wing.position.x + wing.size.x * u,
							vy + sin(u * 5.1 + float(v) * 1.93
							+ float(wing_i)) * 46.0
							+ cos(u * 11.7 + float(v)) * 16.0),
							origin, span))
					draw_polyline(vein,
						Color(0.78, 0.74, 0.92, 0.16), 1.0, true)
				# Trim emas mengikuti tepi bergelombang yang sama.
				var trim: = _soft_rect_world_pts(wing, origin,
					span, 3.0 + wing_i * 2.17, 0.985)
				trim.append(trim[0])
				draw_polyline(trim, Color(0.95, 0.78, 0.4, 0.55),
					1.6, true)
				wing_i += 1
			for av in [Rect2(2576, -560, 128, 2660),
					Rect2(1330, 1006, 1374, 128),
					Rect2(2576, 386, 1374, 128)]:
				var avr: = _wr(av, origin, span)
				draw_rect(avr, Color(0.45, 0.14, 0.3, 0.95))
				draw_rect(avr, Color(0.95, 0.78, 0.4, 0.9), false, 1.6)
			draw_colored_polygon(_wobbly_world_pts(
				Vector2(2640, 760), Vector2(430, 380),
				origin, span, 7.0, 0.14),
				Color(0.36, 0.28, 0.56, 0.8))
		"morgath":
			# Jantung pohon (2250,650) spiral akar hearttree_spiral,
			# kawah spora NE, tulang leviathan selatan, bekas luka
			# diagonal decor asli. Tanpa jalan/air di data.
			var scar: = PackedVector2Array()
			for k in range(13):
				var u: = float(k) / 12.0
				scar.append(_pt(Vector2(1480, 1980).lerp(
					Vector2(3860, -420), u)
					+ Vector2(sin(u * 19.0) * 45.0,
					cos(u * 15.0) * 35.0), origin, span))
			draw_polyline(scar, Color(0.1, 0.24, 0.12, 0.65), 5.0, true)
			draw_polyline(scar, Color(0.45, 0.98, 0.55, 0.4), 1.8, true)
			var spiral: = PackedVector2Array()
			for k in range(49):
				var u2: = float(k) / 48.0
				var sa2: = u2 * TAU * 2.6
				var sr: = lerpf(90.0, 620.0, u2)
				spiral.append(_pt(Vector2(2250, 650)
					+ Vector2(cos(sa2) * sr, sin(sa2) * sr * 0.72),
					origin, span))
			draw_polyline(spiral, Color(0.2, 0.42, 0.2, 0.85), 3.2, true)
			draw_polyline(spiral, Color(0.55, 0.95, 0.5, 0.5), 1.4, true)
			draw_colored_polygon(_wobbly_world_pts(
				Vector2(3400, -60), Vector2(430, 300),
				origin, span, 12.0, 0.24),
				Color(0.22, 0.46, 0.24, 0.55))
			draw_colored_polygon(_wobbly_world_pts(
				Vector2(3400, -60), Vector2(285, 195),
				origin, span, 15.0, 0.28),
				Color(0.42, 0.78, 0.36, 0.5))
			# Petak tulang digeser barat+diperkecil bersama
			# rusuknya supaya portal selatan+label utuh.
			draw_colored_polygon(_wobbly_world_pts(
				Vector2(2050, 1660), Vector2(330, 190),
				origin, span, 18.0, 0.3),
				Color(0.66, 0.64, 0.52, 0.34))

		"sablemere":
			# Rotunda pasang tengah + kanal bentuk S asli decor
			# (chan168) + kolam pasang pools168. Tanpa jalan/air
			# hazard di data; kanal ini fitur decor, bukan hazard.
			var chan: = _curved_world_pts([Vector2(1420, -560),
				Vector2(1960, -160), Vector2(2380, 260),
				Vector2(2760, 760), Vector2(3220, 1280),
				Vector2(3920, 1980)], origin, span, 330.0)
			draw_polyline(chan, Color(0.08, 0.42, 0.46, 0.75),
				17.0 * zoom, true)
			draw_polyline(chan, Color(0.2, 0.72, 0.7, 0.65),
				10.0 * zoom, true)
			draw_polyline(chan, Color(0.55, 0.98, 0.94, 0.5),
				3.0 * zoom, true)
			for pool in [Vector2(1800, 250), Vector2(3550, 1650),
					Vector2(3300, -260)]:
				draw_colored_polygon(_wobbly_world_pts(pool,
					Vector2(300, 170), origin, span, 4.0, 0.3),
					Color(0.16, 0.55, 0.55, 0.5))
			var rotc: = _pt(Vector2(2640, 760), origin, span)
			for rr3 in [52.0, 40.0, 28.0]:
				draw_arc(rotc, rr3 * zoom, 0, TAU, 44,
					Color(0.55, 0.98, 0.94, 0.45), 1.8)
		"thalorion":
			# Jejak hantaman diagonal scar175 + kawah craters175.
			var scar2: = _curved_world_pts([Vector2(1420, -560),
				Vector2(1960, -80), Vector2(2380, 340),
				Vector2(2760, 820), Vector2(3220, 1300),
				Vector2(3920, 1980)], origin, span, 280.0)
			draw_polyline(scar2, Color(0.16, 0.1, 0.3, 0.8),
				9.0 * zoom, true)
			draw_polyline(scar2, Color(0.72, 0.52, 1.0, 0.75),
				4.5 * zoom, true)
			for crater in [Vector2(1900, 100), Vector2(3500, 1500),
					Vector2(2050, 1650)]:
				draw_colored_polygon(_wobbly_world_pts(crater,
					Vector2(320, 185), origin, span, 7.0, 0.32),
					Color(0.3, 0.22, 0.48, 0.55))
				draw_arc(_pt(crater, origin, span), 26.0 * zoom,
					0, TAU, 36, Color(0.85, 0.7, 1, 0.5), 1.8)
			draw_arc(_pt(Vector2(2640, 760), origin, span),
				48.0 * zoom, 0, TAU, 44,
				Color(0.95, 0.8, 0.4, 0.5), 2.0)
		"vaelthrone":
			# Kipas abu selatan dari takhta tengah (strip vertikal
			# x=2640 dihindari decor) + kolam bara pools176.
			var fan: = PackedVector2Array([
				_pt(Vector2(2640, 760), origin, span),
				_pt(Vector2(1850, 1950), origin, span),
				_pt(Vector2(3430, 1950), origin, span)])
			draw_colored_polygon(fan, Color(0.62, 0.42, 0.34, 0.3))
			for ray in [Vector2(2050, 1900), Vector2(2350, 1980),
					Vector2(2930, 1980), Vector2(3230, 1900)]:
				draw_line(_pt(Vector2(2640, 820), origin, span),
					_pt(ray, origin, span),
					Color(0.95, 0.62, 0.34, 0.4), 2.0, true)
			for pool in [Vector2(3500, 100), Vector2(1900, 1500),
					Vector2(3500, 1650)]:
				draw_colored_polygon(_wobbly_world_pts(pool,
					Vector2(300, 170), origin, span, 9.0, 0.32),
					Color(0.72, 0.34, 0.16, 0.45))
			draw_arc(_pt(Vector2(2640, 760), origin, span),
				48.0 * zoom, 0, TAU, 44,
				Color(1, 0.72, 0.35, 0.5), 2.0)
		"xalvorn":
			# Celah vertikal x=2640 (strip dihindari decor) +
			# retakan bercabang + kolam hampa pools177.
			var rift: = PackedVector2Array()
			for k in range(13):
				var ry: = lerpf(-560.0, 1980.0, float(k) / 12.0)
				rift.append(_pt(Vector2(2640.0
					+ sin(float(k) * 2.4) * 55.0, ry),
					origin, span))
			draw_polyline(rift, Color(0.08, 0.05, 0.24, 0.85),
				10.0 * zoom, true)
			draw_polyline(rift, Color(0.5, 0.4, 1, 0.6),
				4.0 * zoom, true)
			for branch in [[Vector2(2640, 200), Vector2(1950, -80)],
					[Vector2(2640, 200), Vector2(3330, -80)],
					[Vector2(2640, 1150), Vector2(1980, 1480)],
					[Vector2(2640, 1150), Vector2(3300, 1480)]]:
				draw_line(_pt(branch[0], origin, span),
					_pt(branch[1], origin, span),
					Color(0.5, 0.42, 1, 0.45), 2.4, true)
			for pool in [Vector2(1900, 100), Vector2(3500, 100),
					Vector2(2050, 1650)]:
				draw_colored_polygon(_wobbly_world_pts(pool,
					Vector2(300, 170), origin, span, 11.0, 0.32),
					Color(0.3, 0.26, 0.62, 0.5))
		"eryndal":
			# Sayap fajar: 4 sinar diagonal asli decor (segmen
			# yang dihindari scatter) + cincin matahari tengah.
			for wing in [[Vector2(2640, 760), Vector2(1380, 90)],
					[Vector2(2640, 760), Vector2(3900, 90)],
					[Vector2(2520, 900), Vector2(1560, 1560)],
					[Vector2(2760, 900), Vector2(3720, 1560)]]:
				draw_line(_pt(wing[0], origin, span),
					_pt(wing[1], origin, span),
					Color(1, 0.86, 0.45, 0.42), 5.0 * zoom, true)
				draw_line(_pt(wing[0], origin, span),
					_pt(wing[1], origin, span),
					Color(1, 0.96, 0.8, 0.5), 2.0 * zoom, true)
			for pool in [Vector2(1900, 100), Vector2(3500, 100),
					Vector2(2050, 1650)]:
				draw_colored_polygon(_wobbly_world_pts(pool,
					Vector2(300, 170), origin, span, 13.0, 0.3),
					Color(0.85, 0.74, 0.48, 0.42))
			var sunc: = _pt(Vector2(2640, 760), origin, span)
			draw_arc(sunc, 50.0 * zoom, 0, TAU, 46,
				Color(1, 0.86, 0.45, 0.65), 2.4)
			draw_arc(sunc, 38.0 * zoom, 0, TAU, 42,
				Color(1, 0.96, 0.8, 0.5), 1.8)
func _denah_landmarks_draw(layout: Dictionary, rd: Dictionary,
		origin: Vector2, span: Vector2) -> void :
	# Landmark di posisi rect asli *_layout.gd, ikon ketuk-untuk-nama.
	# Declutter: semua sekunder kecil/redup; 1 utama per wilayah
	# digambar penuh (_dim_sprites dimatikan sesaat di titik itu).
	_dim_sprites = true
	_dim_scale = 0.62
	match str(rd.biome):
		"verdant":
			# Landmark utama: pohon besar di clearing asli
			# (3000,300); hiasan lain sudah dikurangi+diredupkan.
			_dim_sprites = false
			_spr("big_tree", _pt(Vector2(3000, 300), origin, span), 64)
			_dim_sprites = true
			_icon_mark(_pt(Vector2(3000, 300), origin, span),
				"G", "Great Tree")
		"desert":
			for palm in AshduneLayoutWM.OASIS_PALMS:
				_spr("env_desert_palm",
					_pt(_tw(palm), origin, span), 36)
			_icon_mark(_pt(_rect_center_w(
				AshduneLayoutWM.OASIS_APRON), origin, span),
				"O", "Oasis")
			# Reruntuhan utara (cluster ruins_north) + batu utara.
			var ruins: Rect2i = AshduneLayoutWM.CLUSTERS[0].rect
			var rc: = _rect_center_w(ruins)
			_spr("ashdune_ruin_arch", _pt(rc, origin, span), 58)
			_spr("ashdune_ruin_wall",
				_pt(rc + Vector2(-230, 60), origin, span), 44)
			_spr("ashdune_ruin_stairs",
				_pt(rc + Vector2(230, 70), origin, span), 40)
			_spr("env_desert_pillar",
				_pt(rc + Vector2(-330, -40), origin, span), 34)
			_spr("env_desert_pillar",
				_pt(rc + Vector2(330, -40), origin, span), 34)
			_icon_mark(_pt(rc, origin, span), "R", "Ruins")
			var rocks: Rect2i = AshduneLayoutWM.CLUSTERS[1].rect
			var kc: = _rect_center_w(rocks)
			for off in [Vector2(-180, 0), Vector2(0, -50),
					Vector2(180, 10)]:
				_spr("env_desert_rock",
					_pt(kc + off, origin, span), 36)
			_spr("ashdune_cliff",
				_pt(_tw(Vector2(3.5, 3.5)), origin, span), 54)
			_spr("ashdune_cliff",
				_pt(_tw(Vector2(46.5, 3.5)), origin, span), 54)
		"moors":
			var altar: = _rect_center_w(CursedLayoutWM.HUB_ALTAR)
			_dim_sprites = false
			_spr("moor_cursed_altar", _pt(altar, origin, span), 62)
			_dim_sprites = true
			_icon_mark(_pt(altar, origin, span), "A", "Cursed Altar")
			# Landmark asli: [id, sprite, rect tile].
			var lm_spr: = {
				"graveyard_giant": "env_moor_tombs",
				"gargoyle_statue": "moor_gargoyle",
				"ruined_chapel": "moor_ruined_chapel",
				"sword_pyre": "moor_chaintree",
				"fallen_knight": "moor_fallen",
				"sword_pyre_east": "moor_chaintree",
				"demon_tree_lair": "moor_cave",
			}
			var lm_name: = {
				"graveyard_giant": "Graveyard",
				"gargoyle_statue": "Gargoyle",
				"ruined_chapel": "Ruined Chapel",
				"sword_pyre": "Sword Pyre",
				"fallen_knight": "Fallen Knight",
				"sword_pyre_east": "Sword Pyre",
				"demon_tree_lair": "Demon Tree Lair",
			}
			for lm in CursedLayoutWM.LANDMARKS:
				var lid: = str(lm[0])
				if not lm_spr.has(lid):
					continue
				var lc2: = _rect_center_w(lm[2])
				var w: = 66.0 if lid == "demon_tree_lair" \
					else (54.0 if lid == "graveyard_giant" else 42.0)
				if lid == "demon_tree_lair":
					draw_colored_polygon(_ellipse_pts(lc2,
						Vector2(344, 300), origin, span),
						Color(0.1, 0.16, 0.12, 0.55))
					_spr("moor_chaintree",
						_pt(lc2 + Vector2(-190, -60), origin, span), 52)
					_spr("env_moor_tree",
						_pt(lc2 + Vector2(200, 40), origin, span), 46)
				if lid == "graveyard_giant":
					for off in [Vector2(-220, 30), Vector2(220, 20),
							Vector2(0, -90)]:
						_spr("env_moor_tombs",
							_pt(lc2 + off, origin, span), 38)
				_spr(str(lm_spr[lid]), _pt(lc2, origin, span), w)
				_icon_mark(_pt(lc2, origin, span),
					str(lm_name[lid]).substr(0, 1), str(lm_name[lid]))
			# Kuburan utara (cluster graveyard_north).
			var gy: Rect2i = CursedLayoutWM.CLUSTERS[0].rect
			var gc: = _rect_center_w(gy)
			for off in [Vector2(-200, 0), Vector2(0, -40),
					Vector2(200, 10)]:
				_spr("env_moor_tombs", _pt(gc + off, origin, span), 36)
		"frost":
			var lm_spr2: = {
				"ice_obelisk": "frost_ice_obelisk",
				"yeti_cave": "frost_yeti_cave",
				"golem_ruins": "frost_golem_ruins",
			}
			var lm_name2: = {
				"ice_obelisk": "Ice Obelisk",
				"yeti_cave": "Yeti Cave",
				"golem_ruins": "Golem Ruins",
			}
			for lm in FrostLayoutWM.LANDMARKS:
				var lid2: = str(lm[0])
				var lc3: = _rect_center_w(lm[2])
				_dim_sprites = lid2 != "ice_obelisk"
				_spr(str(lm_spr2[lid2]), _pt(lc3, origin, span), 56)
				_dim_sprites = true
				_icon_mark(_pt(lc3, origin, span),
					str(lm_name2[lid2]).substr(0, 1),
					str(lm_name2[lid2]))
			# Rumpun pinus NW + pohon beku SW (cluster asli).
			for ci in range(FrostLayoutWM.CLUSTERS.size()):
				var cl: Rect2i = FrostLayoutWM.CLUSTERS[ci].rect
				var cc2: = _rect_center_w(cl)
				var spr: = "env_frost_pine" if ci == 0 \
					else "env_frost_deadtree"
				for off in [Vector2(-260, -60), Vector2(-90, 40),
						Vector2(90, -50), Vector2(260, 30),
						Vector2(0, -110)]:
					_spr(spr, _pt(cc2 + off, origin, span), 40)
		"volcano":
			# Pilar asli mengapit 4 jembatan cincin lava.
			for pil in EmberLayoutWM.PILLARS:
				_spr("env_volcano_pillar",
					_pt(_tw(pil), origin, span), 26)
			var lm_spr3: = {
				"dragon_roost": "ember_dragon_roost",
				"obsidian_forge": "ember_obsidian_forge",
			}
			var lm_name3: = {
				"dragon_roost": "Dragon Roost",
				"obsidian_forge": "Obsidian Forge",
			}
			for lm in EmberLayoutWM.LANDMARKS:
				var lid3: = str(lm[0])
				var lc4: = _rect_center_w(lm[2])
				_dim_sprites = lid3 != "dragon_roost"
				_spr(str(lm_spr3[lid3]), _pt(lc4, origin, span),
					62 if lid3 == "dragon_roost" else 50)
				_dim_sprites = true
				_icon_mark(_pt(lc4, origin, span),
					str(lm_name3[lid3]).substr(0, 1),
					str(lm_name3[lid3]))
			# Ladang kristal barat+timur (cluster asli) + kolam lava.
			for ci in range(EmberLayoutWM.CLUSTERS.size()):
				var cl2: Rect2i = EmberLayoutWM.CLUSTERS[ci].rect
				var cc3: = _rect_center_w(cl2)
				for off in [Vector2(-200, 0), Vector2(-70, -40),
						Vector2(70, 30), Vector2(200, -20)]:
					_spr("env_volcano_crystal",
						_pt(cc3 + off, origin, span), 36)
			for pool in [Vector2(6.5, 7.0), Vector2(43.5, 7.0),
					Vector2(6.5, 43.0), Vector2(43.5, 43.0)]:
				_spr("ember_lava_pool_a",
					_pt(_tw(pool), origin, span), 52)
		"steppe":
			# Landmark rect asli wyvern layout.
			var lm_spr4: = {
				"arch_ruin": "steppe_ridge",
				"stone_circle": "steppe_stone_circle",
				"goblin_camp": "steppe_goblin_camp",
				"golem_statue": "env_steppe_rock",
				"wyvern_nest": "steppe_wyvern_nest",
				"monster_den": "steppe_dead_tree",
				"dragon_skeleton": "steppe_bone_pile",
			}
			var lm_name4: = {
				"arch_ruin": "Arch Ruin",
				"stone_circle": "Stone Circle",
				"goblin_camp": "Goblin Camp",
				"golem_statue": "Golem Statue",
				"wyvern_nest": "Wyvern Nest",
				"monster_den": "Monster Den",
				"dragon_skeleton": "Dragon Skeleton",
			}
			for lm in WyvernLayoutWM.LANDMARKS:
				var lid4: = str(lm[0])
				var lc6: = _rect_center_w(lm[2])
				var w4: = 64.0 if lid4 == "dragon_skeleton" \
					else (56.0 if lid4 in ["monster_den", "wyvern_nest"] else 46.0)
				_dim_sprites = lid4 != "dragon_skeleton"
				_spr(str(lm_spr4[lid4]), _pt(lc6, origin, span), w4)
				_dim_sprites = true
				_icon_mark(_pt(lc6, origin, span),
					str(lm_name4[lid4]).substr(0, 1), str(lm_name4[lid4]))
			# Rumpun akasia selatan + ladang tulang (cluster asli).
			for ci in range(WyvernLayoutWM.CLUSTERS.size()):
				var cl3: Rect2i = WyvernLayoutWM.CLUSTERS[ci].rect
				var cc4: = _rect_center_w(cl3)
				var spr4: = "env_steppe_tree" if ci == 0 \
					else "steppe_bone_pile"
				for off in [Vector2(-320, 0), Vector2(-110, -40),
						Vector2(110, 30), Vector2(320, -20)]:
					_spr(spr4, _pt(cc4 + off, origin, span), 38)
		"haunted":
			var lm_spr5: = {
				"crypt_mausoleum": "fen_crypt_mausoleum",
				"hag_hut": "fen_hag_hut",
			}
			var lm_name5: = {
				"crypt_mausoleum": "Crypt Mausoleum",
				"hag_hut": "Hag Hut",
			}
			for lm in GloomfenLayoutWM.LANDMARKS:
				var lid5: = str(lm[0])
				var lc7: = _rect_center_w(lm[2])
				_dim_sprites = lid5 != "crypt_mausoleum"
				_spr(str(lm_spr5[lid5]), _pt(lc7, origin, span), 58)
				_dim_sprites = true
				_icon_mark(_pt(lc7, origin, span),
					str(lm_name5[lid5]).substr(0, 1), str(lm_name5[lid5]))
			# Rumpun jamur barat+timur (cluster asli) + dermaga kayu
			# di tepi selatan danau dekat trail.
			for ci in range(GloomfenLayoutWM.CLUSTERS.size()):
				var cl4: Rect2i = GloomfenLayoutWM.CLUSTERS[ci].rect
				var cc5: = _rect_center_w(cl4)
				for off in [Vector2(-90, 0), Vector2(0, -40),
						Vector2(90, 10)]:
					_spr("fen_toadstool_big",
						_pt(cc5 + off, origin, span), 40)
			_spr("fen_wooden_pier",
				_pt(_tw(Vector2(25, 33.5)), origin, span), 48)
			_icon_mark(_pt(_tw(Vector2(25, 33.5)), origin, span),
				"P", "Wooden Pier")
		"witchwood":
			var lm_spr6: = {
				"gargoyle_statue": "env_witch_rock",
				"signpost_crossroads": "env_witch_stump",
				"ritual_circle": "env_witch_mushroom2",
				"ruined_wall": "env_witch_rock",
				"leshen_totem": "wood_leshen_totem",
				"witch_cottage": "wood_witch_cottage",
			}
			var lm_name6: = {
				"gargoyle_statue": "Gargoyle",
				"signpost_crossroads": "Crossroads",
				"ritual_circle": "Ritual Circle",
				"ruined_wall": "Ruined Wall",
				"leshen_totem": "Leshen Totem",
				"witch_cottage": "Witch Cottage",
			}
			for lm in WitchwoodLayoutWM.LANDMARKS:
				var lid6: = str(lm[0])
				var lc8: = _rect_center_w(lm[2])
				if lid6 == "ritual_circle":
					var rcp: = _pt(lc8, origin, span)
					draw_arc(rcp, 30.0 * zoom, 0, TAU, 40,
						Color(0.72, 0.5, 1, 0.85), 2.2)
					draw_arc(rcp, 21.0 * zoom, 0, TAU, 36,
						Color(0.5, 0.92, 1, 0.7), 1.6)
				var w6: = 62.0 if lid6 == "witch_cottage" \
					else (52.0 if lid6 == "leshen_totem" else 44.0)
				_dim_sprites = lid6 != "witch_cottage"
				_spr(str(lm_spr6[lid6]), _pt(lc8, origin, span), w6)
				_dim_sprites = true
				_icon_mark(_pt(lc8, origin, span),
					str(lm_name6[lid6]).substr(0, 1), str(lm_name6[lid6]))
			# Rumpun jamur bercahaya dalam (cluster asli).
			for ci in range(WitchwoodLayoutWM.CLUSTERS.size()):
				var cl5: Rect2i = WitchwoodLayoutWM.CLUSTERS[ci].rect
				var cc6: = _rect_center_w(cl5)
				for off in [Vector2(-170, 0), Vector2(0, -50),
						Vector2(170, 20)]:
					_spr("env_witch_mushroom",
						_pt(cc6 + off, origin, span), 38)
		"storm":
			# Landmark dari cluster asli MAP_LAYOUTS (tanpa file
			# layout): pulau langit, gerbang, orrery, patung.
			var sky_spr: = ["sky_island_1", "sky_arch_1",
				"sky_island_2", "sky_orrery_1", "sky_statue_1",
				"sky_island_3"]
			var sky_name: = ["Sky Island", "Sky Arch", "Sky Island",
				"Orrery", "Sky Statue", "Sky Island"]
			for ci in range(layout.clusters.size()):
				var cc7: Vector2 = layout.clusters[ci]
				if cc7.distance_to(layout.boss) < 60.0:
					continue
				_dim_sprites = ci != 3
				_spr(sky_spr[ci % sky_spr.size()],
					_pt(cc7, origin, span), 62)
				_dim_sprites = true
				_icon_mark(_pt(cc7, origin, span),
					sky_name[ci % sky_name.size()].substr(0, 1),
					sky_name[ci % sky_name.size()], ci == 3)
		"grave":
			# Landmark dari cluster asli: lengkung iga, tengkorak,
			# makam naga di posisi cluster MAP_LAYOUTS.
			var grave_spr: = ["env_grave_ribarch", "env_grave_skull",
				"env_grave_tomb", "env_grave_ribarch",
				"env_grave_pillar", "env_grave_skull"]
			var grave_name: = ["Rib Arch", "Dragon Skull",
				"Dragon Tomb", "Rib Arch", "Bone Pillar",
				"Dragon Skull"]
			for ci in range(layout.clusters.size()):
				var cc8: Vector2 = layout.clusters[ci]
				if cc8.distance_to(layout.boss) < 60.0:
					continue
				_dim_sprites = ci != 2
				_spr(grave_spr[ci % grave_spr.size()],
					_pt(cc8, origin, span), 60)
				_dim_sprites = true
				_icon_mark(_pt(cc8, origin, span),
					grave_name[ci % grave_name.size()].substr(0, 1),
					grave_name[ci % grave_name.size()], ci == 2)
		"thorn":
			_cluster_landmarks(layout, origin, span,
				["env_thorn_tower", "env_thorn_tree",
				"env_thorn_statue", "env_thorn_monolith",
				"env_thorn_pine", "env_thorn_banner"],
				["Thorn Tower", "Thorn Tree", "Thorn Statue",
				"Monolith", "Thorn Pine", "Thorn Banner"], 60)
		"cath":
			_cluster_landmarks(layout, origin, span,
				["env_cath_tower", "env_cath_arch",
				"env_cath_window", "env_cath_statue",
				"env_cath_altar", "env_cath_column"],
				["Cathedral Tower", "Cathedral Arch",
				"Stained Window", "Cathedral Statue",
				"Cathedral Altar", "Broken Column"], 60)
		"bastion":
			_cluster_landmarks(layout, origin, span,
				["env_bast_gate", "env_bast_tower",
				"env_bast_statue", "env_bast_deadpine",
				"env_bast_catapult", "env_bast_banner"],
				["Bastion Gate", "Bastion Tower",
				"Bastion Statue", "Dead Pine",
				"Catapult", "War Banner"], 60)
		"noctharne":
			# Posisi landmark decor asli: takhta tengah, ratu/griffin,
			# perpustakaan NW, ballroom NE, air mancur taman SW,
			# sarkofagus kript SE.
			var noct_i: = 0
			for lm in [["noct166_throne", Vector2(2640, 690), 66, "Throne"],
					["noct166_queen", Vector2(2180, 560), 48, "Queen"],
					["noct166_griffin", Vector2(3100, 560), 50, "Griffin"],
					["noct166_bookshelf", Vector2(1950, -280), 52, "Library"],
					["noct166_banquet", Vector2(3420, -40), 58, "Ballroom"],
					["noct166_fountain", Vector2(1950, 1650), 58, "Fountain"],
					["noct166_sarcophagus", Vector2(3450, 1250), 52, "Crypt"],
					["noct166_moongate", Vector2(1700, 1070), 52, "Moon Gate"]]:
				_dim_sprites = noct_i != 0
				_spr(str(lm[0]), _pt(lm[1], origin, span), float(lm[2]))
				_dim_sprites = true
				_icon_mark(_pt(lm[1], origin, span),
					str(lm[3]).substr(0, 1), str(lm[3]), noct_i == 0)
				noct_i += 1
		"morgath":
			# Posisi decor asli: jantung pohon, altar akar, kawah
			# spora NE, rusuk leviathan selatan, berhala NW.
			var morg_i: = 0
			for lm in [["morg167_hearttree", Vector2(2250, 650), 86, "Heart Tree"],
					["morg167_rootaltar", Vector2(2250, 1010), 52, "Root Altar"],
					["morg167_crater", Vector2(3400, -60), 64, "Spore Crater"],
					# Rusuk digeser barat (asli 2550,1580) + dikecilkan
					# di peta saja: portal selatan+label terlihat utuh.
					["morg167_ribcage", Vector2(2050, 1620), 56, "Leviathan Ribs"],
					["morg167_idol", Vector2(1760, -480), 50, "Blight Idol"],
					["morg167_rootarch", Vector2(3510, 800), 56, "Root Arch"],
					["morg167_sporecap", Vector2(3310, -340), 52, "Sporecap"]]:
				_dim_sprites = morg_i != 0
				_spr(str(lm[0]), _pt(lm[1], origin, span), float(lm[2]))
				_dim_sprites = true
				_icon_mark(_pt(lm[1], origin, span),
					str(lm[3]).substr(0, 1), str(lm[3]), morg_i == 0)
				morg_i += 1

		"sablemere", "thalorion", "vaelthrone", "xalvorn", "eryndal":
			# Landmark posisi decor asli; pertama = utama penuh di
			# tengah (2640,700), sisanya kecil/redup, ikon tetap.
			var lm4: Array = []
			match str(rd.biome):
				"sablemere":
					lm4 = [["sable168_shellthrone", Vector2(2640, 700), 96, "Shell Throne"],
						["sable168_queenstatue", Vector2(2380, 230), 52, "Queen Statue"],
						["sable168_shipwreck", Vector2(1900, 1580), 58, "Shipwreck"],
						["sable168_sarcophagus", Vector2(3480, 1580), 54, "Sarcophagus"],
						["sable168_tidebell", Vector2(3820, 1320), 52, "Tide Bell"],
						["sable168_seahorsefountain", Vector2(1880, 300), 52, "Seahorse Fountain"]]
				"thalorion":
					lm4 = [["thal175_starcore", Vector2(2640, 700), 96, "Star Core"],
						["thal175_kingstatue", Vector2(2320, 260), 52, "King Statue"],
						["thal175_observatory", Vector2(3500, 1550), 58, "Observatory"],
						["thal175_dragonbones", Vector2(1950, 1650), 58, "Dragon Bones"],
						["thal175_bigcrystal", Vector2(3500, -240), 54, "Great Crystal"],
						["thal175_meteor", Vector2(1800, -280), 54, "Meteor"]]
				"vaelthrone":
					lm4 = [["vael176_crownthrone", Vector2(2640, 700), 96, "Crown Throne"],
						["vael176_emperor", Vector2(2320, 260), 52, "Emperor Statue"],
						["vael176_mausoleum", Vector2(1800, -280), 58, "Mausoleum"],
						["vael176_forge", Vector2(3500, -240), 58, "Ashen Forge"],
						["vael176_gallows", Vector2(1950, 1650), 54, "Gallows"],
						["vael176_vault", Vector2(3500, 1550), 58, "Vault"]]
				"xalvorn":
					lm4 = [["xal177_riftmaw", Vector2(2640, 700), 96, "Rift Maw"],
						["xal177_archon", Vector2(2320, 260), 52, "Archon Statue"],
						["xal177_crystalspire", Vector2(1800, -280), 58, "Crystal Spire"],
						["xal177_shrine", Vector2(3500, -240), 58, "Void Shrine"],
						["xal177_bonearch", Vector2(1950, 1650), 54, "Bone Arch"],
						["xal177_floatingisle", Vector2(3500, 1550), 58, "Floating Isle"]]
				"eryndal":
					lm4 = [["ery178_sunthrone", Vector2(2640, 700), 96, "Sun Throne"],
						["ery178_seraph", Vector2(2320, 260), 52, "Seraph Statue"],
						["ery178_observatory", Vector2(1800, -280), 58, "Observatory"],
						["ery178_harpshrine", Vector2(3500, -240), 58, "Harp Shrine"],
						["ery178_wingarch", Vector2(1950, 1650), 54, "Wing Arch"],
						["ery178_floatingisle", Vector2(3500, 1550), 58, "Floating Isle"]]
			var lm4_i: = 0
			for lm in lm4:
				_dim_sprites = lm4_i != 0
				_spr(str(lm[0]), _pt(lm[1], origin, span), float(lm[2]))
				_dim_sprites = true
				_icon_mark(_pt(lm[1], origin, span),
					str(lm[3]).substr(0, 1), str(lm[3]), lm4_i == 0)
				lm4_i += 1
	_dim_sprites = false
func _layout_draw(layout: Dictionary, rd: Dictionary, 
		origin: Vector2, span: Vector2, wmul: float) -> void :
	# jalan tanah: tepi gelap, isi tanah, kerikil di tengah
	for path in layout.paths:
		var pp: = PackedVector2Array()
		for pt in path:
			pp.append(_pt(pt, origin, span))
		draw_polyline(pp, Color(rd.path1, 0.95), 10.0 * wmul / 2.6 * zoom + 4.0, true)
		draw_polyline(pp, Color(rd.path2, 0.95), 6.5 * wmul / 2.6 * zoom + 2.0, true)
		for i in range(pp.size() - 1):
			var seg: = pp[i + 1] - pp[i]
			var steps: = int(seg.length() / 13.0)
			for k in range(steps):
				var gp: = pp[i] + seg * (float(k) + 0.5) / maxf(float(steps), 1.0)
				gp += Vector2(sin(i * 7.0 + k * 2.3) * 2.4, cos(i * 5.0 + k * 1.9) * 2.0)
				draw_circle(gp, 1.3, Color(rd.path1).darkened(0.18))
	_hazards_draw(layout, rd, origin, span)
func _hazards_draw(layout: Dictionary, rd: Dictionary, origin: Vector2, span: Vector2) -> void :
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
			var rw: float = maxf(7.0, float(hz.half) * 2.0 / span.x * size.x) * zoom
			draw_polyline(rp, Color(rd.stream[0], 0.95), rw + 7.0, true)
			draw_polyline(rp, Color(hz_col, 0.97), rw, true)
			draw_polyline(rp, Color(rd.stream[2], 0.9), rw * 0.55, true)
			for i in range(rp.size() - 1):
				var seg2: = rp[i + 1] - rp[i]
				var steps2: = int(seg2.length() / 16.0)
				for k in range(steps2):
					var wp: = rp[i] + seg2 * (float(k) + 0.5) / maxf(float(steps2), 1.0)
					draw_arc(wp, 3.2, 0.2, PI - 0.2, 8, Color(hz_hi, 0.8), 1.2)
		elif str(hz.kind) == "ellipse":
			var ep: = PackedVector2Array()
			var ep2: = PackedVector2Array()
			for i in range(36):
				var a: = TAU * float(i) / 36.0
				ep.append(_pt(hz.center + Vector2(cos(a) * hz.radii.x, 
					sin(a) * hz.radii.y), origin, span))
				ep2.append(_pt(hz.center + Vector2(cos(a) * hz.radii.x * 0.72, 
					sin(a) * hz.radii.y * 0.72), origin, span))
			draw_colored_polygon(ep, Color(rd.stream[0], 0.95))
			draw_colored_polygon(ep2, Color(hz_col, 0.95))
			draw_polyline(ep2 + PackedVector2Array([ep2[0]]), 
				Color(hz_hi, 0.85), 1.6, true)
			for i in range(7):
				var lp: = _pt(hz.center + Vector2(sin(i * 2.4) * hz.radii.x * 0.5, 
					cos(i * 1.7) * hz.radii.y * 0.45), origin, span)
				draw_arc(lp, 3.4, 0.2, PI - 0.2, 8, Color(hz_hi, 0.75), 1.2)
		elif str(hz.kind) == "ring":
			var cp: = _pt(hz.center, origin, span)
			var rr: float = float(hz.radius) / span.x * size.x * zoom
			var rw2: float = maxf(7.0, float(hz.half) * 2.0 / span.x * size.x) * zoom
			draw_arc(cp, rr, 0, TAU, 48, Color(rd.stream[0], 0.95), rw2 + 7.0, true)
			draw_arc(cp, rr, 0, TAU, 48, Color(hz_col, 0.97), rw2, true)
			draw_arc(cp, rr, 0, TAU, 48, Color(hz_hi, 0.9), 1.8, true)
func _bridges_draw(layout: Dictionary, rd: Dictionary, origin: Vector2, span: Vector2) -> void :
	# jembatan sprite di titik penyeberangan sungai
	for cr in layout.crossings:
		var a2: = _pt(cr[0], origin, span)
		var b2: = _pt(cr[1], origin, span)
		var mid: = (a2 + b2) / 2.0
		var blen: = maxf(a2.distance_to(b2) * 1.25, 30.0)
		var bt: Texture2D = tex.get("bridge_stone" if str(rd.biome) in ["volcano", "frost", "storm"] else "bridge_wood")
		if bt:
			draw_set_transform(mid, (b2 - a2).angle(), Vector2.ONE)
			var bh: = blen * float(bt.get_height()) / float(bt.get_width())
			draw_texture_rect(bt, Rect2(Vector2(-blen / 2, -bh / 2), Vector2(blen, bh)), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_line(a2, b2, Color(0.72, 0.55, 0.34, 0.95), 8.0, true)

func _draw() -> void :
	icon_hits.clear()
	if tab < 0:
		_avoid_reserved = false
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
		draw_circle(plaza_c, 56.0 * zoom, Color(0.62, 0.55, 0.42))
		draw_circle(plaza_c, 50.0 * zoom, Color(0.85, 0.8, 0.68))
		draw_arc(plaza_c, 50.0 * zoom, 0, TAU, 48, Color(0.95, 0.78, 0.4), 2.2)
		draw_arc(plaza_c, 30.0 * zoom, 0, TAU, 40, Color(0.7, 0.62, 0.46), 1.6)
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
				_pt(hp + Vector2(0, -62), origin, span), 30)
			hi += 1

		_spr("pond", _pt(Vector2(1602, 442), origin, span), 58)
		_spr("city_griffin", plaza_c + Vector2(0, -8.0 * zoom), 112)
		_icon_mark(plaza_c, "G", "Griffin Plaza")
		_spr("big_tree", _pt(main_ref.LANDMARK_TREE_POS + Vector2(0, -110), 
			origin, span), 52)
		for tp2 in [Vector2(1180, 320), Vector2(1760, 640), Vector2(-420, 1400), Vector2(240, 1780), Vector2(1560, 1560), Vector2(-500, 420)]:
			_spr("tree", _pt(tp2, origin, span), 32)
		var en_map: bool = main_ref != null and main_ref.language == "en"
		for b in [[Vector2(336, 246), "city_itemshop", "Mira - Shop", "$"], 
				[Vector2(964, 246), "city_guild", "Guild", "G"], 
				[Vector2(1238, 1142), "city_blacksmith", "Gareth - Forge", "F"], 
				[Vector2(338, 1478), "city_bakery", "Oswald - Bakery", "B"], 
				[Vector2(962, 1478), "city_chapel", "Aldous - Chapel", "C"], 
				[Vector2(426, 1926), "city_markethall", "Cassian - Market", "M"], 
				[Vector2(-190, 638), "city_questhall", "Lala - Quests", "!"]]:
			var bp: = _pt(b[0] + Vector2(0, -62), origin, span)
			_spr(b[1], bp, 62)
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
		var irregular: bool = str(rd.biome) in ["storm", "grave",
			"thorn", "cath", "bastion", "noctharne", "morgath",
			"sablemere", "thalorion", "vaelthrone", "xalvorn",
			"eryndal"]
		# declutter: petak tanah 46->29, alpha lebih redup
		for i in range(29):
			var px: = 1300.0 + fmod(i * 173.0, 2680.0)
			var py: = -600.0 + fmod(i * 239.0, 2720.0)
			if irregular:
				# Bentuk tanah/awan bebas, bukan bulatan berulang.
				draw_colored_polygon(_blob_map_pts(
					_pt(Vector2(px, py), origin2, span2),
					lerpf(15.0, 34.0, _hash01(i * 7 + tab * 131)),
					lerpf(7.0, 16.0, _hash01(i * 11 + tab * 137)),
					float(i * 13 + tab * 139) * 0.37, 0.42),
					Color(rd.patch1 if i % 3 else rd.patch2, 0.36))
			else:
				draw_circle(_pt(Vector2(px, py), origin2, span2), 22.0, 
					Color(rd.patch1 if i % 3 else rd.patch2, 0.36))
		# tekstur tanah: rumput/bintik, bukan warna polos
		var no_grass: bool = str(rd.biome) in REGION_TEMPLATE_ENABLED \
			and not bool(rd.get("grass_visible", true))
		for i in range(150):
			var gx: = fmod(i * 61.7, size.x)
			var gy: = fmod(i * 83.3, size.y)
			if i % 4 == 0 or no_grass:
				draw_circle(Vector2(gx, gy), 1.3, Color(rd.patch2, 0.55))
			else:
				draw_line(Vector2(gx, gy), Vector2(gx + 1.2, gy - 3.2), 
					Color(rd.grass, 0.6), 1.0)


		var layout: Dictionary = main_ref._layout_for(tab)
		var portal_positions: Array = []
		for rp0 in main_ref._region_portals(tab):
			portal_positions.append(rp0.pos)
		var use_template: bool = str(rd.biome) in REGION_TEMPLATE_ENABLED
		var theme: Dictionary = _region_theme(rd)
		if use_template:
			_hazards_draw(layout, rd, origin2, span2)
			_denah_ground_draw(layout, rd, theme, origin2, span2)
			_template_paths_draw(layout, rd, theme, origin2, span2, portal_positions)
			_template_elite_branch(layout, rd, theme, origin2, span2)
			_template_decor_draw(layout, rd, theme, origin2, span2, portal_positions)
			_denah_landmarks_draw(layout, rd, origin2, span2)
		else:
			_layout_draw(layout, rd, origin2, span2, 2.6)

			var tree_props: Array = rd.props.tree
			var bush_props: Array = rd.props.get("bush", [])
			var rock_props: Array = rd.props.get("rock", [])
			for ci in range(layout.clusters.size()):
				for k in range(13):
					var tp: Vector2 = layout.clusters[ci] + Vector2(
						sin(ci * 19.0 + k * 2.39) * (80.0 + (k % 5) * 54.0), 
						cos(ci * 13.0 + k * 1.71) * (62.0 + (k % 4) * 50.0))
					if tp.distance_to(layout.boss) < 220.0:
						continue
					_spr(str(tree_props[(ci * 13 + k) % tree_props.size()]), 
						_pt(tp, origin2, span2), 24.0 + float((ci + k) % 4) * 4.5, 
						Color(1, 1, 1, 0.96))
				for k in range(5):
					var bp2: Vector2 = layout.clusters[ci] + Vector2(
						sin(ci * 11.0 + k * 3.1) * 300.0, cos(ci * 7.0 + k * 2.2) * 240.0)
					if bp2.distance_to(layout.boss) < 200.0:
						continue
					var pool: Array = bush_props if k % 2 == 0 else rock_props
					if pool.size() > 0:
						_spr(str(pool[(ci + k) % pool.size()]), 
							_pt(bp2, origin2, span2), 17.0, Color(1, 1, 1, 0.94))
		_bridges_draw(layout, rd, origin2, span2)
		# Tujuan portal persis aturan game (_region_portal_dest_idx):
		# timur/utara -> wilayah berikutnya, barat/selatan -> sebelumnya,
		# ujung rantai -> Emberfall.
		var prev_nm: String = "Emberfall" if tab == 0 else main_ref._region_name(tab - 1)
		var next_nm: String = "Emberfall" if tab >= main_ref.REGIONS.size() - 1 else main_ref._region_name(tab + 1)
		if use_template:
			prev_nm = "Emberfall" if tab == 0 else short_name(tab - 1)
			next_nm = "Emberfall" if tab >= main_ref.REGIONS.size() - 1 else short_name(tab + 1)
		var rp_w151: = {}
		for rp151 in main_ref._region_portals(tab):
			rp_w151[str(rp151.side)] = rp151.pos
		_avoid_reserved = use_template
		# Rect label portal dihitung dulu (untuk label elite);
		# gambarnya sesudah sprite elite supaya tidak tertutup
		# (portal selatan Morgath dekat elite Vesskar).
		_label_rects = [
			_portal_label_rect(_pt(rp_w151.west, origin2, span2),
				prev_nm, -26, 34, use_template),
			_portal_label_rect(_pt(rp_w151.east, origin2, span2),
				next_nm, -26, -34, use_template),
			_portal_label_rect(_pt(rp_w151.north, origin2, span2),
				next_nm, 30, 0.0, use_template),
			_portal_label_rect(_pt(rp_w151.south, origin2, span2),
				prev_nm, -26, 0.0, use_template)]
		var dot_count: int = int(theme.monster_dots) if use_template else 42
		var dot_r: float = 2.3 if use_template else 3.6
		for i5 in range(dot_count):
			var cl: Vector2 = layout.clusters[i5 % layout.clusters.size()]
			var mp: = cl + Vector2(sin(i5 * 2.71) * 260.0, 
				cos(i5 * 1.93) * 210.0)
			if use_template and (mp.distance_to(layout.boss) < 260.0 \
					or _paths_dist_w(mp, layout) < 90.0):
				continue
			var mpc: = _pt(mp, origin2, span2)
			if use_template:
				var dr: = 3.6
				draw_colored_polygon(PackedVector2Array([
					mpc + Vector2(0, -dr - 1.2), mpc + Vector2(dr + 1.2, 0), 
					mpc + Vector2(0, dr + 1.2), mpc + Vector2(-dr - 1.2, 0)]), 
					Color(0.22, 0.03, 0.03, 0.92))
				draw_colored_polygon(PackedVector2Array([
					mpc + Vector2(0, -dr), mpc + Vector2(dr, 0), 
					mpc + Vector2(0, dr), mpc + Vector2(-dr, 0)]), 
					Color(1, 0.3, 0.24, 0.97))
				draw_circle(mpc, 1.1, Color(1, 0.92, 0.85))
			else:
				draw_circle(mpc, dot_r + 0.9, Color(0.25, 0.05, 0.05, 0.85))
				draw_circle(mpc, dot_r, Color(1, 0.38, 0.32, 0.95))
		var boss_p: = _pt(layout.boss, origin2, span2)
		draw_circle(boss_p, 24.0, Color(1, 0.82, 0.25, 0.3))
		_spr("mon_%s_down_walk0" % str(rd.boss_tex), boss_p, 62, Color.WHITE)
		var boss_lbl: = ("ELITE %s" if bool(rd.get("elite", false)) else "BOSS %s") % rd.boss_name
		var blw: = clampf(float(boss_lbl.length()) * 7.6 + 18.0, 90.0, 190.0)
		var blc: = Vector2(clampf(boss_p.x, blw / 2 + 2.0, size.x - blw / 2 - 2.0),
			clampf(boss_p.y + 42.0, 12.0, size.y - 12.0))
		if use_template:
			# Label ELITE tidak boleh menimpa judul/legenda/label
			# portal: coba kandidat posisi, ambil yang bebas
			# (fallback tumpang tindih terkecil).
			var reserved: Array = [Rect2(4, 4, 204, 23),
				Rect2(4, size.y - 24.0, 196, 20)]
			reserved.append_array(_label_rects)
			var best_blc: = blc
			var best_over: = INF
			# Label ELITE di bawah landmark lebih dulu; kandidat
			# lain hanya fallback bila bertimpa judul/portal.
			for off in [Vector2(0, 42), Vector2(0, 62),
					Vector2(-95, 42), Vector2(95, 42),
					Vector2(-95, 0), Vector2(95, 0),
					Vector2(-130, 52), Vector2(130, 52),
					Vector2(0, -42), Vector2(-95, -42),
					Vector2(95, -42), Vector2(0, -62)]:
				var cand: = Vector2(
					clampf(boss_p.x + off.x, blw / 2 + 2.0,
						size.x - blw / 2 - 2.0),
					clampf(boss_p.y + off.y, 12.0, size.y - 12.0))
				var cr: = Rect2(cand - Vector2(blw / 2, 10),
					Vector2(blw, 20))
				var over: = 0.0
				for rr4 in reserved:
					var inter: Rect2 = cr.intersection(rr4)
					if inter.size.x > 0.0 and inter.size.y > 0.0:
						over += inter.size.x * inter.size.y
				if over < best_over:
					best_over = over
					best_blc = cand
				if over <= 0.0:
					break
			blc = best_blc
		_pill(blc, blw, 20.0, Color(0.1, 0.05, 0.02, 0.88))
		_txt(boss_lbl, blc + Vector2( - blw / 2, 5), 12, Color(1, 0.9, 0.45), blw)
		_portal_mark(_pt(rp_w151.west, origin2, span2), prev_nm, -26, 34, use_template)
		_portal_mark(_pt(rp_w151.east, origin2, span2), next_nm, -26, -34, use_template)
		_portal_mark(_pt(rp_w151.north, origin2, span2), next_nm, 30, 0.0, use_template)
		_portal_mark(_pt(rp_w151.south, origin2, span2), prev_nm, -26, 0.0, use_template)
		if use_template:
			# Judul ringkas pojok kiri-atas + legenda pojok kiri-bawah:
			# portal utara/selatan di tengah tidak tertimpa.
			var head2: = "%s LV%d-%d %s" % [short_name(tab), 
				int(rd.lv[0]), int(rd.lv[1]), main_ref._region_element(tab)]
			var hw2: = clampf(float(head2.length()) * 6.6 + 18.0, 110.0, 196.0)
			_pill(Vector2(hw2 / 2 + 4.0, 15), hw2, 21.0, Color(0.04, 0.08, 0.18, 0.88))
			_txt(head2, Vector2(4, 19.5), 12, Color(1, 0.94, 0.78), hw2, HORIZONTAL_ALIGNMENT_CENTER)
			var ly: = size.y - 14.0
			_pill(Vector2(99, ly), 190.0, 19.0, Color(0.04, 0.08, 0.18, 0.85))
			var dc: = Vector2(16, ly)
			draw_colored_polygon(PackedVector2Array([
				dc + Vector2(0, -4.6), dc + Vector2(4.6, 0), 
				dc + Vector2(0, 4.6), dc + Vector2(-4.6, 0)]), 
				Color(1, 0.3, 0.24))
			_txt("monster", Vector2(24, ly + 3.5), 10, Color(1, 0.96, 0.88), 52, HORIZONTAL_ALIGNMENT_LEFT)
			draw_arc(Vector2(84, ly), 5.0, 0, TAU, 20, Color(1, 0.82, 0.35), 1.8)
			_txt("elite", Vector2(92, ly + 3.5), 10, Color(1, 0.96, 0.88), 34, HORIZONTAL_ALIGNMENT_LEFT)
			draw_arc(Vector2(134, ly), 5.0, 0, TAU, 20, Color(0.65, 0.95, 1), 1.8)
			_txt("portal", Vector2(142, ly + 3.5), 10, Color(1, 0.96, 0.88), 44, HORIZONTAL_ALIGNMENT_LEFT)
		else:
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
	scroll_box.size = Vector2(196, 334)
	scroll_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MenuScreen.fix_scroll(scroll_box)
	main_ref.ui_root27.add_child(scroll_box)
	ui_items.append(scroll_box)
	var card_list: = VBoxContainer.new()
	card_list.add_theme_constant_override("separation", 6)
	scroll_box.add_child(card_list)
	for i in range(main_ref.REGIONS.size() + 1):
		var col: = Color(0.13, 0.42, 0.25, 0.98) if i == 0 else Color(main_ref.REGIONS[i - 1].color).darkened(0.34)
		var tb= main_ref._btn("", Vector2.ZERO, Vector2(182, 48), col, ui)
		tb.custom_minimum_size = Vector2(182, 48)
		tb.clip_text = true
		tb.size = Vector2(182, 48)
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
		tlab.size = Vector2(178, 46)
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
	position = Vector2(218, 44)
	size = Vector2(416, 336)
	main_ref.ui_root27.add_child(self)
	ui_items.append(self)

	var detail= main_ref._panel(Vector2(642, 44), Vector2(184, 282), ui)
	detail.add_theme_stylebox_override("panel", 
		main_ref._fantasy_frame29(Vector2(184, 282), Color.WHITE))
	ui_items.append(detail)
	var detail_title= main_ref._label("DETAIL", Vector2(672, 50), 15, Color(1, 0.88, 0.62), ui)
	detail_title.size = Vector2(124, 20)
	detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_items.append(detail_title)
	var drule: = ColorRect.new()
	drule.position = Vector2(654, 73)
	drule.size = Vector2(160, 2)
	drule.color = Color(0.85, 0.68, 0.36, 0.8)
	main_ref.ui_root27.add_child(drule)
	ui_items.append(drule)
	# DETAIL bisa di-scroll: teks panjang tidak terpotong "...".
	detail_scroll = ScrollContainer.new()
	detail_scroll.position = Vector2(650, 79)
	detail_scroll.size = Vector2(168, 214)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	MenuScreen.fix_scroll(detail_scroll)
	main_ref.ui_root27.add_child(detail_scroll)
	ui_items.append(detail_scroll)
	info_label = Label.new()
	info_label.custom_minimum_size = Vector2(150, 0)
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.clip_text = false
	info_label.add_theme_font_size_override("font_size", 10)
	info_label.add_theme_color_override("font_color",
		Color(0.96, 0.93, 0.86))
	info_label.add_theme_constant_override("line_spacing", 0)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_scroll.add_child(info_label)

	prog_label = main_ref._label("", Vector2(650, 294), 10, Color(1, 0.88, 0.62), ui)
	prog_label.size = Vector2(168, 16)
	ui_items.append(prog_label)
	var prog_bg: = ColorRect.new()
	prog_bg.position = Vector2(650, 311)
	prog_bg.size = Vector2(168, 9)
	prog_bg.color = Color(0.35, 0.27, 0.16, 0.9)
	main_ref.ui_root27.add_child(prog_bg)
	ui_items.append(prog_bg)
	prog_fg = ColorRect.new()
	prog_fg.position = Vector2(651, 312)
	prog_fg.size = Vector2(10, 7)
	prog_fg.color = Color(0.3, 0.72, 0.38)
	main_ref.ui_root27.add_child(prog_fg)
	ui_items.append(prog_fg)
	travel_btn = main_ref._btn("TRAVEL", Vector2(642, 334), Vector2(88, 44), 
		Color(0.15, 0.5, 0.28, 0.98), ui)
	travel_btn.add_theme_font_size_override("font_size", 15)
	travel_btn.pressed.connect(travel)
	ui_items.append(travel_btn)
	var close= main_ref._btn("CLOSE", Vector2(738, 334), Vector2(88, 44), 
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
				main_ref._tr("Kamu di sini", "You are here") if main_ref.zone == "town"
				else main_ref._tr("Terbuka", "Open")]
		else:
			var rd: Dictionary = main_ref.REGIONS[i - 1]
			var here: = "" if main_ref.zone == "forest" and main_ref.region_idx == i - 1 else ""
			var kind: = "Elite" if bool(rd.get("elite", false)) else "Boss"
			tlab2.text = "%s%s  LV%d-%d\n%s - %s %s" % [short_name(i - 1), here, 
				int(rd.lv[0]), int(rd.lv[1]), 
				main_ref._tr("Terbuka", "Open"), kind, 
				str(rd.boss_name).replace("Elder Leshen", "Leshen").replace("Emperor Vaelthrone", "Vaelthrone").replace("King Thalorion", "Thalorion").replace("Queen Sableth", "Sableth").replace("Archon Xalvorn", "Xalvorn").replace("Seraphon Eryndal", "Eryndal")]
		b.custom_minimum_size = Vector2(182, 48)
		b.size = Vector2(182, 48)
	if scroll_box and idx + 1 < tab_btns.size():
		scroll_box.ensure_control_visible(tab_btns[idx + 1])
	if detail_scroll:
		detail_scroll.set_deferred("scroll_vertical", 0)
	if travel_btn:
		travel_btn.text = main_ref._tr("PERGI", "TRAVEL")
	var pct= main_ref._exploration_pct()
	if prog_label:
		prog_label.text = main_ref._tr("Eksplorasi: %d%%", "Exploration: %d%%") % pct
	if prog_fg:
		prog_fg.size.x = maxf(2.0, 166.0 * float(pct) / 100.0)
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
			main_ref._tr("! TERBUKA - sangat berbahaya!", "! OPEN - very dangerous!") if danger2 else ""]
