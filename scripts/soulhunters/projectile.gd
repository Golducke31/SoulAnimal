class_name SHProjectile
extends Node2D

var owner_game: Node = null
var velocity: Vector2 = Vector2.RIGHT
var damage: float = 10.0
var life: float = 1.4
var radius: float = 8.0
var color: Color = Color.WHITE
var faction: String = "player"
var pierce: int = 1
var hit_ids: Dictionary = {}
var slow_on_hit: float = 0.0
var stun_on_hit: float = 0.0
# Clasificación por altura: el proyectil solo golpea si Haniko está por debajo
# de z_max_impacto (los runas del jefe van a altura de pecho/cabeza).
var z_max_impacto: float = 9999.0
var attack_id: String = ""
var dodge_notified: bool = false


func configure(
	p_game: Node,
	p_position: Vector2,
	p_velocity: Vector2,
	p_damage: float,
	p_color: Color,
	p_faction: String = "player",
	p_radius: float = 8.0,
	p_life: float = 1.4,
	p_pierce: int = 1
) -> void:
	owner_game = p_game
	position = p_position
	velocity = p_velocity
	damage = p_damage
	color = p_color
	faction = p_faction
	radius = p_radius
	life = p_life
	pierce = p_pierce
	z_index = 8


func _process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if owner_game != null and owner_game.has_method("resolve_projectile"):
		owner_game.resolve_projectile(self)
	queue_redraw()


func register_hit(id: int) -> void:
	hit_ids[id] = true
	pierce -= 1
	if pierce <= 0:
		queue_free()


func has_hit(id: int) -> bool:
	return hit_ids.has(id)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius + 4.0, Color(color.r, color.g, color.b, 0.18))
	draw_circle(Vector2.ZERO, radius, color)
	draw_arc(Vector2.ZERO, radius + 2.0, 0.0, TAU, 16, Color.WHITE, 1.0)
