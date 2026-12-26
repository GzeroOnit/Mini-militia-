extends CharacterBody2D

signal hit(points_left: int)
enum State { IDLE, WALK, JUMP, CROUCH, ATTACK, HURT }
const CLIPS := [&"idle", &"walk", &"jump", &"crouch", &"attack", &"hurt"]
@export var cpu := false
var state := State.IDLE
var state_time := 0.0
var health := 5
var cooldown := 0.0
var connected := false
var facing := 1
var request := ""
var opponent: CharacterBody2D
@onready var pad = $"../Pad"

func _ready() -> void:
	opponent = $"../Player" if cpu else $"../Rival"
	if not cpu:
		pad.pressed.connect(_pressed)

func _pressed(action: String) -> void:
	if action in ["strike","jump"]:
		request = action

func _unhandled_key_input(event: InputEvent) -> void:
	if cpu or not event.is_pressed() or event.is_echo():
		return
	if event.keycode in [KEY_W, KEY_UP]:
		_pressed("jump")
	elif event.keycode in [KEY_SPACE, KEY_X]:
		_pressed("strike")

func _change(next: State) -> void:
	if state == next:
		return
	state = next
	state_time = 0.0
	$Actor.play(CLIPS[next])
	if next == State.ATTACK:
		connected = false
		cooldown = 1.2 if cpu else 0.5
	var crouch := next == State.CROUCH
	$Hurtbox.scale.y = 0.34 if crouch else 1.0
	$Hurtbox.position.y = 46 if crouch else 0

func take_hit(direction: int) -> void:
	if state == State.HURT or health <= 0:
		return
	health -= 1
	_change(State.HURT)
	velocity.x = 465.0 * direction
	hit.emit(health)

func _physics_process(delta: float) -> void:
	state_time += delta
	cooldown -= delta
	var gap := opponent.position.x - position.x
	if state != State.ATTACK:
		facing = 1 if gap > 0 else -1
		$Actor.flip_h = facing < 0
		$Actor.position.x = 16 * facing
		$Hitbox.position.x = 56 * facing
	var axis: float = pad.axis()
	var duck: bool = pad.held("duck") or Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S)
	if cpu:
		axis = float(facing) if absf(gap) > 92 else 0.0
		duck = false
		if absf(gap) < 110 and cooldown <= 0:
			request = "strike"
	if state == State.HURT and state_time < 0.27:
		velocity.x = move_toward(velocity.x,0,1950*delta)
	elif state == State.ATTACK and state_time < 0.36:
		if not connected and state_time > 0.08 and state_time < 0.235:
			if $Hitbox.overlaps_area(opponent.get_node("Hurtbox")):
				opponent.take_hit(facing)
				connected = true
	else:
		velocity.x = axis * (132 if cpu else 270)
		if not is_on_floor():
			_change(State.JUMP)
		elif request == "jump":
			velocity.y = -685
			_change(State.JUMP)
		elif request == "strike" and cooldown <= 0:
			velocity.x = 0
			_change(State.ATTACK)
		elif duck:
			velocity.x = 0
			_change(State.CROUCH)
		else:
			_change(State.IDLE if axis == 0.0 else State.WALK)
	request = ""
	velocity.y += 1540 * delta
	move_and_slide()
	position.x = clampf(position.x,48,912)
