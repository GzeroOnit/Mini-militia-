@tool
extends Node2D

func _draw() -> void:
	for y in range(0, 540, 2):
		var t := smoothstep(30.0, 410.0, float(y))
		draw_rect(Rect2(0, y, 960, 2), Color("22245c").lerp(Color("f88b7b"), t))
	var random := RandomNumberGenerator.new()
	random.seed = 821
	for i in 90:
		draw_circle(Vector2(random.randf_range(0,960),random.randf_range(0,214)),random.randf_range(0.6,1.7),Color("ffdbac99"))
	var sun := Vector2(696, 165)
	draw_circle(sun, 91, Color("ffb27219"))
	draw_circle(sun, 72, Color("ffb27234"))
	draw_circle(sun, 56, Color("ffe5ad"))
	for _i in 14:
		draw_rect(Rect2(random.randi_range(-40, 935),random.randi_range(148, 294),random.randi_range(50, 164),3),Color("ffbd982f"))
	for band in 3:
		var x := -25
		var base := [Color("574079"), Color("343362"), Color("172043")][band] as Color
		while x < 960:
			var w := random.randi_range(36, 116)
			var y := random.randi_range(208, 346) + band * 55
			draw_rect(Rect2(x,y,w,540-y),base)
			draw_rect(Rect2(x+w*0.33,y-13,w*0.41,13),base)
			if random.randf() > 0.62:
				draw_line(Vector2(x+20,y),Vector2(x+20,y-38),base,2)
				draw_circle(Vector2(x+20,y-38),2,Color("ffd083"))
			for row in range(y+12, 498, 14):
				for col in range(x+9,x+w-6,13):
					if random.randf() < 0.3:
						draw_rect(Rect2(col,row,5,6),Color("ffc57d45"))
			x += w + random.randi_range(2, 17)
