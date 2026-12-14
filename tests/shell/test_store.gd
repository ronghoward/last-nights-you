extends GutTest

const FOLDER := "user://test_store/"
var store: Node


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	store = preload("res://src/shell/store.gd").new()
	store.folder = FOLDER
	autofree(store)


func after_each() -> void:
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + file)


func test_run_survives_the_disk() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var run := Gen.run(rng, 0.5)
	store.save_run(run)
	assert_eq(SaveCodec.encode_run(store.load_run()), SaveCodec.encode_run(run))
	store.clear_run()
	assert_null(store.load_run())


func test_truncated_or_altered_files_are_ignored() -> void:
	store.save_run(RunState.begin(1, false))
	var bytes := FileAccess.get_file_as_bytes(FOLDER + "run.dat")
	for damaged: PackedByteArray in [bytes.slice(0, 20), bytes.slice(0, bytes.size() - 5), PackedByteArray()]:
		var file := FileAccess.open(FOLDER + "run.dat", FileAccess.WRITE)
		file.store_buffer(damaged)
		file.close()
		assert_null(store.load_run())


func test_bad_settings_fall_back() -> void:
	var clean: Dictionary = store.clean_settings({"volume": 9.0, "fov": "wide", "brightness": NAN, "gentle": true, "extra": 1})
	assert_eq(clean, {"volume": 1.0, "sensitivity": 1.0, "fov": 75.0, "brightness": 1.0,
		"reduce_flashing": false, "fullscreen": false, "gentle": true, "detailed": true, "coop_port": 24567, "max_fps": 60})
	assert_eq(store.clean_settings(null), store.DEFAULTS)
	assert_eq(store.clean_settings({"max_fps": 45}).max_fps, 60, "only the offered limits")
	assert_eq(store.clean_settings({"max_fps": 0}).max_fps, 0, "Unlimited is kept")
