extends Panel
## MenuScreen: kerangka layar menu full-screen segaya INVENTORY.
## Desain 1600x720 (koordinat referensi), diskalakan sama seperti bag:
## konten 1600x720 * S, dipusatkan, panel memenuhi viewport.
## Layar pemakai mengisi `content` dengan kartu/tombol koordinat desain.

signal back_pressed

const S: = 0.7222
const DESIGN: = Vector2(1600, 720)

var content: Control
var title_label: Label
var stat_label: Label
var back_btn: Button

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.12)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(0)
	add_theme_stylebox_override("panel", sb)
	var grad: = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.015, 0.035, 0.1),
		Color(0.05, 0.12, 0.28), Color(0.02, 0.06, 0.14)])
	var gtex: = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 256
	gtex.height = 256
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0, 0)
	gtex.fill_to = Vector2(1, 1)
	var bg: = TextureRect.new()
	bg.texture = gtex
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	content = Control.new()
	content.size = DESIGN * S
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(content)
	back_btn = make_btn(content, "<", Vector2(24, 24), Vector2(56, 56),
		Color(0.06, 0.12, 0.24, 0.92), Color(0.85, 0.68, 0.36, 0.9), 34)
	back_btn.pressed.connect(func() -> void: back_pressed.emit())
	title_label = make_label(content, "", Vector2(96, 24),
		Vector2(640, 56), 34, Color(1, 0.92, 0.7))
	stat_label = make_label(content, "", Vector2(900, 24),
		Vector2(676, 56), 23, Color(1, 0.88, 0.62),
		HORIZONTAL_ALIGNMENT_RIGHT)
	visible = false

## Angkat tombol back + judul + stat ke depan sesudah pemakai
## menambahkan lapisan dinamis full-screen ke `content`. Tanpa ini
## lapisan dinamis (sibling sesudah back_btn, MOUSE_FILTER_PASS,
## menutupi seluruh desain) menelan ketukan di titik back sehingga
## tombol back tidak pernah menerima input.
func raise_chrome() -> void:
	content.move_child(back_btn, -1)
	content.move_child(title_label, -1)
	content.move_child(stat_label, -1)

## Samakan dengan _layout_bag41: panel memenuhi viewport di ruang UI.
func layout_screen(vp: Vector2, ui_scale: float, origin: Vector2) -> void:
	# Latar Full Rect tanpa celah tepi: panel dilebihkan 2px tiap sisi
	# (bleed) supaya pembulatan skala tidak menyisakan garis di tepi.
	size = vp / ui_scale + Vector2(4, 4) / ui_scale
	position = -origin / ui_scale - Vector2(2, 2) / ui_scale
	var design: = DESIGN * S
	var k: = minf(size.x / design.x, size.y / design.y)
	content.scale = Vector2.ONE * k
	content.position = (size - design * k) * 0.5

static func style(bg: Color, border: Color, bw: int,
		radius: int) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10.0 * S
	sb.content_margin_right = 10.0 * S
	sb.content_margin_top = 6.0 * S
	sb.content_margin_bottom = 6.0 * S
	return sb

static func make_label(parent: Node, text: String, pos: Vector2,
		size_ref: Vector2, font_ref: float, color: Color,
		align: = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: = Label.new()
	l.text = text
	l.position = pos * S
	l.size = size_ref * S
	l.add_theme_font_size_override("font_size",
		maxi(8, int(round(font_ref * S))))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("want_size", size_ref * S)
	parent.add_child(l)
	return l

## Label multi-baris: autowrap dipasang sesudah teks membuat lebar
## minimum label = lebar teks penuh, jadi ukuran harus dikembalikan
## ke ukuran kartu supaya teks membungkus di dalam kartu, bukan
## keluar kartu (War/Costume).
static func wrap_label(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = false
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if l.has_meta("want_size"):
		l.size = l.get_meta("want_size")
	return l

static func make_btn(parent: Node, text: String, pos: Vector2,
		size_ref: Vector2, bg: Color, border: Color,
		font_ref: float) -> Button:
	var b: = Button.new()
	b.text = text
	b.position = pos * S
	b.size = size_ref * S
	b.custom_minimum_size = size_ref * S
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.add_theme_font_size_override("font_size",
		maxi(8, int(round(font_ref * S))))
	b.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	b.add_theme_color_override("font_hover_color", Color(1, 0.98, 0.92))
	b.add_theme_color_override("font_disabled_color",
		Color(0.72, 0.76, 0.84))
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c: = bg
		if st == "hover":
			c = bg.lightened(0.14)
		elif st == "pressed":
			c = bg.darkened(0.14)
		elif st == "disabled":
			c = Color(0.16, 0.18, 0.22, 0.92)
		b.add_theme_stylebox_override(st,
			style(c, border, 2, int(14.0 * S)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(b)
	return b

## Kartu isi: teks pemakai selalu ditaruh di dalam rect kartu ini.
static func make_card(parent: Node, pos: Vector2, size_ref: Vector2,
		bg: = Color(0.05, 0.1, 0.2, 0.88),
		border: = Color(0.45, 0.55, 0.75, 0.55)) -> Panel:
	var card: = Panel.new()
	card.position = pos * S
	card.size = size_ref * S
	card.add_theme_stylebox_override("panel",
		style(bg, border, 2, int(14.0 * S)))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(card)
	return card

## Perbaiki scroll sentuh (HP): tombol/kartu di dalam ScrollContainer
## mouse_filter PASS (termasuk turunan, juga yang ditambah belakangan
## saat daftar dibangun ulang) supaya geseran sampai ke
## ScrollContainer; scroll_deadzone 16 supaya geser tidak dianggap
## ketukan; horizontal mati; scrollbar hanya penanda (IGNORE, pemain
## menggeser langsung di daftarnya).
static func fix_scroll(sc: ScrollContainer) -> ScrollContainer:
	sc.scroll_deadzone = 16
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.get_v_scroll_bar().mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc.get_h_scroll_bar().mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not sc.child_entered_tree.is_connected(_scroll_child_entered):
		sc.child_entered_tree.connect(_scroll_child_entered)
	_scroll_pass_recursive(sc)
	return sc

static func _scroll_child_entered(c: Node) -> void:
	if c is ScrollBar:
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	if c is Control:
		(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	if not c.child_entered_tree.is_connected(_scroll_child_entered):
		c.child_entered_tree.connect(_scroll_child_entered)
	_scroll_pass_recursive(c)

static func _scroll_pass_recursive(n: Node) -> void:
	for c in n.get_children():
		if c is ScrollBar:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		if not c.child_entered_tree.is_connected(_scroll_child_entered):
			c.child_entered_tree.connect(_scroll_child_entered)
		_scroll_pass_recursive(c)
