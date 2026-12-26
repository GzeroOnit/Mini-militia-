extends Node

# Only installed by the test runner in the throwaway project copy.
func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var marker := FileAccess.open("user://scene_started",FileAccess.WRITE)
	marker.store_string(get_tree().current_scene.scene_file_path)
	marker.close()
