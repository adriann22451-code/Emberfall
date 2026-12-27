extends Node
## SavePersistence — Emberfall web save hardening (drop-in autoload).
##
## Problem it fixes: on web, user:// is an in-memory filesystem backed by
## IndexedDB. Writes reach IndexedDB asynchronously, so a reload / tab close
## right after saving can lose progress. The game currently writes
## user://monster_hunt_online.cfg with no explicit flush, no persistence
## check, and no backup copy.
##
## What this does, with zero changes to main.gd:
## 1. On boot (autoload _ready runs before the main scene), if the save file
##    is missing or older than the localStorage mirror, restore it.
## 2. Every 15 s, if the save file changed, mirror it synchronously to
##    localStorage (base64) — setItem persists immediately, no flush race.
## 3. On focus-out / close request, mirror + ask Emscripten to syncfs.
##
## Install: copy to res://scripts/save_persistence.gd in the SOURCE project
## (the GitHub repo only contains exports, no .gd source), then add autoload
## "SavePersistence" -> res://scripts/save_persistence.gd in Project Settings.
## Optional but better: call SavePersistence.persist_after_save() at the end
## of save_game() in main.gd so every save mirrors instantly, not on timer.

const SAVE_PATH := "user://monster_hunt_online.cfg"
const LS_KEY := "emberfall_save_cfg_b64"
const LS_META_KEY := "emberfall_save_cfg_meta"
# v1.2 local accounts: also mirror the accounts file and every
# per-account save (emberfall_save_<username>.cfg), one LS key each.
const EXTRA_FILES := ["emberfall_accounts.cfg"]
const EXTRA_PREFIX := "emberfall_save_"
const LS_MIRROR_PREFIX := "emberfall_mirror_"
const CHECK_INTERVAL_SEC := 15.0

var _last_mirrored_hash: String = ""
var _last_mirrored_hashes: Dictionary = {}
var _timer: Timer


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_restore_from_local_storage_if_needed()
	_restore_extra_mirrors()
	_last_mirrored_hash = _file_hash(SAVE_PATH)
	for path in _extra_paths():
		_last_mirrored_hashes[path] = _file_hash(path)
	_timer = Timer.new()
	_timer.wait_time = CHECK_INTERVAL_SEC
	_timer.autostart = true
	_timer.timeout.connect(_on_check_timer)
	add_child(_timer)
	if not OS.is_userfs_persistent():
		push_warning("SavePersistence: userfs not persistent (private mode / storage blocked); localStorage mirror is the only copy.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		persist_after_save()


## Call right after the game writes its save. Safe on non-web (no-op).
func persist_after_save() -> void:
	if not OS.has_feature("web"):
		return
	_mirror_to_local_storage()
	_mirror_extra_files()
	_flush_web_fs()


func _on_check_timer() -> void:
	var h := _file_hash(SAVE_PATH)
	if h != "" and h != _last_mirrored_hash:
		persist_after_save()
		return
	for path in _extra_paths():
		var eh := _file_hash(path)
		if eh != "" and eh != str(_last_mirrored_hashes.get(path, "")):
			persist_after_save()
			return


func _extra_paths() -> Array:
	var out: Array = []
	for name in EXTRA_FILES:
		out.append("user://" + name)
	var dir := DirAccess.open("user://")
	if dir != null:
		for f in dir.get_files():
			if f.begins_with(EXTRA_PREFIX) and f.ends_with(".cfg"):
				out.append("user://" + f)
	return out


func _ls_key_for(path: String) -> String:
	return LS_MIRROR_PREFIX + path.get_file().replace(".", "_")


func _mirror_extra_files() -> void:
	for path in _extra_paths():
		if not FileAccess.file_exists(path):
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			continue
		var key := _ls_key_for(path)
		var meta := "%d|%d|%s" % [int(Time.get_unix_time_from_system()),
			bytes.size(), _file_hash(path)]
		JavaScriptBridge.eval(
			"try{localStorage.setItem('%s','%s');localStorage.setItem('%s','%s');}catch(e){}"
			% [key, Marshalls.raw_to_base64(bytes), key + "_meta", meta]
		)
		_last_mirrored_hashes[path] = _file_hash(path)


func _restore_extra_mirrors() -> void:
	var keys_json := str(JavaScriptBridge.eval(
		"(function(){try{var out=[];for(var i=0;i<localStorage.length;i++){var k=localStorage.key(i);if(k&&k.indexOf('%s')===0&&k.slice(-5)!=='_meta')out.push(k);}return JSON.stringify(out);}catch(e){return '[]';}})()"
		% LS_MIRROR_PREFIX
	))
	var keys: Variant = JSON.parse_string(keys_json)
	if not (keys is Array):
		return
	for key_v in keys:
		var key := str(key_v)
		# emberfall_mirror_<filename with . as _> -> user://<filename>
		var fname := key.trim_prefix(LS_MIRROR_PREFIX)
		var dot := fname.rfind("_cfg")
		if dot < 0:
			continue
		fname = fname.substr(0, dot) + ".cfg"
		var path := "user://" + fname
		var meta := str(JavaScriptBridge.eval(
			"(function(){try{return localStorage.getItem('%s')||'';}catch(e){return '';}})()"
			% (key + "_meta")
		))
		var parts := meta.split("|")
		var mirror_time := int(parts[0]) if parts.size() >= 1 else 0
		var mirror_hash := parts[2] if parts.size() >= 3 else ""
		var file_exists := FileAccess.file_exists(path)
		if file_exists and _file_hash(path) == mirror_hash:
			continue
		var file_time := int(FileAccess.get_modified_time(path)) if file_exists else 0
		if file_exists and file_time > mirror_time:
			continue
		var b64 := str(JavaScriptBridge.eval(
			"(function(){try{return localStorage.getItem('%s')||'';}catch(e){return '';}})()" % key
		))
		var bytes := Marshalls.base64_to_raw(b64)
		if bytes.is_empty():
			continue
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			continue
		f.store_buffer(bytes)
		f.close()
		print("SavePersistence: restored %s from localStorage mirror (%d bytes)"
			% [fname, bytes.size()])


func _file_hash(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


func _mirror_to_local_storage() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var bytes := FileAccess.get_file_as_bytes(SAVE_PATH)
	if bytes.is_empty():
		return false
	var b64 := Marshalls.raw_to_base64(bytes)
	var meta := "%d|%d|%s" % [int(Time.get_unix_time_from_system()), bytes.size(), _file_hash(SAVE_PATH)]
	# base64 + the meta format contain no quotes/backslashes, safe to inline.
	JavaScriptBridge.eval(
		"try{localStorage.setItem('%s','%s');localStorage.setItem('%s','%s');}catch(e){}"
		% [LS_KEY, b64, LS_META_KEY, meta]
	)
	_last_mirrored_hash = _file_hash(SAVE_PATH)
	return true


func _restore_from_local_storage_if_needed() -> void:
	var b64 := str(JavaScriptBridge.eval(
		"(function(){try{return localStorage.getItem('%s')||'';}catch(e){return '';}})()" % LS_KEY
	))
	if b64 == "":
		return
	var meta := str(JavaScriptBridge.eval(
		"(function(){try{return localStorage.getItem('%s')||'';}catch(e){return '';}})()" % LS_META_KEY
	))
	var parts := meta.split("|")
	var mirror_time := int(parts[0]) if parts.size() >= 1 else 0
	var mirror_hash := parts[2] if parts.size() >= 3 else ""
	var file_exists := FileAccess.file_exists(SAVE_PATH)
	if file_exists and _file_hash(SAVE_PATH) == mirror_hash:
		return # already in sync
	var file_time := int(FileAccess.get_modified_time(SAVE_PATH)) if file_exists else 0
	if file_exists and file_time > mirror_time:
		return # on-disk save is newer; timer will mirror it
	var bytes := Marshalls.base64_to_raw(b64)
	if bytes.is_empty():
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("SavePersistence: cannot write restored save, err=%d" % FileAccess.get_open_error())
		return
	f.store_buffer(bytes)
	f.close()
	_flush_web_fs()
	print("SavePersistence: restored save from localStorage mirror (%d bytes)" % bytes.size())


func _flush_web_fs() -> void:
	# Best effort: ask Emscripten IDBFS to flush now instead of racing reload.
	JavaScriptBridge.eval(
		"try{if(window.FS&&FS.syncfs){FS.syncfs(false,function(e){});}}catch(e){}"
	)
