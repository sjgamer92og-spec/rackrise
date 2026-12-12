class_name SaveSystem
## Save/load to user:// plus portable import/export codes.
## Files: rackrise_save.json (main) and rackrise_backup.json (previous good save).

const SAVE_PATH := "user://rackrise_save.json"
const BACKUP_PATH := "user://rackrise_backup.json"
const CODE_PREFIX := "RR1."


static func write_json(path: String, data: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


## Save with a rotating backup so a crash mid-write cannot destroy progress.
static func save(data: Dictionary, backup := true) -> bool:
	if backup and FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(BACKUP_PATH))
	return write_json(SAVE_PATH, data)


static func load_main() -> Dictionary:
	var d := read_json(SAVE_PATH)
	if d.is_empty():
		d = read_json(BACKUP_PATH)
	return d


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)


static func delete_save() -> void:
	for p in [SAVE_PATH, BACKUP_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# ---------------------------------------------------------------------------
# Import / export codes: gzip + base64 so a save fits in a chat message.
# ---------------------------------------------------------------------------
static func export_code(data: Dictionary) -> String:
	var text := JSON.stringify(data)
	var raw := text.to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_GZIP)
	return CODE_PREFIX + Marshalls.raw_to_base64(packed)


static func import_code(code: String) -> Dictionary:
	code = code.strip_edges()
	var idx := code.find(CODE_PREFIX)
	if idx >= 0:
		code = code.substr(idx + CODE_PREFIX.length())
	code = code.replace("\n", "").replace("\r", "").replace(" ", "")
	var packed := Marshalls.base64_to_raw(code)
	if packed.is_empty():
		return {}
	var raw := packed.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	return parsed if parsed is Dictionary else {}
