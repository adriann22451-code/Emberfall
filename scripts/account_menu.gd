extends Control
## AccountMenu — Emberfall start menu (v1.7): Create Account / Login /
## Play as Guest, shown by the bootstrap before the main scene.
##
## Honest scope: accounts are LOCAL to this device / browser origin
## (no server yet). The subtitle says so. Each account has its own
## save slot; Guest keeps using the pre-account save file, and a new
## account can claim (copy) that guest progress. See account_system.gd
## for the migration-ready record format.
##
## v1.5 mobile layout (phone test 27 Dec): on the real phone the
## keyboard covers ~54% of the landscape height, so the free area
## above it is only ~46% (~178 of 390) — shorter than the v1.4
## compact panel (200), and the reported keyboard height was
## over-counted, so bottom-aligning pushed the fields off the top
## of the screen. Now the compact panel is ~152-162 tall, the
## keyboard height is clamped to 58% of the viewport, and the
## shift is hard-clamped so the panel top never leaves the screen.
##
## v1.4 mobile layout (phone test 27 Dec): the v1.3 panel filled
## the whole landscape screen and looked oversized/untidy, and the
## shift-up pushed its top off-screen. The panel is now ~624x296
## in the 844x390 viewport with smaller fields; while typing it
## compacts further (branding/tabs/claim hidden, shorter fields)
## and its bottom is aligned just above the keyboard, so the
## focused field and the primary button stay visible. Typing on
## web also needs html/experimental_virtual_keyboard=true in the
## Web export preset.

signal finished

const GOLD := Color(0.85, 0.68, 0.38)
const CREAM := Color(0.95, 0.9, 0.8)
const MUTED := Color(0.7, 0.74, 0.84)
const PANEL_BG := Color(0.05, 0.09, 0.17, 0.97)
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
var _tabs: HBoxContainer
var _edits: Array = []
var _wall: TextureRect
var _typing := false
var _title_overlay: Control


func _acct() -> Node:
	return get_tree().root.get_node_or_null("AccountSystem")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var acct := _acct()
	# First run with no accounts: start on Create Account.
	if acct != null and acct.list_accounts().is_empty():
		_mode = "create"
	_build()
	_refresh_mode()
	# Title first (Zico 28 Dec 12.36): login must not be the first
	# screen, it is only called from the title Account button. A
	# new bootstrap shows the title itself and only creates this
	# menu from Account; an old APK bootstrap (bundled script,
	# finished -> game, no _show_title) creates this menu first,
	# so here the title overlay goes up immediately, covering the
	# login form before the first frame. Account on the title
	# removes the overlay and reveals this form once.
	if _host_needs_title_fallback():
		_show_title_overlay()
		return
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
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02) if primary else CREAM)
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size = Vector2(0, 42)


func _field(label_text: String, secret: bool) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(92, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", CREAM)
	row.add_child(label)
	var edit := LineEdit.new()
	edit.secret = secret
	edit.custom_minimum_size = Vector2(240, 40)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 16)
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
		_wall = TextureRect.new()
		_wall.texture = load(WALLPAPER)
		_wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_wall.stretch_mode = TextureRect.STRETCH_SCALE
		_wall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(_wall)
		_layout_wall()
		get_tree().root.size_changed.connect(_layout_wall)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.027, 0.063, 0.122, 0.45)
	add_child(bg)
	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	_panel = PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL_BG
	panel_style.set_corner_radius_all(16)
	panel_style.border_color = GOLD
	panel_style.set_border_width_all(1)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 10
	panel_style.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", panel_style)
	_center.add_child(_panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	_panel.add_child(cols)

	# Left column: branding + guest.
	_brand_col = VBoxContainer.new()
	_brand_col.custom_minimum_size = Vector2(190, 0)
	_brand_col.add_theme_constant_override("separation", 6)
	cols.add_child(_brand_col)
	if ResourceLoader.exists("res://assets/android/emberfall_logo_512.jpg"):
		var logo := TextureRect.new()
		logo.texture = load("res://assets/android/emberfall_logo_512.jpg")
		logo.custom_minimum_size = Vector2(88, 88)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_brand_col.add_child(logo)
	var title := Label.new()
	title.text = "EMBERFALL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", GOLD)
	_brand_col.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Local account — saved on\nthis device only.\nOnline accounts coming later."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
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
	guest_note.add_theme_font_size_override("font_size", 11)
	guest_note.add_theme_color_override("font_color", MUTED)
	_brand_col.add_child(guest_note)

	# Right column: the form.
	var form := VBoxContainer.new()
	form.custom_minimum_size = Vector2(380, 0)
	form.add_theme_constant_override("separation", 5)
	cols.add_child(form)
	_tabs = HBoxContainer.new()
	var tabs := _tabs
	tabs.add_theme_constant_override("separation", 8)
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
	_claim_check.text = "Use my existing guest progress"
	_claim_check.add_theme_font_size_override("font_size", 13)
	_claim_check.add_theme_color_override("font_color", CREAM)
	_claim_check.custom_minimum_size = Vector2(0, 24)
	_claim_check.button_pressed = true
	_claim_available = acct != null and acct.has_legacy_save() \
		and acct.legacy_claimed_by() == ""
	_claim_check.visible = _claim_available
	form.add_child(_claim_check)

	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.custom_minimum_size = Vector2(0, 16)
	_error_label.add_theme_font_size_override("font_size", 13)
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	form.add_child(_error_label)

	_primary_btn = Button.new()
	_primary_btn.pressed.connect(_on_primary)
	form.add_child(_primary_btn)

	_edits = [_user_edit, _pin_edit, _confirm_edit]
	if acct != null and acct.last_username() != "":
		_user_edit.text = acct.last_username()


func _refresh_mode() -> void:
	var create := _mode == "create"
	_confirm_row.visible = create
	_claim_check.visible = create and _claim_available and not _typing
	_primary_btn.text = "Create Account" if create else "Login"
	_style_btn(_primary_btn, true)
	_style_btn(_login_tab, not create)
	_style_btn(_create_tab, create)
	_error_label.text = ""


# Wallpaper anchored to the top at full width: the hero art title
# stays visible instead of being centre-cropped off the top.
func _layout_wall() -> void:
	if _wall == null or _wall.texture == null:
		return
	var vp := get_viewport_rect().size
	var tex := _wall.texture.get_size()
	if tex.x <= 0.0:
		return
	var h := maxf(vp.y, vp.x * tex.y / tex.x)
	_wall.position = Vector2.ZERO
	_wall.size = Vector2(vp.x, h)


# While typing on a phone the virtual keyboard covers the lower
# half of the landscape screen. Compact the panel (branding, tabs
# and claim row hidden, shorter fields) so it fits in the free
# area above the keyboard, then align its bottom just above the
# keyboard top: focused field and primary button stay visible
# and nothing is pushed off the top of the screen.
func _set_typing(on: bool) -> void:
	if _typing == on:
		return
	_typing = on
	_brand_col.visible = not on
	_tabs.visible = not on
	_claim_check.visible = not on and _mode == "create" and _claim_available
	for e in _edits:
		(e as LineEdit).custom_minimum_size.y = 26.0 if on else 40.0
		(e as LineEdit).add_theme_font_size_override("font_size", 14 if on else 16)
	_primary_btn.custom_minimum_size.y = 30.0 if on else 42.0
	_primary_btn.add_theme_font_size_override("font_size", 14 if on else 16)
	# Compact create panel must fit the ~179-unit free area above a
	# phone keyboard: collapse the empty error row entirely.
	_error_label.visible = not on or _error_label.text != ""
	_error_label.custom_minimum_size.y = 0.0 if on and _error_label.text == "" else 16.0
	if not on:
		_apply_shift(0.0)


func _on_field_focus(edit: LineEdit) -> void:
	_focused_edit = edit
	if DisplayServer.is_touchscreen_available():
		_set_typing(true)


func _on_field_unfocus(edit: LineEdit) -> void:
	if _focused_edit == edit:
		_focused_edit = null
	# Deferred: focus may be moving to the next field.
	await get_tree().process_frame
	if _focused_edit == null and is_inside_tree():
		_set_typing(false)


func _process(_delta: float) -> void:
	# Shift only as much as needed so the focused field (and the
	# primary button below it) fits above the keyboard — approach
	# suggested by Zico 27 Dec, with the stretch-scale correction.
	# Two clamps stay: the phone over-reports keyboard height
	# (implied 84% of the screen in the v1.4 test, real ~54%), so
	# never trust more than 58% of the viewport; and the panel top
	# must never leave the screen.
	var field := get_viewport().gui_get_focus_owner()
	if not _typing or not (field is LineEdit):
		return
	var vp_h := get_viewport_rect().size.y
	var kb := 0.0
	var kb_px := float(DisplayServer.virtual_keyboard_get_height())
	if kb_px > 0.0:
		var skala := get_viewport().get_screen_transform().get_scale().y
		if skala > 0.0:
			kb = kb_px / skala
	if kb <= 0.0:
		# Web does not always report a height; the phone keyboard
		# takes roughly the lower 54% in landscape.
		kb = vp_h * 0.54
	kb = minf(kb, vp_h * 0.58)
	var area := vp_h - kb
	# Unshifted bottoms (add back the current shift).
	var bawah: float = maxf((field as Control).get_global_rect().end.y,
		_primary_btn.get_global_rect().end.y) - _center.position.y
	var shift := maxf(0.0, bawah + 12.0 - area)
	var panel_top: float = _panel.get_global_rect().position.y - _center.position.y
	shift = minf(shift, maxf(0.0, panel_top - 6.0))
	_apply_shift(shift)


func _apply_shift(shift: float) -> void:
	if absf(shift - _shift) < 1.0:
		return
	_shift = shift
	_center.offset_top = -shift
	_center.offset_bottom = -shift


func _fail(msg: String) -> void:
	_error_label.text = msg
	_error_label.visible = true


func _host_needs_title_fallback() -> bool:
	# On Android the bootstrap script instance runs from the APK's
	# bundled pack, so a downloaded update pack cannot replace its
	# flow. An old APK (<= v2.8) creates this menu first and
	# connects finished straight to the game or via its own
	# login-first title; it has no title-first flow. This menu is
	# load()ed fresh from the pack, so when the host bootstrap has
	# no _show_title_first() marker, this menu owns the title:
	# title first on open, and title again after a login from the
	# Account button. New bootstraps keep owning the flow.
	var host := get_parent()
	return host != null and not host.has_method("_show_title_first") \
		and ResourceLoader.exists("res://scripts/title_screen.gd")


func _finish() -> void:
	if _done:
		return
	# After Login/Create/Guest from the title Account button, go
	# back to the title (save line now shows the chosen account);
	# finished only fires on Continue / New Game there, so the
	# login form never shows twice in a row.
	if _title_overlay == null and _host_needs_title_fallback():
		_show_title_overlay()
		return
	_done = true
	finished.emit()


func _show_title_overlay() -> void:
	DisplayServer.virtual_keyboard_hide()
	_set_typing(false)
	var title_script: GDScript = load("res://scripts/title_screen.gd")
	var title: Control = title_script.new()
	_title_overlay = title
	title.continue_pressed.connect(func() -> void:
		title.queue_free()
		_title_overlay = null
		_done = true
		finished.emit())
	title.new_game_done.connect(func() -> void:
		title.queue_free()
		_title_overlay = null
		_done = true
		finished.emit())
	title.account_pressed.connect(func() -> void:
		# Back to this account menu to switch account; the next
		# successful login shows the title again.
		title.queue_free()
		_title_overlay = null)
	add_child(title)
	var host := get_parent()
	var ver := ""
	if host != null and "_current_version" in host:
		ver = str(host.get("_current_version"))
	if ver != "":
		title.set_version_text("Emberfall " + ver)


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
		if _mode == "create" and acct.account_exists(username):
			# Already registered on this device: go straight to
			# Login with the username (and typed PIN) kept.
			_mode = "login"
			_refresh_mode()
			_fail("That account already exists on this device. "
				+ "Enter its PIN and tap Login.")
			return
		if _mode == "login" and not acct.account_exists(username) \
				and acct.validate_username(username) == "":
			_mode = "create"
			_refresh_mode()
			_fail("No account with that username yet. "
				+ "Create it here, or check the spelling.")
			return
		_fail(str(result.get("error", "Something went wrong.")))
		return
	# PIN baru saja dimasukkan di sini: tandai sesi ini terverifikasi
	# supaya Continue di title tidak meminta PIN lagi (tidak dobel).
	acct.set_meta("pin_verified_for", str(acct.current_username))
	DisplayServer.virtual_keyboard_hide()
	_finish()


func _on_guest() -> void:
	var acct := _acct()
	if acct != null:
		acct.set_meta("pin_verified_for", "")
		acct.play_as_guest()
		# Remember guest as the last choice so the title screen
		# does not restore the previous account next launch.
		# Written here because the AccountSystem autoload may run
		# from an old bundled pack without this behaviour.
		var cfg := ConfigFile.new()
		cfg.load(acct.accounts_path())
		cfg.set_value("meta", "last_username", "")
		cfg.save(acct.accounts_path())
	_finish()
