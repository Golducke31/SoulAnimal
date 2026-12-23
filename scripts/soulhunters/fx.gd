class_name SHFx
extends Node2D

## Drawn VFX: arcs, rings and bursts. Pure geometry keeps the art style crisp.

var shape: String = "ring" # ring | arc | spark | trail | dust | slash | wave | ember
var color: Color = Color.WHITE
var age: float = 0.0
var lifetime: float = 0.35
var start_radius: float = 12.0
var end_radius: float = 90.0
var from_angle: float = -0.8
var to_angle: float = 0.8
var direction: float = 0.0
var thickness: float = 5.0
var flatten_y: float = 1.0


func configure(
	p_position: Vector2,
	p_shape: String,
	p_color: Color,
	p_lifetime: float = 0.35,
	p_start_radius: float = 12.0,
	p_end_radius: float = 90.0,
	p_direction: float = 0.0,
	p_flatten_y: float = 1.0
) -> void:
	position = p_position
	shape = p_shape
	color = p_color
	lifetime = maxf(0.05, p_lifetime)
	start_radius = p_start_radius
	end_radius = p_end_radius
	direction = p_direction
	flatten_y = p_flatten_y
	z_index = 12


func _process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(age / lifetime, 0.0, 1.0)
	var fade := 1.0 - t
	var radius := lerpf(start_radius, end_radius, t)
	var tint := Color(color.r, color.g, color.b, fade * 0.9)
	match shape:
		"arc":
			var half := lerpf(0.85, 0.35, t)
			draw_arc(Vector2.ZERO, radius, direction - half, direction + half, 28, tint, thickness * fade, true)
		"spark":
			for i: int in 8:
				var angle := TAU * float(i) / 8.0 + t * 0.6
				var inner := radius * 0.55
				var outer := radius * (0.9 + 0.2 * sin(float(i) * 2.1))
				draw_line(Vector2.RIGHT.rotated(angle) * inner, Vector2.RIGHT.rotated(angle) * outer, tint, 3.0 * fade, true)
		"dust":
			# Footstep / landing puff: a few soft circles expanding and fading.
			for i: int in 4:
				var offset := Vector2(cos(float(i) * 1.9 + direction), sin(float(i) * 1.9 + direction) * 0.55)
				draw_circle(offset * radius * 0.45, radius * (0.55 - 0.08 * float(i)), Color(color.r, color.g, color.b, fade * 0.34))
		"slash":
			# Separate SlashVFX arc: a bright crescent drawn on top of the
			# weapon pose at the impact frame, never baked into the sheet.
			var half := lerpf(0.85, 0.32, t)
			draw_arc(Vector2.ZERO, radius, direction - half, direction + half, 24, tint, thickness * fade, true)
			draw_arc(
				Vector2.ZERO, radius * 0.74, direction - half * 0.8, direction + half * 0.8,
				18, Color(1.0, 1.0, 1.0, fade * 0.45), 2.0, true
			)
		"trail":
			draw_circle(Vector2.ZERO, radius * 0.5, Color(color.r, color.g, color.b, fade * 0.22))
		"wave":
			# Onda de impacto circular achatada en el plano de las baldosas
			# (perspectiva 2.5D: flatten_y ~0.36).
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, maxf(0.05, flatten_y)))
			draw_circle(Vector2.ZERO, radius * 0.74, Color(color.r, color.g, color.b, fade * 0.26))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, tint, thickness * 2.2 * fade, true)
			draw_arc(
				Vector2.ZERO, radius * 0.78, 0.0, TAU, 40,
				Color(color.r, color.g, color.b, fade * 0.72), thickness * 1.3 * fade, true
			)
			draw_arc(
				Vector2.ZERO, radius * 1.05, 0.0, TAU, 48,
				Color(1.0, 1.0, 1.0, fade * 0.50), maxf(1.0, thickness * 0.55 * fade), true
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"ember":
			# Brasas pequeñas que ascienden: estela de la Picada de Brasa.
			for i: int in 5:
				var ox := sin(float(i) * 2.1 + age * 16.0 + direction) * radius * 0.55
				var oy := -radius * (0.25 + 0.2 * float(i)) * (1.0 - t * 0.5)
				draw_circle(
					Vector2(ox, oy), maxf(1.2, 3.4 * fade),
					Color(color.r, color.g, color.b, fade * 0.85)
				)
		_:
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, tint, thickness * fade, true)
			draw_arc(Vector2.ZERO, radius * 0.72, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, fade * 0.3), 2.0, true)
