extends Node3D

func _ready() -> void:
	var player: AnimationPlayer = $Kinetic/AnimationPlayer
	player.get_animation("Spin").loop_mode = Animation.LOOP_LINEAR
	player.play("Spin")

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton or event.is_action_pressed("ui_accept"):
		if absf($Gem.linear_velocity.y) < 0.45:
			$Gem.apply_central_impulse(Vector3.UP*6.2)
