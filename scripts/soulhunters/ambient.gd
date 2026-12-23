class_name SHAmbient
extends Node2D

## Lightweight screen-space atmosphere: fireflies, drifting leaves and low mist.
## Drawn procedurally so it adds no textures and stays crisp at any resolution.

var motes: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var time: float = 0.0
var theme_id: String = "sendero"


func set_theme(id: String) -> void:
	theme_id = id


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	for i: int in 34:
		motes.append({
			"pos": Vector2(rng.randf_range(0.0, 1280.0), rng.randf_range(90.0, 660.0)),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.35, 0.9),
			"radius": rng.randf_range(1.2, 2.8),
			"warm": rng.randf() < 0.65,
		})
	for i: int in 11:
		leaves.append({
			"pos": Vector2(rng.randf_range(0.0, 1280.0), rng.randf_range(-40.0, 520.0)),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(22.0, 52.0),
			"spin": rng.randf_range(-1.8, 1.8),
			"size": rng.randf_range(3.0, 6.0),
			"tone": rng.randf_range(0.0, 1.0),
		})
	set_process(true)


func _process(delta: float) -> void:
	time += delta
	for mote: Dictionary in motes:
		var pos: Vector2 = mote.pos
		pos.x += cos(time * float(mote.speed) + float(mote.phase)) * 14.0 * delta
		pos.y += sin(time * float(mote.speed) * 0.7 + float(mote.phase)) * 9.0 * delta
		mote.pos = pos
	for leaf: Dictionary in leaves:
		var pos: Vector2 = leaf.pos
		pos.x -= float(leaf.speed) * delta
		pos.y += (18.0 + sin(time * 1.4 + float(leaf.phase)) * 16.0) * delta
		if pos.x < -20.0:
			pos.x = 1300.0
		if pos.y > 720.0:
			pos.y = -20.0
		leaf.pos = pos
	queue_redraw()


func _draw() -> void:
	# Low ground mist drifting just above the painted terrain.
	for band: int in 3:
		var y := 560.0 + float(band) * 34.0
		var offset := sin(time * 0.18 + float(band) * 1.7) * 60.0
		draw_circle(Vector2(320.0 + float(band) * 310.0 + offset, y), 120.0, Color(0.82, 0.92, 0.86, 0.028))
		draw_circle(Vector2(180.0 + float(band) * 390.0 - offset, y + 8.0), 90.0, Color(0.90, 0.96, 0.88, 0.022))
	var warm := Color("f4d98a")
	var cool := Color("bfe8a8")
	match theme_id:
		"arroyo":
			warm = Color("e4f6ee")
			cool = Color("9fd8e8")
		"crepusculo":
			warm = Color("f2c08a")
			cool = Color("d8a8d8")
		"cascada":
			warm = Color("d8f4ff")
			cool = Color("a8e0f0")
		"santuario":
			warm = Color("ffd98a")
			cool = Color("f4c070")
	for mote: Dictionary in motes:
		var pulse := 0.45 + 0.55 * (0.5 + 0.5 * sin(time * 1.6 + float(mote.phase)))
		var color := warm if bool(mote.warm) else cool
		var radius := float(mote.radius)
		draw_circle(mote.pos, radius * 2.6, Color(color.r, color.g, color.b, 0.07 * pulse))
		draw_circle(mote.pos, radius, Color(color.r, color.g, color.b, 0.62 * pulse))
	for leaf: Dictionary in leaves:
		var angle := time * float(leaf.spin) + float(leaf.phase)
		var size := float(leaf.size)
		var tone := float(leaf.tone)
		var tint := Color("c9823f").lerp(Color("7f9a55"), tone)
		draw_set_transform(leaf.pos, angle, Vector2(1.0, 0.55))
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(-size, 0.0), Vector2(0.0, -size * 0.55), Vector2(size, 0.0), Vector2(0.0, size * 0.55),
			]),
			Color(tint.r, tint.g, tint.b, 0.55)
		)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
