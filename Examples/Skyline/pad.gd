extends Node2D

# Screen touches own their buttons independently. Sliding off cancels the hold.
signal pressed(action: String)
@export var sparring := false
var buttons := {"left": Vector2(78, 467), "right": Vector2(188, 467), "jump": Vector2(877, 467)}
var holds := {}

func _ready() -> void:
	if sparring:
		buttons.jump = Vector2(858, 363)
		buttons.duck = Vector2(298, 467)
		buttons.strike = Vector2(872, 467)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		holds.clear()
		queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_update(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag:
		_update(event.index, event.position, true)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_update(-1, event.position, event.pressed)
		elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_update(-1, event.position, true)

func _update(index: int, point: Vector2, down: bool) -> void:
	var last: String = holds.get(index, "")
	holds.erase(index)
	if down:
		for action: String in buttons:
			if point.distance_to(buttons[action]) < 51:
				holds[index] = action
				if action != last:
					pressed.emit(action)
				break
	queue_redraw()

func held(action: String) -> bool:
	return action in holds.values()

func axis() -> float:
	var right := held("right") or Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D)
	var left := held("left") or Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A)
	return float(right) - float(left)

func _draw() -> void:
	for key: String in buttons:
		var p: Vector2 = buttons[key]
		var primary := key == ("strike" if sparring else "jump")
		var accent := Color("ffb263") if primary else Color("99f8e6")
		draw_circle(p + Vector2(0, 5), 45, Color("09132999"))
		draw_circle(p, 44, accent if held(key) else Color("112038ed"))
		draw_arc(p, 44, 0, TAU, 64, accent, 3.0, true)
		var color := Color("10203c") if held(key) else accent
		if key == "strike":
			draw_polygon(PackedVector2Array([p+Vector2(9,-24),p+Vector2(-16,4),p+Vector2(-2,4),p+Vector2(-9,24),p+Vector2(16,-4),p+Vector2(2,-4)]), PackedColorArray([color]))
		else:
			var angle := float({"left": PI, "right": 0, "jump": -PI/2, "duck": PI/2}[key])
			var dir := Vector2.RIGHT.rotated(angle)
			var side := dir.orthogonal()
			draw_line(p-dir*15, p+dir*14, color, 5.0, true)
			draw_polyline(PackedVector2Array([p+side*14, p+dir*15, p-side*14]), color, 5.0, true)
