extends Node
## AccountSystem — Emberfall local (offline) accounts, v1.2.
##
## There is no game server yet, so an "account" here is a local profile on
## this device / browser origin only: username + PIN (salted, iterated
## SHA-256 hash — the PIN itself is never stored), with its own save file.
## The UI says this honestly; nothing here talks to a network.
##
## Migration-ready by design (server accounts come later):
## - username is the stable identity (lowercase key, display name kept).
## - Each account record is a flat, JSON-exportable dictionary
##   (see export_account_record) with account_version + origin="local",
##   so a future server can import it as-is and re-hash the PIN there.
## - Each account's progress is one self-contained ConfigFile save
##   (user://emberfall_save_<username>.cfg) in the same format the game
##   already writes, so it can be uploaded per account later.
## - The pre-account save (user://monster_hunt_online.cfg) stays the
##   Guest save. Creating an account can claim (copy) that progress into
##   the new account; the guest file itself is never deleted or moved.

const LEGACY_SAVE_NAME := "monster_hunt_online.cfg"
const ACCOUNTS_NAME := "emberfall_accounts.cfg"
const ACCOUNT_SAVE_PREFIX := "emberfall_save_"
const ACCOUNT_VERSION := 1
const HASH_ROUNDS := 4096

# Overridable for headless QA (tests point this at a scratch folder).
var base_dir := "user://"

var current_username := "" # "" = guest
var current_display := "ZYX"
var is_guest := true


func accounts_path() -> String:
	return base_dir + ACCOUNTS_NAME


func legacy_save_path() -> String:
	return base_dir + LEGACY_SAVE_NAME


func save_path_for(username: String) -> String:
	var key := username.strip_edges().to_lower()
	if key == "":
		return legacy_save_path()
	return base_dir + ACCOUNT_SAVE_PREFIX + key + ".cfg"


func current_save_path() -> String:
	return save_path_for(current_username)


func hero_name() -> String:
	return current_display if current_display != "" else "ZYX"


func _load_accounts() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(accounts_path()) # missing file = no accounts yet, fine
	return cfg


func _section(username: String) -> String:
	return "account:" + username.strip_edges().to_lower()


func account_exists(username: String) -> bool:
	return _load_accounts().has_section(_section(username))


func list_accounts() -> Array:
	var cfg := _load_accounts()
	var out: Array = []
	for section in cfg.get_sections():
		if section.begins_with("account:"):
			out.append(str(cfg.get_value(section, "display", section.trim_prefix("account:"))))
	out.sort()
	return out


func last_username() -> String:
	return str(_load_accounts().get_value("meta", "last_username", ""))


func has_legacy_save() -> bool:
	return FileAccess.file_exists(legacy_save_path())


func legacy_claimed_by() -> String:
	return str(_load_accounts().get_value("meta", "legacy_claimed_by", ""))


func validate_username(username: String) -> String:
	var name := username.strip_edges()
	if name.length() < 3 or name.length() > 16:
		return "Username must be 3-16 characters."
	for i in name.length():
		var c := name[i]
		var ok := (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") \
			or (c >= "0" and c <= "9") or c == "_"
		if not ok:
			return "Username may only use letters, numbers and _."
	return ""


func validate_pin(pin: String) -> String:
	if pin.length() < 4 or pin.length() > 32:
		return "PIN must be 4-32 characters."
	return ""


func _hash_pin(salt: String, pin: String) -> String:
	var h := (salt + ":" + pin).sha256_text()
	for i in HASH_ROUNDS - 1:
		h = (h + ":" + salt).sha256_text()
	return h


func _new_salt() -> String:
	var crypto := Crypto.new()
	return crypto.generate_random_bytes(16).hex_encode()


func _set_session(username: String, display: String) -> void:
	current_username = username.strip_edges().to_lower()
	current_display = display
	is_guest = current_username == ""
	var cfg := _load_accounts()
	cfg.set_value("meta", "last_username", current_username)
	cfg.save(accounts_path())


func play_as_guest() -> Dictionary:
	current_username = ""
	current_display = "ZYX"
	is_guest = true
	return {"ok": true, "error": ""}


## Create a local account. If claim_legacy and an unclaimed guest save
## exists, copy it into the new account's save slot (guest file kept).
func create_account(username: String, pin: String, claim_legacy: bool) -> Dictionary:
	var name := username.strip_edges()
	var err := validate_username(name)
	if err != "":
		return {"ok": false, "error": err}
	err = validate_pin(pin)
	if err != "":
		return {"ok": false, "error": err}
	var cfg := _load_accounts()
	var section := _section(name)
	if cfg.has_section(section):
		return {"ok": false, "error": "That username is already taken on this device."}
	var salt := _new_salt()
	cfg.set_value(section, "display", name)
	cfg.set_value(section, "salt", salt)
	cfg.set_value(section, "pin_hash", _hash_pin(salt, pin))
	cfg.set_value(section, "account_version", ACCOUNT_VERSION)
	cfg.set_value(section, "origin", "local")
	cfg.set_value(section, "created_unix", int(Time.get_unix_time_from_system()))
	cfg.set_value(section, "save_file", ACCOUNT_SAVE_PREFIX + name.to_lower() + ".cfg")
	var claimed := false
	if claim_legacy and has_legacy_save() and legacy_claimed_by() == "":
		var bytes := FileAccess.get_file_as_bytes(legacy_save_path())
		if not bytes.is_empty():
			var f := FileAccess.open(save_path_for(name), FileAccess.WRITE)
			if f != null:
				f.store_buffer(bytes)
				f.close()
				claimed = true
				cfg.set_value("meta", "legacy_claimed_by", name.to_lower())
	if cfg.save(accounts_path()) != OK:
		return {"ok": false, "error": "Could not save the account on this device."}
	_set_session(name, name)
	return {"ok": true, "error": "", "claimed_legacy": claimed}


func login(username: String, pin: String) -> Dictionary:
	var name := username.strip_edges()
	var cfg := _load_accounts()
	var section := _section(name)
	if not cfg.has_section(section):
		return {"ok": false, "error": "No account with that username on this device."}
	var salt := str(cfg.get_value(section, "salt", ""))
	var expected := str(cfg.get_value(section, "pin_hash", ""))
	if salt == "" or _hash_pin(salt, pin) != expected:
		return {"ok": false, "error": "Wrong PIN. Try again."}
	_set_session(name, str(cfg.get_value(section, "display", name)))
	return {"ok": true, "error": ""}


## Flat record for a future server import. Contains no PIN, only the
## salted hash (a server should still ask the player to set a password
## on first online login rather than trusting a device-side hash).
func export_account_record(username: String) -> Dictionary:
	var cfg := _load_accounts()
	var section := _section(username)
	if not cfg.has_section(section):
		return {}
	return {
		"username": username.strip_edges().to_lower(),
		"display": str(cfg.get_value(section, "display", username)),
		"account_version": int(cfg.get_value(section, "account_version", ACCOUNT_VERSION)),
		"origin": str(cfg.get_value(section, "origin", "local")),
		"created_unix": int(cfg.get_value(section, "created_unix", 0)),
		"save_file": str(cfg.get_value(section, "save_file", "")),
		"salt": str(cfg.get_value(section, "salt", "")),
		"pin_hash": str(cfg.get_value(section, "pin_hash", "")),
	}
