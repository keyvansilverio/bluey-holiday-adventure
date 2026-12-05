extends Node

signal sync_status_changed(status: String)

const LOCAL_SAVE_PATH := "user://bluey_save_v1.json"
const META_SAVE_PATH := "user://bluey_cloud_meta_v1.json"
const DEFAULT_BACKEND_URL := "https://143.47.116.241.nip.io"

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


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_load_meta()
	if device_id.is_empty():
		device_id = _generate_device_id()
		_save_meta()
	load_local()


func save_local() -> void:
	var payload := GameState.to_save_dict()
	var file := FileAccess.open(LOCAL_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func load_local() -> void:
	if not FileAccess.file_exists(LOCAL_SAVE_PATH):
		return
	var file := FileAccess.open(LOCAL_SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		GameState.load_from_save_dict(parsed)


func configure_backend(base_url: String) -> void:
	backend_base_url = base_url.strip_edges().trim_suffix("/")
	_backend_explicitly_configured = true
	_save_meta()
	if backend_base_url.is_empty():
		_set_status("offline")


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

	if get_res.ok and get_res.data is Dictionary:
		save_version = int(get_res.data.get("version", save_version))
		var remote_payload: Variant = get_res.data.get("payload", {})
		if remote_payload is Dictionary and not remote_payload.is_empty():
			GameState.load_from_save_dict(remote_payload)
			save_local()

	var put_res := await _request_json(
		HTTPClient.METHOD_PUT,
		"/v1/saves/me",
		{"base_version": save_version, "payload": GameState.to_save_dict()},
		true
	)
	if not put_res.ok:
		_set_status("error")
		return

	if put_res.data is Dictionary:
		save_version = int(put_res.data.get("version", save_version + 1))
		var merged_payload: Variant = put_res.data.get("payload", {})
		if merged_payload is Dictionary and not merged_payload.is_empty():
			GameState.load_from_save_dict(merged_payload)
			save_local()

	_save_meta()
	_set_status("synced")


func _request_json(method: HTTPClient.Method, path: String, body: Variant, with_auth: bool) -> Dictionary:
	if backend_base_url.is_empty():
		return {"ok": false, "code": 0, "data": {}}
	var url := backend_base_url + path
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


func _save_meta() -> void:
	var meta := {
		"backend_base_url": backend_base_url,
		"backend_url_configured": _backend_explicitly_configured,
		"device_id": device_id,
		"access_token": access_token,
		"profile_id": profile_id,
		"family_code": family_code,
		"save_version": save_version,
	}
	var file := FileAccess.open(META_SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(meta, "\t"))
		file.close()


func _load_meta() -> void:
	if not FileAccess.file_exists(META_SAVE_PATH):
		backend_base_url = DEFAULT_BACKEND_URL
		return
	var file := FileAccess.open(META_SAVE_PATH, FileAccess.READ)
	if file == null:
		backend_base_url = DEFAULT_BACKEND_URL
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		var saved_url := str(parsed.get("backend_base_url", ""))
		_backend_explicitly_configured = bool(parsed.get("backend_url_configured", false))
		if not saved_url.is_empty() or _backend_explicitly_configured:
			backend_base_url = saved_url
		else:
			backend_base_url = DEFAULT_BACKEND_URL
		device_id = str(parsed.get("device_id", ""))
		access_token = str(parsed.get("access_token", ""))
		profile_id = str(parsed.get("profile_id", ""))
		family_code = str(parsed.get("family_code", ""))
		save_version = int(parsed.get("save_version", 0))


func _generate_device_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var parts: Array[String] = []
	for i in 4:
		parts.append("%08x" % rng.randi())
	return "bluey-dev-" + "-".join(parts)
