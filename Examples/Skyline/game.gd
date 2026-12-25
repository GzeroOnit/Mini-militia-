extends Node2D

const BEACONS := [Vector2(211,310),Vector2(486,241),Vector2(758,171),Vector2(1040,245),Vector2(1321,191),Vector2(1720,269)]
var collected := {}
var spawn := Vector2(76,326)
var elapsed := 0.0
var complete := false
@onready var runner := $Runner
@onready var status := $HUD/Status

func _ready() -> void:
	$HUD/Pad.pressed.connect(_pressed)
	_update_status()

func _pressed(action: String) -> void:
	if complete and action == "jump":
		get_tree().reload_current_scene()

func _unhandled_key_input(event: InputEvent) -> void:
	if complete and event.is_pressed() and not event.is_echo() and event.keycode in [KEY_SPACE,KEY_UP,KEY_W]:
		_pressed("jump")

func _update_status() -> void:
	status.text = "%02d   /   %02d" % [collected.size(), BEACONS.size()]
	if collected.size() == BEACONS.size():
		complete = true
		runner.set_physics_process(false)
		runner.actor.play("idle")
		$HUD/Message.text = "All six sparks collected!     Jump to replay"
	elif collected.size() > 0:
		$HUD/Message.text = ""

func _physics_process(delta: float) -> void:
	elapsed += delta
	$Camera2D.position.x = clampf(runner.position.x + 160, 480, 1395)
	if runner.position.y > 614:
		runner.position = spawn
		runner.velocity = Vector2.ZERO
	for point: Vector2 in BEACONS:
		if not collected.has(point) and runner.position.distance_to(point) < 54:
			collected[point] = true
			spawn = point
			_update_status()
	queue_redraw()

func _draw() -> void:
	for point: Vector2 in BEACONS:
		if collected.has(point):
			continue
		var p := point + Vector2(0,4*sin(elapsed*3 + point.x))
		draw_circle(p,24,Color("ffdf6828"))
		draw_circle(p,17,Color("ffdf6838"))
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-15),p+Vector2(10,0),p+Vector2(0,15),p+Vector2(-10,0)]), Color("ffce56"))
		draw_line(p+Vector2(0,-8),p+Vector2(-4,0),Color.WHITE,3)
