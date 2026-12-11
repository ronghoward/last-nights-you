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
		"reduce_flashing": false, "fullscreen": false, "gentle": true, "detailed": true})
	assert_eq(store.clean_settings(null), store.DEFAULTS)


func test_map_remembers_past_routes() -> void:
	var track := EchoTrack.new()
	track.record(0.1, Vector3(4, 0, 4), 0.0, 0)
	track.record(0.1, Vector3(12, 0, 4), 0.0, 0)
	var tonight: Dictionary[Vector2i, bool] = {Vector2i(3, 3): true}
	assert_eq(DreamMap.known_rooms(tonight, [track] as Array[EchoTrack]).size(), 3)
	assert_eq(tonight.size(), 1)
