extends SceneTree

var _failures: Array[String] = []


func _initialize() -> void:
	var save_sync_script: GDScript = load("res://scripts/autoload/save_sync.gd")
	if save_sync_script == null:
		push_error("Failed to load res://scripts/autoload/save_sync.gd")
		quit(1)
		return

	var secure_path: String = save_sync_script.SECURE_META_PATH
	var legacy_path: String = save_sync_script.META_SAVE_PATH

	var had_secure := FileAccess.file_exists(secure_path)
	var secure_backup := FileAccess.get_file_as_bytes(secure_path) if had_secure else PackedByteArray()
	var had_legacy := FileAccess.file_exists(legacy_path)
	var legacy_backup := FileAccess.get_file_as_bytes(legacy_path) if had_legacy else PackedByteArray()

	_run_url_validation_tests(save_sync_script)
	_run_encrypted_storage_tests(save_sync_script, secure_path, legacy_path)
	_run_error_formatting_tests(save_sync_script)

	_remove_if_exists(secure_path)
	_remove_if_exists(legacy_path)
	if had_secure:
		_restore_bytes(secure_path, secure_backup)
	if had_legacy:
		_restore_bytes(legacy_path, legacy_backup)

	if _failures.is_empty():
		print("GODOT_SECURITY_SELF_TEST_PASS")
		quit(0)
	else:
		for msg in _failures:
			push_error("SECURITY_SELF_TEST_FAIL: " + msg)
		quit(1)


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)


func _run_url_validation_tests(save_sync_script: GDScript) -> void:
	_check(save_sync_script.validate_backend_url("", true) == "", "empty url allowed")
	_check(
		save_sync_script.validate_backend_url("https://143.47.116.241.nip.io/", true) == "https://143.47.116.241.nip.io",
		"production https url normalized"
	)
	_check(
		save_sync_script.validate_backend_url("HTTPS://api.example.com:8443/v1/", true) == "https://api.example.com:8443/v1",
		"https custom port and path normalized"
	)
	_check(
		save_sync_script.validate_backend_url("http://localhost:8080/", true) == "http://localhost:8080",
		"http localhost allowed in strict mode"
	)
	_check(
		save_sync_script.validate_backend_url("http://127.0.0.1:8080", true) == "http://127.0.0.1:8080",
		"http 127.0.0.1 allowed in strict mode"
	)
	_check(
		save_sync_script.validate_backend_url("http://10.0.2.2:8080", true) == "http://10.0.2.2:8080",
		"http emulator host 10.0.2.2 allowed in strict mode"
	)
	_check(
		save_sync_script.validate_backend_url("http://dev-box.local:8080", false) == "http://dev-box.local:8080",
		"http non-local allowed only when enforce_https=false"
	)

	var blocked_strict: Array[String] = [
		"http://143.47.116.241.nip.io",
		"http://evil.com/api",
		"https://user:pass@evil.com",
		"https://143.47.116.241.nip.io@evil.com",
		"javascript:alert(1)",
		"file:///etc/passwd",
		"ftp://example.com",
		"data:text/html,test",
		"intent://scan",
		"143.47.116.241.nip.io",
		"https://example.com/../admin",
		"https://example.com/ bad",
		"https://example.com\nX-Injected: 1",
		"https://example.com?token=abc",
	]
	for bad_url in blocked_strict:
		_check(
			save_sync_script.validate_backend_url(bad_url, true) == "",
			"blocked unsafe url: " + bad_url
		)


func _run_encrypted_storage_tests(save_sync_script: GDScript, secure_path: String, legacy_path: String) -> void:
	_remove_if_exists(secure_path)
	_remove_if_exists(legacy_path)

	var sync_a: Node = save_sync_script.new()
	sync_a.set_storage_passphrase_override("test-passphrase-masvs-01")
	sync_a.backend_base_url = "https://143.47.116.241.nip.io"
	sync_a.device_id = "dev-test-001"
	sync_a.access_token = "eyJhbGciOiJIUzI1NiJ9.SENSITIVE_JWT_SECRET_TOKEN.sig"
	sync_a.profile_id = "prof-1"
	sync_a.family_code = "HEELER"
	sync_a.save_version = 7
	sync_a._save_meta()

	_check(FileAccess.file_exists(secure_path), "encrypted meta file written")
	_check(not FileAccess.file_exists(legacy_path), "legacy plaintext meta not written")

	var raw_bytes := FileAccess.get_file_as_bytes(secure_path)
	var raw_ascii := raw_bytes.get_string_from_ascii()
	_check(raw_bytes.size() > 0, "encrypted file non-empty")
	_check(not raw_ascii.contains("SENSITIVE_JWT_SECRET_TOKEN"), "encrypted file hides token")
	_check(not raw_ascii.contains("HEELER"), "encrypted file hides family code")
	_check(not raw_ascii.contains("eyJhbGciOiJIUzI1NiJ9"), "encrypted file hides jwt header")

	var sync_b: Node = save_sync_script.new()
	sync_b.set_storage_passphrase_override("test-passphrase-masvs-01")
	sync_b._load_meta()
	_check(sync_b.access_token == sync_a.access_token, "encrypted token roundtrip")
	_check(sync_b.profile_id == "prof-1", "encrypted profile roundtrip")
	_check(sync_b.family_code == "HEELER", "encrypted family_code roundtrip")
	_check(sync_b.save_version == 7, "encrypted save_version roundtrip")
	sync_a.free()
	sync_b.free()

	# Legacy plaintext migration test
	_remove_if_exists(secure_path)
	var legacy_file := FileAccess.open(legacy_path, FileAccess.WRITE)
	_check(legacy_file != null, "opened legacy file for migration test")
	if legacy_file != null:
		legacy_file.store_string(JSON.stringify({
			"backend_base_url": "https://143.47.116.241.nip.io",
			"backend_url_configured": true,
			"device_id": "legacy-dev",
			"access_token": "LEGACY_TOKEN_MIGRATE_ME",
			"profile_id": "legacy-prof",
			"family_code": "BINGO9",
			"save_version": 3,
		}))
		legacy_file.close()

	var sync_m: Node = save_sync_script.new()
	sync_m.set_storage_passphrase_override("test-passphrase-masvs-01")
	sync_m._load_meta()
	_check(not FileAccess.file_exists(legacy_path), "legacy plaintext deleted after migration")
	_check(FileAccess.file_exists(secure_path), "encrypted file created during migration")
	_check(sync_m.access_token == "LEGACY_TOKEN_MIGRATE_ME", "migrated token loaded")
	_check(sync_m.family_code == "BINGO9", "migrated family_code loaded")

	var migrated_ascii := FileAccess.get_file_as_bytes(secure_path).get_string_from_ascii()
	_check(not migrated_ascii.contains("LEGACY_TOKEN_MIGRATE_ME"), "migrated token encrypted on disk")

	# LGPD clear_session test
	sync_m.clear_session()
	_check(sync_m.access_token == "", "clear_session clears access_token")
	_check(sync_m.profile_id == "", "clear_session clears profile_id")
	_check(sync_m.family_code == "", "clear_session clears family_code")
	_check(sync_m.save_version == 0, "clear_session resets save_version")
	_check(not FileAccess.file_exists(secure_path), "clear_session deletes encrypted file")
	_check(not FileAccess.file_exists(legacy_path), "clear_session ensures legacy file deleted")
	sync_m.free()


func _run_error_formatting_tests(save_sync_script: GDScript) -> void:
	for code in [401, 429]:
		for lang in ["pt-BR", "en"]:
			var msg: String = save_sync_script.format_sync_error(code, lang)
			var lower := msg.to_lower()
			_check(not msg.is_empty(), "format_sync_error non-empty for %d/%s" % [code, lang])
			_check(not lower.contains("bearer"), "no bearer in error msg")
			_check(not lower.contains("token"), "no token in error msg")
			_check(not lower.contains("jwt"), "no jwt in error msg")
			_check(not lower.contains("http://"), "no http url in error msg")
			_check(not lower.contains("https://"), "no https url in error msg")
			_check(not lower.contains("143.47.116.241"), "no internal ip in error msg")


func _remove_if_exists(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))


func _restore_bytes(user_path: String, data: PackedByteArray) -> void:
	var file := FileAccess.open(user_path, FileAccess.WRITE)
	if file != null:
		file.store_buffer(data)
		file.close()
