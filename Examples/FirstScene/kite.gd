extends Node2D

signal turned(degrees: int)

func _ready() -> void:
	turned.connect(_announce)

func _unhandled_input(event: InputEvent) -> void:
	var tap := event is InputEventScreenTouch
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if (tap or click) and event.is_pressed() and event.device != InputEvent.DEVICE_ID_EMULATION:
		$Kite.rotate(PI / 4.0)
		turned.emit(roundi($Kite.rotation_degrees))

func _announce(degrees: int) -> void:
	print("Kite angle ", degrees)
