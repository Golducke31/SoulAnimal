extends Area2D

## Fast water projectile spawned from the rune ring.
var velocity: Vector2 = Vector2.LEFT * 360.0
var damage: float = 12.0
var life: float = 2.2
var owner_game: Node = null
# Lanza rúnica a altura de pecho: no se salta con Espacio.
var z_max_impacto: float = 170.0
var ataque_id: String = "attack_rafaga_runas"
var dodge_notified: bool = false

func configure(game: Node, at: Vector2, dir: Vector2, hit_damage: float) -> void:
	owner_game = game
	position = at
	velocity = dir.normalized() * 360.0
	damage = hit_damage
	rotation = velocity.angle()

func _process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if owner_game == null or not owner_game.has_method("is_combat_active"):
		return
	var player = owner_game.get("player")
	if player != null and is_instance_valid(player):
		# La lanza apunta al pecho (pies - 30 px); se compara contra ese centro.
		var chest: Vector2 = player.position + Vector2(0.0, -30.0)
		if position.distance_to(chest) <= 42.0:
			if player.z_height >= z_max_impacto:
				if not dodge_notified and owner_game.has_method("_notify_air_dodge"):
					dodge_notified = true
					owner_game._notify_air_dodge(ataque_id, player.position)
			else:
				if owner_game.has_method("_apply_enemy_hit"):
					owner_game._apply_enemy_hit(null, damage, velocity.normalized() * 120.0, z_max_impacto, ataque_id)
				queue_free()
