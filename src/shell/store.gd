extends Node
## The only place that touches the disk.

const DEFAULTS := {
	"volume": 0.8, "sensitivity": 1.0, "fov": 75.0, "brightness": 1.0,
	"reduce_flashing": false, "fullscreen": false, "gentle": false, "detailed": true,
	"coop_port": 24567,
	# Frames per second during a night; 0 means no limit (vsync still applies).
	"max_fps": 60,
}
## The frame rate limits Settings offers.
const FPS_CHOICES := [30, 60, 120, 0]
const RANGES := {"volume": [0.0, 1.0], "sensitivity": [0.2, 3.0], "fov": [60.0, 100.0], "brightness": [0.5, 2.0]}

var folder := "user://"
var settings := DEFAULTS.duplicate()
var profile := {"best_night": 0, "weeks": 0}
## How the last load_run() went: "" (no file or fine), &"old_version" or &"damaged".
var run_state := &""


func _ready() -> void:
	load_all()


func load_all() -> void:
	settings = clean_settings(_read("settings.dat"))
	var saved: Variant = _read("profile.dat")
	if saved is Dictionary:
		for key: String in profile:
			if saved.get(key) is int and saved[key] >= 0:
				profile[key] = saved[key]


static func clean_settings(data: Variant) -> Dictionary:
	var clean := DEFAULTS.duplicate()
	if data is Dictionary:
		for key: String in DEFAULTS:
			var value: Variant = data.get(key)
			if typeof(value) != typeof(DEFAULTS[key]):
				continue
			if RANGES.has(key):
				if not is_finite(value):
					continue
				value = clampf(value, RANGES[key][0], RANGES[key][1])
			elif key == "max_fps":
				if not FPS_CHOICES.has(value):
					continue
			elif key == "coop_port":
				if not (value is int and value >= 1024 and value <= 65535):
					continue
			clean[key] = value
	return clean


func save_settings() -> void:
	_write("settings.dat", settings)


func note_progress(nights: int, week_won: bool) -> void:
	profile.best_night = maxi(profile.best_night, nights)
	profile.weeks += int(week_won)
	_write("profile.dat", profile)


func save_run(run: RunState) -> void:
	_write("run.dat", SaveCodec.encode_run(run))


func load_run() -> RunState:
	var data: Variant = _read("run.dat")
	if data == null:
		run_state = &""
		return null
	var result := SaveCodec.decode_run(data)
	if result.has("run"):
		run_state = &""
		return result.run
	run_state = result.get("error", &"damaged")
	return null


func clear_run() -> void:
	if FileAccess.file_exists(folder + "run.dat"):
		DirAccess.remove_absolute(folder + "run.dat")


func _read(file_name: String) -> Variant:
	if not FileAccess.file_exists(folder + file_name):
		return null
	var bytes := FileAccess.get_file_as_bytes(folder + file_name)
	# bytes_to_var never creates objects. The digest catches truncated files.
	if bytes.size() < 33 or _digest(bytes.slice(32)) != bytes.slice(0, 32):
		return null
	return bytes_to_var(bytes.slice(32))


func _write(file_name: String, data: Variant) -> void:
	var body := var_to_bytes(data)
	var temporary := folder + file_name + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save %s: %s" % [file_name, error_string(FileAccess.get_open_error())])
		return
	file.store_buffer(_digest(body))
	file.store_buffer(body)
	file.close()
	var result := DirAccess.rename_absolute(temporary, folder + file_name)
	if result != OK:
		push_warning("Could not save %s: %s" % [file_name, error_string(result)])


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()
