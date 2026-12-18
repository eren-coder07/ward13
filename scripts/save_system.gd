## Checkpoint / autosave system. Writes a single JSON snapshot to user://.
## Autoload. Save data is plain state (positions, flags) - never asset paths.
extends Node

const SAVE_PATH := "user://save_01.json"
const SAVE_VERSION := 1

var last_saved: float = -1.0


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Store a checkpoint snapshot produced by LevelFlow.
func save_checkpoint(data: Dictionary) -> void:
	data["version"] = SAVE_VERSION
	data["unix_time"] = int(Time.get_unix_time_from_system())
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("WARD13: save failed: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(data, "\t"))
	last_saved = Time.get_ticks_msec() / 1000.0


func load_checkpoint() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("WARD13: corrupt save, ignoring.")
		return {}
	return parsed


func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
