extends CharacterBody2D

const SPEED := 265.0
const GRAVITY := 1440.0
const JUMP := 595.0
@onready var pad = $"../HUD/Pad"
@onready var actor: AnimatedSprite2D = $AnimatedSprite2D
var jump_buffer := 0.0
var coyote_time := 0.0

func _ready() -> void:
	pad.pressed.connect(_pressed)

func _pressed(action: String) -> void:
	if action == "jump":
		jump_buffer = 0.13

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode in [KEY_SPACE,KEY_UP,KEY_W]:
		_pressed("jump")

func _physics_process(delta: float) -> void:
	var direction: float = pad.axis()
	velocity.x = move_toward(velocity.x, direction*SPEED, 2250*delta)
	coyote_time = 0.105 if is_on_floor() else maxf(0, coyote_time-delta)
	velocity.y = minf(900, velocity.y + GRAVITY*delta)
	if coyote_time > 0 and jump_buffer > 0:
		velocity.y = -JUMP
		coyote_time = 0
		jump_buffer = 0
	jump_buffer = maxf(0, jump_buffer-delta)
	move_and_slide()
	position.x = clampf(position.x, 18, 1856)
	if direction != 0:
		actor.flip_h = direction < 0
	actor.play("jump" if not is_on_floor() else ("walk" if absf(velocity.x)>5 else "idle"))
