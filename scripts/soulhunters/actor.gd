class_name SHActor
extends CharacterBody2D

## Lightweight action-RPG actor (Fase 1: CharacterBody2D + Area2D Hitbox/Hurtbox).
## El movimiento y el daño siguen siendo deterministas por distancia/carril para
## no romper el combate ni el Y-sort; los nodos Area2D de Hitbox/Hurtbox están
## montados y sincronizados con los frames de ataque para capacitor el combate
## estilo Legend of Mana. Nunca se llama move_and_slide(): CharacterBody2D
## hereda de Node2D, así que toda la lógica previa permanece intacta.
##
## Capas (project.godot [layer_names]):
##   1 world · 2 player_body · 3 enemy_body · 4 player_hurtbox ·
##   5 player_hitbox · 6 enemy_hurtbox · 7 enemy_hitbox
signal hitbox_activated(area: Area2D)
signal hurtbox_damaged(area: Area2D)

## Factor de perspectiva inclinada: el eje Y se mueve más lento que X.
@export var y_perspective_factor: float = 0.72
## Fase 2: multiplicador de ritmo del combo según la clase de arma.
@export var combo_fps_mult: float = 1.0
var weapon_data: SHWeaponData = null

## Sheet-based actors drive combat visuals from frame events: frame 2 of the
## five-frame attack is the impact (Hitbox + SlashVFX), frame 5 ends the combo.
signal anim_event(event: Dictionary)

## Altura visual de referencia (ápice del salto de Haniko) para escalar la sombra.
const Z_APEX_REF := 81.0
const SHADOW_JUMP_SCALE := 0.58
const SHADOW_JUMP_ALPHA := 0.25

var sheet_anims: bool = false
var current_anim: String = "idle_side"
var anim_frame: int = 0
var anim_clock: float = 0.0
var forced_frame: int = -1
var attack_active: bool = false
var attack_impact_fired: bool = false
var attack_anim: String = "attack_side"
var attack_impact_frame: int = 2
var weapon_angles: Array = []
var weapon_grip: Vector2 = Vector2.ZERO
var last_direction: String = "side"
var running: bool = false
# 2.5D lane bounds and reusable enemy state.
var lane_enabled: bool = false
var lane_rect: Rect2 = Rect2(0.0, 0.0, 9999.0, 9999.0)
var lane_rects: Array = []
var enemy_frames: Array = []
var attack_kind: String = ""
var attacking: bool = false
var attack_timer: float = 0.0
var attack_dir: Vector2 = Vector2.RIGHT
var attack_speed: float = 300.0
var attack_duration: float = 0.4
var attack_hit_done: bool = false

var owner_game: Node = null
var kind: String = "player" # player | enemy
var actor_id: String = ""
var display_name: String = ""
var max_hp: float = 100.0
var hp: float = 100.0
var speed: float = 200.0
var base_damage: float = 10.0
var radius: float = 20.0
var alive: bool = true
var cooldown: float = 0.0
var invuln: float = 0.0
var stun: float = 0.0
var slow: float = 0.0
var marked: float = 0.0
var flash: float = 0.0
var facing: float = 1.0
var knockback: Vector2 = Vector2.ZERO
var target: SHActor = null
var sprite: Sprite2D = null
var shadow: Sprite2D = null
var visual_pivot: Node2D = null
var weapon_pivot: Marker2D = null
var weapon_sprite: Sprite2D = null
# Fase 1 — nodos de detección de combate (CharacterBody2D + Area2D).
var body_shape: CollisionShape2D = null
var hurtbox: Area2D = null
var hurtbox_shape: CollisionShape2D = null
var hitbox: Area2D = null
var hitbox_shape: CollisionShape2D = null
var anim_player: AnimationPlayer = null
var hitbox_timer: float = 0.0
# Ángulo natural del cuchillo cuando no hay ataque en curso (por animación).
var weapon_rest_angles: Dictionary = {}
# Altura aérea: z_height/z_vel viven aparte de position (pies/sombra en el suelo).
var z_height: float = 0.0
var z_vel: float = 0.0
var en_el_aire: bool = false
var air_anim_frame: int = -1
var visual_squash: Vector2 = Vector2.ONE
var visual_lean: float = 0.0
var visual_lean_target: float = 0.0
var shadow_base_scale: Vector2 = Vector2(1.35, 0.55)
var shadow_base_alpha: float = 0.34
# Pose de carga de la especial "Lluvia de Brasas": sustituye temporalmente la
# tira animada por una textura única calibrada a la misma línea de botas.
var special_pose_active: bool = false
var special_pose_texture: Texture2D = null
var special_pose_cell: Vector2 = Vector2(580.0, 520.0)
var special_pose_ground: float = 492.0
var special_pose_modulate: Color = Color.WHITE
# Pose única parametrizable por estado (subida/caída/picada/lanzamiento):
# nombre en SHKeyPoseData.POSES, o "" para volver a la tira animada.
var key_pose_name: String = ""
var accent: Color = Color.WHITE
var sprite_scale: float = 0.34

# Path-locked locomotion: the actor owns a distance, not a free world position.
var path_locked: bool = false
var path_id: int = 0
var path_distance: float = 0.0
var path_speed: float = 0.0

# Visual animation state.
var motion: Vector2 = Vector2.ZERO
var moving: bool = false
var anim_time: float = 0.0
var pose_textures: Dictionary = {}
var base_texture: Texture2D = null
var current_pose: String = "idle"
var pose_timer: float = 0.0
var walk_phase: float = 0.0
var walk_direction: String = "down"
var directional_walk: Dictionary = {}
var telegraph: float = 0.0
var telegraph_duration: float = 0.0
# Encuentros rejugables: hogar/patrulla, aggro acotado y rol de combate.
var has_home: bool = false
var home_position: Vector2 = Vector2.ZERO
var home_radius: float = 150.0
var aggro_radius: float = 320.0
var loot_table: SHLootTable = null
var recover_timer: float = 0.0 # jabali: ventana vulnerable tras la carga
var retreat_timer: float = 0.0 # conejo: salto de retirada antes de soltar token
var patrol_angle: float = 0.0


func configure(
	p_game: Node,
	p_kind: String,
	p_id: String,
	p_name: String,
	p_texture: Texture2D,
	p_max_hp: float,
	p_speed: float,
	p_damage: float,
	p_scale: float,
	p_accent: Color
) -> void:
	owner_game = p_game
	kind = p_kind
	actor_id = p_id
	display_name = p_name
	max_hp = maxf(1.0, p_max_hp)
	hp = max_hp
	speed = p_speed
	base_damage = p_damage
	sprite_scale = p_scale
	accent = p_accent
	radius = 20.0 * p_scale / 0.34
	base_texture = p_texture
	_make_combat_nodes()
	_make_sprite(p_texture)
	z_index = 0


## Monta la jerarquía de colisión/combate reutilizable sobre el CharacterBody2D.
## El body no participa en física (collision_layer/mask = 0): el Y-sort y el
## movimiento determinista siguen mandando, y los Area2D son la capa de detección
## de golpes sincronizada con los frames de ataque.
func _make_combat_nodes() -> void:
	var is_player := kind == "player"
	body_shape = CollisionShape2D.new()
	body_shape.name = "BodyShape"
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(radius * 1.4, radius * 0.8)
	body_shape.shape = body_rect
	body_shape.position = Vector2(0.0, -radius * 0.9)
	add_child(body_shape)
	collision_layer = 0
	collision_mask = 0

	hurtbox = Area2D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 1 << (3 if is_player else 5)   # 4 player_hurtbox / 6 enemy_hurtbox
	hurtbox.collision_mask = 1 << (6 if is_player else 4)    # 7 enemy_hitbox / 5 player_hitbox
	hurtbox.monitoring = true
	hurtbox.monitorable = true
	add_child(hurtbox)
	hurtbox_shape = CollisionShape2D.new()
	hurtbox_shape.name = "HurtboxShape"
	var hurt_circle := CircleShape2D.new()
	hurt_circle.radius = radius
	hurtbox_shape.shape = hurt_circle
	hurtbox_shape.position = Vector2(0.0, -radius * 0.9)
	hurtbox.add_child(hurtbox_shape)
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)

	hitbox = Area2D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 1 << (4 if is_player else 6)    # 5 player_hitbox / 7 enemy_hitbox
	hitbox.collision_mask = 1 << (5 if is_player else 3)     # 6 enemy_hurtbox / 4 player_hurtbox
	hitbox.monitoring = false   # solo activo durante la ventana de impacto
	hitbox.monitorable = false
	add_child(hitbox)
	hitbox_shape = CollisionShape2D.new()
	hitbox_shape.name = "HitboxShape"
	var hit_rect := RectangleShape2D.new()
	hit_rect.size = Vector2(radius * 2.4, radius * 1.3)
	hitbox_shape.shape = hit_rect
	hitbox_shape.position = Vector2(radius * 1.4, -radius * 0.9)
	hitbox.add_child(hitbox_shape)
	hitbox.area_entered.connect(_on_hitbox_area_entered)

	anim_player = AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	add_child(anim_player)


func _on_hurtbox_area_entered(area: Area2D) -> void:
	if alive:
		hurtbox_damaged.emit(area)


func _on_hitbox_area_entered(area: Area2D) -> void:
	if hitbox.monitoring and alive:
		hitbox_activated.emit(area)


## Activa la Hitbox solo durante la ventana de impacto del frame de ataque.
func activate_hitbox(duration: float = 0.10, reach: float = -1.0, offset_x: float = -1.0) -> void:
	if hitbox == null or not alive:
		return
	if reach > 0.0 and hitbox_shape != null and hitbox_shape.shape is RectangleShape2D:
		(hitbox_shape.shape as RectangleShape2D).size = Vector2(reach, radius * 1.4)
		if offset_x >= 0.0:
			hitbox_shape.position.x = offset_x
	hitbox.monitoring = true
	hitbox.monitorable = true
	hitbox_timer = duration


func deactivate_hitbox() -> void:
	hitbox_timer = 0.0
	if hitbox != null:
		hitbox.monitoring = false
		hitbox.monitorable = false


func _make_sprite(texture: Texture2D) -> void:
	if texture == null:
		return
	if visual_pivot == null:
		visual_pivot = Node2D.new()
		add_child(visual_pivot)
	if shadow == null:
		shadow = Sprite2D.new()
		shadow.texture = _make_shadow_texture()
		shadow.position = Vector2(0.0, 4.0)
		shadow.scale = Vector2(1.35, 0.55)
		shadow_base_scale = shadow.scale
		shadow_base_alpha = 0.55 if kind == "player" else 0.34
		shadow.modulate = Color(0.0, 0.0, 0.0, shadow_base_alpha)
		shadow.z_index = -1
		add_child(shadow)
	sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.scale = Vector2.ONE * sprite_scale
	sprite.position.y = -34.0 * sprite_scale / 0.34
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual_pivot.add_child(sprite)
	if weapon_pivot == null:
		weapon_pivot = Marker2D.new()
		weapon_pivot.name = "WeaponAnchor"
		visual_pivot.add_child(weapon_pivot)
		weapon_sprite = Sprite2D.new()
		weapon_sprite.visible = false
		weapon_sprite.centered = false
		weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		weapon_sprite.z_index = 2
		weapon_pivot.add_child(weapon_sprite)


func _make_shadow_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = PackedColorArray([Color(0.0, 0.0, 0.0, 0.55), Color(0.0, 0.0, 0.0, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 32
	return texture


func set_character_visual(texture: Texture2D, p_scale: float, color: Color) -> void:
	base_texture = texture
	if sprite == null:
		_make_sprite(texture)
		return
	sprite.texture = texture
	sprite.scale = Vector2.ONE * p_scale
	sprite.position.y = -34.0 * p_scale / 0.34
	accent = color


func set_pose_textures(poses: Dictionary) -> void:
	pose_textures = poses
	current_pose = "idle"
	pose_timer = 0.0
	walk_phase = 0.0
	_apply_pose_texture()


func set_directional_walk(frames: Dictionary) -> void:
	directional_walk = frames


func set_sheet_anims(enabled: bool) -> void:
	sheet_anims = enabled
	current_anim = "idle_side"
	anim_frame = 0
	anim_clock = 0.0
	forced_frame = -1
	attack_active = false
	attack_impact_fired = false
	last_direction = "side"
	if sprite != null:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if shadow != null:
		shadow.position.y = 20.0 if enabled else 4.0
	_apply_pose_texture()


func setup_weapon(texture: Texture2D, grip: Vector2, angles: Array) -> void:
	if weapon_sprite == null or weapon_pivot == null:
		return
	weapon_grip = grip
	weapon_angles = angles.duplicate()
	weapon_sprite.texture = texture
	weapon_sprite.scale = Vector2.ONE * sprite_scale
	weapon_sprite.position = -grip * sprite_scale
	weapon_sprite.visible = texture != null
	weapon_pivot.rotation = 0.0


func set_weapon_visual(texture: Texture2D, grip_offset: Vector2 = Vector2.ZERO) -> void:
	if weapon_sprite == null:
		return
	weapon_sprite.texture = texture
	weapon_pivot.position = grip_offset
	weapon_sprite.visible = texture != null


## Corta una animación de ataque en curso (cancelación de recuperación hacia
## salto/esquiva/habilidad) sin dejar fotogramas forzados ni eventos colgados.
func cancel_attack() -> void:
	deactivate_hitbox()
	attack_active = false
	attack_impact_fired = false
	forced_frame = -1
	pose_timer = 0.0
	anim_clock = 0.0
	anim_frame = 0
	if sheet_anims:
		current_anim = "jump_side" if air_anim_frame >= 0 else "idle_side"
		_apply_pose_texture()


func start_attack(
	angles: Array,
	anim_id: String = "attack_side",
	impact_frame: int = 2
) -> void:
	if not sheet_anims:
		return
	weapon_angles = angles.duplicate()
	attack_anim = anim_id
	attack_impact_frame = impact_frame
	attack_active = true
	attack_impact_fired = false
	anim_clock = 0.0
	anim_frame = 0
	forced_frame = -1
	current_anim = anim_id
	_update_sheet_anim(0.0)


func play_pose(pose: String, duration: float) -> void:
	if sheet_anims:
		var next_anim := "react_side"
		var frame := 1
		match pose:
			"guard":
				frame = 0
			"hurt":
				frame = 1
			"knockback":
				frame = 2
			"down", "death":
				frame = 3
			"dash":
				next_anim = "react_side"
				frame = 1
			"jump", "run":
				next_anim = "jump_side"
				frame = 1
			"windup":
				next_anim = "attack_side"
				frame = 0
			"impact":
				next_anim = "attack_side"
				frame = 2
			_:
				return
		current_anim = next_anim
		forced_frame = frame
		anim_frame = frame
		pose_timer = maxf(pose_timer, duration)
		_apply_pose_texture()
		return
	if not pose_textures.has(pose):
		return
	current_pose = pose
	pose_timer = maxf(pose_timer, duration)
	_apply_pose_texture()


func _apply_pose_texture() -> void:
	if sprite == null:
		return
	if not enemy_frames.is_empty():
		var enemy_frame := 1 if (attacking or telegraph > 0.0) else 0
		sprite.texture = enemy_frames[clampi(enemy_frame, 0, enemy_frames.size() - 1)] as Texture2D
		if visual_pivot != null:
			visual_pivot.scale.x = -1.0 if facing < 0.0 else 1.0
		return
	if sheet_anims:
		_update_sheet_anim(0.0)
		return
	var texture: Texture2D = base_texture
	var use_directional := false
	if pose_timer > 0.0 and pose_textures.has(current_pose):
		texture = pose_textures[current_pose]
	elif moving and not directional_walk.is_empty() and directional_walk.has(walk_direction):
		var frames: Array = directional_walk[walk_direction]
		if not frames.is_empty():
			texture = frames[int(walk_phase) % frames.size()] as Texture2D
			use_directional = true
	elif moving and pose_textures.has("walk_a"):
		var frame := "walk_a" if int(walk_phase) % 2 == 0 else "walk_b"
		if pose_textures.has(frame):
			texture = pose_textures[frame]
	elif pose_textures.has("idle"):
		texture = pose_textures["idle"]
	if sprite.texture != texture:
		sprite.texture = texture
	if visual_pivot != null:
		if use_directional and walk_direction != "side":
			visual_pivot.scale.x = 1.0
		else:
			visual_pivot.scale.x = -1.0 if facing < 0.0 else 1.0


func flip_to(direction: float) -> void:
	if is_zero_approx(direction):
		return
	facing = signf(direction)
	# Sheet actors mirror the whole VisualPivot (body + weapon together); the
	# legacy painterly actors mirror the Sprite2D itself.
	if sprite != null and not sheet_anims:
		sprite.flip_h = facing < 0.0


func clamp_to_lane(point: Vector2) -> Vector2:
	if lane_rects.is_empty():
		return Vector2(
			clampf(point.x, lane_rect.position.x + 18.0, lane_rect.end.x - 18.0),
			clampf(point.y, lane_rect.position.y, lane_rect.end.y)
		)
	var best := point
	var best_dist := 1.0e20
	for item in lane_rects:
		var r: Rect2 = item
		if r.grow(0.5).has_point(point):
			return point
		var candidate := Vector2(
			clampf(point.x, r.position.x + 18.0, r.end.x - 18.0),
			clampf(point.y, r.position.y, r.end.y)
		)
		var d := candidate.distance_squared_to(point)
		if d < best_dist:
			best_dist = d
			best = candidate
	return best


func _process(delta: float) -> void:
	if not alive or owner_game == null:
		return
	if owner_game.has_method("is_combat_active") and not owner_game.is_combat_active():
		return
	# Hitstop de juego (micro-congelación sin pausar el árbol): todos los
	# actores se detienen el mismo puñado de fotogramas.
	if owner_game.has_method("en_hitstop") and owner_game.en_hitstop():
		return
	cooldown = maxf(0.0, cooldown - delta)
	invuln = maxf(0.0, invuln - delta)
	stun = maxf(0.0, stun - delta)
	slow = maxf(0.0, slow - delta)
	marked = maxf(0.0, marked - delta)
	flash = maxf(0.0, flash - delta)
	pose_timer = maxf(0.0, pose_timer - delta)
	anim_time += delta
	if hitbox_timer > 0.0:
		hitbox_timer = maxf(0.0, hitbox_timer - delta)
		if hitbox_timer <= 0.0:
			deactivate_hitbox()
	if telegraph > 0.0:
		telegraph = maxf(0.0, telegraph - delta)
		if telegraph <= 0.0 and kind == "enemy" and target != null and is_instance_valid(target) and target.alive:
			if owner_game.has_method("enemy_strike"):
				owner_game.enemy_strike(self, target)

	if stun <= 0.0 and kind == "enemy":
		if owner_game.has_method("enemy_path_step"):
			owner_game.enemy_path_step(self, delta)
		else:
			_enemy_step(delta)

	# Knockback becomes an impulse along the path, never a free-world push.
	if knockback.length_squared() > 1.0:
		if path_locked:
			var paths: Array = SHData.paths()
			if path_id >= 0 and path_id < paths.size():
				var path: SHPath = paths[path_id]
				path_speed += path.tangent(path_distance).dot(knockback) * 0.02
		else:
			position += knockback * delta
		knockback = Vector2.ZERO

	if lane_enabled:
		position = clamp_to_lane(position)
	elif not path_locked:
		position.y = clampf(position.y, SHData.WORLD_TOP, SHData.WORLD_BOTTOM)
		position.x = clampf(position.x, 30.0, SHData.WORLD_WIDTH - 30.0)
	_animate_sprite(delta)
	queue_redraw()


func _animate_sprite(delta: float) -> void:
	if sprite == null:
		return
	_update_shadow_height()
	if moving:
		# Belt-scroller bias: diagonals prefer the side sheet.
		if absf(motion.x) >= absf(motion.y) * 0.6:
			walk_direction = "side"
		else:
			walk_direction = "up" if motion.y < 0.0 else "down"
		walk_phase += delta * (6.2 + absf(motion.length()) * 0.012)
	else:
		walk_phase = 0.0
	if sheet_anims:
		_update_sheet_anim(delta)
		return
	_apply_pose_texture()
	if visual_pivot != null:
		visual_pivot.position.y = -z_height
	var stride := fposmod(walk_phase, 2.0) * PI
	var bob := sin(stride) * (2.2 if moving else 0.8)
	var base_y := -34.0 * sprite_scale / 0.34
	sprite.position.y = lerpf(sprite.position.y, base_y + bob, clampf(delta * 14.0, 0.0, 1.0))
	var lean := clampf(motion.x * 0.030, -0.13, 0.13) if moving else 0.0
	sprite.rotation = lerp_angle(sprite.rotation, lean, clampf(delta * 10.0, 0.0, 1.0))
	var target_scale := Vector2.ONE * sprite_scale
	if pose_timer > 0.0:
		match current_pose:
			"windup":
				target_scale *= Vector2(0.92, 1.10)
			"impact":
				target_scale *= Vector2(1.14, 0.88)
			"hurt":
				target_scale *= Vector2(0.90, 1.10)
			"dash", "run":
				target_scale *= Vector2(1.18, 0.86)
	sprite.scale = sprite.scale.lerp(target_scale, clampf(delta * 15.0, 0.0, 1.0))
	sprite.modulate = Color.WHITE if flash <= 0.0 else Color(1.6, 1.6, 1.6, 1.0)


## La sombra ovalada vive en el plano del suelo (hijo directo del actor, nunca
## de VisualPivot): se encoge y aclara a medida que sube z_height.
func _weapon_rest_angle() -> float:
	var rest := float(weapon_rest_angles.get(current_anim, 0.0))
	# Balanceo suave del cuchillo al caminar/correr.
	if current_anim == "walk_side" or current_anim == "run_side":
		rest += sin(float(anim_frame) * 1.7) * 0.07
	return rest


func _update_shadow_height() -> void:
	if shadow == null:
		return
	var ratio := clampf(z_height / Z_APEX_REF, 0.0, 1.0)
	shadow.scale = shadow_base_scale * lerpf(1.0, SHADOW_JUMP_SCALE, ratio)
	var alpha := lerpf(shadow_base_alpha, SHADOW_JUMP_ALPHA, ratio)
	shadow.modulate = Color(0.0, 0.0, 0.0, alpha)


func _update_sheet_anim(delta: float) -> void:
	# Frame-driven animation for the Haniko pixel-art strips. No squash/stretch
	# or lean: the sheets are pixel art and must stay crisp. The body is centred
	# on its cell, the feet share a ground line, and WeaponPivot follows the
	# recorded right-fist anchor.
	if special_pose_active and special_pose_texture != null:
		# Especial "Lluvia de Brasas": pose única de carga. El juego controla
		# visual_squash / visual_lean / special_pose_modulate cada fotograma.
		forced_frame = -1
		current_anim = "pose_carga"
		if sprite.texture != special_pose_texture:
			sprite.texture = special_pose_texture
		sprite.position.y = 24.0 - (special_pose_ground - special_pose_cell.y * 0.5) * sprite_scale
		sprite.scale = Vector2.ONE * sprite_scale
		sprite.rotation = 0.0
		if visual_pivot != null:
			visual_pivot.position.y = -z_height
			var flip_s := 1.0 if facing >= 0.0 else -1.0
			visual_pivot.scale = Vector2(flip_s * visual_squash.x, visual_squash.y)
			visual_pivot.rotation = visual_lean
		if weapon_sprite != null:
			weapon_sprite.visible = false
		sprite.modulate = special_pose_modulate
		return
	# Pose única de estado (salto subida / caída / picada / lanzamiento especial):
	# tiene prioridad sobre el aire, pero NUNCA sobre un ataque ni una pose de
	# reacción (hurt/down); misma celda y línea de piso que las tiras, con ancla
	# y rotación de cuchillo parametrizables en SHKeyPoseData.POSES.
	if not attack_active and not (pose_timer > 0.0 and forced_frame >= 0) \
			and key_pose_name != "" and SHKeyPoseData.POSES.has(key_pose_name):
		_apply_key_pose(SHKeyPoseData.POSES[key_pose_name] as Dictionary)
		return
	var definition: Dictionary = {}
	if moving:
		last_direction = walk_direction
	if attack_active:
		if current_anim != attack_anim:
			current_anim = attack_anim
			anim_clock = 0.0
			anim_frame = 0
		definition = SHHanikoAnim.ANIMS.get(current_anim, {})
		var fps_a := maxf(1.0, float(definition.get("fps", 8.0)) * combo_fps_mult)
		var count_a := maxi(1, int(definition.get("frames", 1)))
		anim_clock += delta
		var exact_a := anim_clock * fps_a
		var previous_frame := anim_frame
		anim_frame = clampi(int(exact_a), 0, count_a - 1)
		if anim_frame != previous_frame:
			anim_event.emit({"type": "attack_frame", "frame": anim_frame, "actor": self})
		if anim_frame == attack_impact_frame and not attack_impact_fired:
			attack_impact_fired = true
			anim_event.emit({"type": "attack_impact", "frame": anim_frame, "actor": self})
		if exact_a >= float(count_a):
			attack_active = false
			anim_event.emit({"type": "attack_end", "frame": count_a - 1, "actor": self})
	elif pose_timer > 0.0 and forced_frame >= 0:
		anim_frame = forced_frame
		definition = SHHanikoAnim.ANIMS.get(current_anim, {})
	elif air_anim_frame >= 0:
		# Tira jump_side: 0 despegue, 1 ascenso, 2 caída/ápice, 3 aterrizaje.
		forced_frame = -1
		if current_anim != "jump_side":
			current_anim = "jump_side"
			anim_clock = 0.0
		anim_frame = clampi(air_anim_frame, 0, 3)
		definition = SHHanikoAnim.ANIMS.get(current_anim, {})
	else:
		forced_frame = -1
		var next_anim := "idle_side"
		if moving:
			if last_direction == "side":
				next_anim = "run_side" if motion.length() > speed * 0.75 else "walk_side"
			else:
				next_anim = "walk_" + last_direction
		elif last_direction != "side":
			next_anim = "walk_" + last_direction
		if next_anim != current_anim:
			current_anim = next_anim
			anim_clock = 0.0
			anim_frame = 0
		definition = SHHanikoAnim.ANIMS.get(current_anim, {})
		var fps := maxf(1.0, float(definition.get("fps", 8.0)))
		var frame_count := maxi(1, int(definition.get("frames", 1)))
		anim_clock += delta
		var exact := anim_clock * fps
		if bool(definition.get("loop", true)):
			anim_frame = int(exact) % frame_count
		else:
			anim_frame = clampi(int(exact), 0, frame_count - 1)
	if definition.is_empty():
		definition = SHHanikoAnim.ANIMS.get(current_anim, {})
	var frame_texture := SHData.haniko_anim_frame(current_anim, anim_frame)
	if frame_texture != null and sprite.texture != frame_texture:
		sprite.texture = frame_texture
	var cell := definition.get("cell", Vector2.ZERO) as Vector2
	var ground := float(definition.get("ground", cell.y))
	sprite.position.y = 24.0 - (ground - cell.y * 0.5) * sprite_scale
	sprite.scale = Vector2.ONE * sprite_scale
	sprite.rotation = 0.0
	if visual_pivot != null:
		# Solo el nodo visual sube con z_height; position sigue en las baldosas.
		visual_pivot.position.y = -z_height
		var front_or_back := current_anim.begins_with("walk_up") or current_anim.begins_with("walk_down")
		var flip := 1.0 if (facing >= 0.0 or front_or_back) else -1.0
		if delta > 0.0:
			visual_squash = visual_squash.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))
			visual_lean = lerp_angle(visual_lean, visual_lean_target, clampf(delta * 12.0, 0.0, 1.0))
		visual_pivot.scale = Vector2(flip * visual_squash.x, visual_squash.y)
		visual_pivot.rotation = visual_lean
	if weapon_pivot != null:
		var hands: Array = definition.get("hands", [])
		var hand: Variant = null
		if not hands.is_empty():
			hand = hands[clampi(anim_frame, 0, hands.size() - 1)]
		var grip_point := Vector2(28.0, -8.0)
		if hand is Vector2:
			var point := hand as Vector2
			grip_point = Vector2(
				(point.x - cell.x * 0.5) * sprite_scale,
				(point.y - cell.y * 0.5) * sprite_scale
			) + Vector2(0.0, sprite.position.y)
		weapon_pivot.position = grip_point
		weapon_pivot.rotation = (
			float(weapon_angles[anim_frame])
			if attack_active and anim_frame < weapon_angles.size()
			else _weapon_rest_angle()
		)
		# The knocked-down frame keeps the hands empty; a floating blade here
		# reads as a rendering bug.
		var down_pose := current_anim == "react_side" and forced_frame == 3 and pose_timer > 0.0
		weapon_sprite.visible = weapon_sprite.texture != null and not down_pose
	sprite.modulate = Color.WHITE if flash <= 0.0 else Color(1.35, 1.35, 1.35, 1.0)


## Pinta una pose única de estado calibrada por SHKeyPoseData (misma escala,
## celda y línea de piso que las tiras; el cuchillo sigue el puño anclado).
func _apply_key_pose(cfg: Dictionary) -> void:
	forced_frame = -1
	var tex := SHData.tex(str(cfg.get("texture", "")))
	if tex != null and sprite.texture != tex:
		sprite.texture = tex
	var cell := cfg.get("cell", Vector2(860.0, 640.0)) as Vector2
	var ground := float(cfg.get("ground", cell.y - 28.0))
	sprite.position.y = 24.0 - (ground - cell.y * 0.5) * sprite_scale
	sprite.scale = Vector2.ONE * sprite_scale
	sprite.rotation = 0.0
	if visual_pivot != null:
		visual_pivot.position.y = -z_height
		var flip := 1.0 if facing >= 0.0 else -1.0
		visual_pivot.scale = Vector2(flip * visual_squash.x, visual_squash.y)
		visual_pivot.rotation = visual_lean
	if weapon_pivot != null:
		var hand := cfg.get("hand", Vector2(28.0, -8.0)) as Vector2
		weapon_pivot.position = Vector2(
			(hand.x - cell.x * 0.5) * sprite_scale,
			(hand.y - cell.y * 0.5) * sprite_scale + sprite.position.y
		)
		weapon_pivot.rotation = float(cfg.get("weapon_angle", 0.0))
		if weapon_sprite != null:
			weapon_sprite.visible = bool(cfg.get("weapon_visible", false)) and weapon_sprite.texture != null
	sprite.modulate = Color.WHITE if flash <= 0.0 else Color(1.35, 1.35, 1.35, 1.0)


func _enemy_step(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var to_target := target.global_position - global_position
	var distance := to_target.length()
	if distance > radius + target.radius + 34.0:
		var factor := 0.48 if slow > 0.0 else 1.0
		position += to_target.normalized() * speed * factor * delta
		flip_to(to_target.x)
	elif cooldown <= 0.0:
		cooldown = 1.15
		if owner_game.has_method("enemy_strike"):
			owner_game.enemy_strike(self, target)


func take_damage(amount: float, source: Node = null) -> float:
	if not alive or invuln > 0.0:
		return 0.0
	var multiplier := 1.5 if marked > 0.0 else 1.0
	var dealt := maxf(0.0, amount * multiplier)
	hp -= dealt
	flash = 0.11
	play_pose("hurt", 0.24)
	if source != null and source is SHActor:
		var from: SHActor = source
		var away := global_position - from.global_position
		if away.length_squared() > 0.1:
			knockback += away.normalized() * 90.0
	if hp <= 0.0:
		die()
	queue_redraw()
	return dealt


func heal(amount: float) -> void:
	if not alive:
		return
	hp = minf(max_hp, hp + maxf(0.0, amount))
	queue_redraw()


func die() -> void:
	if not alive:
		return
	alive = false
	hp = 0.0
	if owner_game != null and owner_game.has_method("on_actor_died"):
		owner_game.on_actor_died(self)
	# The player revives in place after the knockdown frame; never free it or
	# the game loop would stop updating gameplay forever.
	if alive:
		return
	queue_free()


func _draw() -> void:
	if not alive:
		return
	# Sombra de contacto siempre en el plano del suelo; se encoge con z_height.
	var height_ratio := clampf(z_height / Z_APEX_REF, 0.0, 1.0)
	var shadow_k := lerpf(1.0, SHADOW_JUMP_SCALE, height_ratio)
	draw_ellipse(
		Vector2(0.0, 4.0), radius * 1.15 * shadow_k, radius * 0.36 * shadow_k,
		Color(0.05, 0.09, 0.07, lerpf(0.28, 0.10, height_ratio)), true
	)
	if kind == "enemy":
		var width := maxf(34.0, radius * 1.9)
		var y := -radius * 2.2 - 18.0
		draw_rect(Rect2(Vector2(-width * 0.5, y), Vector2(width, 5.0)), Color(0.12, 0.10, 0.08, 0.75))
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		var color := accent if ratio > 0.35 else SHData.PALETTE.coral
		draw_rect(Rect2(Vector2(-width * 0.5, y), Vector2(width * ratio, 5.0)), color)
	if telegraph > 0.0:
		var progress := 1.0 - telegraph / maxf(0.001, telegraph_duration)
		draw_circle(Vector2.ZERO, radius + 18.0, Color(SHData.PALETTE.coral, 0.12))
		draw_arc(
			Vector2.ZERO, radius + 18.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 32,
			Color(SHData.PALETTE.coral, 0.9), 4.0, true
		)
	if marked > 0.0:
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 24, Color(SHData.PALETTE.coral, 0.8), 2.0)
