extends Node2D
## Ghana's mission flag on a supported crossbar. It stays fixed in the scene.

func place(view: Vector2, marker: float, player: float, zoom: float) -> void:
	position = Vector2(view.x * (0.565 + (marker - player) * 0.012), view.y * 0.795)
	scale = Vector2.ONE * (view.y / 720.0) * clampf(zoom, 0.85, 1.45)

func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(27, 0), Vector2(17, 5), Vector2(-10, 4)]), Color(0, 0, 0, 0.35))
	draw_line(Vector2(0, 0), Vector2(0, -125), Color("bac6cf"), 4, true)
	draw_line(Vector2(0, -123), Vector2(86, -123), Color("bac6cf"), 3, true)
	draw_rect(Rect2(2, -122, 84, 18), Color("ce1126"))
	draw_rect(Rect2(2, -104, 84, 18), Color("fcd116"))
	draw_rect(Rect2(2, -86, 84, 18), Color("006b3f"))
	var points := PackedVector2Array()
	for point: int in range(10):
		var angle: float = point * PI / 5.0 - PI * 0.5
		points.append(Vector2(44, -95) + Vector2.from_angle(angle) * (11.0 if point % 2 == 0 else 4.5))
	draw_colored_polygon(points, Color("101214"))
