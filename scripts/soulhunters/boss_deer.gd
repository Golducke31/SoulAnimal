class_name SHBoss
extends Node2D

## Ciervo Guardián de la Cascada — ONE rigid sprite block. No independently
## moving head, neck, collar, legs or torso. Only CuerpoContainer animates;
## rune glow and charge orb are children of the same block.

enum State { INTRO, CHASE, CARGA, ATTACK, RECOVER, STAGGER, PHASE2, DEAD }

const DURATIONS := {
	"intro_despertar": 2.2,
	"attack_embestida": 0.95,
	"attack_pisoton": 0.95,
	"attack_runas": 1.35,
	"attack_rafaga_runas": 1.45,
	"attack_geiser": 1.35,
	"attack_bramido_marea": 1.0,
	"stagger": 2.0,
	"transicion_fase2": 1.8,
}
const RING_CENTER := Vector2(0, -295)
const COL_FISICO := Color(0.95, 0.66, 0.29, 1.0)
const COL_RUNA := Color(0.30, 0.91, 0.96, 1.0)
const COL_BRAMIDO := Color(0.66, 0.90, 0.86, 1.0)
const BOSS_SCALE := 1.13

# Clasificación por altura (px sobre las baldosas). El daño solo se aplica si
# Haniko está por debajo de z_max_impacto; el ápice del salto ronda 81 px.
const Z_MAX_PISOTON := 42.0    # onda baja rasante: 100 % saltable con Espacio
const Z_MAX_BRAMIDO := 50.0    # ola rasante: saltable en el ápice
const Z_MAX_EMBESTIDA := 180.0 # cuerpo + astas: NO saltable
const Z_MAX_GEISER := 240.0    # columna vertical: NO saltable
const Z_MAX_RUNAS := 170.0     # proyectiles a pecho/cabeza: NO saltables

var owner_game: Node = null
var actor_id: String = "deer_guardian"
var kind: String = "enemy"
var display_name: String = "Ciervo Guardián"
var alive: bool = true
var hp: float = 460.0
var max_hp: float = 460.0
var radius: float = 58.0
var base_damage: float = 18.0
var speed: float = 74.0
var stun: float = 0.0
var slow: float = 0.0
var marked: float = 0.0
var telegraph: float = 0.0
var telegraph_duration: float = 0.70
var cooldown: float = 1.0
var target: Node2D = null
var facing: float = -1.0
var accent: Color = Color("c98f5a")
var state: State = State.INTRO
var attack_dir: Vector2 = Vector2.LEFT

var shadow: Sprite2D
var visual_pivot: Node2D
var cuerpo_container: Node2D
var pose_fx: Node2D
var cuerpo_completo: Sprite2D
var anillo: Sprite2D
var runas_glow: Sprite2D
var orbe_carga: Sprite2D
var rim_light: Sprite2D
var runa_particulas: CPUParticles2D
var punto_ataque: Marker2D
var anim_player: AnimationPlayer
var capa_telegraphs: Node2D

@export_group("Poses clave")
@export var tex_pose_idle: Texture2D
@export var tex_pose_embestida: Texture2D
@export var tex_pose_encabritado: Texture2D
@export var tex_pose_stagger: Texture2D
@export var tex_pose_muerte: Texture2D

## Proporciones normalizadas: las cuatro pose tenían áreas de cuerpo muy
## distintas (embestida 1.48x, encabritado 0.80x respecto al idle). El factor
## compensa el tamaño aparente sin alterar la anatomía dibujada ni el anillo.
## "muerte" es la pose caído/purificado: mismo cuerpo/montura/cuernos y la
## misma línea de piso que las pezuñas de pie (anim_vivo 0 = sin respiración).
const POSE_CONFIG := {
	"idle": {"origin": Vector2(164, 331), "anillo_pos": Vector2(0, -295), "anillo_rot": 0.0, "anillo_scale": 0.95, "skew": 0.0, "anim_vivo": 1.0, "body_scale": 1.00},
	"embestida": {"origin": Vector2(374, 331), "anillo_pos": Vector2(-135, -255), "anillo_rot": -12.0, "anillo_scale": 0.90, "skew": -0.07, "anim_vivo": 0.65, "body_scale": 1.00},
	"encabritado": {"origin": Vector2(212, 331), "anillo_pos": Vector2(-30, -315), "anillo_rot": 10.0, "anillo_scale": 0.92, "skew": 0.05, "anim_vivo": 0.8, "body_scale": 1.10},
	"stagger": {"origin": Vector2(203, 331), "anillo_pos": Vector2(-66, -255), "anillo_rot": -6.0, "anillo_scale": 0.88, "skew": -0.03, "anim_vivo": 1.45, "body_scale": 1.02},
	"muerte": {"origin": Vector2(171.5, 331), "anillo_pos": Vector2(0, -295), "anillo_rot": 0.0, "anillo_scale": 0.95, "skew": 0.0, "anim_vivo": 0.0, "body_scale": 1.00},
}

var _t: float = 0.0
var _timer: float = 0.0
var _flash: float = 0.0
var _attack_name: String = ""
var _attack_fired: bool = false
var _hit_done: bool = false
var _close_time: float = 0.0
var _stagger_meter: float = 0.0
var _hitstop_timer: float = 0.0
var _telegraphs_activos: Array[TelegraphZona] = []
var _cargando: bool = false
var _attack_serial: int = 0
var _dano_ruptura_carga: float = 0.0
var _carga_ataque: String = ""
var _carga_tween: Tween
var _pose_actual: String = ""
var _tween_pose: Tween
var _contactos: Array[Sprite2D] = []
var _intro_pose_stage: int = 0
var _fase2_pose_stage: int = 0
var _paso_bruma_activo: bool = false
var phase2: bool = false

var _glow_tex: Texture2D
var sparks: Array[Sprite2D] = []


func setup(game: Node, player: Node2D, spawn: Vector2) -> void:
	owner_game = game
	target = player
	position = spawn
	max_hp = float(SHData.ENEMIES.deer_guardian.hp)
	hp = max_hp
	base_damage = float(SHData.ENEMIES.deer_guardian.damage)
	speed = float(SHData.ENEMIES.deer_guardian.speed)
	_glow_tex = _make_glow_texture()
	_build_rig()
	_build_animations()
	flip_to(-1.0)
	if tex_pose_idle == null: tex_pose_idle = SHData.tex(SHData.ART + "boss/unified/ciervo_completo.png")
	if tex_pose_embestida == null: tex_pose_embestida = SHData.tex(SHData.ART + "boss/unified/pose_embestida.png")
	if tex_pose_encabritado == null: tex_pose_encabritado = SHData.tex(SHData.ART + "boss/unified/pose_encabritado.png")
	if tex_pose_stagger == null: tex_pose_stagger = SHData.tex(SHData.ART + "boss/unified/pose_stagger.png")
	if tex_pose_muerte == null: tex_pose_muerte = SHData.tex(SHData.ART + "boss/unified/pose_muerte.png")
	aplicar_pose("stagger", false)
	state = State.INTRO
	_timer = float(DURATIONS["intro_despertar"])
	anim_player.play("intro_despertar")


func _make_glow_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 128
	texture.height = 128
	return texture


func _make_orb(color: Color, scale_value: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _glow_tex
	sprite.modulate = color
	sprite.scale = Vector2.ONE * scale_value
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = material
	return sprite


func _build_rig() -> void:
	shadow = Sprite2D.new()
	shadow.name = "Sombra"
	shadow.texture = SHData.tex("res://assets/soulhunters/boss/unified/sombra.png")
	shadow.position = Vector2(2, 4)
	shadow.modulate = Color(1, 1, 1, 0.9)
	shadow.z_index = -10
	add_child(shadow)
	for hoof: Vector2 in [Vector2(-50, 2), Vector2(-28, 2), Vector2(30, 2), Vector2(52, 2)]:
		var contact := Sprite2D.new()
		contact.texture = SHData.tex("res://assets/soulhunters/boss/unified/contact_shadow.png")
		contact.position = hoof * BOSS_SCALE
		contact.scale = Vector2.ONE * BOSS_SCALE
		contact.modulate = Color(0, 0, 0, 0.60)
		contact.z_index = -9
		add_child(contact)
		_contactos.append(contact)
	shadow.scale = Vector2.ONE * BOSS_SCALE

	visual_pivot = Node2D.new()
	visual_pivot.name = "Visuals"
	add_child(visual_pivot)
	cuerpo_container = Node2D.new()
	cuerpo_container.name = "CuerpoContainer"
	visual_pivot.add_child(cuerpo_container)
	# PoseFx carries the per-pose squash & skew so it never fights the
	# AnimationPlayer tracks (which animate CuerpoContainer).
	pose_fx = Node2D.new()
	pose_fx.name = "PoseFx"
	cuerpo_container.add_child(pose_fx)

	# Ring layer sits strictly BEHIND the deer sprite.
	anillo = Sprite2D.new()
	anillo.name = "AnilloRunico"
	anillo.texture = SHData.tex("res://assets/soulhunters/boss/unified/anillo_runico.png")
	anillo.position = RING_CENTER
	anillo.scale = Vector2.ONE * 0.95
	anillo.z_index = -1
	pose_fx.add_child(anillo)

	cuerpo_completo = Sprite2D.new()
	cuerpo_completo.name = "CiervoCompleto"
	cuerpo_completo.texture = SHData.tex("res://assets/soulhunters/boss/unified/ciervo_completo.png")
	cuerpo_completo.centered = false
	cuerpo_completo.position = Vector2(-104, -331)
	var deer_shader := load("res://shaders/ciervo_efecto.gdshader") as Shader
	var deer_material := ShaderMaterial.new()
	deer_material.shader = deer_shader
	deer_material.resource_local_to_scene = true
	cuerpo_completo.material = deer_material
	pose_fx.add_child(cuerpo_completo)

	runas_glow = Sprite2D.new()
	runas_glow.name = "RunasGlow"
	runas_glow.texture = SHData.tex("res://assets/soulhunters/boss/unified/runas_glow.png")
	runas_glow.position = Vector2.ZERO
	runas_glow.modulate = Color(1, 1, 1, 0.35)
	var rune_material := CanvasItemMaterial.new()
	rune_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	runas_glow.material = rune_material
	anillo.add_child(runas_glow)

	punto_ataque = Marker2D.new()
	punto_ataque.name = "PuntoAtaqueRunas"
	punto_ataque.position = Vector2.ZERO
	anillo.add_child(punto_ataque)

	orbe_carga = _make_orb(Color(0.42, 0.95, 0.88, 0.75), 0.50)
	orbe_carga.name = "OrbeCarga"
	punto_ataque.add_child(orbe_carga)

	rim_light = _make_orb(Color(0.35, 0.85, 0.95, 0.10), 1.55)
	rim_light.name = "RimLight"
	rim_light.position = Vector2(26, 46)
	anillo.add_child(rim_light)

	runa_particulas = CPUParticles2D.new()
	runa_particulas.name = "ParticulasRunas"
	runa_particulas.texture = _glow_tex
	runa_particulas.amount = 8
	runa_particulas.lifetime = 3.2
	runa_particulas.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	runa_particulas.emission_rect_extents = Vector2(58, 40)
	runa_particulas.direction = Vector2(0, -1)
	runa_particulas.spread = 55.0
	runa_particulas.initial_velocity_min = 6.0
	runa_particulas.initial_velocity_max = 16.0
	runa_particulas.gravity = Vector2.ZERO
	runa_particulas.scale_amount_min = 0.08
	runa_particulas.scale_amount_max = 0.18
	runa_particulas.color = Color(0.6, 1.0, 0.95, 0.55)
	runa_particulas.z_index = -1
	anillo.add_child(runa_particulas)

	for i: int in 6:
		var spark := _make_orb(Color(0.6, 1.0, 0.95, 0.45), 0.10)
		punto_ataque.add_child(spark)
		sparks.append(spark)

	anim_player = AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	add_child(anim_player)


func aplicar_pose(nombre: String, con_golpe_squash: bool = true) -> void:
	if not POSE_CONFIG.has(nombre):
		return
	var tex: Texture2D
	match nombre:
		"idle": tex = tex_pose_idle
		"embestida": tex = tex_pose_embestida
		"encabritado": tex = tex_pose_encabritado
		"stagger": tex = tex_pose_stagger
		"muerte": tex = tex_pose_muerte
	if tex == null:
		return
	var cambio := nombre != _pose_actual
	_pose_actual = nombre
	cuerpo_completo.texture = tex
	var cfg: Dictionary = POSE_CONFIG[nombre]
	var body_scale := float(cfg.get("body_scale", 1.0))
	cuerpo_completo.position = -cfg["origin"]
	# El anillo vive bajo PoseFx: se compensa su escala y su posición para que
	# mantenga tamaño y altura constantes aunque el cuerpo se normalice.
	anillo.position = (cfg["anillo_pos"] as Vector2) / body_scale
	anillo.rotation_degrees = float(cfg["anillo_rot"])
	anillo.scale = Vector2.ONE * (float(cfg["anillo_scale"]) / body_scale)
	if cuerpo_completo.material is ShaderMaterial:
		(cuerpo_completo.material as ShaderMaterial).set_shader_parameter("anim_vivo", float(cfg["anim_vivo"]))
	for i: int in _contactos.size():
		# En "muerte" el cuerpo yace en el suelo: las huellas de pezuña se apagan
		# y queda solo la sombra ancha bajo el cuerpo.
		if nombre == "muerte":
			_contactos[i].modulate.a = 0.0
		else:
			_contactos[i].modulate.a = 0.25 if (nombre == "encabritado" and i < 2) else 0.60
	if _tween_pose != null and _tween_pose.is_valid():
		_tween_pose.kill()
	_tween_pose = create_tween().set_parallel(true)
	_tween_pose.tween_property(pose_fx, "skew", float(cfg["skew"]), 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if cambio and con_golpe_squash:
		# Micro squash & stretch de 0.06-0.11 s para que el cambio de sprite tenga peso físico.
		pose_fx.scale = Vector2(body_scale * 1.07, body_scale * 0.92)
		_tween_pose.tween_property(pose_fx, "scale", Vector2.ONE * body_scale, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween_pose.tween_property(pose_fx, "scale", Vector2.ONE * body_scale, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _make_anim(length: float, loop: bool, tracks: Dictionary, methods: Array = []) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for path: String in tracks.keys():
		var track := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track, NodePath(path))
		anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
		for key: Array in tracks[path]:
			anim.track_insert_key(track, float(key[0]), key[1])
	for m: Array in methods:
		var mt := anim.add_track(Animation.TYPE_METHOD)
		anim.track_set_path(mt, NodePath("."))
		anim.track_insert_key(mt, float(m[0]), {"method": StringName(m[1]), "args": m[2]})
	return anim


func _build_animations() -> void:
	var lib := AnimationLibrary.new()
	var cc := "Visuals/CuerpoContainer"
	var pfx := cc + "/PoseFx"
	var glow := pfx + "/AnilloRunico/RunasGlow"
	var orb := pfx + "/AnilloRunico/PuntoAtaqueRunas/OrbeCarga"
	var base := {
		cc + ":position": Vector2.ZERO,
		cc + ":rotation": 0.0,
		cc + ":scale": Vector2.ONE,
		pfx + ":scale": Vector2.ONE,
		pfx + ":skew": 0.0,
		glow + ":modulate": Color(1, 1, 1, 0.35),
		orb + ":scale": Vector2.ONE * 0.50,
	}
	var reset_tracks := {}
	for path: String in base.keys():
		reset_tracks[path] = [[0.0, base[path]]]
	lib.add_animation("RESET", _make_anim(0.01, false, reset_tracks, [[0.0, "aplicar_pose", ["idle", false]]]))

	lib.add_animation("intro_despertar", _make_anim(2.2, false, {
		cc + ":scale": [[0.0, Vector2(0.98, 0.96)], [1.4, Vector2(1.03, 0.98)], [2.2, Vector2.ONE]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.0)], [0.6, Color(1, 1, 1, 0.0)], [1.4, Color(1, 1, 1, 1.0)], [2.2, Color(1, 1, 1, 0.35)]],
		orb + ":scale": [[0.0, Vector2.ZERO], [1.4, Vector2.ONE * 0.55], [2.2, Vector2.ONE * 0.50]],
	}))

	lib.add_animation("idle", _make_anim(2.6, true, {
		cc + ":scale": [[0.0, Vector2.ONE], [1.3, Vector2(1.015, 0.98)], [2.6, Vector2.ONE]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [1.3, Color(1, 1, 1, 0.85)], [2.6, Color(1, 1, 1, 0.35)]],
		orb + ":scale": [[0.0, Vector2.ONE * 0.50], [1.3, Vector2.ONE * 0.50], [2.6, Vector2.ONE * 0.50]],
	}))

	lib.add_animation("attack_embestida", _make_anim(0.95, false, {
		cc + ":position": [[0.0, Vector2.ZERO], [0.34, Vector2(12, 0)], [0.45, Vector2(-26, 0)], [0.54, Vector2(-22, 0)], [0.95, Vector2.ZERO]],
		cc + ":scale": [[0.0, Vector2.ONE], [0.34, Vector2(0.95, 1.05)], [0.45, Vector2(1.06, 0.95)], [0.54, Vector2(1.03, 0.98)], [0.95, Vector2.ONE]],
		cc + ":rotation": [[0.0, 0.0], [0.34, deg_to_rad(-3.0)], [0.45, deg_to_rad(4.0)], [0.95, 0.0]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.34, Color(1, 1, 1, 0.9)], [0.45, Color(1, 1, 1, 1.0)], [0.95, Color(1, 1, 1, 0.35)]],
		orb + ":scale": [[0.0, Vector2.ONE * 0.50], [0.34, Vector2.ONE * 0.55], [0.45, Vector2.ONE * 0.65], [0.95, Vector2.ONE * 0.50]],
	}))

	lib.add_animation("attack_pisoton", _make_anim(0.95, false, {
		cc + ":rotation": [[0.0, 0.0], [0.38, deg_to_rad(5.0)], [0.46, 0.0], [0.95, 0.0]],
		cc + ":scale": [[0.0, Vector2.ONE], [0.38, Vector2(0.98, 1.04)], [0.46, Vector2(1.06, 0.92)], [0.95, Vector2.ONE]],
		"Sombra:scale": [[0.0, Vector2.ONE], [0.38, Vector2(0.9, 1.0)], [0.46, Vector2(1.06, 0.95)], [0.95, Vector2.ONE]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.38, Color(1, 1, 1, 0.8)], [0.46, Color(1, 1, 1, 0.95)], [0.95, Color(1, 1, 1, 0.35)]],
	}))

	lib.add_animation("attack_runas", _make_anim(1.35, false, {
		cc + ":position": [[0.0, Vector2.ZERO], [0.7, Vector2.ZERO], [0.85, Vector2(12, 0)], [1.35, Vector2.ZERO]],
		cc + ":scale": [[0.0, Vector2.ONE], [0.7, Vector2(0.98, 1.02)], [0.85, Vector2(1.03, 0.98)], [1.35, Vector2.ONE]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.7, Color(0.5, 1.0, 0.95, 1.0)], [0.85, Color(0.5, 1.0, 0.95, 1.0)], [1.35, Color(1, 1, 1, 0.35)]],
		orb + ":scale": [[0.0, Vector2.ONE * 0.50], [0.7, Vector2.ONE * 0.72], [0.85, Vector2.ONE * 0.85], [1.35, Vector2.ONE * 0.50]],
	}))

	lib.add_animation("attack_rafaga_runas", _make_anim(1.45, false, {
		cc + ":position": [[0.0, Vector2.ZERO], [0.75, Vector2.ZERO], [0.90, Vector2(14, 0)], [1.45, Vector2.ZERO]],
		cc + ":scale": [[0.0, Vector2.ONE], [0.75, Vector2(0.97, 1.03)], [0.90, Vector2(1.05, 0.96)], [1.45, Vector2.ONE]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.75, Color(0.3, 1.0, 0.95, 1.0)], [0.90, Color(0.3, 1.0, 0.95, 1.0)], [1.45, Color(1, 1, 1, 0.35)]],
		orb + ":scale": [[0.0, Vector2.ONE * 0.50], [0.75, Vector2.ONE * 0.85], [0.90, Vector2.ONE * 0.95], [1.45, Vector2.ONE * 0.50]],
	}))

	lib.add_animation("attack_geiser", _make_anim(1.35, false, {
		cc + ":position": [[0.0, Vector2.ZERO], [0.70, Vector2.ZERO], [0.86, Vector2(12, 0)], [1.35, Vector2.ZERO]],
		cc + ":scale": [[0.0, Vector2.ONE], [0.70, Vector2(0.96, 1.05)], [0.86, Vector2(1.04, 0.97)], [1.35, Vector2.ONE]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.70, Color(0.35, 1.0, 0.9, 1.0)], [0.86, Color(0.35, 1.0, 0.9, 1.0)], [1.35, Color(1, 1, 1, 0.35)]],
		orb + ":scale": [[0.0, Vector2.ONE * 0.50], [0.70, Vector2.ONE * 0.80], [0.86, Vector2.ONE * 0.90], [1.35, Vector2.ONE * 0.50]],
	}))

	lib.add_animation("attack_bramido_marea", _make_anim(1.0, false, {
		cc + ":position": [[0.0, Vector2.ZERO], [0.35, Vector2(10, 0)], [0.55, Vector2(-8, 0)], [1.0, Vector2.ZERO]],
		cc + ":scale": [[0.0, Vector2.ONE], [0.35, Vector2(0.96, 1.05)], [0.55, Vector2(1.04, 0.97)], [1.0, Vector2.ONE]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.35, Color(1, 1, 1, 0.9)], [0.55, Color(1, 1, 1, 1.0)], [1.0, Color(1, 1, 1, 0.35)]],
	}))

	lib.add_animation("stagger", _make_anim(2.0, false, {
		cc + ":scale": [[0.0, Vector2.ONE], [0.25, Vector2(1.05, 0.92)], [1.0, Vector2(1.03, 0.95)], [1.75, Vector2(1.05, 0.92)], [2.0, Vector2.ONE]],
		cc + ":rotation": [[0.0, 0.0], [0.25, deg_to_rad(-4.0)], [1.75, deg_to_rad(-3.0)], [2.0, 0.0]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.4, Color(1, 1, 1, 0.12)], [1.0, Color(1, 1, 1, 0.30)], [1.6, Color(1, 1, 1, 0.10)], [2.0, Color(1, 1, 1, 0.35)]],
	}))

	lib.add_animation("transicion_fase2", _make_anim(1.8, false, {
		cc + ":position": [[0.0, Vector2.ZERO], [0.15, Vector2(-4, 0)], [0.3, Vector2(4, 0)], [0.45, Vector2(-4, 0)], [0.6, Vector2.ZERO], [1.1, Vector2(-10, 0)], [1.8, Vector2.ZERO]],
		cc + ":rotation": [[0.0, 0.0], [0.6, 0.0], [1.1, deg_to_rad(5.0)], [1.8, 0.0]],
		glow + ":modulate": [[0.0, Color(1, 1, 1, 0.35)], [0.3, Color(1, 1, 1, 1.0)], [0.6, Color(1, 1, 1, 0.4)], [1.1, Color(0.4, 1.0, 0.9, 1.0)], [1.8, Color(0.4, 1.0, 0.9, 0.75)]],
		orb + ":scale": [[0.0, Vector2.ONE * 0.50], [1.1, Vector2.ONE * 0.8], [1.8, Vector2.ONE * 0.55]],
	}))

	anim_player.add_animation_library("", lib)


func flip_to(direction: float) -> void:
	if is_zero_approx(direction):
		return
	facing = signf(direction)
	if visual_pivot != null:
		visual_pivot.scale = Vector2(BOSS_SCALE * (1.0 if facing < 0.0 else -1.0), BOSS_SCALE)


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		if _hitstop_timer <= 0.0:
			anim_player.speed_scale = 1.0
	cooldown = maxf(0.0, cooldown - delta)
	telegraph = maxf(0.0, telegraph - delta)
	if visual_pivot != null:
		# Preserve alpha so paso_de_bruma fades are not overwritten by the hit flash.
		var alpha_pivote := visual_pivot.modulate.a
		visual_pivot.modulate = Color(2.0, 1.85, 1.55, alpha_pivote) if _flash > 0.0 else Color(1.0, 1.0, 1.0, alpha_pivote)
	var charging := state == State.ATTACK and _attack_name.begins_with("attack_runas") or (state == State.ATTACK and _attack_name == "attack_rafaga_runas")
	if state != State.DEAD:
		if rim_light != null:
			rim_light.modulate.a = 0.18 if (charging or phase2) else 0.10
		if runa_particulas != null:
			runa_particulas.amount = 14 if (charging or phase2) else 8
		if cuerpo_completo != null and cuerpo_completo.material is ShaderMaterial:
			var mat := cuerpo_completo.material as ShaderMaterial
			mat.set_shader_parameter("rim_strength", 0.68 if charging else (0.42 if phase2 else 0.24))
		for i: int in sparks.size():
			var angle := _t * 0.55 + float(i) * TAU / float(maxi(sparks.size(), 1))
			var radius := 22.0 + 6.0 * sin(_t * 1.3 + float(i) * 1.7)
			sparks[i].position = Vector2(cos(angle) * radius, sin(angle) * radius * 0.55)
			sparks[i].modulate.a = 0.25 + 0.18 * sin(_t * 2.4 + float(i))
	if not alive or owner_game == null or target == null or not is_instance_valid(target):
		return
	if owner_game.has_method("is_combat_active") and not owner_game.is_combat_active():
		return
	if owner_game.has_method("en_hitstop") and owner_game.en_hitstop():
		return
	var diff: Vector2 = target.position - position
	var dist := diff.length()
	match state:
		State.INTRO:
			_timer -= delta
			if _timer <= 1.55 and _intro_pose_stage == 0:
				_intro_pose_stage = 1
				aplicar_pose("encabritado", false)
			if _timer <= 0.6 and _intro_pose_stage == 1:
				_intro_pose_stage = 2
				aplicar_pose("idle", false)
			if _timer <= 0.0:
				state = State.CHASE
				aplicar_pose("idle", false)
				anim_player.play("idle")
		State.CHASE:
			flip_to(diff.x)
			_close_time = _close_time + delta if dist < 115.0 else maxf(0.0, _close_time - delta)
			if dist > 130.0:
				position += diff.normalized() * speed * (0.55 if slow > 0.0 else 1.0) * delta
				if owner_game.has_method("_clamp_point_to_lane"):
					position = owner_game._clamp_point_to_lane(position)
			if cooldown <= 0.0 and dist < 430.0:
				_choose_attack(dist)
		State.CARGA:
			_timer -= delta
			if _timer <= 0.0:
				_soltar_ataque()
		State.ATTACK:
			_timer -= delta
			_update_attack(delta)
			if _timer <= 0.0:
				state = State.RECOVER
				_timer = 0.55
				aplicar_pose("idle", false)
				anim_player.play("idle")
		State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE
		State.STAGGER:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE
				aplicar_pose("idle", false)
				anim_player.play("idle")
		State.PHASE2:
			_timer -= delta
			var trans_elapsed: float = float(DURATIONS["transicion_fase2"]) - _timer
			if trans_elapsed >= 0.55 and _fase2_pose_stage == 0:
				_fase2_pose_stage = 1
				aplicar_pose("encabritado", true)
			if trans_elapsed >= 1.30 and _fase2_pose_stage == 1:
				_fase2_pose_stage = 2
				aplicar_pose("idle", false)
				paso_de_bruma(_destino_bruma_fase2())
			if _timer <= 0.0:
				state = State.CHASE
				aplicar_pose("idle", false)
				anim_player.play("idle")
				speed *= 1.15


func _choose_attack(dist: float) -> void:
	var pick := "attack_embestida"
	if dist > 215.0:
		pick = "attack_runas"
	elif dist < 110.0:
		pick = "attack_bramido_marea" if _close_time > 1.8 else ("attack_pisoton" if randi() % 2 == 0 else "attack_embestida")
	elif randi() % 3 == 0:
		pick = "attack_runas"
	# Fase 2: el Guardián alterna el chorro de la Cascada y la ráfaga rúnica
	# para que sus hechizos mejorados aparezcan también en partida real.
	if phase2 and randi() % 100 < 34:
		pick = "attack_geiser" if dist > 150.0 else "attack_rafaga_runas"
	_iniciar_ataque_con_carga(pick)


func _iniciar_ataque_con_carga(nombre_ataque: String) -> void:
	_limpiar_telegraphs()
	# Stop idle so its scale track does not fight the charge wind-up tween.
	anim_player.speed_scale = 1.0
	anim_player.stop()
	_cargando = true
	_dano_ruptura_carga = 0.0
	_carga_ataque = nombre_ataque
	var pose_carga := "encabritado"
	if nombre_ataque == "attack_embestida":
		pose_carga = "embestida"
	aplicar_pose(pose_carga, true)
	state = State.CARGA
	var dur := _duracion_carga_para(nombre_ataque)
	_timer = dur
	_animar_postura_carga(nombre_ataque, dur)
	var origen_suelo := global_position
	var frente_x := -40.0 if facing < 0.0 else 40.0
	match nombre_ataque:
		"attack_embestida":
			var z := _crear_zona()
			z.iniciar_carril(origen_suelo + Vector2(frente_x, 0), 340.0, 68.0, facing < 0.0, dur, COL_FISICO)
			z.carga_completada.connect(func(_z): _soltar_ataque())
		"attack_pisoton":
			var z := _crear_zona()
			z.iniciar_ovalo(global_position + Vector2(-62.0 if facing < 0.0 else 62.0, 0.0), 105.0, dur, COL_FISICO)
			z.carga_completada.connect(func(_z): _soltar_ataque())
		"attack_bramido_marea":
			var z := _crear_zona()
			z.iniciar_abanico(origen_suelo + Vector2(frente_x, -6), 210.0, 0.78, facing < 0.0, dur, COL_BRAMIDO)
			z.carga_completada.connect(func(_z): _soltar_ataque())
		"attack_runas", "attack_rafaga_runas", "attack_geiser":
			var dir_base := _direccion_hacia_objetivo_suelo()
			var angulos := [0.0] if nombre_ataque == "attack_runas" else [-0.16, 0.0, 0.16]
			for i in angulos.size():
				var z := _crear_zona()
				z.iniciar_linea(origen_suelo + Vector2(frente_x, -12), dir_base.rotated(angulos[i]), 620.0, 38.0, dur, COL_RUNA)
				if i == 0:
					z.carga_completada.connect(func(_z): _soltar_ataque())


func _duracion_carga_para(nombre_ataque: String) -> float:
	match nombre_ataque:
		"attack_embestida": return 0.50 if phase2 else 0.65
		"attack_pisoton": return 0.48 if phase2 else 0.60
		"attack_bramido_marea": return 0.42 if phase2 else 0.50
		"attack_runas", "attack_rafaga_runas", "attack_geiser": return 0.62 if phase2 else 0.75
	return 0.60


func _animar_postura_carga(nombre_ataque: String, dur: float) -> void:
	if _carga_tween != null and _carga_tween.is_valid():
		_carga_tween.kill()
	_carga_tween = create_tween().set_parallel(true)
	var retroceso := 16.0 if facing < 0.0 else -16.0
	_carga_tween.tween_property(cuerpo_container, "position:x", retroceso, dur * 0.85).set_ease(Tween.EASE_OUT)
	_carga_tween.tween_property(cuerpo_container, "scale", Vector2(0.95, 1.05), dur * 0.85).set_ease(Tween.EASE_OUT)
	if cuerpo_completo != null and cuerpo_completo.material is ShaderMaterial:
		var mat := cuerpo_completo.material as ShaderMaterial
		mat.set_shader_parameter("rim_strength", 0.75 if nombre_ataque.contains("runa") or nombre_ataque == "attack_geiser" else 0.45)


func _crear_zona() -> TelegraphZona:
	var z := TelegraphZona.new()
	var padre := capa_telegraphs if is_instance_valid(capa_telegraphs) else get_parent()
	padre.add_child(z)
	_telegraphs_activos.append(z)
	return z


func _limpiar_telegraphs() -> void:
	_cargando = false
	for z in _telegraphs_activos:
		if is_instance_valid(z):
			z.cancelar()
	_telegraphs_activos.clear()


func _direccion_hacia_objetivo_suelo() -> Vector2:
	if target == null or not is_instance_valid(target):
		return Vector2(facing, 0.0)
	var diff := target.position - position
	return diff.normalized() if diff.length() > 1.0 else Vector2(facing, 0.0)


func _soltar_ataque() -> void:
	if not _cargando or state != State.CARGA:
		return
	_limpiar_telegraphs()
	# Pisoton cae a "embestida" recien en el frame de impacto; el geiser mantiene
	# "encabritado" mientras invoca. El resto dispara ya en "embestida".
	if _carga_ataque == "attack_pisoton" or _carga_ataque == "attack_geiser":
		aplicar_pose("encabritado", false)
	else:
		aplicar_pose("embestida", true)
	state = State.ATTACK
	_attack_name = _carga_ataque
	_attack_serial += 1
	_attack_fired = false
	_hit_done = false
	cooldown = 1.45
	var total := float(DURATIONS.get(_attack_name, 0.9))
	_timer = maxf(0.2, total - 0.30)
	anim_player.speed_scale = 1.0
	anim_player.play(_attack_name)
	anim_player.seek(0.30, true)
	if target != null:
		var diff: Vector2 = target.position - position
		attack_dir = diff.normalized() if diff.length() > 1.0 else Vector2(facing, 0.0)
		attack_dir.y = clampf(attack_dir.y, -0.35, 0.35)
		attack_dir = attack_dir.normalized()
		flip_to(attack_dir.x)


func _hitstop(duration: float = 0.06) -> void:
	if anim_player == null:
		return
	anim_player.speed_scale = 0.12
	_hitstop_timer = duration


## Identificador único de la instancia de ataque: el juego lo usa para dar el
## aviso de "SALTO" una sola vez por ataque.
func _token_ataque() -> String:
	return "%s#%d" % [_attack_name, _attack_serial]


## Verdadero mientras el jefe está cargando un ataque (telegraph / carga).
func esta_en_carga() -> bool:
	return alive and (state == State.CARGA or _cargando)


## Stagger adicional (p. ej. Picada de Brasa). Si cruza el umbral durante un
## ataque, interrumpe al Guardián y entra en STAGGER con micro-hitstop.
func add_stagger(amount: float) -> void:
	if not alive or state == State.INTRO or state == State.PHASE2 or state == State.DEAD:
		return
	if amount <= 0.0:
		return
	_stagger_meter += amount
	if _stagger_meter >= 130.0 and state == State.ATTACK:
		_entrar_en_stagger()


func _entrar_en_stagger() -> void:
	_stagger_meter = 0.0
	_limpiar_telegraphs()
	aplicar_pose("stagger", true)
	state = State.STAGGER
	_timer = float(DURATIONS["stagger"])
	anim_player.speed_scale = 1.0
	anim_player.play("stagger")
	_hitstop(0.08)
	if owner_game != null and owner_game.has_method("hitstop"):
		owner_game.hitstop(0.08)


func _start_attack(pick: String) -> void:
	state = State.ATTACK
	_attack_name = pick
	_attack_serial += 1
	_timer = float(DURATIONS.get(pick, 0.9))
	_attack_fired = false
	_hit_done = false
	cooldown = 1.45
	telegraph = _timer
	anim_player.speed_scale = 1.0
	anim_player.play(pick)
	if target != null:
		var diff: Vector2 = target.position - position
		attack_dir = diff.normalized() if diff.length() > 1.0 else Vector2(facing, 0.0)
		attack_dir.y = clampf(attack_dir.y, -0.35, 0.35)
		attack_dir = attack_dir.normalized()
		flip_to(attack_dir.x)


func _update_attack(delta: float) -> void:
	var total := float(DURATIONS.get(_attack_name, 0.9))
	var elapsed := total - _timer
	match _attack_name:
		"attack_embestida":
			if elapsed >= 0.38 and elapsed <= 0.50:
				position += attack_dir * 300.0 * delta
				if owner_game.has_method("_clamp_point_to_lane"):
					position = owner_game._clamp_point_to_lane(position)
				if not _hit_done and elapsed >= 0.42:
					_hit_done = true
					_hitstop(0.06)
					_spawn_quick_vfx("vfx_tajo_embestida", position + Vector2(facing * 105.0, -175.0), 0.45, 0.16, 0.26)
					owner_game._spawn_fx(position + Vector2(facing * 60.0, 6.0), "dust", Color("d8c9a8"), 0.38, 8.0, 44.0)
					owner_game._spawn_fx(position + Vector2(facing * 105.0, -20.0), "spark", Color("f0c27a"), 0.26, 8.0, 36.0)
					owner_game.camera_shake = maxf(owner_game.camera_shake, 5.5)
					if position.distance_to(target.position) <= radius + 30.0:
						owner_game._apply_enemy_hit(self, base_damage, attack_dir * 190.0, Z_MAX_EMBESTIDA, _token_ataque())
		"attack_pisoton":
			if elapsed >= 0.38 and not _attack_fired:
				_attack_fired = true
				aplicar_pose("embestida", true)
				var impact: Vector2 = position + Vector2(facing * 62.0, 0.0)
				owner_game._spawn_fx(impact, "ring", Color("d8c9a8"), 0.55, 18.0, 170.0)
				_spawn_quick_vfx("vfx_onda_pisoton", impact, 0.7, 0.35, 1.2)
				owner_game._spawn_fx(impact + Vector2(0.0, 6.0), "wave", Color("d8c9a8"), 0.42, 16.0, 108.0, 0.0, 0.36)
				owner_game.camera_shake = maxf(owner_game.camera_shake, 6.0)
				if impact.distance_to(target.position) <= 175.0:
					owner_game._apply_enemy_hit(self, base_damage * 0.85, Vector2(facing, 0.0) * 150.0, Z_MAX_PISOTON, _token_ataque())
		"attack_runas":
			if elapsed >= 0.70 and not _attack_fired:
				_attack_fired = true
				_spawn_rune_bolt()
		"attack_rafaga_runas":
			if elapsed >= 0.75 and not _attack_fired:
				_attack_fired = true
				for i: int in 2:
					var aim := (target.position + Vector2(0, -40) - punto_ataque.global_position).normalized()
					aim = aim.rotated((float(i) - 0.5) * 0.20)
					_spawn_lance(aim)
		"attack_geiser":
			if elapsed >= 0.68 and not _attack_fired:
				_attack_fired = true
				for i: int in 3:
					var at := target.position + Vector2(230.0 + float(i) * 95.0, 8.0)
					var geiser: Node = load("res://scenes/soulhunters/vfx_geiser_runa.tscn").instantiate()
					owner_game.fx_layer.add_child(geiser)
					geiser.configure(owner_game, at, float(i) * 0.27)
					geiser.z_max_impacto = Z_MAX_GEISER
					geiser.ataque_id = _token_ataque()
		"attack_bramido_marea":
			if elapsed >= 0.36 and not _attack_fired:
				_attack_fired = true
				owner_game._spawn_fx(position + Vector2(facing * 40.0, -70.0), "arc", Color("9fe0e8"), 0.45, 20.0, 180.0, 0.0 if facing > 0.0 else PI)
				_spawn_quick_vfx("vfx_ola_bramido", position + Vector2(facing * 110.0, -50.0), 0.6, 0.35, 1.1)
				owner_game._spawn_fx(position + Vector2(facing * 110.0, 6.0), "wave", Color("9fe0e8"), 0.36, 14.0, 96.0, 0.0, 0.36)
				owner_game.camera_shake = maxf(owner_game.camera_shake, 4.0)
				if position.distance_to(target.position) <= 175.0:
					owner_game._apply_enemy_hit(self, base_damage * 0.5, Vector2(facing, 0.0) * 220.0, Z_MAX_BRAMIDO, _token_ataque())


func _spawn_quick_vfx(vfx_id: String, at: Vector2, dur: float, from_scale: float, to_scale: float) -> void:
	if owner_game == null or not owner_game.has_method("is_combat_active"):
		return
	var fx: Node = load("res://scenes/soulhunters/vfx_efecto_rapido.tscn").instantiate()
	owner_game.fx_layer.add_child(fx)
	fx.play(at, SHData.tex(SHData.ART + "vfx/" + vfx_id + ".png"), dur, from_scale, to_scale)


func _spawn_lance(direction: Vector2) -> void:
	var projectile: Node = load("res://scenes/soulhunters/proyectil_lanza_runica.tscn").instantiate()
	owner_game.projectile_layer.add_child(projectile)
	var spawn_at := punto_ataque.global_position + Vector2(facing * 30.0, 18.0)
	projectile.z_index = -5
	projectile.configure(owner_game, spawn_at, direction, base_damage * 0.65)
	projectile.z_max_impacto = Z_MAX_RUNAS
	projectile.ataque_id = _token_ataque()


func _spawn_rune_bolt() -> void:
	var origin: Vector2 = punto_ataque.global_position
	var aim: Vector2 = target.position + Vector2(0, -30) - origin
	if aim.length_squared() < 1.0:
		aim = Vector2(facing, 0.0)
	var bolt := SHProjectile.new()
	owner_game.projectile_layer.add_child(bolt)
	bolt.configure(owner_game, origin, aim.normalized() * 360.0, base_damage * 0.75, Color("7fe5cf"), "enemy", 15.0, 2.4, 1)
	bolt.z_max_impacto = Z_MAX_RUNAS
	bolt.attack_id = _token_ataque()
	owner_game._spawn_fx(origin, "ring", Color("7fe5cf"), 0.4, 10.0, 86.0)
	owner_game._spawn_fx(origin, "wave", Color("7fe5cf"), 0.34, 10.0, 58.0, 0.0, 0.36)
	owner_game._spawn_fx(origin, "spark", Color("c8f4ff"), 0.26, 5.0, 22.0)


## Reposicionamiento de Fase 2: el jefe se desvanece en bruma celeste y
## reaparece al otro lado del círculo de piedra, volteando hacia Haniko.
## No es un ciclo de caminata: es un fundido con partículas y cambio de pose.
func paso_de_bruma(destino_x: float) -> void:
	if _paso_bruma_activo or not alive or visual_pivot == null:
		return
	_paso_bruma_activo = true
	_limpiar_telegraphs()
	var destino := Vector2(destino_x, position.y)
	if owner_game != null and owner_game.has_method("_clamp_point_to_lane"):
		destino = owner_game._clamp_point_to_lane(destino)
	_bruma_vfx(position)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(visual_pivot, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(shadow, "modulate:a", 0.0, 0.24)
	for contacto: Sprite2D in _contactos:
		tw.tween_property(contacto, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(_reaparecer_bruma.bind(destino))


func _reaparecer_bruma(destino: Vector2) -> void:
	if not alive or not is_inside_tree():
		return
	position = destino
	if target != null and is_instance_valid(target):
		var dx: float = target.position.x - position.x
		if absf(dx) > 4.0:
			flip_to(signf(dx))
	_bruma_vfx(position)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(visual_pivot, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(shadow, "modulate:a", 0.9, 0.28)
	for i: int in _contactos.size():
		var a_contacto := 0.25 if (_pose_actual == "encabritado" and i < 2) else 0.60
		tw.tween_property(_contactos[i], "modulate:a", a_contacto, 0.28)
	tw.chain().tween_callback(func() -> void: _paso_bruma_activo = false)


func _bruma_vfx(at: Vector2) -> void:
	if owner_game == null or not is_instance_valid(owner_game.fx_layer):
		return
	if owner_game.has_method("_spawn_fx"):
		owner_game._spawn_fx(at + Vector2(0.0, -10.0), "ring", Color("c8f4ff"), 0.55, 14.0, 150.0)
	var bruma := CPUParticles2D.new()
	bruma.name = "BrumaPaso"
	bruma.texture = _glow_tex
	bruma.amount = 26
	bruma.lifetime = 0.75
	bruma.one_shot = true
	bruma.explosiveness = 0.85
	bruma.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bruma.emission_rect_extents = Vector2(70.0, 26.0)
	bruma.direction = Vector2(0, -1)
	bruma.spread = 70.0
	bruma.initial_velocity_min = 30.0
	bruma.initial_velocity_max = 95.0
	bruma.gravity = Vector2(0, -30)
	bruma.scale_amount_min = 0.22
	bruma.scale_amount_max = 0.55
	bruma.color = Color(0.78, 0.96, 1.0, 0.8)
	bruma.position = at + Vector2(0.0, -10.0)
	bruma.z_index = 6
	owner_game.fx_layer.add_child(bruma)
	bruma.emitting = true
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_callback(bruma.queue_free)


func _destino_bruma_fase2() -> float:
	if owner_game == null or target == null or not is_instance_valid(target):
		return position.x
	var lane: Rect2 = owner_game.zone_walk_rect
	if lane.size.x <= 0.0:
		return position.x
	var centro_x := lane.position.x + lane.size.x * 0.5
	# Espeja la posición actual del jefe respecto al centro del círculo de piedra.
	var destino_x := 2.0 * centro_x - position.x
	# Nunca reaparece encima de Haniko: si cae demasiado cerca, se corre a un costado.
	if absf(destino_x - target.position.x) < 190.0:
		destino_x = target.position.x + (190.0 if destino_x >= target.position.x else -190.0)
	return clampf(destino_x, lane.position.x + 130.0, lane.end.x - 130.0)


func take_damage(amount: float, _source: Node = null) -> float:
	if not alive or state == State.INTRO or state == State.PHASE2:
		return 0.0
	hp = maxf(0.0, hp - amount)
	_flash = 0.12
	if cuerpo_completo != null and cuerpo_completo.material is ShaderMaterial:
		var mat := cuerpo_completo.material as ShaderMaterial
		mat.set_shader_parameter("flash_amount", 0.85)
		var tween := create_tween()
		tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("flash_amount", v), 0.85, 0.0, 0.1)
	_stagger_meter += amount * 1.5 if _cargando else amount
	if hp <= 0.0:
		_die()
		return amount
	if not phase2 and hp <= max_hp * 0.5:
		phase2 = true
		_limpiar_telegraphs()
		_fase2_pose_stage = 0
		aplicar_pose("stagger", true)
		state = State.PHASE2
		_timer = float(DURATIONS["transicion_fase2"])
		_stagger_meter = 0.0
		anim_player.speed_scale = 1.0
		anim_player.play("transicion_fase2")
		if target != null and position.distance_to(target.position) <= 190.0:
			owner_game._apply_enemy_hit(self, base_damage * 0.35, (target.position - position).normalized() * 220.0, Z_MAX_EMBESTIDA, "transicion_fase2#0")
		return amount
	if _stagger_meter >= 130.0 and state == State.ATTACK:
		_entrar_en_stagger()
	return amount


func _die() -> void:
	alive = false
	# Desactiva cualquier golpe/telegraph pendiente antes de caer: al estar
	# `alive = false` y en State.DEAD, _process() sale temprano y no vuelve a
	# atacar ni a aplicar daño.
	_limpiar_telegraphs()
	_cargando = false
	state = State.DEAD
	telegraph = 0.0
	anim_player.stop()
	# Pose caído/purificado: misma escala y línea de piso que de pie, gotas
	# celestes intactas (están pintadas en pose_muerte.png).
	aplicar_pose("muerte", false)
	# Apaga los efectos de combate del Guardián (anillo rúnico, orbe, chispas).
	if runa_particulas != null:
		runa_particulas.emitting = false
	if orbe_carga != null:
		orbe_carga.visible = false
	for spark: Sprite2D in sparks:
		spark.visible = false
	if owner_game != null and owner_game.has_method("on_boss_defeated"):
		owner_game.on_boss_defeated(self)
	# Secuencia de purificación: el cuerpo permanece apoyado en el suelo, el
	# anillo rúnico se disuelve y luego el cuerpo se desvanece en luz. Nunca
	# desaparece de golpe con queue_free().
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(anillo, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(runas_glow, "modulate:a", 0.0, 0.9)
	tw.tween_property(rim_light, "modulate:a", 0.0, 0.9)
	tw.chain().tween_interval(0.85)
	tw.chain().tween_property(visual_pivot, "modulate:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(shadow, "modulate:a", 0.0, 1.1)
	tw.chain().tween_callback(queue_free)


func play_pose(_pose: String, _duration: float) -> void:
	pass
