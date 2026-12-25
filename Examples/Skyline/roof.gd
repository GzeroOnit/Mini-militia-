@tool
extends StaticBody2D

func _draw() -> void:
	var rect: Rect2 = $CollisionShape2D.shape.get_rect()
	draw_rect(rect, Color("10192f"))
	draw_rect(Rect2(rect.position,Vector2(rect.size.x,8)),Color("82ead9"))
	draw_rect(Rect2(rect.position + Vector2(0,8),Vector2(rect.size.x,10)),Color("227789"))
	for x in range(int(rect.position.x)+15, int(rect.end.x)-16, 27):
		draw_rect(Rect2(x,rect.position.y+33,10,16),Color("23334e"))
