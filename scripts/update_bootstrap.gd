extends Control









const BUNDLED_LABEL: = 41
const BUNDLED_VERSION: = "v3.22"
const MANIFEST_URL: = "https://adriann22451-code.github.io/Emberfall/apk-update.json"
const MAIN_SCENE: = "res://scenes/main.tscn"
const CACHE_PACK: = "user://emberfall_update.pck"
const TMP_PACK: = "user://emberfall_update_tmp.pck"
const STATE_PATH: = "user://emberfall_update.cfg"

var _status: Label
var _bar: ProgressBar
var _ver_label: Label
var _http: HTTPRequest
var _current_label: = BUNDLED_LABEL
var _current_version: = BUNDLED_VERSION
var _manifest_url: = MANIFEST_URL
var _downloading: = false
var _download_total: = 0
var _target_version: = ""
var _finished: = false


func _ready() -> void :
	_build_splash()
	var args: = OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--apk-manifest="):
			_manifest_url = a.trim_prefix("--apk-manifest=")
		if a.begins_with("--apk-bundled-label="):
			_current_label = int(a.trim_prefix("--apk-bundled-label="))
	if "--qa-account" in args:
		_qa_account()
		return
	if "--qa-apk37" in args:
		_qa_apk37()
		return
	if "--shot-apk37" in args:
		_shot_apk37()
		return
	if "--qa-title" in args:
		_qa_title()
		return
	if "--qa-login-title" in args or "--qa-title-first" in args:
		_qa_login_title()
		return
	for a in args:
		if a.begins_with("--shot-title="):
			_shot_title(a.trim_prefix("--shot-title="))
			return
	var force: = "--apk-force-update" in args
	if not OS.has_feature("android") and not force:
		_enter_game()
		return
	_run_update()


func _build_splash() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# v1.3: same loading wallpaper as the web shell (hero art with
	# griffin + crystal), full-bleed, status strip along the bottom
	# like the web loading screen. CI derives the jpg from
	# web/shell.html (tools/ci/make_icons.py) so there is one source.
	if ResourceLoader.exists("res://assets/android/loading_wallpaper.png"):
		var wall: = TextureRect.new()
		wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wall.texture = load("res://assets/android/loading_wallpaper.png")
		wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		wall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(wall)
	var bg: = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.027, 0.063, 0.122, 0.35)
	add_child(bg)
	var center: = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 150
	add_child(center)
	var vbox: = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	center.add_child(vbox)
	var studio: = Label.new()
	studio.text = "ZVX LABS"
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.add_theme_font_size_override("font_size", 15)
	studio.add_theme_color_override("font_color", Color(0.85, 0.68, 0.38))
	vbox.add_child(studio)
	_status = Label.new()
	_status.text = "Memeriksa update..."
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 17)
	_status.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	vbox.add_child(_status)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(430, 16)
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	var bar_bg: = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.1, 0.14, 0.24)
	bar_bg.corner_radius_top_left = 8
	bar_bg.corner_radius_top_right = 8
	bar_bg.corner_radius_bottom_left = 8
	bar_bg.corner_radius_bottom_right = 8
	bar_bg.border_color = Color(0.85, 0.68, 0.38)
	bar_bg.set_border_width_all(1)
	var bar_fill: = StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.98, 0.55, 0.16)
	bar_fill.corner_radius_top_left = 8
	bar_fill.corner_radius_top_right = 8
	bar_fill.corner_radius_bottom_left = 8
	bar_fill.corner_radius_bottom_right = 8
	_bar.add_theme_stylebox_override("background", bar_bg)
	_bar.add_theme_stylebox_override("fill", bar_fill)
	vbox.add_child(_bar)
	_ver_label = Label.new()
	_ver_label.text = "Emberfall " + BUNDLED_VERSION
	_ver_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ver_label.add_theme_font_size_override("font_size", 13)
	_ver_label.add_theme_color_override("font_color", Color(0.7, 0.74, 0.84))
	vbox.add_child(_ver_label)


func _set_status(text: String, pct: float) -> void :
	if _status:
		_status.text = text
	if _bar:
		_bar.value = clampf(pct, 0.0, 100.0)


func _process(_delta: float) -> void :
	if _downloading and _http and _download_total > 0:
		var got: = _http.get_downloaded_bytes()
		var pct: = clampf(float(got) / float(_download_total) * 100.0, 0.0, 100.0)
		_set_status("Mengunduh update %s... %d%%" % [_target_version, int(pct)], pct)


func _read_state() -> Dictionary:
	var cfg: = ConfigFile.new()
	if cfg.load(STATE_PATH) != OK:
		return {}
	return {
		"label": int(cfg.get_value("update", "label", 0)), 
		"version": str(cfg.get_value("update", "version", "")), 
		"sha256": str(cfg.get_value("update", "sha256", "")), 
	}


func _write_state(label: int, version: String, sha: String) -> void :
	var cfg: = ConfigFile.new()
	cfg.set_value("update", "label", label)
	cfg.set_value("update", "version", version)
	cfg.set_value("update", "sha256", sha)
	cfg.save(STATE_PATH)


func _parse_manifest(body: PackedByteArray) -> Dictionary:
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		return {}
	var m: Dictionary = parsed
	var label: = int(m.get("label", 0))
	var url: = str(m.get("pack_url", ""))
	var sha: = str(m.get("sha256", "")).to_lower()
	var size: = int(m.get("size", 0))
	if label <= 0 or size < 1000000 or sha.length() != 64:
		return {}
	if not (url.begins_with("https://") or url.begins_with("http://127.0.0.1")):
		return {}
	var parts: Array = []
	var raw_parts: Variant = m.get("pack_parts", [])
	if raw_parts is Array:
		for part_url in raw_parts:
			var u: = str(part_url)
			if u.begins_with("https://") or u.begins_with("http://127.0.0.1"):
				parts.append(u)
	return {"label": label, "version": str(m.get("version", "")), 
		"pack_url": url, "pack_parts": parts, "sha256": sha, "size": size}


func _run_update() -> void :


	var state: = _read_state()
	var cached_label: = int(state.get("label", 0))
	if cached_label > _current_label and FileAccess.file_exists(CACHE_PACK):
		if ProjectSettings.load_resource_pack(CACHE_PACK, true):
			_current_label = cached_label
			_current_version = str(state.get("version", _current_version))
			print("APK_UPDATE cached label=", _current_label)
	_ver_label.text = "Emberfall " + _current_version
	_set_status("Memeriksa update...", 8.0)
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_manifest_done)
	var err: = _http.request(_manifest_url + "?ts=" + str(Time.get_unix_time_from_system()))
	if err != OK:
		_enter_game()


func _on_manifest_done(result: int, code: int, _headers: PackedStringArray, 
		body: PackedByteArray) -> void :
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_status("Offline - lanjut versi terpasang", 100.0)
		_enter_game(0.6)
		return
	var m: = _parse_manifest(body)
	if m.is_empty() or int(m["label"]) <= _current_label:
		_set_status("Sudah versi terbaru", 100.0)
		_enter_game(0.4)
		return
	_target_version = str(m["version"])
	_download_total = int(m["size"])
	_set_status("Mengunduh update %s... 0%%" % _target_version, 0.0)
	_http.request_completed.disconnect(_on_manifest_done)
	_http.timeout = 300.0
	_downloading = true
	var parts: Array = m.get("pack_parts", [])
	if not parts.is_empty():
		# Pack di-host terpecah (<25 MB/potongan, limit upload GitHub):
		# unduh berurutan lalu gabung; sha256 file utuh tetap diverifikasi.
		if FileAccess.file_exists(TMP_PACK):
			DirAccess.remove_absolute(TMP_PACK)
		_http.download_file = ""
		_http.request_completed.connect(_on_part_done.bind(m, 0))
		if _http.request(str(parts[0])) != OK:
			_downloading = false
			_enter_game()
		return
	_http.download_file = TMP_PACK
	_http.request_completed.connect(_on_pack_done.bind(m))
	if _http.request(str(m["pack_url"])) != OK:
		_downloading = false
		_enter_game()


func _on_part_done(result: int, code: int, _headers: PackedStringArray, 
		body: PackedByteArray, m: Dictionary, idx: int) -> void :
	var parts: Array = m.get("pack_parts", [])
	var ok: = result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0
	if ok:
		var f: = FileAccess.open(TMP_PACK, FileAccess.READ_WRITE)
		if f == null:
			f = FileAccess.open(TMP_PACK, FileAccess.WRITE)
		ok = f != null
		if ok:
			f.seek_end()
			f.store_buffer(body)
			f.close()
	if not ok:
		_on_pack_done(result, code, _headers, body, m)
		return
	if idx + 1 < parts.size():
		_http.request_completed.disconnect(_on_part_done)
		_http.request_completed.connect(_on_part_done.bind(m, idx + 1))
		if _http.request(str(parts[idx + 1])) != OK:
			_on_pack_done(HTTPRequest.RESULT_CANT_CONNECT, 0, _headers, body, m)
		return
	_on_pack_done(result, code, _headers, body, m)


func _on_pack_done(result: int, code: int, _headers: PackedStringArray, 
		_body: PackedByteArray, m: Dictionary) -> void :
	_downloading = false
	var ok: = result == HTTPRequest.RESULT_SUCCESS and code == 200\
	and FileAccess.file_exists(TMP_PACK)
	if ok:
		var f: = FileAccess.open(TMP_PACK, FileAccess.READ)
		ok = f != null and f.get_length() == int(m["size"])
		if f:
			f.close()
	if ok:
		ok = FileAccess.get_sha256(TMP_PACK) == str(m["sha256"])
	if ok:
		if FileAccess.file_exists(CACHE_PACK):
			DirAccess.remove_absolute(CACHE_PACK)
		ok = DirAccess.rename_absolute(TMP_PACK, CACHE_PACK) == OK
	if ok:
		ok = ProjectSettings.load_resource_pack(CACHE_PACK, true)
	if ok:
		_write_state(int(m["label"]), str(m["version"]), str(m["sha256"]))
		_current_label = int(m["label"])
		_current_version = str(m["version"])
		_ver_label.text = "Emberfall " + _current_version
		_set_status("Update selesai - Emberfall " + _current_version, 100.0)
		print("APK_UPDATE updated label=", _current_label)
		_enter_game(0.8)
	else:
		if FileAccess.file_exists(TMP_PACK):
			DirAccess.remove_absolute(TMP_PACK)
		_set_status("Update gagal - lanjut versi terpasang", 100.0)
		print("APK_UPDATE failed, keep label=", _current_label)
		_enter_game(0.8)


func _enter_game(delay: = 0.0) -> void :
	if _finished:
		return
	_finished = true
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	# QA / screenshot runs skip the account menu (guest, legacy save).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qa-") or a.begins_with("--shot") \
				or a == "--account-guest":
			_goto_main()
			return
	# Hide the update splash (status text + bar) so it does not
	# show through behind the account menu / title screen.
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false
	_show_title()


# Marker for account_menu.gd: this bootstrap owns the title-first
# flow, so the menu must not add its own title overlay (that
# fallback exists for old APK bootstraps, bundled script, whose
# flow a downloaded pack cannot replace).
func _show_title_first() -> void :
	pass


# Title first (Zico 28 Dec 12.36): Continue enters with the
# last-used account on this device (small PIN panel first for
# PIN accounts, 12.44), login is only called from
# the title Account button, and after login the title shows
# again — the login form never appears twice in a row.
func _show_account_menu() -> void :
	var menu_script: GDScript = load("res://scripts/account_menu.gd")
	var menu: Control = menu_script.new()
	menu.finished.connect(func() -> void :
		menu.queue_free()
		_show_title())
	add_child(menu)


func _show_title() -> void :
	var title_script: GDScript = load("res://scripts/title_screen.gd")
	var title: Control = title_script.new()
	title.continue_pressed.connect(func() -> void :
		title.queue_free()
		_goto_main())
	title.new_game_done.connect(func() -> void :
		title.queue_free()
		_goto_main())
	title.account_pressed.connect(func() -> void :
		title.queue_free()
		_show_account_menu())
	add_child(title)
	title.set_version_text("Emberfall " + _current_version)


# Fixture save in a scratch folder for title screenshot/QA so the
# real save is never touched: guest ZYX, Lv.42 Swordmaster.
func _title_fixture() -> void :
	var acct: Node = get_tree().root.get_node_or_null("AccountSystem")
	if acct == null:
		return
	acct.base_dir = "user://title_fixture/"
	DirAccess.make_dir_recursive_absolute("user://title_fixture")
	acct.play_as_guest()
	var cfg: = ConfigFile.new()
	cfg.set_value("player", "lv", 42)
	cfg.set_value("player", "class_key", "hunter")
	cfg.set_value("player", "region_idx", 2)
	cfg.set_value("player", "adv_active", {})
	cfg.set_value("settings", "language", "en")
	cfg.set_value("settings", "cam_near170", false)
	cfg.save(acct.current_save_path())


func _qa_title() -> void :
	_title_fixture()
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false
	var title_script: GDScript = load("res://scripts/title_screen.gd")
	var title: Control = title_script.new()
	add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame
	var ok: bool = title.qa_run()
	var acct: Node = get_tree().root.get_node_or_null("AccountSystem")
	var save_kept: bool = acct != null and FileAccess.file_exists(
		str(acct.current_save_path()))
	print("TITLE_QA save_kept=", save_kept)
	get_tree().quit(0 if ok and save_kept else 1)


# QA harness (--qa-login-title / --qa-title-first): title-first
# flow (Zico 28 Dec 12.36 + small PIN panel 12.44). Old APK host
# (plain Control, no _show_title_first marker) creates the
# account menu first, so the menu must show the title
# immediately, Continue asks the last account's PIN in the small
# panel (wrong PIN stays, Cancel returns, correct PIN enters
# once), Account reveals login once and after that login
# Continue does not ask PIN again. Also Guest (no PIN), no-save,
# and the
# new-bootstrap menu (no overlay, bootstrap owns the title).
# Scratch account folder only; the real save is never touched.
func _qa_login_title() -> void :
	var log: Array = []
	var acct: Node = get_tree().root.get_node_or_null("AccountSystem")
	if acct == null:
		print("TITLE_FIRST_QA FAIL | no AccountSystem")
		get_tree().quit(1)
		return
	acct.base_dir = "user://qa_title_first/"
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(acct.base_dir))
	for f in DirAccess.get_files_at(acct.base_dir):
		DirAccess.remove_absolute(acct.base_dir + f)
	acct.create_account("Zico", "1234", false)
	var seed: = ConfigFile.new()
	seed.set_value("player", "lv", 42)
	seed.set_value("player", "class_key", "hunter")
	seed.set_value("player", "adv_active", {})
	seed.save(acct.save_path_for("zico"))
	seed.save(acct.legacy_save_path())
	# Simulate a fresh launch: session back to default guest,
	# last_username still points at Zico.
	acct.play_as_guest()
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false
	var menu_script: GDScript = load("res://scripts/account_menu.gd")
	# 1) Old host: title first, Continue -> small PIN panel.
	var old_host: = Control.new()
	add_child(old_host)
	var menu: Control = menu_script.new()
	var finished_count: = [0]
	menu.finished.connect(func() -> void : finished_count[0] += 1)
	old_host.add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	log.append("title_first=%s" % str(menu._title_overlay != null))
	log.append("login_not_first=%s" % str(finished_count[0] == 0))
	if menu._title_overlay != null:
		log.append("save_line=%s" % menu._title_overlay._save_line.text)
		log.append("continue_visible=%s" % str(
			menu._title_overlay._continue_btn.visible))
		var t1: Control = menu._title_overlay
		t1._continue_btn.pressed.emit()
		await get_tree().process_frame
		log.append("pin_panel_shown=%s" % str(
			t1._pin_overlay.visible and finished_count[0] == 0))
		t1._pin_edit.text = "9999"
		t1._submit_pin()
		await get_tree().process_frame
		log.append("pin_wrong_stays=%s" % str(
			t1._pin_overlay.visible and finished_count[0] == 0
			and t1._pin_edit.text == ""))
		t1._hide_pin()
		log.append("pin_cancel_back=%s" % str(
			not t1._pin_overlay.visible and finished_count[0] == 0))
		t1._continue_btn.pressed.emit()
		await get_tree().process_frame
		t1._pin_edit.text = "1234"
		t1._submit_pin()
		await get_tree().process_frame
	log.append("pin_correct_once=%s" % str(finished_count[0] == 1))
	log.append("session_last_account=%s" % str(
		str(acct.current_username) == "zico"))
	old_host.queue_free()
	await get_tree().process_frame
	# 2) Old host: title -> Account -> login -> title -> Continue
	#    (no second PIN: login already verified this session).
	acct.set_meta("pin_verified_for", "")
	var old_host2: = Control.new()
	add_child(old_host2)
	var menu2: Control = menu_script.new()
	var finished2: = [0]
	menu2.finished.connect(func() -> void : finished2[0] += 1)
	old_host2.add_child(menu2)
	await get_tree().process_frame
	await get_tree().process_frame
	if menu2._title_overlay != null:
		menu2._title_overlay.account_pressed.emit()
		await get_tree().process_frame
	log.append("account_shows_login=%s" % str(
		menu2._title_overlay == null and finished2[0] == 0))
	menu2._mode = "login"
	menu2._user_edit.text = "Zico"
	menu2._pin_edit.text = "1234"
	menu2._on_primary()
	await get_tree().process_frame
	await get_tree().process_frame
	log.append("login_back_to_title=%s" % str(
		menu2._title_overlay != null and finished2[0] == 0))
	if menu2._title_overlay != null:
		menu2._title_overlay._continue_btn.pressed.emit()
		await get_tree().process_frame
		log.append("login_no_second_pin=%s" % str(
			finished2[0] == 1))
	log.append("login_continue_once=%s" % str(finished2[0] == 1))
	old_host2.queue_free()
	await get_tree().process_frame
	# 3) Old host: title -> Account -> Guest -> title (guest line).
	var old_host3: = Control.new()
	add_child(old_host3)
	var menu3: Control = menu_script.new()
	var finished3: = [0]
	menu3.finished.connect(func() -> void : finished3[0] += 1)
	old_host3.add_child(menu3)
	await get_tree().process_frame
	await get_tree().process_frame
	if menu3._title_overlay != null:
		menu3._title_overlay.account_pressed.emit()
		await get_tree().process_frame
	menu3._on_guest()
	await get_tree().process_frame
	await get_tree().process_frame
	log.append("guest_back_to_title=%s" % str(
		menu3._title_overlay != null and finished3[0] == 0))
	log.append("guest_remembered=%s" % str(acct.last_username() == ""))
	if menu3._title_overlay != null and menu3._title_overlay._continue_btn.visible:
		menu3._title_overlay._continue_btn.pressed.emit()
		await get_tree().process_frame
		log.append("guest_continue_no_pin=%s" % str(finished3[0] == 1))
	else:
		log.append("guest_continue_no_pin=false")
	old_host3.queue_free()
	await get_tree().process_frame
	# 4) New host (this bootstrap): menu has no overlay, login
	# finishes once and the bootstrap shows the title.
	var menu4: Control = menu_script.new()
	var finished4: = [0]
	menu4.finished.connect(func() -> void : finished4[0] += 1)
	add_child(menu4)
	await get_tree().process_frame
	await get_tree().process_frame
	log.append("new_host_no_overlay=%s" % str(menu4._title_overlay == null))
	menu4._mode = "login"
	menu4._user_edit.text = "Zico"
	menu4._pin_edit.text = "1234"
	menu4._on_primary()
	await get_tree().process_frame
	log.append("new_host_login_once=%s" % str(finished4[0] == 1))
	menu4.queue_free()
	await get_tree().process_frame
	# 5) No save at all: Continue hidden on the title.
	acct.base_dir = "user://qa_title_first_empty/"
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(acct.base_dir))
	for f in DirAccess.get_files_at(acct.base_dir):
		DirAccess.remove_absolute(acct.base_dir + f)
	acct.play_as_guest()
	var title_script: GDScript = load("res://scripts/title_screen.gd")
	var title5: Control = title_script.new()
	add_child(title5)
	await get_tree().process_frame
	await get_tree().process_frame
	log.append("no_save_continue_hidden=%s" % str(
		not title5._continue_btn.visible))
	log.append("no_save_line=%s" % title5._save_line.text)
	title5.queue_free()
	for f in DirAccess.get_files_at("user://qa_title_first/"):
		DirAccess.remove_absolute("user://qa_title_first/" + f)
	var ok: = true
	for entry in log:
		if str(entry).ends_with("=false"):
			ok = false
	print("TITLE_FIRST_QA ", "PASS" if ok else "FAIL", " | ", " | ".join(log))
	get_tree().quit(0 if ok else 1)


func _shot_title(path: String) -> void :
	_title_fixture()
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false
	var title_script: GDScript = load("res://scripts/title_screen.gd")
	var title: Control = title_script.new()
	add_child(title)
	title.set_version_text("Emberfall " + _current_version)
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	img.save_png(path)
	print("TITLE_SHOT saved=", path, " size=", img.get_size())
	get_tree().quit(0)


# Transition guard (v1.6): v1.4/v1.5 shipped a main.gd parse error
# (hero_name referenced inside the MapView inner class), so entering
# the game loaded an empty Node2D over the green clear colour — a
# blank screen with no message. Never change scene blind: verify the
# main script loads first, show a loading overlay that survives the
# scene change (main.gd frees it on its first _process frame), and
# if anything fails, stay on a screen that says so with a retry.
func _goto_main() -> void :
	var main_script: Variant = load("res://scripts/main.gd")
	if main_script == null:
		_show_transition_error()
		return
	_show_loading_overlay()
	# Let the overlay actually present before the heavy synchronous
	# main-scene load blocks the main thread.
	await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().change_scene_to_file(MAIN_SCENE) != OK:
		_show_transition_error()


func _show_loading_overlay() -> void :
	if get_tree().root.get_node_or_null("EmberfallLoadingOverlay") != null:
		return
	var layer: = CanvasLayer.new()
	layer.name = "EmberfallLoadingOverlay"
	layer.layer = 128
	var bg: = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.027, 0.063, 0.122)
	layer.add_child(bg)
	var label: = Label.new()
	label.name = "LoadingLabel"
	label.text = "Loading Emberfall..."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	layer.add_child(label)
	get_tree().root.add_child(layer)
	# Watchdog: if the main scene never takes over, say so instead
	# of sitting on a silent blank screen.
	var watchdog: = Timer.new()
	watchdog.wait_time = 25.0
	watchdog.one_shot = true
	watchdog.autostart = true
	layer.add_child(watchdog)
	watchdog.timeout.connect(func() -> void :
		label.text = "Loading is taking too long.\nClose and reopen the game; your save is safe.")


func _show_transition_error() -> void :
	var layer: Node = get_tree().root.get_node_or_null("EmberfallLoadingOverlay")
	if layer == null:
		_show_loading_overlay()
		layer = get_tree().root.get_node_or_null("EmberfallLoadingOverlay")
	if layer != null:
		var label: Label = layer.get_node_or_null("LoadingLabel")
		if label != null:
			label.text = "Could not load the game world.\nClose and reopen the game; your save is safe."
	push_error("Emberfall: main scene failed to load, staying on error screen")


func _qa_account() -> void :
	# Headless logic test on a scratch folder: create, wrong PIN,
	# duplicate, per-account save separation, legacy claim copy.
	var acct: Node = get_tree().root.get_node_or_null("AccountSystem")
	var log: Array = []
	if acct == null:
		print("ACCOUNT_QA FAIL | no AccountSystem autoload")
		get_tree().quit(1)
		return
	acct.base_dir = "user://qa_account_test/"
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(acct.base_dir))
	for f in DirAccess.get_files_at(acct.base_dir):
		DirAccess.remove_absolute(acct.base_dir + f)
	# Seed a legacy guest save.
	var legacy: = ConfigFile.new()
	legacy.set_value("player", "lv", 7)
	legacy.save(acct.legacy_save_path())
	var created: Dictionary = acct.create_account("Zico", "1234", true)
	log.append("create=%s" % str(bool(created.get("ok", false))))
	log.append("claimed=%s" % str(bool(created.get("claimed_legacy", false))))
	var claimed_cfg: = ConfigFile.new()
	log.append("claim_lv=%s" % str(claimed_cfg.load(
		acct.save_path_for("zico")) == OK
		and int(claimed_cfg.get_value("player", "lv", 0)) == 7))
	log.append("legacy_kept=%s" % str(FileAccess.file_exists(
		acct.legacy_save_path())))
	log.append("dup_rejected=%s" % str(not bool(
		acct.create_account("zico", "9999", false).get("ok", true))))
	log.append("wrong_pin_rejected=%s" % str(not bool(
		acct.login("zico", "0000").get("ok", true))))
	log.append("login_ok=%s" % str(bool(
		acct.login("ZICO", "1234").get("ok", false))))
	log.append("session_save=%s" % str(acct.current_save_path()
		== acct.save_path_for("zico")))
	var second: Dictionary = acct.create_account("alt_1", "abcd", true)
	log.append("second_create=%s" % str(bool(second.get("ok", false))))
	log.append("second_no_claim=%s" % str(not bool(
		second.get("claimed_legacy", true))))
	log.append("saves_separate=%s" % str(acct.save_path_for("alt_1")
		!= acct.save_path_for("zico")
		and not FileAccess.file_exists(acct.save_path_for("alt_1"))))
	log.append("bad_name_rejected=%s" % str(not bool(
		acct.create_account("a b", "1234", false).get("ok", true))))
	log.append("short_pin_rejected=%s" % str(not bool(
		acct.create_account("valid_name", "12", false).get("ok", true))))
	var record: Dictionary = acct.export_account_record("zico")
	log.append("record=%s" % str(str(record.get("username", "")) == "zico"
		and str(record.get("origin", "")) == "local"
		and str(record.get("pin_hash", "")).length() == 64))
	acct.play_as_guest()
	log.append("guest_legacy=%s" % str(acct.current_save_path()
		== acct.legacy_save_path() and acct.hero_name() == "ZYX"))
	for f in DirAccess.get_files_at(acct.base_dir):
		DirAccess.remove_absolute(acct.base_dir + f)
	var ok: = not log.has("create=false") and not log.has("claimed=false")\
		and not log.has("claim_lv=false") and not log.has("legacy_kept=false")\
		and not log.has("dup_rejected=false")\
		and not log.has("wrong_pin_rejected=false")\
		and not log.has("login_ok=false") and not log.has("session_save=false")\
		and not log.has("second_create=false")\
		and not log.has("second_no_claim=false")\
		and not log.has("saves_separate=false")\
		and not log.has("bad_name_rejected=false")\
		and not log.has("short_pin_rejected=false")\
		and not log.has("record=false") and not log.has("guest_legacy=false")
	print("ACCOUNT_QA ", "PASS" if ok else "FAIL", " | ", " | ".join(log))
	get_tree().quit(0 if ok else 1)




func _qa_apk37() -> void :
	var log: Array = []
	var good: = _parse_manifest(JSON.stringify({
		"label": 1, "version": "v1.0", 
		"pack_url": "https://adriann22451-code.github.io/Emberfall/index_emberfall_v1_0.pck", 
		"sha256": "a".repeat(64), "size": 24880493}).to_utf8_buffer())
	log.append("manifest_ok=%s" % str(int(good.get("label", 0)) == 1))
	log.append("manifest_bad_ditolak=%s" % str(_parse_manifest(
		"{\"label\":28}".to_utf8_buffer()).is_empty()))
	log.append("manifest_http_ditolak=%s" % str(_parse_manifest(JSON.stringify({
		"label": 1, "pack_url": "http://contoh.com/x.pck", 
		"sha256": "a".repeat(64), "size": 2000000}).to_utf8_buffer()).is_empty()))
	var tmp: = "user://qa_apk37.bin"
	var f: = FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("emberfall")
	f.close()
	log.append("sha256=%s" % str(FileAccess.get_sha256(tmp) == 
		"emberfall".sha256_text()))
	DirAccess.remove_absolute(tmp)
	log.append("bundled=%d/%s" % [BUNDLED_LABEL, BUNDLED_VERSION])
	log.append("logo=%s" % str(ResourceLoader.exists(
		"res://assets/android/emberfall_logo_512.jpg")))
	log.append("splash=%s" % str(_status != null and _bar != null))
	var ok: = not log.has("manifest_ok=false")\
	and not log.has("manifest_bad_ditolak=false")\
	and not log.has("manifest_http_ditolak=false")\
	and not log.has("sha256=false") and not log.has("logo=false")\
	and not log.has("splash=false")
	print("APK37_QA ", "PASS" if ok else "FAIL", " | ", " | ".join(log))
	get_tree().quit(0 if ok else 1)


func _shot_apk37() -> void :
	var dir: = "res://shots_emberfall27/frames_apk37"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var states: = [
		["Memeriksa update...", 8.0, "cek"], 
		["Mengunduh update v1.0... 47%", 47.0, "unduh"], 
		["Update selesai - Emberfall v1.0", 100.0, "selesai"], 
	]
	_ver_label.text = "Emberfall " + BUNDLED_VERSION
	for s in states:
		_set_status(str(s[0]), float(s[1]))
		if str(s[2]) == "selesai":
			_ver_label.text = "Emberfall v1.0"
		await get_tree().create_timer(0.35).timeout
		get_viewport().get_texture().get_image().save_png(
			ProjectSettings.globalize_path(
				"res://shots_emberfall27/apk-update-%s-20261226-1430-1600x720.png"
				%str(s[2])))

	_ver_label.text = "Emberfall " + BUNDLED_VERSION
	for i in range(24):
		var pct: = float(i) / 23.0 * 100.0
		if i < 3:
			_set_status("Memeriksa update...", 8.0)
		elif i < 21:
			_set_status("Mengunduh update v1.0... %d%%" % int(pct), pct)
		else:
			_ver_label.text = "Emberfall v1.0"
			_set_status("Update selesai - Emberfall v1.0", 100.0)
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(
			ProjectSettings.globalize_path("%s/apk37-%02d.png" % [dir, i]))
	print("SHOT_APK37 done vp=", get_viewport_rect().size)
	get_tree().quit(0)
