@tool
extends EditorPlugin

func _enter_tree() -> void:
	call_deferred("create")

func create() -> void:
	for _i in 40:
		await get_tree().process_frame
	var root := Node2D.new()
	root.name = "Authored"
	var sprite := Sprite2D.new()
	sprite.name = "TestSprite"
	sprite.texture = load("res://kite.svg")
	root.add_child(sprite)
	sprite.owner = root
	var packed := PackedScene.new()
	if packed.pack(root) != OK or ResourceSaver.save(packed,"res://created.tscn") != OK:
		push_error("Could not write fixture")
		get_tree().quit(1)
		return
	root.free()
	EditorInterface.open_scene_from_path("res://created.tscn")
	for _i in 20:
		await get_tree().process_frame
	var scene = EditorInterface.get_edited_scene_root()
	if scene is Node2D and scene.name == "Authored":
		scene.get_node("TestSprite").position = Vector2(160,180)
		EditorInterface.mark_scene_as_unsaved()
		# Headless rendering has no screen texture for generating previews.
		EditorInterface.save_scene_as("res://created.tscn", false)
		if not EditorInterface.get_unsaved_scenes().has("res://created.tscn"):
			print("PASS EditorInterface wrote Sprite2D")
			if not await play_and_stop():
				push_error("Desktop Play/Stop failed")
				get_tree().quit(1)
				return
			get_tree().quit()
			return
	push_error("Could not save the scene open in the editor")
	get_tree().quit(1)

func play_and_stop() -> bool:
	const MARKER := "user://scene_started"
	for mode in ["main", "current", "custom"]:
		if FileAccess.file_exists(MARKER):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKER))
		match mode:
			"main":
				EditorInterface.play_main_scene()
			"current":
				EditorInterface.play_current_scene()
			"custom":
				EditorInterface.play_custom_scene("res://main.tscn")
		var expected := "res://created.tscn" if mode == "current" else "res://main.tscn"
		var started := false
		for attempt in range(100):
			await get_tree().create_timer(0.05).timeout
			if FileAccess.file_exists(MARKER) and FileAccess.get_file_as_string(MARKER) == expected:
				started = EditorInterface.is_playing_scene()
				break
		EditorInterface.stop_playing_scene()
		await get_tree().create_timer(0.20).timeout
		if not started or EditorInterface.is_playing_scene():
			return false
		print("PASS Desktop Play/Stop ",mode)
	return true
