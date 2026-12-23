extends Node2D

## Marcador de runa en el suelo -> chorro de agua de la Cascada.
## Usa los DOS assets dedicados: vfx_chorro_cascada.png (columna vertical) y
## vfx_geiser_agua.png (salpicadura en la base). Antes solo se veía una bolita
## celeste del marcador; ahora la erupción es una columna alta con salpicadura.
var owner_game: Node = null
var timer: float = 0.62
var fired: bool = false
## Columna vertical: no se salta con Espacio (z_max muy por encima del ápice).
var z_max_impacto: float = 240.0
var ataque_id: String = "attack_geiser"


func configure(game: Node, at: Vector2, delay: float = 0.0) -> void:
	owner_game = game
	position = at
	timer = 0.62 + delay


func _process(delta: float) -> void:
	modulate.a = 0.85 + 0.15 * sin(timer * 14.0)
	if fired:
		return
	timer -= delta
	if timer > 0.0:
		return
	fired = true
	_erupt()


func _erupt() -> void:
	var telegrafo: Sprite2D = get_node_or_null("Telegrafo") as Sprite2D
	if telegrafo != null:
		telegrafo.visible = false
	# 1) Columna vertical: crece desde el suelo en 0.14 s y se desvanece.
	var columna: Sprite2D = get_node_or_null("Columna") as Sprite2D
	if columna != null:
		columna.texture = SHData.tex(SHData.ART + "vfx/vfx_chorro_cascada.png")
		columna.visible = true
		columna.position = Vector2(0.0, -150.0)
		columna.scale = Vector2(0.85, 0.05)
		columna.modulate = Color(0.86, 0.98, 1.0, 0.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(columna, "scale:y", 0.58, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(columna, "position:y", -142.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(columna, "modulate:a", 0.95, 0.07)
		tw.tween_property(columna, "modulate:a", 0.0, 0.30).set_delay(0.48)
	# 2) Salpicadura en la base (asset dedicado), escalada en 0.12 s.
	var splash: Sprite2D = get_node_or_null("Geiser") as Sprite2D
	if splash != null:
		splash.texture = SHData.tex(SHData.ART + "vfx/vfx_geiser_agua.png")
		splash.position = Vector2(0.0, -12.0)
		splash.scale = Vector2(0.62, 0.62)
		splash.modulate = Color(1.0, 1.0, 1.0, 0.0)
		splash.visible = true
		var tw := create_tween().set_parallel(true)
		tw.tween_property(splash, "scale", Vector2.ONE * 1.02, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(splash, "modulate:a", 1.0, 0.06)
		tw.tween_property(splash, "modulate:a", 0.0, 0.32).set_delay(0.46)
	modulate.a = 1.0
	# Gotas y onda en las baldosas: el impacto se lee en 2.5D.
	if owner_game != null and owner_game.has_method("_spawn_fx"):
		owner_game._spawn_fx(position + Vector2(0.0, 4.0), "wave", Color("8fe8f2"), 0.36, 14.0, 78.0, 0.0, 0.36)
		for i: int in 6:
			var ang := TAU * float(i) / 6.0
			var dir := Vector2(cos(ang), sin(ang) * 0.5)
			owner_game._spawn_fx(position + dir * randf_range(18.0, 46.0), "spark", Color("b7f4ff"), 0.26, 5.0, 18.0, ang)
	if owner_game != null:
		var player = owner_game.get("player")
		if player != null and is_instance_valid(player) and position.distance_to(player.position) <= 120.0:
			if player.z_height >= z_max_impacto:
				if owner_game.has_method("_notify_air_dodge"):
					owner_game._notify_air_dodge(ataque_id, player.position)
			else:
				owner_game._apply_enemy_hit(null, 16.0, Vector2.UP * 180.0, z_max_impacto, ataque_id)
	await get_tree().create_timer(0.9).timeout
	queue_free()
