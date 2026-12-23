class_name SHRewardChest
extends Node2D

## Cofre de recompensa reutilizable. Aparece tras la purificacion del Guardian,
## se materializa con squash, anticipa con vibracion + brillo, abre con micro
## squash & stretch y deja flotar la reliquia antes del panel de cierre.
## auto_open=false permite que Haniko lo abra acercandose (J/Espacio/Enter).

signal chest_spawned
signal chest_opened
signal reward_claimed

enum State { HIDDEN, MATERIALIZING, ANTICIPATION, READY, OPENING, REWARD, DONE }

@export var auto_open: bool = true
@export var tex_closed: Texture2D
@export var tex_open: Texture2D
@export var reward_texture: Texture2D = null # fallback geometrico si es null
@export var reward_name: String = "Reliquia del Guardian"
@export var sprite_scale: float = 0.40
@export var interact_radius: float = 80.0

const CANVAS := Vector2(344, 318)
const GROUND := 294.0 # fila base comun de ambos PNG dentro del lienzo

var state: State = State.HIDDEN
var _t: float = 0.0
var _sprite: Sprite2D = null
var _glow: Sprite2D = null
var _reward_y: float = 0.0
var _vib: float = 0.0
var _drop_y: float = 0.0
var _game: Node = null
var _relic_node: Node2D = null


func _ready() -> void:
	if tex_closed == null:
		tex_closed = SHData.tex(SHData.ART + "props/cofre_cerrado.png")
	if tex_open == null:
		tex_open = SHData.tex(SHData.ART + "props/cofre_abierto.png")
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture = tex_closed
	add_child(_sprite)
	_glow = Sprite2D.new()
	_glow.centered = false
	_glow.texture = tex_closed
	_glow.modulate = Color(0.5, 0.95, 0.9, 0.0)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	add_child(_glow)
	_set_sprite_scale(Vector2.ONE * sprite_scale)
	# La reliquia flota POR DELANTE de la tapa abierta (z_index mayor que el sprite).
	_relic_node = SHRewardRelic.new()
	_relic_node.texture = reward_texture
	_relic_node.z_index = 3
	add_child(_relic_node)
	_relic_node.visible = false
	_sprite.visible = false
	_glow.visible = false
	z_index = 1


## Escala el sprite manteniendo SIEMPRE la base de la caja en y=0 del nodo
## (linea del suelo), sin importar squash & stretch ni el tamano del lienzo.
func _set_sprite_scale(s: Vector2, vib_x: float = 0.0) -> void:
	_sprite.scale = s
	_glow.scale = s
	var pos := Vector2(-CANVAS.x * 0.5 * s.x + vib_x, -GROUND * s.y + _drop_y)
	_sprite.position = pos
	_glow.position = pos


func setup(game: Node) -> void:
	_game = game


func spawn() -> void:
	state = State.MATERIALIZING
	_t = 0.0
	_drop_y = -70.0
	_sprite.visible = true
	_glow.visible = true
	_sprite.texture = tex_closed
	_glow.texture = tex_closed
	_sprite.modulate = Color(1, 1, 1, 0)
	_set_sprite_scale(Vector2.ONE * sprite_scale)
	chest_spawned.emit()


func try_interact(player_pos: Vector2) -> bool:
	if auto_open or state != State.READY:
		return false
	if position.distance_to(player_pos) > interact_radius:
		return false
	_begin_open()
	return true


func open_now() -> void:
	if state == State.READY or state == State.ANTICIPATION:
		_begin_open()


func _begin_open() -> void:
	state = State.OPENING
	_t = 0.0
	_sprite.texture = tex_open
	_glow.texture = tex_open
	chest_opened.emit()
	if _game != null and _game.has_method("play_sfx"):
		_game.call("play_sfx", "chest_open")
	# Ráfaga liviana de motas turquesa/doradas desde el interior.
	if _game != null and _game.has_method("spawn_fx_public"):
		for i: int in 10:
			var col := Color("7fe5cf") if i % 2 == 0 else Color("f2d9a1")
			_game.call("spawn_fx_public", position + Vector2(randf_range(-24, 24), -60.0 - randf_range(0, 30)), "ember", col, 0.6, 6.0, 26.0, randf_range(-1.2, -0.4))


func _process(delta: float) -> void:
	if state == State.HIDDEN or state == State.DONE:
		return
	_t += delta
	match state:
		State.MATERIALIZING:
			var k := clampf(_t / 0.5, 0.0, 1.0)
			var ease := 1.0 - pow(1.0 - k, 3.0)
			_drop_y = -70.0 * (1.0 - ease)
			_sprite.modulate.a = ease
			_set_sprite_scale(Vector2.ONE * sprite_scale)
			_glow.modulate.a = 0.35 * ease
			if k >= 1.0:
				_drop_y = 0.0
				state = State.ANTICIPATION
				_t = 0.0
				_squash(Vector2(1.12, 0.86), Vector2.ONE, 0.16)
		State.ANTICIPATION:
			_vib += delta
			_set_sprite_scale(_sprite.scale / sprite_scale * sprite_scale, sin(_vib * 40.0) * 2.0)
			_glow.modulate.a = 0.35 + 0.35 * clampf(_t / 0.6, 0.0, 1.0)
			if _t >= 0.6:
				_set_sprite_scale(Vector2.ONE * sprite_scale)
				if auto_open:
					_begin_open()
				else:
					state = State.READY
		State.READY:
			_glow.modulate.a = 0.5 + sin(_t * 4.0) * 0.15
		State.OPENING:
			# Micro squash & stretch en ~0.22 s, anclado al suelo.
			if _t < 0.10:
				_set_sprite_scale(Vector2(1.10, 0.88) * sprite_scale)
			elif _t < 0.16:
				_set_sprite_scale(Vector2(0.96, 1.06) * sprite_scale)
			else:
				_set_sprite_scale(Vector2.ONE * sprite_scale)
			_glow.modulate.a = maxf(0.0, 0.7 - _t * 2.0)
			if _t >= 0.22:
				_set_sprite_scale(Vector2.ONE * sprite_scale)
				state = State.REWARD
				_t = 0.0
				_reward_y = -40.0
				_relic_node.visible = true
		State.REWARD:
			_reward_y = lerpf(_reward_y, -140.0, clampf(delta * 6.0, 0.0, 1.0))
			_relic_node.position = Vector2(0.0, _reward_y + sin(_t * 3.0) * 4.0)
			_relic_node.queue_redraw()
			_glow.modulate.a = maxf(0.0, _glow.modulate.a - delta * 0.6)
			if _t >= 1.2:
				state = State.DONE
				reward_claimed.emit()
	queue_redraw()


func _squash(from: Vector2, to: Vector2, dur: float) -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		_set_sprite_scale(from.lerp(to, v) * sprite_scale)
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if state == State.HIDDEN:
		return
	# Sombra ovalada de contacto fija en la linea del suelo (no en el PNG).
	draw_ellipse(Vector2(0.0, 3.0), 56.0 * sprite_scale * 2.0, 13.0 * sprite_scale * 2.0, Color(0.05, 0.09, 0.07, 0.30), true)