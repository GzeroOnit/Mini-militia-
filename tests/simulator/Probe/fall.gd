extends Node2D

const OUT := "res://.checks/"
var mover := CharacterBody2D.new()
var landed := false
var mode := ""

func _ready() -> void:
	if FileAccess.file_exists(OUT + "mode.json"):
		mode = JSON.parse_string(FileAccess.get_file_as_string(OUT + "mode.json"))
	var platform := StaticBody2D.new()
	add_child(platform)
	platform.position = Vector2(240, 210)
	_box(platform, Vector2(400, 22))
	add_child(mover)
	mover.position = $Lantern.position
	_box(mover, Vector2(26, 26))

func _box(body: PhysicsBody2D, size: Vector2) -> void:
	var box := RectangleShape2D.new()
	box.size = size
	var collision := CollisionShape2D.new()
	collision.shape = box
	body.add_child(collision)

func _draw() -> void:
	draw_rect(Rect2(40, 199, 400, 22), Color.LIGHT_SEA_GREEN)
	draw_circle(Vector2(240, 40), 13, Color.SKY_BLUE, false, 2.0)

func _physics_process(delta: float) -> void:
	if landed:
		return
	mover.velocity.y += 800.0 * delta
	mover.move_and_slide()
	$Lantern.position = mover.position
	if mover.is_on_floor():
		landed = true
		if not mode.is_empty():
			var data := {"floor": mover.is_on_floor(), "distance": mover.position.y - 40.0,
				"editor_hint": Engine.is_editor_hint(), "pid": OS.get_process_id(),
				"tree": str(get_tree().get_instance_id())}
			print("HARBOR_PHYSICS ", mode, " ", data)
			var result := FileAccess.open(OUT + mode + ".json", FileAccess.WRITE)
			result.store_string(JSON.stringify(data))
			result.close()
