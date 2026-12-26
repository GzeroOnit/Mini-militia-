extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail:String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ",detail)

func wait_steps(steps: int) -> void:
	for _step in steps:
		await physics_frame

func touch(point:Vector2, pressed:bool, index:int = 0) -> void:
	var tap := InputEventScreenTouch.new()
	tap.position = point
	tap.index = index
	tap.pressed = pressed
	root.push_input(tap, true)

func run() -> void:
	var loaded: PackedScene = load("res://main.tscn")
	var game = loaded.instantiate()
	root.add_child(game)
	current_scene = game
	await wait_steps(30)
	match ProjectSettings.get_setting("application/config/name"):
		"FirstScene":
			var target := game.get_node("Kite") as Sprite2D
			check(target.texture.get_size() == Vector2(320,320), "Imported SVG sprite")
			check(target.position == Vector2(480,270),"Original desktop scene coordinates")
			var angles := []
			game.turned.connect(func(n: int) -> void: angles.append(n))
			touch(Vector2(480,270),true)
			touch(Vector2(480,270),false)
			check(angles == [45] and is_equal_approx(target.rotation_degrees,45.0),"Kite emits 45 degree turn signal")
			var edit := PackedScene.new()
			target.rotation = 0.125
			check(edit.pack(game) == OK,"Pack modified desktop scene")
			check(ResourceSaver.save(edit, "res://edited.tscn") == OK,"Save scene")
			var first = ResourceLoader.load("res://created.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE).instantiate()
			check(first is Node2D and first.get_node("TestSprite").texture.get_width() == 320,"Reopen editor-created scene in fresh process")
			first.free()
			for i in 8:
				var tex := load("res://extra_%s.svg" % i) as Texture2D
				check(tex.get_width() == 320,"Texture %s imported" % i)
		"Skyline":
			await skyline(game)
		"Sparring":
			await sparring(game)
		"Observatory":
			await observatory(game)
		_:
			check(false, "Unexpected project")
	game.queue_free()
	await process_frame
	await process_frame
	print("CHECKS ",checks," FAILED ",failures)
	quit(1 if failures else 0)

func skyline(game:Node) -> void:
	var player := game.get_node("Runner") as CharacterBody2D
	var actor := player.get_node("AnimatedSprite2D") as AnimatedSprite2D
	check(player.is_on_floor() and absf(player.position.y-345) < 2,"Gravity lands on a StaticBody2D")
	touch(Vector2(188,467),true)
	await wait_steps(30)
	check(actor.animation == &"walk" and player.position.x > 162,"Touch to run")
	check(game.collected.size() == 1,"Collect first spark")
	await wait_steps(13)
	touch(Vector2(877,467),true,1)
	await wait_steps(12)
	check(player.velocity.y < 0 and player.position.y < 310 and actor.animation == &"jump","Two-finger running jump")
	touch(Vector2(877,467),false,1)
	await wait_steps(34)
	touch(Vector2(188,467),false)
	await wait_steps(16)
	check(player.is_on_floor() and absf(player.position.y-276) < 2 and actor.animation == &"idle","Land on second roof then stop")
	check(game.collected.size() == 2,"Collect second spark")
	player.position.y = 800
	await wait_steps(12)
	check(absf(player.position.x-game.spawn.x)<2 and player.position.y<300,"Checkpoint recovers a fall")
	touch(Vector2(78,467),true)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not game.get_node("HUD/Pad").held("left"),"Simulated pause clears held touch")

	# No teleports after the forced fall. Finish with real touch events.
	touch(Vector2(188,467),true)
	var jumps := [541,810,1086,1394]
	for _frame in 360:
		if game.complete:
			break
		if jumps.size() and player.is_on_floor() and player.position.x >= jumps.front():
			jumps.pop_front()
			touch(Vector2(877,467),true,1)
			touch(Vector2(877,467),false,1)
		await physics_frame
	touch(Vector2(188,467),false)
	check(game.complete and game.collected.size() == 6,"Finish all rooftops with touch controls")

func sparring(game:Node) -> void:
	var hero = game.get_node("Player")
	var rival = game.get_node("Rival")
	rival.set_physics_process(false)
	check(hero.state == hero.State.IDLE,"Idle animation state")
	touch(Vector2(188,467),true)
	await wait_steps(8)
	check(hero.velocity.x>0 and hero.get_node("Actor").animation == &"walk","Walk animation")
	touch(Vector2(188,467),false)
	touch(Vector2(298,467),true)
	await wait_steps(8)
	check(hero.get_node("Actor").animation == &"crouch" and hero.get_node("Hurtbox").scale.y < 0.5,"Guard shrinks hurtbox")
	touch(Vector2(298,467),false)
	touch(Vector2(858,363),true)
	await wait_steps(8)
	touch(Vector2(858,363),false)
	check(hero.velocity.y<0 and hero.get_node("Actor").animation == &"jump","Jump animation")
	await wait_steps(58)
	rival.position = hero.position + Vector2(94,0)
	await wait_steps(5)
	touch(Vector2(872,467),true)
	await wait_steps(10)
	touch(Vector2(872,467),false)
	check(hero.get_node("Actor").animation == &"attack" and rival.get_node("Actor").animation == &"hurt","Strike transitions into hit reaction")
	await wait_steps(22)
	check(rival.health == 4 and hero.state == hero.State.IDLE,"One hit per strike then recovery")
	rival._change(rival.State.CROUCH)
	touch(Vector2(872,467),true)
	await wait_steps(24)
	touch(Vector2(872,467),false)
	check(rival.health == 4,"Crouch avoids attack hitbox")

func observatory(game:Node) -> void:
	var rotor := game.get_node("Kinetic")
	var actor := rotor.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var player := rotor.get_node("AnimationPlayer") as AnimationPlayer
	var old := actor.global_transform
	check(game.get_node("View").current and game.get_node("Key").light_energy>0,"Active 3D camera and lighting")
	check(actor.mesh.get_surface_count()==2 and actor.mesh.surface_get_material(1) != null, "GLB imported with two surfaces and material")
	await wait_steps(18)
	check(player.current_animation=="Spin" and not actor.global_transform.is_equal_approx(old),"GLB animation changes transform")
	await wait_steps(380)
	var gem := game.get_node("Gem") as RigidBody3D
	check(absf(gem.position.y-0.28) < 0.04,"RigidBody3D collided with floor")
	touch(Vector2(410,190),true)
	await wait_steps(4)
	touch(Vector2(410,190),false)
	check(gem.linear_velocity.y > 3,"Touch impulse launches orb")
