extends Node

signal sync_status_changed(status: String)

const LOCAL_SAVE_PATH := "user://bluey_save_v1.json"
const META_SAVE_PATH := "user://bluey_cloud_meta_v1.json"
const SECURE_META_PATH := "user://bluey_cloud_meta_v2.enc"
const DEFAULT_BACKEND_URL := "https://143.47.116.241.nip.io"
const _APP_STORAGE_SALT := "bluey-holiday-adventure::masvs-storage-v2::com.keyvansilverio.blueyholiday"

var backend_base_url: String = DEFAULT_BACKEND_URL
var _backend_explicitly_configured: bool = false
var device_id: String = ""
var access_token: String = ""
var profile_id: String = ""
var family_code: String = ""
var save_version: int = 0
var sync_status: String = "offline"

var _http: HTTPRequest
var _busy: bool = false
var _storage_passphrase_override: String = ""


static func validate_backend_url(raw_url: String, enforce_https: bool = not OS.is_debug_build()) -> String:
	var trimmed := raw_url.strip_edges()
	if trimmed.is_empty():
		return ""
	if trimmed.contains(".."):
		return ""
	for i in trimmed.length():
		var code := trimmed.unicode_at(i)
		if code <= 32 or code == 127:
			return ""
	if trimmed.contains("@") or trimmed.contains("?") or trimmed.contains("#"):
		return ""

	var lower := trimmed.to_lower()
	var scheme := ""
	var rest := ""
	if lower.begins_with("https://"):
		scheme = "https"
		rest = trimmed.substr(8)
	elif lower.begins_with("http://"):
		scheme = "http"
		rest = trimmed.substr(7)
	else:
		return ""

	if rest.is_empty():
		return ""

	var slash_idx := rest.find("/")
	var authority := rest if slash_idx == -1 else rest.substr(0, slash_idx)
	var path_part := "" if slash_idx == -1 else rest.substr(slash_idx)
	if authority.is_empty():
		return ""

	var host := authority
	if authority.begins_with("["):
		var close_bracket := authority.find("]")
		if close_bracket <= 1:
			return ""
		host = authority.substr(1, close_bracket - 1)
		var after_bracket := authority.substr(close_bracket + 1)
		if not after_bracket.is_empty():
			if not after_bracket.begins_with(":") or not _is_valid_port(after_bracket.substr(1)):
				return ""
	else:
		var colon_idx := authority.find(":")
		if colon_idx != -1:
			if authority.find(":", colon_idx + 1) != -1:
				return ""
			host = authority.substr(0, colon_idx)
			var port_str := authority.substr(colon_idx + 1)
			if not _is_valid_port(port_str):
				return ""

	var host_lower := host.to_lower()
	if host_lower.is_empty():
		return ""

	if enforce_https and scheme == "http":
		var is_local_dev := host_lower == "localhost" or host_lower == "127.0.0.1" or host_lower == "10.0.2.2"
		if not is_local_dev:
			return ""

	var normalized := "%s://%s%s" % [scheme, authority, path_part]
	while normalized.ends_with("/"):
		normalized = normalized.substr(0, normalized.length() - 1)
	return normalized


static func _is_valid_port(port_str: String) -> bool:
	if port_str.is_empty() or not port_str.is_valid_int():
		return false
	var port := port_str.to_int()
	return port >= 1 and port <= 65535


static func format_sync_error(response_code: int, lang: String = "pt-BR") -> String:
	var use_en := lang.to_lower().begins_with("en")
	match response_code:
		0:
			return "No cloud connection. Progress saved on device." if use_en else "Sem conexão com a nuvem. Progresso salvo no dispositivo."
		400, 422:
			return "Could not validate adventure save data." if use_en else "Não foi possível validar os dados da aventura."
		401, 403:
			return "Session expired. Please reconnect your family account." if use_en else "Sessão expirada. Reconecte a conta da família."
		404:
			return "Cloud save not found yet." if use_en else "Progresso na nuvem ainda não encontrado."
		409:
			return "Save version conflict. Please sync again." if use_en else "Conflito de versão do progresso. Tente sincronizar novamente."
		429:
			return "Too many sync attempts. Please wait a moment and try again." if use_en else "Muitas tentativas seguidas. Aguarde um momento e tente novamente."
		_:
			if response_code >= 500:
				return "Cloud service temporarily unavailable. Try again later." if use_en else "Serviço na nuvem indisponível no momento. Tente mais tarde."
			return "Could not sync progress right now." if use_en else "Não foi possível sincronizar o progresso agora."


func set_storage_passphrase_override(passphrase: String) -> void:
	_storage_passphrase_override = passphrase


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_load_meta()
	if device_id.is_empty():
		device_id = _generate_device_id()
		_save_meta()
	load_local()


func _get_game_state() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/GameState")
	var main_loop := Engine.get_main_loop()
	if main_loop is SceneTree and main_loop.root != null:
		return main_loop.root.get_node_or_null("GameState")
	return null


func save_local() -> void:
	var gs := _get_game_state()
	if gs == null:
		return
	var payload: Dictionary = gs.to_save_dict()
	var file := FileAccess.open(LOCAL_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func load_local() -> void:
	var gs := _get_game_state()
	if gs == null:
		return
	if not FileAccess.file_exists(LOCAL_SAVE_PATH):
		return
	var file := FileAccess.open(LOCAL_SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		gs.load_from_save_dict(parsed)


func configure_backend(base_url: String) -> void:
	backend_base_url = validate_backend_url(base_url)
	_backend_explicitly_configured = true
	_save_meta()
	if backend_base_url.is_empty():
		_set_status("offline")


func clear_session() -> void:
	access_token = ""
	profile_id = ""
	family_code = ""
	save_version = 0
	_remove_user_file(SECURE_META_PATH)
	_remove_user_file(META_SAVE_PATH)


func delete_cloud_account() -> bool:
	var deleted_remote := true
	var safe_base := validate_backend_url(backend_base_url)
	if not safe_base.is_empty() and not access_token.is_empty() and _http != null:
		var res := await _request_json(HTTPClient.METHOD_DELETE, "/v1/auth/me", null, true)
		deleted_remote = bool(res.get("ok", false))
	clear_session()
	_remove_user_file(LOCAL_SAVE_PATH)
	_set_status("offline")
	return deleted_remote


func sync_with_cloud() -> void:
	save_local()
	if backend_base_url.is_empty():
		_set_status("offline")
		return
	if _busy:
		return
	_busy = true
	_set_status("syncing")
	await _run_sync_flow()
	_busy = false


func pair_family_code(code: String) -> void:
	save_local()
	var clean_code := code.strip_edges().to_upper()
	if backend_base_url.is_empty() or clean_code.is_empty():
		_set_status("error" if not backend_base_url.is_empty() else "offline")
		return
	if _busy:
		return
	_busy = true
	_set_status("syncing")

	var res := await _request_json(
		HTTPClient.METHOD_POST,
		"/v1/auth/pair",
		{"device_id": device_id, "family_code": clean_code},
		false
	)
	if not res.ok:
		_set_status("error")
		_busy = false
		return

	var data: Dictionary = res.data
	access_token = str(data.get("access_token", ""))
	profile_id = str(data.get("profile_id", ""))
	family_code = str(data.get("family_code", clean_code))
	save_version = 0
	_save_meta()

	await _pull_and_push_save()
	_busy = false


func _run_sync_flow() -> void:
	if access_token.is_empty():
		var auth_res := await _request_json(
			HTTPClient.METHOD_POST,
			"/v1/auth/guest",
			{"device_id": device_id, "platform": "android"},
			false
		)
		if not auth_res.ok:
			_set_status("error")
			return
		var auth_data: Dictionary = auth_res.data
		access_token = str(auth_data.get("access_token", ""))
		profile_id = str(auth_data.get("profile_id", ""))
		family_code = str(auth_data.get("family_code", ""))
		_save_meta()

	await _pull_and_push_save()


func _pull_and_push_save() -> void:
	var get_res := await _request_json(HTTPClient.METHOD_GET, "/v1/saves/me", null, true)
	if get_res.code == 401:
		access_token = ""
		var reauth := await _request_json(
			HTTPClient.METHOD_POST,
			"/v1/auth/guest",
			{"device_id": device_id, "platform": "android"},
			false
		)
		if not reauth.ok:
			_set_status("error")
			return
		access_token = str(reauth.data.get("access_token", ""))
		profile_id = str(reauth.data.get("profile_id", ""))
		family_code = str(reauth.data.get("family_code", ""))
		_save_meta()
		get_res = await _request_json(HTTPClient.METHOD_GET, "/v1/saves/me", null, true)

	var gs := _get_game_state()
	if get_res.ok and get_res.data is Dictionary:
		save_version = int(get_res.data.get("version", save_version))
		var remote_payload: Variant = get_res.data.get("payload", {})
		if gs != null and remote_payload is Dictionary and not remote_payload.is_empty():
			gs.load_from_save_dict(remote_payload)
			save_local()

	var current_payload: Dictionary = gs.to_save_dict() if gs != null else {}
	var put_res := await _request_json(
		HTTPClient.METHOD_PUT,
		"/v1/saves/me",
		{"base_version": save_version, "payload": current_payload},
		true
	)
	if not put_res.ok:
		_set_status("error")
		return

	if put_res.data is Dictionary:
		save_version = int(put_res.data.get("version", save_version + 1))
		var merged_payload: Variant = put_res.data.get("payload", {})
		if gs != null and merged_payload is Dictionary and not merged_payload.is_empty():
			gs.load_from_save_dict(merged_payload)
			save_local()

	_save_meta()
	_set_status("synced")


func _request_json(method: HTTPClient.Method, path: String, body: Variant, with_auth: bool) -> Dictionary:
	var safe_base := validate_backend_url(backend_base_url)
	if safe_base.is_empty() or not path.begins_with("/") or path.contains(".."):
		return {"ok": false, "code": 0, "data": {}}
	backend_base_url = safe_base
	if _http == null:
		return {"ok": false, "code": 0, "data": {}}
	var url := safe_base + path
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if with_auth and not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)

	var body_str := ""
	if body != null:
		body_str = JSON.stringify(body)

	var err := _http.request(url, headers, method, body_str)
	if err != OK:
		return {"ok": false, "code": 0, "data": {}}

	var completed: Array = await _http.request_completed
	var result: int = completed[0]
	var response_code: int = completed[1]
	var raw_bytes: PackedByteArray = completed[3]
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		return {"ok": false, "code": response_code, "data": {}}

	var text := raw_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return {"ok": true, "code": response_code, "data": parsed}
	return {"ok": true, "code": response_code, "data": {}}


func _set_status(status: String) -> void:
	if sync_status == status:
		return
	sync_status = status
	sync_status_changed.emit(sync_status)


func _derive_storage_passphrase() -> String:
	if not _storage_passphrase_override.is_empty():
		return _storage_passphrase_override
	var dev_uid := OS.get_unique_id().strip_edges()
	var seed_material := "%s|%s|%s" % [
		_APP_STORAGE_SALT,
		dev_uid if not dev_uid.is_empty() else "fallback-device-key",
		OS.get_name(),
	]
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(seed_material.to_utf8_buffer())
	return ctx.finish().hex_encode()


func _remove_user_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))


func _apply_meta_dict(parsed: Dictionary) -> void:
	var saved_url := str(parsed.get("backend_base_url", ""))
	_backend_explicitly_configured = bool(parsed.get("backend_url_configured", false))
	if not saved_url.is_empty():
		backend_base_url = validate_backend_url(saved_url)
	elif _backend_explicitly_configured:
		backend_base_url = ""
	else:
		backend_base_url = DEFAULT_BACKEND_URL
	device_id = str(parsed.get("device_id", ""))
	access_token = str(parsed.get("access_token", ""))
	profile_id = str(parsed.get("profile_id", ""))
	family_code = str(parsed.get("family_code", ""))
	save_version = int(parsed.get("save_version", 0))


func _save_meta() -> void:
	var meta := {
		"backend_base_url": validate_backend_url(backend_base_url),
		"backend_url_configured": _backend_explicitly_configured,
		"device_id": device_id,
		"access_token": access_token,
		"profile_id": profile_id,
		"family_code": family_code,
		"save_version": save_version,
	}
	var file := FileAccess.open_encrypted_with_pass(SECURE_META_PATH, FileAccess.WRITE, _derive_storage_passphrase())
	if file != null:
		file.store_string(JSON.stringify(meta, "\t"))
		file.close()
	_remove_user_file(META_SAVE_PATH)


func _load_meta() -> void:
	var migrated_legacy := false
	if FileAccess.file_exists(META_SAVE_PATH):
		var legacy_file := FileAccess.open(META_SAVE_PATH, FileAccess.READ)
		var legacy_parsed: Variant = null
		if legacy_file != null:
			legacy_parsed = JSON.parse_string(legacy_file.get_as_text())
			legacy_file.close()
		_remove_user_file(META_SAVE_PATH)
		if not FileAccess.file_exists(SECURE_META_PATH) and legacy_parsed is Dictionary:
			_apply_meta_dict(legacy_parsed)
			_save_meta()
			migrated_legacy = true

	if migrated_legacy:
		return

	if not FileAccess.file_exists(SECURE_META_PATH):
		backend_base_url = DEFAULT_BACKEND_URL
		return

	var file := FileAccess.open_encrypted_with_pass(SECURE_META_PATH, FileAccess.READ, _derive_storage_passphrase())
	if file == null:
		backend_base_url = DEFAULT_BACKEND_URL
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		_apply_meta_dict(parsed)
	else:
		backend_base_url = DEFAULT_BACKEND_URL


func _generate_device_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var parts: Array[String] = []
	for i in 4:
		parts.append("%08x" % rng.randi())
	return "bluey-dev-" + "-".join(parts)
