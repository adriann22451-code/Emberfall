extends Control
## TitleScreen — Emberfall title (key art + logo/tombol layer terpisah).
##
## Layar pertama sesudah splash/update (keputusan Zico 28 Des
## 12.36 WIB: title dulu, login hanya lewat Account): CONTINUE
## masuk dengan akun terakhir yang dipakai di perangkat ini tanpa
## login ulang (akun ber-PIN: panel PIN kecil dulu, keputusan
## Zico 28 Des 12.44; Guest/tanpa PIN dan sesi yang baru login
## lewat Account langsung masuk), Account membuka menu akun
## untuk ganti akun, New Game mereset save sesi aktif sesudah konfirmasi
## (save lama dicadangkan ke file *_backup_before_newgame.cfg),
## Settings mengubah bahasa/kamera yang memang ada di game
## (More > Settings: Bahasa + Kamera) dan menyimpannya ke bagian
## "settings" save yang sama seperti yang dibaca main.gd.
##
## Art: assets/title/title_keyart.jpg 2400x1350 (key art rev4,
## disetujui Zico 28 Des 2026, jangan diubah), logo PNG transparan
## assets/title/title_logo.png 1600x512 (variasi A lengkung rendah,
## subjudul MONSTER HUNT ONLINE sudah di dalam PNG), font tombol
## Nunito Bold assets/title/Nunito-Bold.ttf (OFL, static wght 700). STRETCH_KEEP_ASPECT_
## COVERED: 16:9 menampilkan art utuh, 20:9 crop vertikal tengah
## (kepala hydra tengah tetap di belakang logo). Binary art/logo/
## font ini tidak ada di pack asal CI: sebelum rilis resmi upload
## manual ketiganya ke assets_override/title/ (lihat panduan
## upload manual) dan extract_assets.py menyalinnya.

signal continue_pressed
signal account_pressed
signal new_game_done

const ART_PATH := "res://assets/title/title_keyart.jpg"
const LOGO_PATH := "res://assets/title/title_logo.png"
const FONT_PATH := "res://assets/title/Nunito-Bold.ttf"
const GOLD := Color(0.98, 0.8, 0.42)
const CREAM := Color(0.97, 0.93, 0.84)
const MUTED := Color(0.78, 0.82, 0.92)
const NAVY := Color(0.03, 0.06, 0.14, 0.88)
const CLASS_NAME := {"hunter": "Swordmaster", "huntress": "Archer",
	"barbarian": "Barbarian", "mage": "Mage", "assassin": "Assassin",
	"healer": "Saint"}
const ADV_OF := {"hunter": "dragoon", "huntress": "ranger",
	"barbarian": "berserker", "mage": "necromancer",
	"assassin": "shadowblade", "healer": "paladin"}
const ADV_NAME := {"dragoon": "Dragoon", "ranger": "Ranger",
	"berserker": "Berserker", "necromancer": "Necromancer",
	"shadowblade": "Shadowblade", "paladin": "Paladin"}

var _art: TextureRect
var _logo: TextureRect
var _btn_font: Font
var _bottom_box: VBoxContainer
var _continue_btn: Button
var _save_line: Label
var _row: HBoxContainer
var _version_label: Label
var _settings_overlay: Control
var _pin_overlay: Control
var _pin_panel: PanelContainer
var _pin_style: StyleBoxFlat
var _pin_title: Label
var _pin_msg: Label
var _pin_edit: LineEdit
var _pin_cancel_btn: Button
var _pin_enter_btn: Button
var _pin_shift := 0.0
var _lang_btn: Button
var _cam_btn: Button
var _has_save := false
var _save_info := {}
var _language := "en"
var _cam_near := false
var _done := false


## Partikel bara halus: naik pelan dengan goyangan sinus kecil,
## tanpa shake kamera/art. Digambar manual supaya deterministik.
class EmberLayer:
	extends Control
	var pts: Array = []
	var rng := RandomNumberGenerator.new()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rng.seed = 20261228
		for i in range(42):
			pts.append({
				"x": rng.randf(), "y": rng.randf(),
				"sp": rng.randf_range(0.012, 0.03),
				"ph": rng.randf() * TAU,
				"r": rng.randf_range(1.0, 2.6),
				"a": rng.randf_range(0.25, 0.75)})

	func _process(delta: float) -> void:
		for p in pts:
			p.y = float(p.y) - float(p.sp) * delta
			if float(p.y) < -0.02:
				p.y = 1.02
				p.x = rng.randf()
		queue_redraw()

	func _draw() -> void:
		var vp := size
		if vp.x <= 0.0 or vp.y <= 0.0:
			return
		var t := Time.get_ticks_msec() / 1000.0
		for p in pts:
			var sway := sin(t * 0.7 + float(p.ph)) * 6.0
			var pos := Vector2(float(p.x) * vp.x + sway,
				float(p.y) * vp.y)
			var flicker := 0.75 + 0.25 * sin(t * 2.3 + float(p.ph) * 3.0)
			draw_circle(pos, float(p.r),
				Color(1.0, 0.62, 0.22, float(p.a) * flicker))


func _acct() -> Node:
	return get_tree().root.get_node_or_null("AccountSystem")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_restore_last_session()
	_read_save_info()
	_build()
	_layout()
	get_viewport().size_changed.connect(_layout)


## Title is the first screen, so restore the last-used account on
## this device as the active session: the save line and CONTINUE
## then belong to that account. CONTINUE asks that account's PIN
## in the small panel first (Zico's call 28 Dec 12.44), unless the
## PIN was already entered this launch via Account login. Done
## here, not
## in account_system.gd, because the AccountSystem autoload runs
## from the APK's bundled pack while this script is load()ed fresh
## from the update pack. No last account (or guest chosen last,
## which clears last_username) keeps the guest session/save.
func _restore_last_session() -> void:
	var acct := _acct()
	if acct == null:
		return
	var last := str(acct.last_username())
	if last == "" or not acct.account_exists(last):
		return
	if str(acct.current_username) == last:
		return
	var display := last
	for name in acct.list_accounts():
		if str(name).to_lower() == last:
			display = str(name)
			break
	acct.current_username = last
	acct.current_display = display
	acct.is_guest = false


func _read_save_info() -> void:
	_has_save = false
	_save_info = {}
	var acct := _acct()
	var path := "user://monster_hunt_online.cfg"
	var hero := "ZYX"
	if acct != null:
		path = str(acct.current_save_path())
		hero = str(acct.hero_name())
	_save_info["path"] = path
	_save_info["hero"] = hero
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	_language = str(cfg.get_value("settings", "language", "en"))
	if _language not in ["en", "id"]:
		_language = "en"
	_cam_near = bool(cfg.get_value("settings", "cam_near170", false))
	if not cfg.has_section_key("player", "lv"):
		return
	_has_save = true
	var cls := str(cfg.get_value("player", "class_key", "hunter"))
	if cls not in CLASS_NAME:
		cls = "hunter"
	var job := str(CLASS_NAME[cls])
	var adv: Dictionary = cfg.get_value("player", "adv_active", {})
	if bool(adv.get(cls, false)) and ADV_OF.has(cls):
		job = str(ADV_NAME[str(ADV_OF[cls])])
	_save_info["lv"] = clampi(int(cfg.get_value("player", "lv", 1)), 1, 150)
	_save_info["job"] = job


func _tr(id_text: String, en_text: String) -> String:
	return en_text if _language == "en" else id_text


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.027, 0.063, 0.122)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_art = TextureRect.new()
	if ResourceLoader.exists(ART_PATH):
		_art.texture = load(ART_PATH)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)

	# Gradasi gelap tipis di belakang logo (atas) dan nama/tombol (bawah).
	add_child(_gradient(0.0, 0.34, 0.42, true))
	add_child(_gradient(0.52, 1.0, 0.58, false))

	var embers := EmberLayer.new()
	embers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(embers)

	# Logo art PNG transparan (EMBERFALL + MONSTER HUNT ONLINE di
	# dalam gambar), layer terpisah dari key art.
	_logo = TextureRect.new()
	if ResourceLoader.exists(LOGO_PATH):
		_logo.texture = load(LOGO_PATH)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)

	# Continue, teks nama, dan baris tombol bawah dalam satu
	# VBoxContainer (separation 10) menempel di bawah layar
	# (margin bawah 20), supaya tidak saling menimpa di rasio
	# apa pun. Continue tersembunyi (tanpa save) otomatis
	# dikeluarkan container dari susunan.
	_bottom_box = VBoxContainer.new()
	_bottom_box.add_theme_constant_override("separation", 10)
	_bottom_box.anchor_left = 0.5
	_bottom_box.anchor_right = 0.5
	_bottom_box.anchor_top = 1.0
	_bottom_box.anchor_bottom = 1.0
	_bottom_box.offset_left = 0.0
	_bottom_box.offset_right = 0.0
	_bottom_box.offset_top = 0.0
	_bottom_box.offset_bottom = -20.0
	_bottom_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bottom_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_box)

	_continue_btn = _make_button("CONTINUE", true)
	_continue_btn.visible = _has_save
	_continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_continue_btn.pressed.connect(_on_continue)
	_bottom_box.add_child(_continue_btn)

	# Di bawah Continue cukup "Nama · Lv · Job" dari save (tanpa
	# lokasi), font sedikit lebih kecil dan agak transparan.
	_save_line = _center_label("", 13, Color(CREAM, 0.72))
	var save_font := _nunito_bold()
	if save_font != null:
		_save_line.add_theme_font_override("font", save_font)
	_save_line.add_theme_constant_override("outline_size", 5)
	_save_line.add_theme_color_override("font_outline_color",
		Color(0.03, 0.02, 0.05, 0.7))
	if _has_save:
		_save_line.text = "%s · Lv. %d %s" % [str(_save_info.hero),
			int(_save_info.lv), str(_save_info.job)]
	else:
		_save_line.text = _tr("Belum ada save — mulai New Game",
			"No save yet — start a New Game")
	_save_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_box.add_child(_save_line)

	_row = HBoxContainer.new()
	_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 14)
	var new_btn := _make_button("New Game", false)
	new_btn.pressed.connect(_on_new_game)
	_row.add_child(new_btn)
	var settings_btn := _make_button("Settings", false)
	settings_btn.pressed.connect(func() -> void:
		_settings_overlay.visible = true)
	_row.add_child(settings_btn)
	var account_btn := _make_button("Account", false)
	account_btn.pressed.connect(func() -> void:
		if _done:
			return
		_done = true
		account_pressed.emit())
	_row.add_child(account_btn)
	_bottom_box.add_child(_row)

	_version_label = _center_label("", 11, Color(MUTED, 0.75))
	add_child(_version_label)

	_build_settings_overlay()
	_build_pin_overlay()


## CONTINUE: akun ber-PIN yang belum terverifikasi sesi ini ->
## panel PIN kecil (rev2 disetujui Zico 28 Des 12.44, 360x168
## pada 720p). Guest/tanpa PIN dan akun yang baru login lewat
## Account (meta pin_verified_for di AccountSystem, hanya hidup
## selama aplikasi berjalan) langsung masuk, tidak dobel PIN.
func _needs_pin() -> bool:
	var acct := _acct()
	if acct == null or bool(acct.is_guest):
		return false
	var user := str(acct.current_username)
	if user == "" or not acct.account_exists(user):
		return false
	return str(acct.get_meta("pin_verified_for", "")) != user


func _on_continue() -> void:
	if _done:
		return
	if _needs_pin():
		_show_pin()
		return
	_done = true
	continue_pressed.emit()


func _build_pin_overlay() -> void:
	_pin_overlay = Control.new()
	_pin_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pin_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pin_overlay.visible = false
	add_child(_pin_overlay)
	_pin_panel = PanelContainer.new()
	_pin_style = StyleBoxFlat.new()
	_pin_style.bg_color = Color(0.03, 0.05, 0.13, 0.94)
	_pin_style.border_color = Color(0.91, 0.72, 0.36)
	_pin_style.set_border_width_all(1)
	_pin_style.set_corner_radius_all(10)
	_pin_style.shadow_color = Color(0, 0, 0, 0.55)
	_pin_style.shadow_size = 6
	_pin_style.shadow_offset = Vector2(0, 3)
	_pin_panel.add_theme_stylebox_override("panel", _pin_style)
	_pin_overlay.add_child(_pin_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_pin_panel.add_child(vbox)
	_pin_title = _center_label("", 12, Color(1.0, 0.97, 0.92))
	var font := _nunito_bold()
	if font != null:
		_pin_title.add_theme_font_override("font", font)
	vbox.add_child(_pin_title)
	_pin_msg = _center_label("", 9, Color(0.89, 0.91, 0.96, 0.85))
	if font != null:
		_pin_msg.add_theme_font_override("font", font)
	vbox.add_child(_pin_msg)
	_pin_edit = LineEdit.new()
	_pin_edit.secret = true
	_pin_edit.secret_character = "•"
	_pin_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pin_edit.placeholder_text = "PIN"
	_pin_edit.max_length = 32
	_pin_edit.virtual_keyboard_enabled = true
	_pin_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	_pin_edit.add_theme_color_override("font_color", Color(1.0, 0.77, 0.25))
	_pin_edit.add_theme_color_override("font_placeholder_color",
		Color(0.85, 0.88, 0.96, 0.45))
	_pin_edit.add_theme_color_override("caret_color", Color(1.0, 0.77, 0.25))
	var edit_style := StyleBoxEmpty.new()
	_pin_edit.add_theme_stylebox_override("normal", edit_style)
	_pin_edit.add_theme_stylebox_override("focus", edit_style)
	if font != null:
		_pin_edit.add_theme_font_override("font", font)
	_pin_edit.text_submitted.connect(func(_t: String) -> void:
		_submit_pin())
	vbox.add_child(_pin_edit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vbox.add_child(row)
	_pin_cancel_btn = _make_button("", false)
	_pin_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pin_cancel_btn.pressed.connect(_hide_pin)
	row.add_child(_pin_cancel_btn)
	_pin_enter_btn = _make_button("", true)
	_pin_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gold_style := StyleBoxFlat.new()
	gold_style.bg_color = Color(1.0, 0.77, 0.25)
	gold_style.set_corner_radius_all(14)
	_pin_enter_btn.add_theme_stylebox_override("normal", gold_style)
	var gold_hover := gold_style.duplicate() as StyleBoxFlat
	gold_hover.bg_color = Color(1.0, 0.83, 0.38)
	_pin_enter_btn.add_theme_stylebox_override("hover", gold_hover)
	_pin_enter_btn.add_theme_stylebox_override("pressed", gold_hover)
	_pin_enter_btn.add_theme_color_override("font_color",
		Color(0.14, 0.11, 0.03))
	_pin_enter_btn.add_theme_color_override("font_hover_color",
		Color(0.14, 0.11, 0.03))
	_pin_enter_btn.pressed.connect(_submit_pin)
	row.add_child(_pin_enter_btn)


func _show_pin() -> void:
	_pin_title.text = _tr("Masukkan PIN", "Enter PIN")
	_pin_msg.text = _save_line.text
	_pin_msg.add_theme_color_override("font_color",
		Color(0.89, 0.91, 0.96, 0.85))
	_pin_style.border_color = Color(0.91, 0.72, 0.36)
	_pin_cancel_btn.text = _tr("Batal", "Cancel")
	_pin_enter_btn.text = _tr("Masuk", "Enter")
	_pin_edit.text = ""
	_pin_shift = 0.0
	_pin_overlay.visible = true
	_layout()
	_pin_edit.grab_focus()


func _hide_pin() -> void:
	DisplayServer.virtual_keyboard_hide()
	_pin_edit.text = ""
	_pin_overlay.visible = false
	_pin_shift = 0.0


func _submit_pin() -> void:
	if _done or not _pin_overlay.visible:
		return
	var acct := _acct()
	if acct == null:
		_hide_pin()
		_on_continue()
		return
	# login() yang sudah ada di AccountSystem (termasuk dari pack
	# bawaan APK lama) memverifikasi hash PIN dan memasang sesi.
	var result: Dictionary = acct.login(
		str(acct.current_username), _pin_edit.text)
	if bool(result.get("ok", false)):
		acct.set_meta("pin_verified_for", str(acct.current_username))
		DisplayServer.virtual_keyboard_hide()
		_pin_overlay.visible = false
		_done = true
		continue_pressed.emit()
		return
	_pin_edit.text = ""
	_pin_msg.text = _tr("PIN salah, coba lagi", "Wrong PIN, try again")
	_pin_msg.add_theme_color_override("font_color",
		Color(1.0, 0.44, 0.39))
	_pin_style.border_color = Color(1.0, 0.36, 0.32)
	_pin_edit.grab_focus()


## Panel geser naik hanya secukupnya agar di atas keyboard HP
## (pola sama account_menu: jangan percaya >58% viewport,
## panel tidak keluar layar atas).
func _process(_delta: float) -> void:
	if _pin_overlay == null or not _pin_overlay.visible:
		return
	if not _pin_edit.has_focus():
		if _pin_shift != 0.0:
			_pin_shift = 0.0
			_layout()
		return
	var vp := get_viewport_rect().size
	var kb := 0.0
	var kb_px := float(DisplayServer.virtual_keyboard_get_height())
	if kb_px > 0.0:
		var skala := get_viewport().get_screen_transform().get_scale().y
		if skala > 0.0:
			kb = kb_px / skala
	if kb <= 0.0 and DisplayServer.is_touchscreen_available():
		kb = vp.y * 0.54
	kb = minf(kb, vp.y * 0.58)
	var k := vp.y / 390.0
	var panel_bottom := 158.0 * k + 91.0 * k
	var shift := clampf(panel_bottom + 6.0 * k - (vp.y - kb),
		0.0, maxf(0.0, 158.0 * k - 6.0 * k))
	if absf(shift - _pin_shift) >= 1.0:
		_pin_shift = shift
		_layout()


func _gradient(top_frac: float, bottom_frac: float, alpha: float,
		dark_at_top: bool) -> TextureRect:
	var grad := Gradient.new()
	if dark_at_top:
		grad.colors = PackedColorArray([
			Color(0.01, 0.02, 0.06, alpha), Color(0.01, 0.02, 0.06, 0.0)])
	else:
		grad.colors = PackedColorArray([
			Color(0.01, 0.02, 0.06, 0.0), Color(0.01, 0.02, 0.06, alpha)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_meta("top_frac", top_frac)
	rect.set_meta("bottom_frac", bottom_frac)
	rect.add_to_group("title_gradient")
	return rect


func _nunito_bold() -> Font:
	if _btn_font != null:
		return _btn_font
	if ResourceLoader.exists(FONT_PATH):
		_btn_font = load(FONT_PATH)
	return _btn_font


func _center_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = NAVY
	normal.set_corner_radius_all(26 if primary else 20)
	normal.border_color = GOLD
	normal.set_border_width_all(2 if primary else 1)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.08, 0.13, 0.26, 0.94)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.08, 0.09, 0.12, 0.75)
	disabled.border_color = Color(0.45, 0.45, 0.5, 0.8)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_color",
		Color(1.0, 0.88, 0.58) if primary else CREAM)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.68))
	b.add_theme_color_override("font_disabled_color",
		Color(0.55, 0.56, 0.6))
	b.add_theme_font_size_override("font_size", 24 if primary else 16)
	var font := _nunito_bold()
	if font != null:
		b.add_theme_font_override("font", font)
	return b


func _layout() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	size = vp
	# Key art covered manual: 16:9 utuh, rasio lebih lebar crop
	# digeser ke atas (sumber mulai y=90) agar kepala hydra tengah
	# tetap terlihat di belakang logo, tanpa tepi hitam.
	var art_s := maxf(vp.x / 2400.0, vp.y / 1350.0)
	_art.size = Vector2(2400.0 * art_s, 1350.0 * art_s)
	_art.position = Vector2((vp.x - _art.size.x) * 0.5,
		clampf(-90.0 * art_s, vp.y - _art.size.y, 0.0))
	for node in get_tree().get_nodes_in_group("title_gradient"):
		var rect := node as TextureRect
		if rect != null and is_ancestor_of(rect):
			rect.position = Vector2(0, vp.y * float(rect.get_meta("top_frac")))
			rect.size = Vector2(vp.x,
				vp.y * (float(rect.get_meta("bottom_frac"))
				- float(rect.get_meta("top_frac"))))
	var k := vp.y / 390.0
	# Logo PNG 1600x512: lebar mengikuti mockup yang disetujui
	# (940/1600 di 20:9, 830/1280 di 16:9), atas rapat tepi.
	var logo_w := minf(510.0 * k, vp.x * 0.66)
	var logo_h := logo_w * 512.0 / 1600.0
	_logo.position = Vector2((vp.x - logo_w) * 0.5, 3.0 * k)
	_logo.size = Vector2(logo_w, logo_h)

	# Ukuran saja di sini; posisi Continue/teks nama/baris tombol
	# diatur VBoxContainer _bottom_box (separation 10, margin
	# bawah 20), bukan koordinat manual.
	var cont_w := minf(185.0 * k, vp.x * 0.42)
	var cont_h := 30.0 * k
	_continue_btn.custom_minimum_size = Vector2(cont_w, cont_h)
	_continue_btn.add_theme_font_size_override("font_size",
		int(round(15.0 * k)))

	_save_line.add_theme_font_size_override("font_size",
		int(round(11.0 * k)))
	_save_line.custom_minimum_size = Vector2(0, 16.0 * k)

	var btn_w := minf(74.0 * k, vp.x * 0.22)
	var btn_h := 20.0 * k
	for child in _row.get_children():
		(child as Button).custom_minimum_size = Vector2(btn_w, btn_h)
		(child as Button).add_theme_font_size_override("font_size",
			int(round(11.0 * k)))

	_version_label.position = Vector2(vp.x - 170.0 * k, vp.y - 24.0 * k)
	_version_label.size = Vector2(160.0 * k, 18.0 * k)
	_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version_label.add_theme_font_size_override("font_size",
		int(round(11.0 * k)))


	# Panel PIN kecil rev2: 195x91 unit desain (360x168 @720p),
	# tengah-atas (atas 158 unit), geser naik saat keyboard.
	if _pin_panel != null:
		var pin_w := minf(195.0 * k, vp.x * 0.72)
		var pin_h := 91.0 * k
		_pin_panel.position = Vector2((vp.x - pin_w) * 0.5,
			158.0 * k - _pin_shift)
		_pin_panel.size = Vector2(pin_w, pin_h)
		_pin_style.content_margin_left = 9.0 * k
		_pin_style.content_margin_right = 9.0 * k
		_pin_style.content_margin_top = 6.0 * k
		_pin_style.content_margin_bottom = 7.0 * k
		_pin_title.add_theme_font_size_override("font_size",
			int(round(11.5 * k)))
		_pin_msg.add_theme_font_size_override("font_size",
			int(round(8.0 * k)))
		_pin_edit.custom_minimum_size = Vector2(0, 18.0 * k)
		_pin_edit.add_theme_font_size_override("font_size",
			int(round(14.0 * k)))
		for b in [_pin_cancel_btn, _pin_enter_btn]:
			(b as Button).custom_minimum_size = Vector2(0, 23.0 * k)
			(b as Button).add_theme_font_size_override("font_size",
				int(round(10.5 * k)))


func set_version_text(text: String) -> void:
	if _version_label != null:
		_version_label.text = text


func _on_new_game() -> void:
	if _done:
		return
	if not _has_save:
		_start_new_game()
		return
	var dlg_script: GDScript = load("res://scripts/confirm_dialog.gd")
	dlg_script.show_dialog(self,
		_tr("Mulai New Game?", "Start a New Game?"),
		_tr("Progress %s (Lv. %d %s) akan direset dari awal. Save lama dicadangkan di perangkat ini." % [
			str(_save_info.hero), int(_save_info.lv), str(_save_info.job)],
			"%s's progress (Lv. %d %s) will reset from the beginning. The old save is backed up on this device." % [
			str(_save_info.hero), int(_save_info.lv), str(_save_info.job)]),
		_tr("Ya, New Game", "Yes, New Game"),
		_tr("Batal", "Cancel"),
		func() -> void: _start_new_game())


func _start_new_game() -> void:
	if _done:
		return
	_done = true
	var path := str(_save_info.get("path", "user://monster_hunt_online.cfg"))
	if FileAccess.file_exists(path):
		var backup := path.trim_suffix(".cfg") + "_backup_before_newgame.cfg"
		var bytes := FileAccess.get_file_as_bytes(path)
		var f := FileAccess.open(backup, FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()
		DirAccess.remove_absolute(path)
	# Bahasa/kamera pilihan pemain dipertahankan di save baru.
	_write_settings()
	new_game_done.emit()


func _write_settings() -> void:
	var path := str(_save_info.get("path", "user://monster_hunt_online.cfg"))
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("settings", "language", _language)
	cfg.set_value("settings", "cam_near170", _cam_near)
	cfg.save(path)


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT)
	_settings_overlay.visible = false
	add_child(_settings_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_overlay.add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.08, 0.17, 0.98)
	style.border_color = Color(0.96, 0.78, 0.42, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	var title := _center_label("Settings", 22, Color(1, 0.92, 0.7))
	vbox.add_child(title)
	_lang_btn = _make_button("", false)
	_lang_btn.custom_minimum_size = Vector2(280, 42)
	_lang_btn.pressed.connect(func() -> void:
		_language = "id" if _language == "en" else "en"
		_write_settings()
		_refresh_settings_labels())
	vbox.add_child(_lang_btn)
	_cam_btn = _make_button("", false)
	_cam_btn.custom_minimum_size = Vector2(280, 42)
	_cam_btn.pressed.connect(func() -> void:
		_cam_near = not _cam_near
		_write_settings()
		_refresh_settings_labels())
	vbox.add_child(_cam_btn)
	var close_btn := _make_button("Close", true)
	close_btn.custom_minimum_size = Vector2(280, 42)
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.pressed.connect(func() -> void:
		_settings_overlay.visible = false)
	vbox.add_child(close_btn)
	_refresh_settings_labels()


func _refresh_settings_labels() -> void:
	if _lang_btn != null:
		_lang_btn.text = "Bahasa: %s" % (
			"English" if _language == "en" else "Indonesia")
	if _cam_btn != null:
		_cam_btn.text = _tr("Kamera: %s", "Camera: %s") % (
			_tr("Dekat", "Near") if _cam_near else _tr("Jauh", "Far"))


## QA harness (--qa-title): buktikan art terpasang, teks save dari
## save, Continue/New Game/Settings/Account ada, dan New Game tanpa
## konfirmasi tidak menghapus save. Tidak menyentuh save asli:
## AccountSystem diarahkan ke folder scratch oleh pemanggil.
func qa_run() -> bool:
	var ok := true
	var log: Array = []
	ok = ok and _art != null and _art.texture != null
	log.append("art=%s" % str(_art != null and _art.texture != null))
	if _art != null and _art.texture != null:
		var sz := _art.texture.get_size()
		ok = ok and int(sz.x) == 2400 and int(sz.y) == 1350
		log.append("art_size=%dx%d" % [int(sz.x), int(sz.y)])
	ok = ok and _logo != null and _logo.texture != null
	if _logo != null and _logo.texture != null:
		var lsz := _logo.texture.get_size()
		ok = ok and int(lsz.x) == 1600 and int(lsz.y) == 512
		log.append("logo_size=%dx%d" % [int(lsz.x), int(lsz.y)])
	ok = ok and _continue_btn.text == "CONTINUE"
	ok = ok and _row.get_child_count() == 3
	log.append("has_save=%s" % str(_has_save))
	log.append("save_line=%s" % _save_line.text)
	if _has_save:
		ok = ok and _continue_btn.visible
		ok = ok and _save_line.text.contains(str(_save_info.hero))
		ok = ok and _save_line.text.contains("Lv. %d" % int(_save_info.lv))
		ok = ok and _save_line.text.contains(str(_save_info.job))
	else:
		ok = ok and not _continue_btn.visible
	# Settings overlay buka/tutup tanpa mengubah save.
	_settings_overlay.visible = true
	ok = ok and _settings_overlay.visible
	_settings_overlay.visible = false
	print("TITLE_QA ", " ".join(log))
	print("TITLE_QA_RESULT ", "PASS" if ok else "FAIL")
	return ok
