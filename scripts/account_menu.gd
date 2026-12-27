extends Control
## AccountMenu — Emberfall start menu (v1.3): Create Account / Login /
## Play as Guest, shown by the bootstrap before the main scene.
##
## Honest scope: accounts are LOCAL to this device / browser origin
## (no server yet). The subtitle says so. Each account has its own
## save slot; Guest keeps using the pre-account save file, and a new
## account can claim (copy) that guest progress. See account_system.gd
## for the migration-ready record format.
##
## v1.3 mobile layout: the old single column was taller than the
## 844x390 landscape viewport, so on phones the panel overflowed and
## the virtual keyboard covered the fields. Now branding sits in a
## left column and the form in a right column (fits 390 height with
## big touch targets), the branding column hides while typing, and
## the panel shifts up by half the reported keyboard height. Typing
## on web also needs html/experimental_virtual_keyboard=true in the
## Web export preset (was false, so no keyboard input reached the
## fields at all).

signal finished

const GOLD := Color(0.85, 0.68, 0.38)
const CREAM := Color(0.95, 0.9, 0.8)
const MUTED := Color(0.7, 0.74, 0.84)
const PANEL_BG := Color(0.05, 0.09, 0.17, 0.94)
const WALLPAPER := "res://assets/android/loading_wallpaper.png"

var _mode := "login" # "login" | "create"
var _user_edit: LineEdit
var _pin_edit: LineEdit
var _confirm_edit: LineEdit
var _confirm_row: HBoxContainer
var _claim_check: CheckBox
var _error_label: Label
var _primary_btn: Button
var _login_tab: Button
var _create_tab: Button
var _center: CenterContainer
var _panel: PanelContainer
var _brand_col: VBoxContainer
var _done := false
var _claim_available := false
var _focused_edit: LineEdit
var _shift := 0.0


func _acct() -> Node:
	return get_tree().root.get_node_or_null("AccountSystem")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var acct := _acct()
	# First run with no accounts: start on Create Account.
	if acct != null and acct.list_accounts().is_empty():
		_mode = "create"
	_build()
	_refresh_mode()
	# No autofocus on touch screens: it popped the big virtual
	# keyboard over the menu before the player tapped anything.
	if not DisplayServer.is_touchscreen_available():
		_user_edit.grab_focus()


func _style_btn(b: Button, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.98, 0.55, 0.16) if primary else Color(0.1, 0.14, 0.24)
	normal.set_corner_radius_all(12)
	normal.border_color = GOLD
	normal.set_border_width_all(1)
	normal.content_margin_top = 12
	normal.content_margin_bottom = 12
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02) if primary else CREAM)
	b.add_theme_font_size_override("font_size", 19)
	b.custom_minimum_size = Vector2(0, 50)


func _field(label_text: String, secret: bool) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(118, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", CREAM)
	row.add_child(label)
	var edit := LineEdit.new()
	edit.secret = secret
	edit.custom_minimum_size = Vector2(280, 50)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 20)
	edit.focus_mode = Control.FOCUS_ALL
	edit.virtual_keyboard_enabled = true
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	edit.text_submitted.connect(func(_t: String) -> void: _on_primary())
	edit.focus_entered.connect(func() -> void: _on_field_focus(edit))
	edit.focus_exited.connect(func() -> void: _on_field_unfocus(edit))
	row.add_child(edit)
	return [row, edit]


func _build() -> void:
	# Same loading wallpaper as the web shell / APK splash.
	if ResourceLoader.exists(WALLPAPER):
		var wall := TextureRect.new()
		wall.set_anchors_preset(Control.PRESET_FULL_RECT)
		wall.texture = load(WALLPAPER)
		wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		wall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(wall)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.027, 0.063, 0.122, 0.45)
	add_child(bg)
	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	_panel = PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL_BG
	panel_style.set_corner_radius_all(16)
	panel_style.border_color = GOLD
	panel_style.set_border_width_all(1)
	panel_style.content_margin_left = 24
	panel_style.content_margin_right = 24
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", panel_style)
	_center.add_child(_panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	_panel.add_child(cols)

	# Left column: branding + guest.
	_brand_col = VBoxContainer.new()
	_brand_col.custom_minimum_size = Vector2(232, 0)
	_brand_col.add_theme_constant_override("separation", 8)
	cols.add_child(_brand_col)
	if ResourceLoader.exists("res://assets/android/emberfall_logo_512.jpg"):
		var logo := TextureRect.new()
		logo.texture = load("res://assets/android/emberfall_logo_512.jpg")
		logo.custom_minimum_size = Vector2(150, 150)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_brand_col.add_child(logo)
	var title := Label.new()
	title.text = "EMBERFALL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD)
	_brand_col.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Local account — saved on this device only.\nOnline accounts coming later."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", MUTED)
	_brand_col.add_child(subtitle)
	var guest_btn := Button.new()
	guest_btn.text = "Play as Guest"
	_style_btn(guest_btn, false)
	guest_btn.pressed.connect(_on_guest)
	_brand_col.add_child(guest_btn)
	var guest_note := Label.new()
	guest_note.text = "Guest keeps the existing save on this device."
	guest_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guest_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guest_note.add_theme_font_size_override("font_size", 12)
	guest_note.add_theme_color_override("font_color", MUTED)
	_brand_col.add_child(guest_note)

	# Right column: the form.
	var form := VBoxContainer.new()
	form.custom_minimum_size = Vector2(440, 0)
	form.add_theme_constant_override("separation", 7)
	cols.add_child(form)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	_login_tab = Button.new()
	_login_tab.text = "Login"
	_login_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_login_tab.pressed.connect(func() -> void:
		_mode = "login"
		_refresh_mode())
	tabs.add_child(_login_tab)
	_create_tab = Button.new()
	_create_tab.text = "Create Account"
	_create_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_create_tab.pressed.connect(func() -> void:
		_mode = "create"
		_refresh_mode())
	tabs.add_child(_create_tab)
	form.add_child(tabs)

	var user_field := _field("Username", false)
	form.add_child(user_field[0])
	_user_edit = user_field[1]
	_user_edit.placeholder_text = "3-16 letters, numbers, _"
	var pin_field := _field("PIN", true)
	form.add_child(pin_field[0])
	_pin_edit = pin_field[1]
	_pin_edit.placeholder_text = "4+ characters"
	var confirm_field := _field("Repeat PIN", true)
	_confirm_row = confirm_field[0]
	form.add_child(_confirm_row)
	_confirm_edit = confirm_field[1]

	var acct := _acct()
	_claim_check = CheckBox.new()
	_claim_check.text = "Use my existing guest progress for this account"
	_claim_check.add_theme_font_size_override("font_size", 15)
	_claim_check.add_theme_color_override("font_color", CREAM)
	_claim_check.custom_minimum_size = Vector2(0, 30)
	_claim_check.button_pressed = true
	_claim_available = acct != null and acct.has_legacy_save() \
		and acct.legacy_claimed_by() == ""
	_claim_check.visible = _claim_available
	form.add_child(_claim_check)

	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.custom_minimum_size = Vector2(0, 20)
	_error_label.add_theme_font_size_override("font_size", 15)
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	form.add_child(_error_label)

	_primary_btn = Button.new()
	_primary_btn.pressed.connect(_on_primary)
	form.add_child(_primary_btn)

	if acct != null and acct.last_username() != "":
		_user_edit.text = acct.last_username()


func _refresh_mode() -> void:
	var create := _mode == "create"
	_confirm_row.visible = create
	_claim_check.visible = create and _claim_available
	_primary_btn.text = "Create Account & Play" if create else "Login & Play"
	_style_btn(_primary_btn, true)
	_style_btn(_login_tab, not create)
	_style_btn(_create_tab, create)
	_error_label.text = ""


# While typing on a phone the virtual keyboard covers the lower half
# of the landscape screen. Hide the branding column (form gets the
# width, panel gets shorter) and shift the panel up so the focused
# field and the primary button stay above the keyboard.
func _on_field_focus(edit: LineEdit) -> void:
	_focused_edit = edit
	if DisplayServer.is_touchscreen_available():
		_brand_col.visible = false


func _on_field_unfocus(edit: LineEdit) -> void:
	if _focused_edit == edit:
		_focused_edit = null
	# Deferred: focus may be moving to the next field.
	await get_tree().process_frame
	if _focused_edit == null and is_inside_tree():
		_brand_col.visible = true
		_apply_shift(0.0)


func _process(_delta: float) -> void:
	if _focused_edit == null:
		return
	var vp_h := get_viewport_rect().size.y
	var kb_px := float(DisplayServer.virtual_keyboard_get_height())
	var shift := 0.0
	if kb_px > 0.0:
		var win_h := float(DisplayServer.window_get_size().y)
		if win_h > 0.0:
			# Keyboard height in window pixels -> viewport units,
			# shift by half so the panel centres in the free area.
			shift = kb_px * (vp_h / win_h) * 0.5
	elif DisplayServer.is_touchscreen_available():
		# Web does not always report a height; assume the keyboard
		# takes roughly the lower 45% and lift by half of that.
		shift = vp_h * 0.22
	_apply_shift(shift)


func _apply_shift(shift: float) -> void:
	if absf(shift - _shift) < 1.0:
		return
	_shift = shift
	_center.offset_top = -shift
	_center.offset_bottom = -shift


func _fail(msg: String) -> void:
	_error_label.text = msg


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


func _on_primary() -> void:
	var acct := _acct()
	if acct == null:
		_finish()
		return
	var username := _user_edit.text.strip_edges()
	var pin := _pin_edit.text
	var result: Dictionary
	if _mode == "create":
		if pin != _confirm_edit.text:
			_fail("PINs do not match. Type the same PIN twice.")
			return
		result = acct.create_account(username, pin, _claim_check.button_pressed)
	else:
		result = acct.login(username, pin)
	if not bool(result.get("ok", false)):
		_fail(str(result.get("error", "Something went wrong.")))
		return
	DisplayServer.virtual_keyboard_hide()
	_finish()


func _on_guest() -> void:
	var acct := _acct()
	if acct != null:
		acct.play_as_guest()
	_finish()
