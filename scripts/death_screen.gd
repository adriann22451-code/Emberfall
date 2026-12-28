extends CanvasLayer
## DeathScreen — tampilan mati Emberfall (keputusan Zico 28 Des
## 13.11 WIB). Hanya tampilan: tujuan respawn dan penalti mati
## tetap logika lama di main.gd (HP/MP penuh di kota, dungeon/
## boss/arena keluar, siege respawn gerbang, tanpa penalti).
## Font Cinzel assets/title/Cinzel.ttf (OFL) — biner baru, sebelum
## rilis resmi upload manual ke assets_override/title/ seperti
## art/logo/font title; tanpa itu fallback font bawaan.

signal revive_pressed

const FONT_PATH := "res://assets/title/Cinzel.ttf"
const BTN_FONT_PATH := "res://assets/title/Nunito-Bold.ttf"
const GOLD := Color(0.98, 0.8, 0.42)
const CREAM := Color(0.97, 0.93, 0.84)

var _root: Control
var _dim: ColorRect
var _title: Label
var _sub: Label
var _ring: Control
var _count: Label
var _btn: Button
var _fx: Control
var _t := 0.0
var _counting := false
var _reviving := false
var _feathers: Array = []
var _rng := RandomNumberGenerator.new()


class Ring:
	extends Control
	var frac := 1.0
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 6.0
		draw_arc(c, r, 0.0, TAU, 64, Color(1, 1, 1, 0.18), 5.0, true)
		if frac > 0.001:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * frac, 64,
				Color(0.98, 0.8, 0.42, 0.95), 5.0, true)


class ReviveFx:
	extends Control
	var t := 0.0
	var feathers: Array = []
	func _draw() -> void:
		var cx := size.x * 0.5
		var a := clampf(1.0 - t / 1.6, 0.0, 1.0)
		# Pilar cahaya emas di tengah layar (posisi bangkit).
		for i in range(5):
			var w := 26.0 + float(i) * 34.0
			draw_rect(Rect2(cx - w * 0.5, 0.0, w, size.y),
				Color(1.0, 0.84, 0.4, 0.17 * a * (1.0 - float(i) * 0.16)))
		draw_circle(Vector2(cx, size.y * 0.72), 90.0,
			Color(1.0, 0.88, 0.5, 0.20 * a))
		# Bulu griffin: elips kecil miring jatuh berputar pelan.
		for f in feathers:
			var p: Vector2 = f.pos
			var rot: float = f.rot
			var s: float = f.size
			var pts := PackedVector2Array()
			for k in range(10):
				var ang := TAU * float(k) / 10.0
				var local := Vector2(cos(ang) * s * 0.32, sin(ang) * s)
				pts.append(p + local.rotated(rot))
			draw_colored_polygon(pts, Color(0.98, 0.94, 0.84, 0.85 * a))
			draw_line(p - Vector2(0, s).rotated(rot),
				p + Vector2(0, s).rotated(rot),
				Color(0.85, 0.72, 0.45, 0.8 * a), 1.6, true)


func _ready() -> void:
	layer = 90
	_rng.seed = 4242
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = Color(0.04, 0.04, 0.05, 0.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dim)
	var font: Font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
	var btn_font: Font = load(BTN_FONT_PATH) if ResourceLoader.exists(BTN_FONT_PATH) else font
	_title = _label("YOU HAVE FALLEN", font, 34, CREAM)
	_title.position = Vector2(0, 150)
	_root.add_child(_title)
	_sub = _label("The Griffin Altar is calling your soul...", font, 14,
		Color(0.82, 0.84, 0.9))
	_sub.position = Vector2(0, 238)
	_root.add_child(_sub)
	_ring = Ring.new()
	_root.add_child(_ring)
	_count = _label("5", font, 24, GOLD)
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(_count)
	_btn = Button.new()
	_btn.text = "REVIVE AT GRIFFIN ALTAR"
	if btn_font:
		_btn.add_theme_font_override("font", btn_font)
	_btn.add_theme_font_size_override("font_size", 13)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.14, 0.92)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	_btn.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(0.10, 0.14, 0.26, 0.95)
	_btn.add_theme_stylebox_override("hover", sbh)
	_btn.add_theme_stylebox_override("pressed", sbh)
	_btn.add_theme_color_override("font_color", GOLD)
	_btn.visible = false
	_btn.pressed.connect(func() -> void: revive_pressed.emit())
	_root.add_child(_btn)
	_fx = ReviveFx.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.visible = false
	_root.add_child(_fx)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _label(text: String, font: Font, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.modulate.a = 0.0
	return l


func _layout() -> void:
	# Viewport logis 844x390 (stretch expand): desain di skala ini,
	# tampil 1600x720 di HP 20:9.
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0:
		vp = Vector2(844, 390)
	var sc := vp.y / 390.0
	_title.size = Vector2(vp.x, 46.0 * sc)
	_title.position = Vector2(0, 74.0 * sc)
	_sub.size = Vector2(vp.x, 22.0 * sc)
	_sub.position = Vector2(0, 124.0 * sc)
	_ring.size = Vector2(64, 64) * sc
	_ring.position = Vector2(vp.x * 0.5 - 32.0 * sc, 160.0 * sc)
	_count.size = Vector2(64, 34) * sc
	_count.position = Vector2(vp.x * 0.5 - 32.0 * sc, 175.0 * sc)
	_btn.size = Vector2(228, 32) * sc
	_btn.position = Vector2(vp.x * 0.5 - 114.0 * sc, 252.0 * sc)


## Mulai urutan mati: gelap+abu 0,8 dtk, hitung mundur 5 dtk
## lingkaran menyusut, lalu tombol revive.
func begin() -> void:
	_t = 0.0
	_counting = true
	_reviving = false
	_btn.visible = false
	_fx.visible = false
	_count.visible = true
	_ring.visible = true
	_layout()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_dim, "color:a", 0.78, 0.8)
	tw.tween_property(_title, "modulate:a", 1.0, 0.8).set_delay(0.25)
	tw.tween_property(_sub, "modulate:a", 1.0, 0.8).set_delay(0.45)
	tw.tween_property(_count, "modulate:a", 1.0, 0.5).set_delay(0.5)


## Efek bangkit: pilar emas + bulu griffin, overlay memudar.
func play_revive_fx() -> void:
	_counting = false
	_reviving = true
	_t = 0.0
	_btn.visible = false
	_count.visible = false
	_ring.visible = false
	_title.visible = false
	_sub.visible = false
	_feathers.clear()
	var vp := get_viewport().get_visible_rect().size
	for i in range(26):
		_feathers.append({
			"pos": Vector2(vp.x * 0.5 + _rng.randf_range(-150.0, 150.0),
				_rng.randf_range(-80.0, vp.y * 0.45)),
			"rot": _rng.randf_range(0.0, TAU),
			"size": _rng.randf_range(5.0, 9.0),
			"fall": _rng.randf_range(55.0, 110.0),
			"sway": _rng.randf_range(0.6, 1.6),
			"phase": _rng.randf_range(0.0, TAU)})
	_fx.feathers = _feathers
	_fx.t = 0.0
	_fx.visible = true
	var tw := create_tween()
	tw.tween_property(_dim, "color:a", 0.0, 1.1)


func _process(delta: float) -> void:
	if _counting:
		_t += delta
		var left := maxf(0.0, 5.0 - _t)
		_ring.frac = left / 5.0
		_ring.queue_redraw()
		_count.text = str(maxi(0, int(ceil(left))))
		if left <= 0.0:
			_counting = false
			_count.visible = false
			_ring.visible = false
			_btn.visible = true
	elif _reviving:
		_t += delta
		for f in _feathers:
			f.pos.y += f.fall * delta
			f.pos.x += sin(_t * f.sway + f.phase) * 34.0 * delta
			f.rot += delta * 0.7
		_fx.t = _t
		_fx.queue_redraw()
