extends Control
## AccountMenu — Emberfall start menu (v1.2): Create Account / Login /
## Play as Guest, shown by the bootstrap before the main scene.
##
## Honest scope: accounts are LOCAL to this device / browser origin
## (no server yet). The subtitle says so. Each account has its own
## save slot; Guest keeps using the pre-account save file, and a new
## account can claim (copy) that guest progress. See account_system.gd
## for the migration-ready record format.

signal finished

const GOLD := Color(0.85, 0.68, 0.38)
const CREAM := Color(0.95, 0.9, 0.8)
const MUTED := Color(0.7, 0.74, 0.84)
const PANEL_BG := Color(0.05, 0.09, 0.17, 0.97)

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
var _done := false
var _claim_available := false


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


func _style_btn(b: Button, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.98, 0.55, 0.16) if primary else Color(0.1, 0.14, 0.24)
	normal.set_corner_radius_all(10)
	normal.border_color = GOLD
	normal.set_border_width_all(1)
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02) if primary else CREAM)
	b.add_theme_font_size_override("font_size", 17)


func _field(label_text: String, secret: bool) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(110, 0)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", CREAM)
	row.add_child(label)
	var edit := LineEdit.new()
	edit.secret = secret
	edit.custom_minimum_size = Vector2(260, 42)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 17)
	edit.text_submitted.connect(func(_t: String) -> void: _on_primary())
	row.add_child(edit)
	return [row, edit]


func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.027, 0.063, 0.122)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL_BG
	panel_style.set_corner_radius_all(16)
	panel_style.border_color = GOLD
	panel_style.set_border_width_all(1)
	panel_style.content_margin_left = 28
	panel_style.content_margin_right = 28
	panel_style.content_margin_top = 20
	panel_style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	if ResourceLoader.exists("res://assets/android/emberfall_logo_512.jpg"):
		var logo := TextureRect.new()
		logo.texture = load("res://assets/android/emberfall_logo_512.jpg")
		logo.custom_minimum_size = Vector2(120, 120)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		vbox.add_child(logo)
	var title := Label.new()
	title.text = "EMBERFALL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", GOLD)
	vbox.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Local account — saved on this device only.\nOnline accounts coming later."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", MUTED)
	vbox.add_child(subtitle)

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
	vbox.add_child(tabs)

	var user_field := _field("Username", false)
	vbox.add_child(user_field[0])
	_user_edit = user_field[1]
	_user_edit.placeholder_text = "3-16 letters, numbers, _"
	var pin_field := _field("PIN", true)
	vbox.add_child(pin_field[0])
	_pin_edit = pin_field[1]
	_pin_edit.placeholder_text = "4+ characters"
	var confirm_field := _field("Repeat PIN", true)
	_confirm_row = confirm_field[0]
	vbox.add_child(_confirm_row)
	_confirm_edit = confirm_field[1]

	var acct := _acct()
	_claim_check = CheckBox.new()
	_claim_check.text = "Use my existing guest progress for this account"
	_claim_check.add_theme_font_size_override("font_size", 14)
	_claim_check.add_theme_color_override("font_color", CREAM)
	_claim_check.button_pressed = true
	_claim_available = acct != null and acct.has_legacy_save() \
		and acct.legacy_claimed_by() == ""
	_claim_check.visible = _claim_available
	vbox.add_child(_claim_check)

	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_font_size_override("font_size", 14)
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	vbox.add_child(_error_label)

	_primary_btn = Button.new()
	_primary_btn.pressed.connect(_on_primary)
	vbox.add_child(_primary_btn)
	var guest_btn := Button.new()
	guest_btn.text = "Play as Guest"
	_style_btn(guest_btn, false)
	guest_btn.pressed.connect(_on_guest)
	vbox.add_child(guest_btn)
	var guest_note := Label.new()
	guest_note.text = "Guest keeps the existing save on this device."
	guest_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guest_note.add_theme_font_size_override("font_size", 12)
	guest_note.add_theme_color_override("font_color", MUTED)
	vbox.add_child(guest_note)

	if acct != null and acct.last_username() != "":
		_user_edit.text = acct.last_username()
	_user_edit.grab_focus()


func _refresh_mode() -> void:
	var create := _mode == "create"
	_confirm_row.visible = create
	_claim_check.visible = create and _claim_available
	_primary_btn.text = "Create Account & Play" if create else "Login & Play"
	_style_btn(_primary_btn, true)
	_style_btn(_login_tab, not create)
	_style_btn(_create_tab, create)
	_error_label.text = ""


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
	_finish()


func _on_guest() -> void:
	var acct := _acct()
	if acct != null:
		acct.play_as_guest()
	_finish()
