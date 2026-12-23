class_name SHXPCrystal
extends Node2D

## Cristal de XP soltado al morir un enemigo. Rebote corto al aparecer, iman
## suave cuando Haniko se acerca y recoleccion automatica al cerrar la oleada.
## Geometria limpia (sin PNG) hasta sumar el arte final.

signal collected(xp: float)

@export var xp_value: float = 8.0
@export var magnet_radius: float = 120.0
@export var collect_radius: float = 26.0

var _game: Node = null
var _z: float = 26.0
var _zv: float = 120.0
var _age: float = 0.0
var _magnet: bool = false
var _done: bool = false
var _bob: float = 0.0


func setup(game: Node, value: float) -> void:
	_game = game
	xp_value = value
	_bob = randf() * TAU
	z_index = 3


func force_collect() -> void:
	_magnet = true


func _process(delta: float) -> void:
	if _done:
		return
	_age += delta
	# Rebote corto con gravedad hasta apoyar en el suelo.
	if _z > 0.0 or _zv > 0.0:
		_zv -= 420.0 * delta
		_z += _zv * delta
		if _z <= 0.0:
			_z = 0.0
			if absf(_zv) > 40.0:
				_zv = -_zv * 0.35
			else:
				_zv = 0.0
	var player: Node = _game.get("player") if _game != null else null
	if player != null and is_instance_valid(player):
		var to: Vector2 = player.position - position
		var dist := to.length()
		if _magnet or dist < magnet_radius:
			_magnet = true
			var pull := 320.0 if _magnet and dist < collect_radius * 2.0 else 180.0
			position += to.normalized() * pull * delta
			if dist < collect_radius:
				_collect()
				return
	_bob += delta * 3.0
	queue_redraw()


func _collect() -> void:
	if _done:
		return
	_done = true
	collected.emit(xp_value)
	queue_free()


func _draw() -> void:
	var y := -_z - 8.0 + sin(_bob) * 2.0
	var glow := Color(0.45, 0.9, 0.82, 0.28)
	draw_circle(Vector2(0.0, y), 12.0, glow)
	var pts := PackedVector2Array([
		Vector2(0.0, y - 10.0), Vector2(6.0, y), Vector2(0.0, y + 10.0), Vector2(-6.0, y),
	])
	draw_colored_polygon(pts, Color(0.62, 0.95, 0.88, 0.95))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.16, 0.5, 0.45, 0.9), 1.5, true)
	draw_line(Vector2(0.0, y - 10.0), Vector2(0.0, y + 10.0), Color(1, 1, 1, 0.5), 1.0)
	# Sombra de contacto en el suelo.
	draw_ellipse(Vector2(0.0, 2.0), 7.0, 2.6, Color(0.05, 0.09, 0.07, 0.22), true)