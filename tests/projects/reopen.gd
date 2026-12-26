extends SceneTree
func _initialize()->void:
	var edited = load("res://edited.tscn").instantiate()
	var from_editor = load("res://created.tscn").instantiate()
	var ok: bool = is_equal_approx(edited.get_node("Kite").rotation,0.125) and from_editor.get_node("TestSprite").position == Vector2(160,180)
	edited.free()
	from_editor.free()
	print("PASS reopened modified standard tscn files" if ok else "FAIL round trip")
	quit(0 if ok else 1)
