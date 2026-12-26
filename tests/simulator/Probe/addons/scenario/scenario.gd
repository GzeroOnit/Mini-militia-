@tool
extends EditorPlugin

const OUT := "res://.checks/"
const LEVEL := "res://Playground.tscn"
var results := {}

func _enter_tree() -> void:
	if FileAccess.file_exists(OUT + "enabled"):
		call_deferred("_exercise")

func _record(file: String, data: Variant) -> void:
	var stream := FileAccess.open(OUT + file, FileAccess.WRITE)
	stream.store_string(JSON.stringify(data))
	stream.close()

func _check(label: String, condition: bool) -> bool:
	results[label] = condition
	print("HARBOR ", label, " ", condition)
	_record("checks.json", results)
	if not condition:
		_record("failed.json", label)
	return condition

func _settle(count: int = 3) -> void:
	for tick in count:
		await get_tree().process_frame

func _capture(stage: String) -> bool:
	_record(stage + ".ready", true)
	if FileAccess.file_exists(OUT + "host"):
		var end := Time.get_ticks_msec() + 150000
		while not FileAccess.file_exists(OUT + stage + ".ack") and Time.get_ticks_msec() < end:
			await get_tree().process_frame
		return _check("capture_" + stage, FileAccess.file_exists(OUT + stage + ".ack"))
	return true

func _exercise() -> void:
	await _settle(8)
	var fs := EditorInterface.get_resource_filesystem()
	while fs.is_scanning() or fs.is_importing():
		await get_tree().process_frame
	await _settle()
	var initial := Node2D.new()
	initial.name = "Playground"
	initial.set_script(load("res://fall.gd"))
	var packed := PackedScene.new()
	var packed_ok := packed.pack(initial)
	initial.free()
	if not _check("create_level", packed_ok == OK and ResourceSaver.save(packed, LEVEL) == OK):
		return
	packed = null
	EditorInterface.open_scene_from_path(LEVEL)
	await _settle(5)
	var root := EditorInterface.get_edited_scene_root()
	if not _check("open_level", root is Node2D and root.scene_file_path == LEVEL):
		return
	var sprite := Sprite2D.new()
	sprite.name = "Lantern"
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color.CORAL, Color.GOLD])
	texture.width = 26
	texture.height = 26
	sprite.texture = texture
	sprite.position = Vector2(240, 40)
	root.add_child(sprite)
	sprite.owner = root
	EditorInterface.mark_scene_as_unsaved()
	var saved := OK
	if DisplayServer.get_name() == "headless":
		EditorInterface.save_scene_as(LEVEL, false)
		ProjectSettings.set_setting("editor/run/main_run_args", "--headless")
	else:
		saved = EditorInterface.save_scene()
	await _settle()
	if not _check("save_sprite", saved == OK and FileAccess.get_file_as_string(LEVEL).contains("Lantern")):
		return
	var old_id := root.get_instance_id()
	var closed := EditorInterface.close_scene()
	await _settle()
	if not _check("close_level", closed == OK and not EditorInterface.get_open_scenes().has(LEVEL)):
		return
	EditorInterface.open_scene_from_path(LEVEL)
	await _settle(5)
	root = EditorInterface.get_edited_scene_root()
	if not _check("reopen_level", root != null and old_id != root.get_instance_id() and root.has_node("Lantern")):
		return
	sprite = root.get_node("Lantern")
	if not _check("saved_texture", sprite.texture != null and sprite.texture.get_width() == 26):
		return
	ProjectSettings.set_setting("application/run/main_scene", LEVEL)
	if not _check("save_project", ProjectSettings.save() == OK):
		return
	EditorInterface.set_main_screen_editor("2D")
	EditorInterface.edit_node(sprite)
	await _settle()
	if not await _capture("editor"):
		return
	var passes: Array[String] = ["main", "current", "custom"]
	var measurements: Array = []
	for mode in passes:
		_record("mode.json", mode)
		match mode:
			"main": EditorInterface.play_main_scene()
			"current": EditorInterface.play_current_scene()
			"custom": EditorInterface.play_custom_scene(LEVEL)
		var deadline := Time.get_ticks_msec() + 50000
		var evidence := OUT + mode + ".json"
		while not FileAccess.file_exists(evidence) and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		await _settle()
		if not _check("running_" + mode, EditorInterface.is_playing_scene() and FileAccess.file_exists(evidence)):
			return
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(evidence))
		if not _check("physics_" + mode, info["floor"] and info["distance"] > 80 and not info["editor_hint"]):
			return
		if OS.get_name() == "iOS":
			if not _check("isolated_tree_" + mode, int(info["pid"]) == OS.get_process_id() and info["tree"] != str(get_tree().get_instance_id())):
				return
		if mode == "main" and not await _capture("play"):
			return
		EditorInterface.stop_playing_scene()
		await _settle(6)
		if not _check("stopped_" + mode, not EditorInterface.is_playing_scene()):
			return
		if OS.get_name() == "iOS":
			if not _check("freed_tree_" + mode, not is_instance_id_valid(int(info["tree"]))):
				return
		if not _check("preserved_" + mode, Engine.is_editor_hint() and EditorInterface.get_edited_scene_root() == root and sprite.position == Vector2(240,40)):
			return
		measurements.append(OS.get_static_memory_usage())
	if not await _capture("stopped"):
		return
	_record("complete.json", {
		"checks": results, "os": OS.get_name(), "version": Engine.get_version_info().string,
		"editor_pid": OS.get_process_id(),
		"renderer": RenderingServer.get_current_rendering_method(), "engine_static_bytes_after_stop": measurements,
	})

	if DisplayServer.get_name() == "headless":
		get_tree().quit()
