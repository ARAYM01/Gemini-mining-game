extends Node

const SAVE_PATH := "user://save_game.json"

func save_data(payload: Dictionary) -> void:
	var json_str := JSON.stringify(payload, "\t")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(json_str)
		f.close()

func load_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

func reset_data() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

static func safe_int(v, fallback: int = 0, min_val: int = 0) -> int:
	if typeof(v) == TYPE_FLOAT and (is_nan(v) or is_inf(v)):
		return fallback
	var n := int(v)
	return max(min_val, n)

static func safe_float(v, fallback: float = 0.0, min_val: float = 0.0) -> float:
	if typeof(v) in [TYPE_FLOAT, TYPE_INT]:
		var f := float(v)
		if is_nan(f) or is_inf(f):
			return fallback
		return max(min_val, f)
	return fallback
