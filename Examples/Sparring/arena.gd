@tool
extends Node2D

var finished := false

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	$Player.hit.connect(_score)
	$Rival.hit.connect(_score)
	$Pad.pressed.connect(_restart)

func _restart(action:String) -> void:
	if finished and action == "strike":
		get_tree().reload_current_scene()

func _unhandled_key_input(event:InputEvent) -> void:
	if not Engine.is_editor_hint() and event.is_pressed() and not event.is_echo() and event.keycode in [KEY_X,KEY_SPACE]:
		_restart("strike")

func _score(points_left: int) -> void:
	queue_redraw()
	if points_left == 0:
		finished = true
		$Player.set_physics_process(false)
		$Rival.set_physics_process(false)
		$Hint.text = ("Victory" if $Player.health else "Defeat") + "    ·    Strike to replay"

func _draw() -> void:
	draw_rect(Rect2(0,0,960,540),Color("0f142f"))
	draw_circle(Vector2(480,326), 220, Color("392257"))
	for i in range(26):
		draw_rect(Rect2(0,117+i*10,960,6),Color("0f142f").lerp(Color("ea638c"),i/26.0))
	for i in range(20):
		draw_rect(Rect2(i*52-20,350-abs(sin(i*13))*116,46,166),Color("182445"))
	draw_rect(Rect2(0,372,960,168),Color("161531"))
	draw_line(Vector2(0,372),Vector2(960,372),Color("aef9e1"),6)
	for i in range(18):
		draw_line(Vector2(480,372) + Vector2.RIGHT*(i-9)*50,Vector2(480,540) + Vector2.RIGHT*(i-9)*100,Color("2e2c52"),2)
	for i in range(5):
		for side in [0,1]:
			var fighter = $Player if side == 0 else $Rival
			var active: bool = Engine.is_editor_hint() or i < fighter.health
			var color := Color("aef9e1") if side == 0 else Color("ef7891")
			var x := 44 + i*78 if side == 0 else 846 - i*78
			draw_rect(Rect2(x,32,70,20),color if active else Color("423a64"))
	draw_string(ThemeDB.fallback_font,Vector2(466,52),"VS",HORIZONTAL_ALIGNMENT_LEFT,-1,21)
