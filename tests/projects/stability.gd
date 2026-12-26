extends SceneTree

func _initialize() -> void:
	call_deferred("cycle")

func cycle() -> void:
	var baseline := 0.0
	var memory := 0.0
	for index in range(40):
		var game = ResourceLoader.load("res://main.tscn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
		root.add_child(game)
		current_scene = game
		await physics_frame
		game.queue_free()
		await process_frame
		await process_frame
		memory = Performance.get_monitor(Performance.MEMORY_STATIC)
		if index == 4:
			baseline = memory
		if root.get_child_count() != 0:
			push_error("Unreleased children")
			quit(1)
			return
	print("PASS 40 scene create/free cycles, Godot tracked memory at cycle 5 ",baseline," bytes, at 40 ",memory," bytes")
	quit(0 if memory-baseline < 1048576 else 1)
