extends RefCounted

const DEFAULTS = {"sens": 0.35, "crosshair": 0, "crosscolor": 0,
	"cross_size": 3.0, "cross_width": 1.0, "cross_gap": 2.0, "cross_wide": 1.0,
	"wall": 0, "target": 1, "volume": 0.3, "fullscreen": false}
var settings = DEFAULTS.duplicate()
var history = {}
var file_path = "user://profile.json"
var save_error = ""

func load_profile() -> void:
	if not FileAccess.file_exists(file_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	if not parsed is Dictionary or parsed.get("version") != 1:
		# Preserve unreadable data rather than silently replacing it.
		DirAccess.copy_absolute(file_path, file_path + ".corrupt-backup")
		return
	var loaded = parsed.get("settings", {})
	if loaded is Dictionary:
		for key in DEFAULTS:
			if loaded.has(key) and typeof(loaded[key]) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]:
				settings[key] = loaded[key]
	settings.sens = clampf(float(settings.sens), 0.001, 100.0)
	settings.volume = clampf(float(settings.volume), 0.0, 1.0)
	# Old index 1 was a gapped cross. Preserve its style during migration.
	if loaded is Dictionary and not loaded.has("cross_size") and int(settings.crosshair) == 1:
		settings.crosshair = 2
	settings.target = clampi(int(settings.target), 0, 1)
	for key in ["crosshair", "crosscolor", "wall"]:
		settings[key] = clampi(int(settings[key]), 0, 2)
	settings.cross_size = clampf(float(settings.cross_size),1,8)
	settings.cross_width = clampf(float(settings.cross_width),1,3)
	settings.cross_gap = clampf(float(settings.cross_gap),1,5)
	settings.cross_wide = clampf(float(settings.cross_wide),1,2)
	if parsed.get("history") is Dictionary:
		for key in parsed.history:
			var entry = parsed.history[key]
			if entry is Dictionary and entry.get("recent") is Array and entry.get("best") is Dictionary:
				var valid = entry.best.get("score") is float or entry.best.get("score") is int
				for run in entry.recent:
					valid = valid and run is Dictionary and (run.get("score") is float or run.get("score") is int)
				if valid:
					history[key] = entry

func save() -> bool:
	var temp_path = file_path + ".tmp"
	var file = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		save_error = "成绩暂时无法保存，请检查本地存储权限。"
		return false
	file.store_string(JSON.stringify({"version": 1, "settings": settings, "history": history}))
	file.flush()
	file.close()
	var err = DirAccess.rename_absolute(temp_path, file_path)
	if err != OK:
		save_error = "成绩保存失败，已保留临时数据。"
		return false
	save_error = ""
	return true

func record(key: String, run: Dictionary, lower_is_better: bool) -> void:
	if not run.get("completed", false):
		return
	var entry = history.get(key, {"recent": [], "best": {}})
	entry.recent.append(run.duplicate(true))
	while entry.recent.size() > 4:
		entry.recent.pop_front()
	if entry.best.is_empty() or (lower_is_better and run.score < entry.best.score) or (not lower_is_better and run.score > entry.best.score):
		entry.best = run.duplicate(true)
	history[key] = entry

func average(key: String) -> float:
	var recent = history.get(key, {}).get("recent", [])
	if recent.is_empty():
		return 0.0
	var total = 0.0
	for run in recent:
		total += run.score
	return total / recent.size()
