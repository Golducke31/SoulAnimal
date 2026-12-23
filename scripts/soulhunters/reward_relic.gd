class_name SHRewardRelic
extends Node2D

## Reliquia flotante del cofre. Se dibuja en su propio nodo (z_index superior
## a la tapa abierta) con fallback geometrico limpio hasta sumar el PNG final.

@export var texture: Texture2D = null


func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(-24, -24, 48, 48), false)
		return
	draw_circle(Vector2.ZERO, 20.0, Color(0.45, 0.9, 0.82, 0.30))
	var pts := PackedVector2Array([
		Vector2(0, -16), Vector2(12, 0), Vector2(0, 16), Vector2(-12, 0),
	])
	draw_colored_polygon(pts, Color(0.62, 0.95, 0.88, 0.95))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.16, 0.5, 0.45, 0.9), 1.5, true)
	draw_circle(Vector2.ZERO, 5.0, Color("f2d9a1"))