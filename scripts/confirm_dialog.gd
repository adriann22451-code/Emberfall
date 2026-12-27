extends CanvasLayer
## ConfirmDialog: satu komponen popup konfirmasi untuk semua layar
## (cancel listing MARKET, craft Epic/Legendary FORGE, Reload Save nanti).
## Spesifikasi Zico: lebar 460, Label autowrap rata tengah, margin 24,
## tinggi mengikuti isi. Koordinat desain 1600x720 diskalakan S,
## sama seperti MenuScreen. Overlay Full Rect di CanvasLayer paling
## atas (layer 120, di atas story cinema 100): dim menutup seluruh
## layar apa pun aspect-nya, panel diskalakan pas viewport.

signal confirmed
signal cancelled

const S: = 0.7222
const WIDTH: = 460.0
const MARGIN: = 24.0

const MenuScreen: = preload("res://scripts/menu_screen.gd")

## Tampilkan dialog di atas segalanya; [parent] hanya penanda pohon
## scene (dialog dipasang di root, bukan di dyn layar pemanggil).
## [danger] mewarnai tombol konfirmasi merah; selain itu hijau.
static func show_dialog(parent: Node, title: String, body: String,
		confirm_text: String, cancel_text: String,
		on_confirm: Callable, on_cancel: = Callable(),
		danger: = true) -> CanvasLayer:
	var dlg: CanvasLayer = load("res://scripts/confirm_dialog.gd").new()
	parent.get_tree().root.add_child(dlg)
	dlg.setup(title, body, confirm_text, cancel_text, danger)
	dlg.confirmed.connect(on_confirm)
	if on_cancel.is_valid():
		dlg.cancelled.connect(on_cancel)
	return dlg

func setup(title: String, body: String, confirm_text: String,
		cancel_text: String, danger: = true) -> void:
	add_to_group("confirm_dialog")
	layer = 121  # di atas popup Server & Save (120)
	var root: = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim: = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var center: = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Panel desain 1600x720*S diskalakan pas viewport (tidak meluber
	# di aspect sempit, tidak menyisakan celah dim di aspect lebar).
	var vp: = get_viewport().get_visible_rect().size
	var design: = Vector2(1600, 720) * S
	var k: = minf(vp.x / design.x, vp.y / design.y)
	center.scale = Vector2.ONE * k
	center.position = (vp - design * k) * 0.5
	center.size = design
	root.add_child(center)
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(WIDTH * S, 0)
	panel.add_theme_stylebox_override("panel", MenuScreen.style(
		Color(0.04, 0.08, 0.17, 0.98), Color(0.96, 0.78, 0.42, 0.95),
		2, int(14.0 * S)))
	center.add_child(panel)
	var margin: = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side,
			int(round(MARGIN * S)))
	panel.add_child(margin)
	var vbox: = VBoxContainer.new()
	vbox.add_theme_constant_override("separation",
		int(round(16.0 * S)))
	margin.add_child(vbox)
	vbox.add_child(_center_label(title, 28, Color(1, 0.92, 0.7)))
	vbox.add_child(_center_label(body, 20, Color(0.96, 0.93, 0.86)))
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation",
		int(round(16.0 * S)))
	vbox.add_child(row)
	# Tombol Cancel selalu abu-abu (bukan hijau), di semua popup.
	var cancel_b: = _dialog_btn(cancel_text,
		Color(0.22, 0.24, 0.28, 0.97), Color(0.55, 0.58, 0.64, 0.9))
	cancel_b.pressed.connect(func() -> void:
		cancelled.emit()
		queue_free())
	row.add_child(cancel_b)
	var confirm_b: = _dialog_btn(confirm_text,
		Color(0.38, 0.14, 0.14, 0.97) if danger
		else Color(0.08, 0.3, 0.18, 0.97),
		Color(1.0, 0.55, 0.45, 0.9) if danger
		else Color(0.45, 0.95, 0.62, 0.9))
	confirm_b.pressed.connect(func() -> void:
		confirmed.emit()
		queue_free())
	row.add_child(confirm_b)

func _center_label(text: String, font_ref: float,
		color: Color) -> Label:
	var l: = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = (WIDTH - 2.0 * MARGIN) * S
	var lines: = maxi(1, int(ceil(float(text.length())
		/ maxf(10.0, (WIDTH - 2.0 * MARGIN)
			/ (font_ref * 0.52)))))
	l.custom_minimum_size.y = float(lines) * (font_ref + 8.0) * S
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing",
		int(round(6.0 * S)))
	l.add_theme_font_size_override("font_size",
		maxi(8, int(round(font_ref * S))))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _dialog_btn(text: String, bg: Color, border: Color) -> Button:
	var b: = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56.0 * S)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.add_theme_font_size_override("font_size",
		maxi(8, int(round(21.0 * S))))
	b.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	b.add_theme_color_override("font_hover_color", Color(1, 0.98, 0.92))
	for st in ["normal", "hover", "pressed"]:
		var c: = bg
		if st == "hover":
			c = bg.lightened(0.14)
		elif st == "pressed":
			c = bg.darkened(0.14)
		b.add_theme_stylebox_override(st,
			MenuScreen.style(c, border, 2, int(14.0 * S)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

## Tutup lewat tombol back: sama seperti menekan Cancel.
func dismiss() -> void:
	cancelled.emit()
	queue_free()
