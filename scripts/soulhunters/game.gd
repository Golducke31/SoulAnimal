extends Node2D

## SoulAnimals: Hunters — continuous action-RPG controller.
## Nothing in this script sets get_tree().paused: combat never stops.

const CHARACTER_IDS := ["haniko"]
const WEAPON_IDS := ["iron_knife", "bone_blade", "spirit_fang"]
# Three-hit chain: knife slash -> rising cross -> spinning finisher.
const COMBO_ANIMS := ["attack_side", "combo2_side", "combo3_side"]
const COMBO_IMPACTS := [2, 2, 2]
const COMBO_DAMAGE := [1.0, 1.15, 1.45]
const COMBO_RANGE := [1.0, 1.05, 1.45]
const COMBO_GAP := 0.10  # extra pause between chained hits
const COMBO_ANGLES := {
	1: [-1.8, -1.5, -1.2, 0.1],
	2: [-0.8, -0.4, 0.0, 0.3],
}

# --- Salto real de Haniko (plano de suelo X/Y + altura aérea z_height) --------
# v0 = 540 px/s, g = 1800 px/s² -> 0.60 s en el aire y ápice de 81 px.
const VEL_SALTO := 540.0
const GRAVEDAD_SALTO := 1800.0
const AIRE_CONTROL := 0.75        # control aéreo parcial con WASD
const JUMP_BUFFER := 0.12         # colchón de input para saltar al aterrizar
# Fase 5 — pulido de fluidez (game feel).
const COYOTE_TIME := 0.10         # salto permitido poco después de dejar el suelo
const JUMP_CUT_MULT := 0.45       # soltar Espacio acorta el ascenso (variable jump height)
const CAMERA_LOOKAHEAD := 0.16    # anticipación de cámara hacia la dirección de marcha
const CAMERA_LOOKAHEAD_MAX := 46.0
const ATTACK_BUFFER := 0.15       # colchón de input para J / cadena
const DASH_BUFFER := 0.12         # colchón de input para Ctrl al aterrizar
const HANG_TIME := 0.10           # hang-time del tajo aéreo
const VEL_PICADA := 1500.0        # caída rápida de la Picada de Brasa
const PICADA_DANO_MULT := 1.5     # ~1.45x-1.6x del golpe básico J
const PICADA_RADIO := 132.0
const PICADA_ACHATAMIENTO := 0.36 # perspectiva 2.5D de la onda en baldosas
const EMBER_EDGE_TIME := 4.0      # duración del filo de brasa tras K
const EMBER_EDGE_MULT := 1.35     # potencia el siguiente L o la Picada
const COMBO_STEP := 16.0          # leve paso adelante del remate J3
const ATTACK_RECOVERY_DELAY := 0.06
const IFRAMES_TRAS_GOLPE := 0.45

# Ángulo de reposo del cuchillo en cada tira (el ataque usa attack_angles).
const WEAPON_REST_ANGLES := {
	"idle_side": 0.62,
	"walk_side": 0.55,
	"walk_up": 0.30,
	"walk_down": 0.30,
	"run_side": 0.78,
	"jump_side": 0.70,
	"react_side": 0.25,
	"attack_side": 0.25,
	"combo2_side": 0.30,
	"combo3_side": 0.30,
}

# --- Lluvia de Brasas: especial de Haniko (tecla U, requiere Brasa 100) -------
const BRASA_MAX := 100.0
const BRASA_J := 8.0              # cada ataque J ejecutado
const BRASA_L := 18.0             # cada habilidad L ejecutada
const BRASA_K := 10.0             # Paso de Brasa al impactar
const BRASA_ESQUIVA := 15.0       # esquivar con Ctrl o saltar sobre un ataque
const BRASA_DANO := 6.0           # daño recibido
const ESPECIAL_DURACION := 1.30
const ESPECIAL_CARGA_FIN := 0.65
const ESPECIAL_PICO_INICIO := 0.55
const ESPECIAL_RECUP_INICIO := 1.10
const ESPECIAL_BLOQUEO := 0.8     # carga bloqueada durante la especial y 0.8 s después
const ESPECIAL_FAN_HIT_T := 0.70  # tajo del abanico (golpe rápido inicial)
const ESPECIAL_IMPACTOS_METEORO := [0.82, 0.90, 0.98]  # los meteoros tocan el suelo
const ESPECIAL_REMATE_T := 1.00   # último meteoro -> estallido final
const ESPECIAL_RADIO := 178.0
const ESPECIAL_IMPACTO_X := 150.0
const ESPECIAL_GOLPE_MULT := 0.8
const ESPECIAL_REMATE_MULT := 2.4
const ESPECIAL_HITSTOP := 0.045
const ESPECIAL_SHAKE := 8.0
const ESPECIAL_CIRCULO_ESCALA := 0.36
const ESPECIAL_LINEAS_ESCALA := 0.36
const ESPECIAL_ABANICO_ESCALA := 0.42
const ESPECIAL_LLUVIA_ESCALA := 0.52
const ESPECIAL_ESTALLIDO_ESCALA := 1.0

var rng := RandomNumberGenerator.new()

# --- Progresion / encuentros / recompensa (sistemas modulares) --------------
signal stats_changed
signal leveled_up(new_level: int)
signal weapon_changed(weapon_id: String)
signal wave_cleared(zone_index: int, wave_index: int)
signal encounter_cleared(zone_index: int)

var mode: SHGameModeConfig = null
var build: SHCharacterBuild = null
var current_weapon_data: SHWeaponData = null
var weapon_class_data: SHWeaponData = null
var ability_machine: SHAbilityStateMachine = null
var guard_active: bool = false
var land_manager: SHLandManager = null
var director: SHEncounterDirector = null
var sfx: SHSfxManager = null
var stats_panel: SHStatsPanel = null
var victory_panel: SHVictoryPanel = null
var reward_chest: SHRewardChest = null
var crystals: Array = []
var _boss_death_clock: float = -1.0
var _chest_spawned: bool = false
var _victory_shown: bool = false

var title_layer: CanvasLayer
var hud_layer: CanvasLayer
var ui_root: Control = null
var help_overlay: Control
var backdrop: Node2D = null
var backdrop_sprite: Sprite2D = null
var zone_world_size: Vector2 = Vector2(1280, 720)
var zone_walk_rect: Rect2 = Rect2(24, 560, 1232, 130)
var zone_walk_rects: Array = []
var boss: Node = null
var boss_alive: bool = false
var transitioning: bool = false
var fade_rect: ColorRect = null
var backdrop_tint: ColorRect
var actor_layer: Node2D
var capa_telegraphs: Node2D
var projectile_layer: Node2D
var fx_layer: Node2D
var camera: Camera2D

# Sprite-based VFX from the four 2-frame sheets. They live under VisualPivot
# so they mirror together with Haniko when scale.x flips.
var slash_sprite: Sprite2D = null
var spin_sprite: Sprite2D = null
var dash_trail_sprite: Sprite2D = null
var slash_timer: float = 0.0
var dash_trail_timer: float = 0.0
var ambient: SHAmbient = null
var footstep_timer: float = 0.0

var player: SHActor
var enemies: Array = []

var gameplay_active: bool = false
var zone: int = 0
var kills: int = 0
var boss_spawned: bool = false
var paths: Array = []
var camera_shake: float = 0.0
var attack_busy: bool = false
var pending_attack: Dictionary = {}
var last_attack_impact_frame: int = -1
var combo_stage: int = 0
var combo_reset: float = 0.0
var region_card: PanelContainer = null
var region_card_label: Label = null
var region_card_timer: float = 0.0
var boss_hud: Control
var boss_hp_bar: TextureRect
var boss_hp_trail: TextureRect
var boss_hp_prev_ratio: float = 1.0
var boss_hp_tween: Tween
var boss_hud_emblem: TextureRect
var spawn_timer: float = 1.2
var banner_timer: float = 0.0

var attack_cd: float = 0.0
var innate_cd: float = 0.0
var weapon_cd: float = 0.0
var dash_cd: float = 0.0
var dash_time: float = 0.0
var dash_direction: Vector2 = Vector2.RIGHT
var player_moving: bool = false

# --- Estado de salto, ataque aéreo y pulido de combate -----------------------
var jump_buffer: float = 0.0
var coyote_timer: float = 0.0      # Fase 5: gracia de salto tras dejar el suelo
var jump_cut_applied: bool = false # Fase 5: soltar Espacio acorta el ascenso una vez
var jump_from_input: bool = false  # Fase 5: solo corta el salto iniciado por input real
var camera_look_offset: float = 0.0
var attack_buffer: float = 0.0
var dash_buffer: float = 0.0
var especial_buffer: float = 0.0
var hang_timer: float = 0.0
var air_slash_used: bool = false
var air_dive_used: bool = false
var air_dive_active: bool = false
var air_dive_trail_timer: float = 0.0
var takeoff_anim_timer: float = 0.0
var land_timer: float = 0.0
var attack_recovery_timer: float = 0.0
var attack_cancelable: bool = false
var ember_edge_timer: float = 0.0
var ember_edge_fx_timer: float = 0.0
var hitstop_timer: float = 0.0
var weapon_skill_active: bool = false
var weapon_skill_serial: int = 0
var weapon_skill_elapsed: float = 0.0
var weapon_skill_cancel_at: float = 0.0
var _dodge_feedback_token: String = ""
var _dodge_feedback_ms: int = -10000

# --- Estado de la especial "Lluvia de Brasas" y de la barra Brasa -----------
var brasa_actual: float = 0.0
var brasa_lock_timer: float = 0.0
var special_active: bool = false
var special_elapsed: float = 0.0
var special_facing: float = 1.0
var special_estallido_done: bool = false
var special_remate_done: bool = false
var special_recup_done: bool = false
var special_fan_hit_done: bool = false
var special_rapidos_done: Array = [false, false, false]
var special_impact_origin: Vector2 = Vector2.ZERO
var special_vibration_x: float = 0.0
var special_serial: int = 0
var special_relay: Node = null
var _special_paused_tree: bool = false
var special_vignette_alpha: float = 0.0
var special_circulo: Sprite2D = null
var special_lineas_back: Sprite2D = null
var special_lineas_front: Sprite2D = null
var special_particles: GPUParticles2D = null
var special_vignette: Node2D = null
var special_dim: ColorRect = null
var special_vignette_rect: TextureRect = null
var _evade_tokens: Dictionary = {}
var _evade_ms: Dictionary = {}

# HUD references
var hp_bar: ProgressBar
var hp_label: Label
var brasa_bar: ProgressBar
var brasa_caption: Label
var brasa_bar_fill: StyleBoxFlat
var cd_especial: Label
var especial_bar: ProgressBar
var especial_bar_fill: StyleBoxFlat
var character_name: Label
var character_title: Label
var character_portrait: TextureRect
var weapon_icon: TextureRect
var weapon_name: Label
var weapon_skill: Label
var zone_label: Label
var kills_label: Label
var cd_innate: Label
var cd_weapon: Label
var cd_dash: Label
var cd_run: Label
var banner: Label
var hints_label: Label
var innate_cd_bar: ProgressBar
var weapon_cd_bar: ProgressBar
var innate_bar_fill: StyleBoxFlat
var weapon_bar_fill: StyleBoxFlat
var equipment_overlay: Control
var equipment_list: VBoxContainer


func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.03, 0.04, 0.035, 1.0)
	fade_rect.modulate.a = 0.0
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade_rect)


func _build_ambient() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	ambient = SHAmbient.new()
	layer.add_child(ambient)


func _ready() -> void:
	SHData.setup_input()
	paths = SHData.paths()
	rng.randomize()
	_init_progression()
	_build_backdrop()
	_build_world()
	_build_ambient()
	_build_title()
	_build_hud()
	_build_fade()
	_show_title()
	set_process(true)


func is_combat_active() -> bool:
	return gameplay_active


# -----------------------------------------------------------------------------
# Progresion, encuentros y recompensa (sistemas modulares)
# -----------------------------------------------------------------------------

func _init_progression() -> void:
	mode = SHGameModeConfig.load_mode("exploracion")
	build = SHCharacterBuild.new()
	build.use_persistent_build = mode.use_persistent_build
	if mode.persistent_progress and mode.use_persistent_build:
		var saved: Dictionary = SHState.data.get("build", {})
		if not saved.is_empty():
			build.stats.from_dict(saved)
	build.stats.stats_changed.connect(func() -> void:
		stats_changed.emit()
		_refresh_player_derived()
		if stats_panel != null and stats_panel.visible:
			stats_panel.refresh()
		_save_build()
	)
	build.stats.leveled_up.connect(func(lv: int) -> void:
		leveled_up.emit(lv)
		_on_level_up(lv)
	)
	build.weapon_changed.connect(func(wid: String) -> void: weapon_changed.emit(wid))
	director = SHEncounterDirector.new()
	director.name = "EncounterDirector"
	director.mode = mode
	add_child(director)
	director.encounter_cleared.connect(func(zi: int) -> void: encounter_cleared.emit(zi))
	sfx = SHSfxManager.new()
	sfx.name = "SfxManager"
	add_child(sfx)
	# Fase 3: máquina de 2 Abilities equipables + combinaciones.
	ability_machine = SHAbilityStateMachine.new()
	ability_machine.name = "AbilityStateMachine"
	add_child(ability_machine)
	ability_machine.equip(SHAbilityData.Slot.A, SHAbilityData.for_id("paso_de_brasa"))
	ability_machine.equip(SHAbilityData.Slot.B, SHAbilityData.for_id("tajo_de_la_cazadora"))
	ability_machine.state_changed.connect(func(_from: String, to: String) -> void:
		if stats_panel != null and stats_panel.visible:
			stats_panel.refresh()
	)
	# Fase 4: parcelas editables de Land Creation.
	land_manager = SHLandManager.new()
	land_manager.name = "LandManager"
	add_child(land_manager)


func _build_stats_and_victory(root: Control) -> void:
	stats_panel = SHStatsPanel.new()
	stats_panel.game = self
	root.add_child(stats_panel)
	stats_panel.spend_requested.connect(_spend_point)
	stats_panel.respec_requested.connect(_respec)
	victory_panel = SHVictoryPanel.new()
	root.add_child(victory_panel)
	victory_panel.continue_pressed.connect(_on_victory_continue)
	victory_panel.retry_pressed.connect(_on_victory_retry)


func _save_build() -> void:
	if mode != null and mode.persistent_progress and build != null and build.use_persistent_build:
		SHState.data["build"] = build.stats.to_dict()
		SHState.save()


## Ratio de escalado del arma equipada respecto a su dano base legacy.
func _weapon_scale() -> float:
	if build == null:
		return 1.0
	var w := build.weapon_data()
	return build.weapon_damage(w) / maxf(1.0, w.base_damage)


func _refresh_player_derived() -> void:
	if player == null or not is_instance_valid(player) or build == null:
		return
	var char_def: Dictionary = SHData.CHARACTERS[SHState.current_character()]
	var bonuses: Dictionary = SHState.equipment_bonuses()
	var ratio := clampf(player.hp / maxf(1.0, player.max_hp), 0.0, 1.0)
	player.max_hp = build.max_hp(float(char_def.hp)) + float(bonuses.hp)
	player.hp = player.max_hp * ratio
	player.speed = float(char_def.speed) * float(bonuses.speed) * build.move_speed_mult()


func _on_level_up(lv: int) -> void:
	_refresh_player_derived()
	if player != null and is_instance_valid(player):
		player.hp = player.max_hp
		# Efecto sutil sin pausar el combate: anillo turquesa + motas doradas.
		_spawn_fx(player.position, "ring", Color("7fe5cf"), 0.6, 12.0, 90.0)
		_spawn_fx(player.position + Vector2(0, -40), "ember", Color("f2d9a1"), 0.7, 8.0, 30.0, -1.2)
		_spawn_floating_text(player.position + Vector2(0, -110), "Nivel %d" % lv, Color("7fe5cf"), 20)
	play_sfx("level_up")
	_show_banner("Nivel %d · +3 puntos de atributo (Tab/C)" % lv, 2.0)


func _spend_point(attr: String) -> void:
	if build != null and build.stats.spend_point(attr):
		_refresh_player_derived()
		if stats_panel != null:
			stats_panel.refresh()


func _respec() -> void:
	if build != null:
		build.stats.respec()
		_refresh_player_derived()
		if stats_panel != null:
			stats_panel.refresh()


func _toggle_stats() -> void:
	if stats_panel == null:
		return
	stats_panel.visible = not stats_panel.visible
	if stats_panel.visible:
		stats_panel.refresh()


func play_sfx(name: String) -> void:
	if sfx != null:
		sfx.play(name)


func spawn_fx_public(pos: Vector2, shape: String, color: Color, life: float, r0: float, r1: float, dir: float = 0.0) -> void:
	_spawn_fx(pos, shape, color, life, r0, r1, dir)


func clamp_point_to_lane_public(point: Vector2) -> Vector2:
	return _clamp_point_to_lane(point)


## Spawn de encuentro: presente y en calma en su hogar, con loot y mult de modo.
func spawn_encounter_enemy(type_id: String, point: Vector2, home_radius: float, aggro_radius: float) -> SHActor:
	if not SHData.ENEMIES.has(type_id):
		return null
	var def: Dictionary = SHData.ENEMIES[type_id]
	var enemy := SHActor.new()
	actor_layer.add_child(enemy)
	var frame0 := SHData.enemy_frame(type_id, 0)
	var frame1 := SHData.enemy_frame(type_id, 1)
	enemy.configure(
		self, "enemy", type_id, str(def.name), frame0,
		float(def.hp) * mode.enemy_hp_mult, float(def.speed),
		float(def.damage) * mode.enemy_dmg_mult, float(def.scale), def.color
	)
	enemy.enemy_frames = [frame0, frame1]
	var enemy_cell: Vector2 = (SHEnemyAnim.ANIMS.get(type_id, {}) as Dictionary).get("cell", Vector2(400, 400)) as Vector2
	enemy.sprite.position.y = -(enemy_cell.y * 0.5 - 28.0) * float(def.scale)
	enemy.path_locked = false
	enemy.lane_enabled = true
	enemy.lane_rect = zone_walk_rect
	enemy.lane_rects = zone_walk_rects.duplicate()
	enemy.attack_kind = str(def.get("attack_kind", ""))
	enemy.attack_speed = float(def.get("attack_speed", 300.0))
	enemy.attack_duration = float(def.get("attack_duration", 0.4))
	enemy.position = _clamp_point_to_lane(point)
	enemy.has_home = true
	enemy.home_position = enemy.position
	enemy.home_radius = home_radius
	enemy.aggro_radius = aggro_radius
	enemy.patrol_angle = rng.randf() * TAU
	enemy.cooldown = rng.randf_range(0.6, 1.4)
	enemy.target = player
	var loot_path := "res://data/loot/%s_loot.tres" % type_id
	if ResourceLoader.exists(loot_path):
		enemy.loot_table = load(loot_path) as SHLootTable
	enemies.append(enemy)
	return enemy


func on_wave_cleared(zone_index: int, wave_index: int) -> void:
	wave_cleared.emit(zone_index, wave_index)
	# Recoleccion automatica de los cristales pendientes al cerrar la oleada.
	for c: Node in crystals:
		if is_instance_valid(c) and c.has_method("force_collect"):
			c.call("force_collect")
	_spawn_fx(player.position + Vector2(0, -60), "ring", Color("7fe5cf"), 0.4, 10.0, 60.0)


## Fase 4: al cerrar un combate suma +1 al uso de la clase de arma y de las
## dos Abilities equipadas; si se desbloquea una ST, avisa con banner y sonido.
func _notify_combat_end_for_st() -> void:
	if current_weapon_data == null or ability_machine == null:
		return
	var ability_ids: Array = []
	if ability_machine.slot_a != null:
		ability_ids.append(ability_machine.slot_a.id)
	if ability_machine.slot_b != null:
		ability_ids.append(ability_machine.slot_b.id)
	var unlocked: Array[String] = SHState.record_combat_end(current_weapon_data.weapon_class, ability_ids)
	for st_id: String in unlocked:
		var name := SHState.st_display_name(st_id)
		_show_banner("Técnica Especial aprendida: %s" % name, 2.6)
		play_sfx("level_up")
		if player != null and is_instance_valid(player):
			_spawn_fx(player.position + Vector2(0.0, -50.0), "ring", Color("7fe5cf"), 0.6, 12.0, 95.0)
		if stats_panel != null and stats_panel.visible:
			stats_panel.refresh()


func on_encounter_cleared(zone_index: int) -> void:
	_show_banner("Zona despejada. El claro queda en calma.", 2.0)
	_notify_combat_end_for_st()


func _spawn_loot(actor: SHActor) -> void:
	var table: SHLootTable = actor.loot_table
	var xp_total := float(SHData.ENEMIES.get(actor.actor_id, {}).get("xp", 10))
	if table != null:
		var result: Dictionary = table.roll(rng, mode.drop_mult, build.rare_drop_mult())
		xp_total = float(result.get("xp", xp_total))
	# Un cristal por cada ~8 XP (minimo 1, maximo 5) para no saturar la escena.
	var count := clampi(int(round(xp_total / 8.0)), 1, 5)
	var each := xp_total / float(count)
	for i: int in count:
		var c := SHXPCrystal.new()
		c.setup(self, each)
		c.position = actor.position + Vector2(rng.randf_range(-26, 26), rng.randf_range(-10, 10))
		c.collected.connect(_on_crystal_collected)
		actor_layer.add_child(c)
		crystals.append(c)


func _on_crystal_collected(xp: float) -> void:
	play_sfx("crystal")
	if build != null:
		build.stats.add_xp(xp, mode.xp_mult)


func _clear_progression_actors() -> void:
	for c: Node in crystals:
		if is_instance_valid(c):
			c.queue_free()
	crystals.clear()
	if reward_chest != null and is_instance_valid(reward_chest):
		reward_chest.queue_free()
	reward_chest = null
	_chest_spawned = false
	_boss_death_clock = -1.0
	_victory_shown = false
	if victory_panel != null:
		victory_panel.visible = false
	if director != null:
		director.reset_run()


func _spawn_reward_chest() -> void:
	if _chest_spawned:
		return
	_chest_spawned = true
	var packed: PackedScene = load("res://scenes/props/reward_chest.tscn") as PackedScene
	reward_chest = packed.instantiate() as SHRewardChest
	# Zona despejada frente al ciervo, nunca encimado con Haniko ni las astas.
	var arena: Rect2 = zone_walk_rect
	var spot := Vector2(arena.get_center().x, arena.position.y + arena.size.y * 0.62)
	if player != null and is_instance_valid(player) and spot.distance_to(player.position) < 120.0:
		spot.x += 160.0
	reward_chest.position = _clamp_point_to_lane(spot)
	reward_chest.setup(self)
	reward_chest.reward_claimed.connect(_on_chest_reward)
	actor_layer.add_child(reward_chest)
	reward_chest.spawn()
	play_sfx("chest_spawn")
	_spawn_fx(reward_chest.position + Vector2(0, -40), "ring", Color("7fe5cf"), 0.6, 12.0, 90.0)


func _on_chest_reward() -> void:
	if _victory_shown:
		return
	_victory_shown = true
	if victory_panel != null:
		victory_panel.show_reward(reward_chest.reward_name if reward_chest != null else "Reliquia del Guardian")


func _on_victory_continue() -> void:
	if victory_panel != null:
		victory_panel.visible = false
	_show_banner("El claro queda en paz. Puedes seguir explorando.", 2.0)


func _on_victory_retry() -> void:
	if victory_panel != null:
		victory_panel.visible = false
	start_hunt()


# -----------------------------------------------------------------------------
# Scene construction
# -----------------------------------------------------------------------------

func _build_backdrop() -> void:
	# One asymmetric painted backdrop per zone, never mirrored. Each zone sets
	# its own texture and real world size in _set_zone().
	backdrop = Node2D.new()
	backdrop.z_index = -20
	add_child(backdrop)
	backdrop_sprite = Sprite2D.new()
	backdrop_sprite.centered = true
	backdrop_sprite.texture = SHData.tex(SHData.ZONES[0].backdrop)
	backdrop.add_child(backdrop_sprite)

	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	backdrop_tint = ColorRect.new()
	backdrop_tint.color = Color(0.07, 0.09, 0.07, 0.12)
	backdrop_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop_tint)

	# Soft warm light wash for depth; no duplicated/mirrored terrain layer.
	var wash_gradient := Gradient.new()
	wash_gradient.offsets = PackedFloat32Array([0.0, 1.0])
	wash_gradient.colors = PackedColorArray([Color("ffe6a8", 0.20), Color("bcd3d0", 0.0)])
	var wash_texture := GradientTexture2D.new()
	wash_texture.gradient = wash_gradient
	wash_texture.fill = GradientTexture2D.FILL_RADIAL
	wash_texture.fill_from = Vector2(0.78, 0.18)
	wash_texture.fill_to = Vector2(0.5, 0.5)
	wash_texture.width = 512
	wash_texture.height = 512
	var wash := TextureRect.new()
	wash.texture = wash_texture
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(wash)


func _build_world() -> void:
	# Everything that stands on the lane lives under the same y-sorted node:
	# lower feet draw in front of anything behind them.
	capa_telegraphs = Node2D.new()
	capa_telegraphs.name = "CapaTelegraphs"
	capa_telegraphs.z_index = 1
	add_child(capa_telegraphs)

	actor_layer = Node2D.new()
	actor_layer.name = "Entities"
	actor_layer.z_index = 2
	actor_layer.y_sort_enabled = true
	add_child(actor_layer)
	projectile_layer = Node2D.new()
	projectile_layer.name = "Projectiles"
	add_child(projectile_layer)
	fx_layer = Node2D.new()
	fx_layer.name = "Fx"
	add_child(fx_layer)
	_add_prop(actor_layer, "props/mossy_rock.png", Vector2(310.0, 665.0), 0.42)
	_add_prop(actor_layer, "props/glowing_ferns.png", Vector2(980.0, 675.0), 0.40)

	camera = Camera2D.new()
	camera.name = "HuntCamera"
	camera.limit_left = 0
	camera.limit_right = 1280
	camera.limit_top = 0
	camera.limit_bottom = 720
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)
	camera.make_current()
	_build_special_overlay()


## Viñeta cálida de "Lluvia de Brasas": capa del mundo con z_index -15, encima
## de la pintura del fondo (z -20) y por debajo de telegraphs (z 1), actores
## (z 2), VFX y HUD. Solo oscurece el fondo; nunca tapa avisos ni interfaz.
func _build_special_overlay() -> void:
	special_vignette = Node2D.new()
	special_vignette.name = "VignetteBrasa"
	special_vignette.z_index = -15
	special_vignette.position = Vector2.ZERO
	special_vignette.visible = false
	add_child(special_vignette)
	special_dim = ColorRect.new()
	special_dim.color = Color(0.10, 0.035, 0.015, 0.0)
	special_dim.position = Vector2.ZERO
	special_dim.size = Vector2(1280.0, 720.0)
	special_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	special_vignette.add_child(special_dim)
	special_vignette_rect = TextureRect.new()
	special_vignette_rect.texture = _make_vignette_texture()
	special_vignette_rect.position = Vector2.ZERO
	special_vignette_rect.size = Vector2(1280.0, 720.0)
	special_vignette_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	special_vignette_rect.stretch_mode = TextureRect.STRETCH_SCALE
	special_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	special_vignette_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	special_vignette.add_child(special_vignette_rect)
	# Reloj ALWAYS: anima la cinemática con el resto del árbol congelado.
	var clock_script: Script = load("res://scripts/soulhunters/especial_clock.gd") as Script
	special_relay = Node.new()
	special_relay.name = "EspecialClock"
	special_relay.set_script(clock_script)
	special_relay.process_mode = Node.PROCESS_MODE_ALWAYS
	special_relay.set("game", self)
	add_child(special_relay)


## Tick de la especial cuando el árbol está pausado. Mantiene el micro-hitstop
## del remate (congela la línea de tiempo, pero no el árbol: ya está congelado).
func _special_clock_tick(delta: float) -> void:
	if not special_active:
		return
	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - delta)
		if hitstop_timer <= 0.0 and camera != null:
			camera.offset = Vector2.ZERO
		else:
			_special_hitstop_jitter()
		_refresh_hud()
		return
	_update_special(delta)
	_refresh_hud()


func _special_hitstop_jitter() -> void:
	if camera == null:
		return
	var amount := camera_shake if camera_shake > 0.0 else ESPECIAL_SHAKE
	camera.offset = Vector2(
		rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)
	) * amount * 0.55


func _make_vignette_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.06, 0.02, 0.005, 0.0), Color(0.06, 0.02, 0.005, 0.0),
		Color(0.06, 0.02, 0.005, 0.34), Color(0.05, 0.015, 0.0, 0.72),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	return texture


func _make_spark_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 0.9, 1.0), Color(1.0, 0.75, 0.35, 0.85), Color(1.0, 0.4, 0.1, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 24
	texture.height = 24
	return texture


func _add_material() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


func _build_special_nodes() -> void:
	if player == null or not is_instance_valid(player):
		return
	# Nombres de árbol pedidos: Sombra / Visuals / SpriteHaniko / CirculoBrasa /
	# LineasCargaBack / LineasCargaFront / GPUParticlesBrasas.
	if player.shadow != null:
		player.shadow.name = "Sombra"
	if player.visual_pivot != null:
		player.visual_pivot.name = "Visuals"
	if player.sprite != null:
		player.sprite.name = "SpriteHaniko"
	# Estructura alrededor de Haniko:
	#   Sombra (ya existe) · CirculoBrasa (detrás de botas) · LineasCargaBack
	#   (detrás de Visuals) · Visuals/SpriteHaniko · LineasCargaFront · Brasas
	special_circulo = Sprite2D.new()
	special_circulo.name = "CirculoBrasa"
	special_circulo.texture = SHData.tex(str(SHBrasaData.VFX["vfx_circulo_brasa"]["texture"]))
	special_circulo.position = Vector2(0.0, 12.0)
	special_circulo.z_index = -2
	special_circulo.visible = false
	special_circulo.material = _add_material()
	player.add_child(special_circulo)

	special_lineas_back = Sprite2D.new()
	special_lineas_back.name = "LineasCargaBack"
	special_lineas_back.texture = SHData.tex(str(SHBrasaData.VFX["vfx_lineas_carga"]["texture"]))
	special_lineas_back.position = Vector2(-4.0, -64.0)
	special_lineas_back.scale = Vector2.ONE * ESPECIAL_LINEAS_ESCALA * 1.12
	special_lineas_back.z_index = -1
	special_lineas_back.visible = false
	special_lineas_back.material = _add_material()
	player.add_child(special_lineas_back)

	special_lineas_front = Sprite2D.new()
	special_lineas_front.name = "LineasCargaFront"
	special_lineas_front.texture = special_lineas_back.texture
	special_lineas_front.position = Vector2(4.0, -52.0)
	special_lineas_front.scale = Vector2.ONE * ESPECIAL_LINEAS_ESCALA * 0.88
	special_lineas_front.flip_h = true
	special_lineas_front.z_index = 1
	special_lineas_front.visible = false
	special_lineas_front.material = _add_material()
	player.add_child(special_lineas_front)

	special_particles = GPUParticles2D.new()
	special_particles.name = "GPUParticlesBrasas"
	special_particles.amount = 28
	special_particles.lifetime = 0.7
	special_particles.emitting = false
	special_particles.position = Vector2(0.0, 6.0)
	special_particles.z_index = 2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, -1.0, 0.0)
	pm.spread = 26.0
	pm.initial_velocity_min = 48.0
	pm.initial_velocity_max = 120.0
	pm.gravity = Vector3(0.0, -85.0, 0.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(34.0, 6.0, 1.0)
	pm.scale_min = 0.45
	pm.scale_max = 1.05
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 0.94, 0.62, 1.0), Color(1.0, 0.62, 0.22, 0.95), Color(1.0, 0.28, 0.08, 0.0),
	])
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	special_particles.process_material = pm
	special_particles.texture = _make_spark_texture()
	special_particles.material = _add_material()
	player.add_child(special_particles)


func _add_prop(layer: Node2D, asset: String, position: Vector2, scale: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = SHData.tex(SHData.ART + asset)
	sprite.position = position
	sprite.scale = Vector2.ONE * scale
	sprite.z_index = 0
	layer.add_child(sprite)


func _make_vfx_sprite(parent: Node2D, blend: int, z: int, size: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.scale = Vector2.ONE * size
	sprite.z_index = z
	sprite.visible = false
	var material := CanvasItemMaterial.new()
	material.blend_mode = blend
	sprite.material = material
	parent.add_child(sprite)
	return sprite


func _style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 5.0)
	return style


func _panel(bg: Color = Color(0.95, 0.89, 0.76, 0.94), border: Color = Color("4b382d")) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(bg, border, 12))
	return panel


func _label(text: String, size: int = 18, color: Color = Color("4b382d")) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, width: float = 260.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 46.0)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color("4b382d"))
	button.add_theme_color_override("font_hover_color", Color("2f2118"))
	var normal := _style(Color("e8d5ae"), Color("6b6558"), 8)
	normal.content_margin_left = 18.0
	normal.content_margin_right = 18.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := _style(Color("f3e4bf"), Color("d46a5a"), 8)
	hover.content_margin_left = 18.0
	hover.content_margin_right = 18.0
	button.add_theme_stylebox_override("hover", hover)
	var pressed := _style(Color("d5bd91"), Color("8fae77"), 8)
	pressed.content_margin_left = 18.0
	pressed.content_margin_right = 18.0
	button.add_theme_stylebox_override("pressed", pressed)
	return button


func _bar(fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 16.0
	bar.add_theme_stylebox_override("background", _style(Color(0.20, 0.18, 0.14, 0.75), Color("4b382d"), 5))
	var fill_style := _style(fill, fill, 5)
	fill_style.set_border_width_all(0)
	bar.add_theme_stylebox_override("fill", fill_style)
	return bar


## Barra fina de cooldown para las tarjetas K y L: se rellena de 0 a 100 %
## mientras la habilidad se recarga (llena = lista), legible en visión periférica.
func _thin_bar(fill: Color, height: float = 6.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, height)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.06, 0.045, 0.72)
	bg.border_color = Color(0.23, 0.16, 0.11, 1.0)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill
	fill_style.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill_style)
	bar.set_meta("fill_style", fill_style)
	return bar


func _texture_rect(texture: Texture2D, size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = size
	rect.size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _build_title() -> void:
	title_layer = CanvasLayer.new()
	title_layer.layer = 20
	add_child(title_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	title_layer.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.08, 0.06, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)

	var haniko := _texture_rect(SHData.haniko_idle_frame(), Vector2(300, 320))
	haniko.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	haniko.position = Vector2(790, 92)
	haniko.scale = Vector2(1.05, 1.05)
	root.add_child(haniko)
	var panel := _panel()
	panel.position = Vector2(76, 78)
	panel.custom_minimum_size = Vector2(630, 505)
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var eyebrow := _label("CRÓNICA DE HANIKO  ·  CAPÍTULO I", 14, Color("7fbf9a"))
	column.add_child(eyebrow)
	var title := _label("SoulAnimals: Hunters", 52, Color("4b382d"))
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color("efe2c4"))
	column.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color("d46a5a")
	rule.custom_minimum_size = Vector2(180, 4)
	column.add_child(rule)
	var lore := _label(
		"La Campana de Savia se quebró y sus voces se volvieron espinas. " \
		+ "Haniko caza sola para devolver la voz al bosque: tres cuchillos, una cadena de tres golpes y un camino entre raíces.",
		18,
		Color("5a483a")
	)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.custom_minimum_size = Vector2(590, 92)
	column.add_child(lore)
	column.add_child(_label("Un combine de combate continuo: camina, corre con Shift y encadena tajos con Haniko.", 15, Color("6f6558")))

	var start := _button("COMENZAR LA CACERÍA", 400)
	start.pressed.connect(start_hunt)
	column.add_child(start)
	var help := _button("CONTROLES", 400)
	help.pressed.connect(_show_help)
	column.add_child(help)
	var note := _label(
		"WASD caminar  ·  Shift correr  ·  Ctrl esquivar  ·  Espacio saltar\n" \
		+ "J atacar  ·  K habilidad  ·  L cuchillo  ·  U especial  ·  I equipo\n" \
		+ "En el aire, J hace tajo aéreo o Picada de Brasa. Con la barra Brasa llena, U desata Lluvia de Brasas.",
		14,
		Color("6b6558")
	)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(590, 80)
	column.add_child(note)

	_build_help(root)


func _build_help(root: Control) -> void:
	help_overlay = Control.new()
	help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	help_overlay.visible = false
	root.add_child(help_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.06, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_overlay.add_child(dim)
	var panel := _panel()
	panel.custom_minimum_size = Vector2(760, 520)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-380, -260)
	help_overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(_label("GUÍA DEL CAZADOR", 30, Color("4b382d")))
	var text := _label(
		"MOVIMIENTO  WASD / flechas — Haniko camina por el carril 2.5D; Shift corre y Ctrl esquiva con invulnerabilidad breve.\n" \
		+ "SALTO  Espacio — salto real: la sombra queda clavada en las baldosas y Haniko sube sobre ella. Control aéreo parcial (0.75x).\n" \
		+ "ATAQUE  J — cadena de tres golpes de cuchillo: tajo, revés ascendente y giro 360° con paso adelante.\n" \
		+ "ATAQUE AÉREO  J en el aire — tajo aéreo rápido (en ascenso) o Picada de Brasa (en descenso, S+J o L en el aire).\n" \
		+ "K  Paso de Brasa — deja un filo de brasa que potencia el siguiente L o la Picada (x1.35 daño y más stagger).\n" \
		+ "L  habilidad del cuchillo equipado (Doble Tajo).\n" \
		+ "U  Lluvia de Brasas — especial con la barra Brasa llena: carga inmóvil e invulnerable (0.65 s) y desata abanico, lluvia de brasas y estallido. La Brasa sube con J (+8), L (+18), K al impactar (+10), esquivas o saltos sobre ataques (+15) y daño recibido (+6).\n" \
		+ "I  equipo — se abre SIN detener el combate. El salto esquiva ondas bajas, no embestidas, géiseres ni runas.",
		16,
		Color("4b382d")
	)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(700, 360)
	column.add_child(text)
	var close := _button("ENTENDIDO", 220)
	close.pressed.connect(func() -> void: help_overlay.visible = false)
	column.add_child(close)


func _show_help() -> void:
	help_overlay.visible = true


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud_layer.visible = false
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(root)
	ui_root = root
	_build_stats_and_victory(root)

	var hero_panel := _panel()
	hero_panel.position = Vector2(18, 16)
	hero_panel.custom_minimum_size = Vector2(336, 136)
	root.add_child(hero_panel)
	var hero_row := HBoxContainer.new()
	hero_panel.add_child(hero_row)
	character_portrait = _texture_rect(SHData.haniko_idle_frame(), Vector2(76, 86))
	character_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero_row.add_child(character_portrait)
	var hero_info := VBoxContainer.new()
	hero_info.add_theme_constant_override("separation", 2)
	hero_row.add_child(hero_info)
	character_name = _label("Haniko", 22, Color("4b382d"))
	hero_info.add_child(character_name)
	character_title = _label("Cazadora de Brasas", 13, Color("7f6550"))
	hero_info.add_child(character_title)
	hp_bar = _bar(Color("d46a5a"))
	hp_bar.custom_minimum_size.x = 210.0
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color("17120e")
	hp_bg.border_color = Color("3a2a1d")
	hp_bg.set_border_width_all(2)
	hp_bg.set_corner_radius_all(5)
	hp_bar.add_theme_stylebox_override("background", hp_bg)
	hero_info.add_child(hp_bar)
	hp_label = _label("120 / 120", 12, Color("261a12"))
	hp_label.add_theme_color_override("font_outline_color", Color("efe2c4"))
	hp_label.add_theme_constant_override("outline_size", 1)
	hero_info.add_child(hp_label)
	# Barra fina de Brasa bajo la vida: se llena con J/L/K, esquivas y daño.
	brasa_caption = _label("Brasa 0 / 100", 11, Color("7a4a22"))
	hero_info.add_child(brasa_caption)
	brasa_bar = _thin_bar(Color("e0a24a"), 7.0)
	brasa_bar.custom_minimum_size = Vector2(210.0, 7.0)
	hero_info.add_child(brasa_bar)
	brasa_bar_fill = brasa_bar.get_meta("fill_style") as StyleBoxFlat

	var zone_panel := _panel()
	zone_panel.position = Vector2(470, 16)
	zone_panel.custom_minimum_size = Vector2(340, 74)
	root.add_child(zone_panel)
	var zone_column := VBoxContainer.new()
	zone_panel.add_child(zone_column)
	zone_label = _label("Sendero de Musgo", 21, Color("4b382d"))
	zone_column.add_child(zone_label)
	kills_label = _label("Espíritus devueltos: 0", 13, Color("6b6558"))
	zone_column.add_child(kills_label)

	var weapon_panel := _panel()
	weapon_panel.position = Vector2(928, 16)
	weapon_panel.custom_minimum_size = Vector2(334, 112)
	root.add_child(weapon_panel)
	var weapon_row := HBoxContainer.new()
	weapon_panel.add_child(weapon_row)
	weapon_icon = _texture_rect(SHData.tex(str(SHData.WEAPONS.iron_knife.icon)), Vector2(72, 72))
	weapon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_row.add_child(weapon_icon)
	var weapon_info := VBoxContainer.new()
	weapon_info.add_theme_constant_override("separation", 2)
	weapon_row.add_child(weapon_info)
	weapon_name = _label("Cuchillo de hierro", 18, Color("4b382d"))
	weapon_info.add_child(weapon_name)
	weapon_skill = _label("L: Doble Tajo", 13, Color("2b1f16", 1.0))
	weapon_info.add_child(weapon_skill)
	cd_weapon = _label("Listo", 12, Color("2b1f16", 1.0))
	weapon_info.add_child(cd_weapon)
	weapon_cd_bar = _thin_bar(Color("7fbf9a"), 6.0)
	weapon_cd_bar.custom_minimum_size = Vector2(196.0, 6.0)
	weapon_info.add_child(weapon_cd_bar)
	weapon_bar_fill = weapon_cd_bar.get_meta("fill_style") as StyleBoxFlat

	var skills_panel := _panel()
	skills_panel.position = Vector2(928, 546)
	skills_panel.custom_minimum_size = Vector2(334, 158)
	root.add_child(skills_panel)
	var skills_column := VBoxContainer.new()
	skills_panel.add_child(skills_column)
	var k_box := VBoxContainer.new()
	k_box.add_theme_constant_override("separation", 2)
	cd_innate = _label("K: Paso de Brasa — listo", 14, Color("4b382d"))
	cd_run = _label("Shift: correr", 14, Color("4b382d"))
	cd_dash = _label("Ctrl: esquiva — lista", 14, Color("4b382d"))
	k_box.add_child(cd_innate)
	innate_cd_bar = _thin_bar(Color("e0a24a"), 6.0)
	innate_cd_bar.custom_minimum_size = Vector2(296.0, 6.0)
	k_box.add_child(innate_cd_bar)
	innate_bar_fill = innate_cd_bar.get_meta("fill_style") as StyleBoxFlat
	skills_column.add_child(k_box)
	# Tarjeta U: indicador de la especial con su propia barra de carga Brasa.
	var u_box := VBoxContainer.new()
	u_box.add_theme_constant_override("separation", 2)
	cd_especial = _label("U: Lluvia de Brasas — 0%", 14, Color("4b382d"))
	u_box.add_child(cd_especial)
	especial_bar = _thin_bar(Color("e0a24a"), 6.0)
	especial_bar.custom_minimum_size = Vector2(296.0, 6.0)
	u_box.add_child(especial_bar)
	especial_bar_fill = especial_bar.get_meta("fill_style") as StyleBoxFlat
	skills_column.add_child(u_box)
	skills_column.add_child(cd_run)
	skills_column.add_child(cd_dash)

	var hint_back := NinePatchRect.new()
	hint_back.texture = SHData.tex(SHData.ART + "ui/panel_controles.png")
	hint_back.patch_margin_left = 16
	hint_back.patch_margin_right = 16
	hint_back.patch_margin_top = 16
	hint_back.patch_margin_bottom = 16
	hint_back.position = Vector2(18.0, 600.0)
	hint_back.size = Vector2(620.0, 100.0)
	hint_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_back)
	hints_label = _label(
		"WASD caminar  ·  Shift correr  ·  Ctrl esquivar  ·  J atacar  ·  H+J fuerte  ·  I equipo\n" \
		+ "Espacio saltar (J aire: ataque/picada)  ·  K/L habilidad  ·  F guardia  ·  U especial",
		13,
		Color("efe2c4")
	)
	hints_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hints_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hints_label.position = Vector2(28, 604)
	hints_label.custom_minimum_size = Vector2(600, 92)
	root.add_child(hints_label)

	banner = _label("", 24, Color("f4ecdc"))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.position = Vector2(420, 124)
	banner.custom_minimum_size = Vector2(500, 70)
	banner.add_theme_constant_override("outline_size", 5)
	banner.add_theme_color_override("font_outline_color", Color("261a12"))
	banner.visible = false
	root.add_child(banner)

	region_card = _panel(Color(0.96, 0.90, 0.77, 0.94), Color("7fbf9a"))
	region_card.position = Vector2(440.0, 126.0)
	region_card.custom_minimum_size = Vector2(400.0, 84.0)
	region_card.visible = false
	root.add_child(region_card)
	region_card_label = _label("", 28, Color("4b382d"))
	region_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	region_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	region_card.add_child(region_card_label)

	_build_boss_hud(root)
	_build_equipment(root)


func _build_boss_hud(root: Control) -> void:
	var ui := SHData.ART + "ui/"
	boss_hud = Control.new()
	boss_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud.visible = false
	boss_hud.modulate.a = 0.0
	root.add_child(boss_hud)

	var name_label := _label("Guardián de la Cascada", 18, Color("2b1f16"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_outline_color", Color("f4ecdc"))
	name_label.add_theme_constant_override("outline_size", 1)
	name_label.position = Vector2(420, 108)
	name_label.custom_minimum_size = Vector2(440, 28)
	boss_hud.add_child(name_label)

	var frame := TextureRect.new()
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.texture = SHData.tex(ui + "marco_barra_jefe.png")
	frame.position = Vector2(410, 138)
	frame.set_size(Vector2(460, 61))
	frame.custom_minimum_size = Vector2(460, 61)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud.add_child(frame)

	boss_hp_trail = TextureRect.new()
	boss_hp_trail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boss_hp_trail.stretch_mode = TextureRect.STRETCH_SCALE
	boss_hp_trail.texture = SHData.tex(ui + "barra_jefe_fase1_roja.png")
	boss_hp_trail.position = Vector2(436, 154)
	boss_hp_trail.set_size(Vector2(408, 28))
	boss_hp_trail.modulate = Color(1.0, 0.86, 0.65, 0.85)
	boss_hp_trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud.add_child(boss_hp_trail)

	boss_hp_bar = TextureRect.new()
	boss_hp_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boss_hp_bar.stretch_mode = TextureRect.STRETCH_SCALE
	boss_hp_bar.texture = SHData.tex(ui + "barra_jefe_fase1_roja.png")
	boss_hp_bar.position = Vector2(436, 154)
	boss_hp_bar.set_size(Vector2(408, 28))
	boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud.add_child(boss_hp_bar)

	boss_hud_emblem = TextureRect.new()
	boss_hud_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boss_hud_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	boss_hud_emblem.texture = SHData.tex(ui + "emblema_rombo_fase.png")
	boss_hud_emblem.position = Vector2(625, 150)
	boss_hud_emblem.set_size(Vector2(50, 34))
	boss_hud_emblem.custom_minimum_size = Vector2(50, 34)
	boss_hud_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud.add_child(boss_hud_emblem)


func _build_equipment(root: Control) -> void:
	equipment_overlay = Control.new()
	equipment_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	equipment_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	equipment_overlay.visible = false
	root.add_child(equipment_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.05, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	equipment_overlay.add_child(dim)
	var panel := _panel()
	panel.custom_minimum_size = Vector2(720, 500)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-360, -250)
	equipment_overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	column.add_child(_label("ARMAS Y EQUIPO  ·  el combate sigue activo", 25, Color("4b382d")))
	# Eight real weapon sprites no longer fit in a fixed panel: scroll the list
	# while the combat simulation keeps running behind the overlay.
	var scroller := ScrollContainer.new()
	scroller.custom_minimum_size = Vector2(680, 380)
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroller)
	equipment_list = VBoxContainer.new()
	equipment_list.add_theme_constant_override("separation", 8)
	equipment_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.add_child(equipment_list)
	var close := _button("CERRAR (I)", 220)
	close.pressed.connect(func() -> void: equipment_overlay.visible = false)
	column.add_child(close)


# -----------------------------------------------------------------------------
# Run lifecycle
# -----------------------------------------------------------------------------

func _show_title() -> void:
	gameplay_active = false
	_clear_actors()
	title_layer.visible = true
	hud_layer.visible = false
	var title_terrain := SHData.tex(SHData.ZONES[0].backdrop)
	if backdrop_sprite != null:
		backdrop_sprite.texture = title_terrain
		backdrop_sprite.flip_h = false
		backdrop_sprite.scale = Vector2.ONE * (720.0 / float(title_terrain.get_height()))
		backdrop_sprite.position = Vector2(640.0, 360.0)
	backdrop_tint.color = Color(0.07, 0.09, 0.07, 0.55)
	if fade_rect != null:
		fade_rect.modulate.a = 0.0
	if region_card != null:
		region_card.visible = false
		region_card_timer = 0.0
	attack_busy = false
	brasa_actual = 0.0
	brasa_lock_timer = 0.0
	_reset_player_action_state()


## Reinicia buffers, salto, filo de brasa, especial y habilidades en curso.
## No toca cooldowns ni vida: solo el estado transitorio de acciones de Haniko.
func _reset_player_action_state() -> void:
	_cancel_special()
	jump_buffer = 0.0
	attack_buffer = 0.0
	dash_buffer = 0.0
	hang_timer = 0.0
	air_slash_used = false
	air_dive_used = false
	air_dive_active = false
	air_dive_trail_timer = 0.0
	takeoff_anim_timer = 0.0
	land_timer = 0.0
	attack_recovery_timer = 0.0
	attack_cancelable = false
	ember_edge_timer = 0.0
	ember_edge_fx_timer = 0.0
	hitstop_timer = 0.0
	weapon_skill_active = false
	weapon_skill_serial += 1
	weapon_skill_elapsed = 0.0
	weapon_skill_cancel_at = 0.0
	_dodge_feedback_token = ""
	_dodge_feedback_ms = -10000
	_evade_tokens.clear()
	_evade_ms.clear()
	if player != null and is_instance_valid(player):
		player.key_pose_name = ""


func start_hunt() -> void:
	_clear_actors()
	kills = 0
	boss_spawned = false
	zone = 0
	spawn_timer = 1.0
	attack_cd = 0.0
	innate_cd = 0.0
	weapon_cd = 0.0
	dash_cd = 0.0
	dash_time = 0.0
	attack_busy = false
	combo_stage = 0
	combo_reset = 0.0
	region_card_timer = 0.0
	brasa_actual = 0.0
	brasa_lock_timer = 0.0
	_reset_player_action_state()
	if region_card != null:
		region_card.visible = false
	title_layer.visible = false
	hud_layer.visible = true
	gameplay_active = true
	_set_zone(0, false)
	_create_player()
	_populate_zone()
	_show_banner("El viento recuerda tu nombre. Devuélvele su voz.", 3.2)
	_refresh_hud()


func _clear_enemies() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	boss = null
	boss_alive = false


func _clear_actors() -> void:
	_clear_progression_actors()
	_clear_enemies()
	# Los nodos de la especial cuelgan de Haniko: se sueltan antes de liberarla.
	_cancel_special()
	special_circulo = null
	special_lineas_back = null
	special_lineas_front = null
	special_particles = null
	if is_instance_valid(player):
		player.queue_free()
	player = null
	for child: Node in projectile_layer.get_children():
		child.queue_free()
	for child: Node in fx_layer.get_children():
		child.queue_free()
	# El Guardián caído sigue en pantalla durante su purificación aunque ya no
	# esté en `enemies`: se libera igualmente al cambiar de zona o reiniciar.
	for child: Node in actor_layer.get_children():
		if child is SHBoss and is_instance_valid(child):
			child.queue_free()


func _create_player() -> void:
	var char_id := SHState.current_character()
	var def: Dictionary = SHData.CHARACTERS[char_id]
	var bonuses: Dictionary = SHState.equipment_bonuses()
	player = SHActor.new()
	actor_layer.add_child(player)
	player.configure(
		self, "player", char_id, str(def.name), SHData.tex(str(def.texture)),
		(build.max_hp(float(def.hp)) if build != null else float(def.hp)) + float(bonuses.hp),
		float(def.speed) * float(bonuses.speed) * (build.move_speed_mult() if build != null else 1.0),
		0.0, 0.42, def.color
	)
	if not player.anim_event.is_connected(_on_actor_anim_event):
		player.anim_event.connect(_on_actor_anim_event)
	slash_sprite = _make_vfx_sprite(
		player.visual_pivot, CanvasItemMaterial.BLEND_MODE_MIX, 20, 0.26
	)
	slash_sprite.position = Vector2(54.0, -70.0)
	spin_sprite = _make_vfx_sprite(
		player.visual_pivot, CanvasItemMaterial.BLEND_MODE_ADD, 20, 0.30
	)
	spin_sprite.position = Vector2(0.0, -70.0)
	dash_trail_sprite = _make_vfx_sprite(
		player.visual_pivot, CanvasItemMaterial.BLEND_MODE_MIX, -1, 0.34
	)
	dash_trail_sprite.position = Vector2(-40.0, -64.0)
	_apply_weapon_visuals()
	_build_special_nodes()
	player.path_locked = false
	player.lane_enabled = true
	player.lane_rect = zone_walk_rect
	player.lane_rects = zone_walk_rects.duplicate()
	player.position = _spawn_for_entry(SHData.ZONES[zone], "west")
	camera.position = player.position
	camera.reset_smoothing()


func _apply_weapon_visuals() -> void:
	if player == null or not is_instance_valid(player):
		return
	var char_id := SHState.current_character()
	var def: Dictionary = SHData.CHARACTERS[char_id]
	var weapon_id := SHState.current_weapon()
	if not SHData.WEAPONS.has(weapon_id):
		weapon_id = WEAPON_IDS[0]
	var weapon: Dictionary = SHData.WEAPONS[weapon_id]
	if build != null:
		build.set_weapon(weapon_id)
	# Fase 2: recursos data-driven del arma y de su clase (11 clases LoM).
	current_weapon_data = SHWeaponData.for_id(weapon_id)
	weapon_class_data = SHWeaponData.for_class(current_weapon_data.weapon_class)
	if char_id == "haniko":
		# Haniko uses the new pixel-art sheet system: one idle/walk/run/attack
		# strip per direction and a separate in-hand weapon on WeaponPivot.
		# El sprite del arma se resuelve desde WeaponData.sprite_texture si existe.
		var idle := SHData.haniko_idle_frame()
		player.set_character_visual(idle, 0.42, def.color)
		player.set_pose_textures({})
		player.set_directional_walk({})
		player.set_sheet_anims(true)
		player.weapon_data = current_weapon_data
		player.combo_fps_mult = weapon_class_data.combo_fps_mult if weapon_class_data != null else 1.0
		var sprite_tex: Texture2D = current_weapon_data.sprite_texture
		if sprite_tex == null:
			sprite_tex = SHData.tex(str(weapon.get("texture", "")))
		player.setup_weapon(
			sprite_tex,
			SHHanikoAnim.GRIPS.get(weapon_id, Vector2.ZERO),
			weapon.get("attack_angles", [])
		)
		player.special_pose_texture = SHData.tex(SHBrasaData.POSE_CARGA)
		player.special_pose_cell = SHBrasaData.POSE_CELL
		player.special_pose_ground = SHBrasaData.POSE_GROUND
		player.weapon_rest_angles = WEAPON_REST_ANGLES
	else:
		# Ixchel and Brom keep their original painted portrait-only artwork;
		# they have no WeaponPivot anchors, so no floating weapon is drawn.
		player.set_sheet_anims(false)
		player.set_character_visual(SHData.tex(str(def.texture)), 0.42, def.color)
		player.set_pose_textures({})
		player.set_directional_walk({})
		player.setup_weapon(null, Vector2.ZERO, [])
	_refresh_hud()


func _place_actor_on_path(actor: SHActor, path_index: int, distance: float) -> void:
	if path_index < 0 or path_index >= paths.size():
		return
	var path: SHPath = paths[path_index]
	actor.path_locked = true
	actor.path_id = path_index
	actor.path_distance = clampf(distance, 0.0, path.length)
	actor.path_speed = 0.0
	actor.position = path.sample(actor.path_distance)


func _rebuild_player() -> void:
	if player == null:
		_create_player()
		return
	var ratio := clampf(player.hp / player.max_hp, 0.0, 1.0)
	var old_position := player.position
	player.queue_free()
	_create_player()
	player.hp = player.max_hp * ratio
	player.position = old_position


# -----------------------------------------------------------------------------
# Frame update
# -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not gameplay_active or player == null or not is_instance_valid(player):
		return
	# Micro-hitstop: congela la simulación unos fotogramas sin pausar el árbol
	# (el combate y los menús siguen vivos; solo se congela el instante del golpe).
	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - delta)
		# No se pierde una pulsación hecha durante el micro-hitstop.
		if Input.is_action_just_pressed("salto"):
			jump_buffer = JUMP_BUFFER
		if Input.is_action_just_pressed("sh_attack"):
			attack_buffer = ATTACK_BUFFER
		if Input.is_action_just_pressed("sh_dash"):
			dash_buffer = DASH_BUFFER
		if Input.is_action_just_pressed("sh_especial"):
			especial_buffer = 0.15
		_refresh_hud()
		return
	# Fase 5: coyote time — ventana de gracia tras dejar el suelo.
	if player.en_el_aire:
		coyote_timer = maxf(0.0, coyote_timer - delta)
	else:
		coyote_timer = COYOTE_TIME
	attack_cd = maxf(0.0, attack_cd - delta)
	innate_cd = maxf(0.0, innate_cd - delta)
	weapon_cd = maxf(0.0, weapon_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	brasa_lock_timer = maxf(0.0, brasa_lock_timer - delta)
	if combo_reset > 0.0:
		combo_reset = maxf(0.0, combo_reset - delta)
		if combo_reset <= 0.0:
			combo_stage = 0
	if ember_edge_timer > 0.0:
		ember_edge_timer = maxf(0.0, ember_edge_timer - delta)
		ember_edge_fx_timer -= delta
		if ember_edge_fx_timer <= 0.0:
			ember_edge_fx_timer = 0.08
			var blade := player.position + Vector2(player.facing * 26.0, -player.z_height - 44.0)
			_spawn_fx(blade + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-6.0, 6.0)), "ember", Color("f2a24c"), 0.32, 8.0, 20.0, rng.randf_range(-0.4, 0.4))
	if attack_recovery_timer > 0.0:
		attack_recovery_timer = maxf(0.0, attack_recovery_timer - delta)
		if attack_recovery_timer <= 0.0 and attack_busy and player.attack_impact_fired:
			attack_cancelable = true
	if land_timer > 0.0:
		land_timer = maxf(0.0, land_timer - delta)
		if land_timer <= 0.0 and not player.en_el_aire and player.air_anim_frame == 3:
			player.air_anim_frame = -1
	if slash_timer > 0.0:
		slash_timer = maxf(0.0, slash_timer - delta)
		if slash_timer <= 0.0 and slash_sprite != null:
			slash_sprite.visible = false
	if dash_trail_timer > 0.0:
		dash_trail_timer = maxf(0.0, dash_trail_timer - delta)
		if dash_trail_timer <= 0.0 and dash_trail_sprite != null:
			dash_trail_sprite.visible = false
	if banner_timer > 0.0:
		banner_timer -= delta
		if banner_timer <= 0.0:
			banner.visible = false
	if region_card_timer > 0.0:
		region_card_timer -= delta
		if region_card_timer < 0.7:
			region_card.modulate.a = clampf(region_card_timer / 0.7, 0.0, 1.0)
		if region_card_timer <= 0.0:
			region_card.visible = false

	# La especial avanza siempre en tiempo real de juego (nunca pausa el árbol).
	_update_special(delta)
	_handle_input(delta)
	_update_jump_physics(delta)
	_update_camera(delta)
	_update_spawning(delta)
	_update_reward_chest(delta)
	_check_portals()
	_refresh_hud()


func _handle_input(delta: float) -> void:
	# --- Buffers y temporizadores de acción --------------------------------
	if weapon_skill_active:
		weapon_skill_elapsed += delta

	var salto_pressed := Input.is_action_just_pressed("salto")
	var ataque_pressed := Input.is_action_just_pressed("sh_attack")
	var dash_pressed := Input.is_action_just_pressed("sh_dash")
	var innate_pressed := Input.is_action_just_pressed("sh_innate")
	var weapon_pressed := Input.is_action_just_pressed("sh_weapon")
	var especial_pressed := Input.is_action_just_pressed("sh_especial") or especial_buffer > 0.0
	# Fase 3: Guardia de Raíz (F mantenido) y Agacharse (S mantenido).
	guard_active = Input.is_action_pressed("sh_guard") and dash_time <= 0.0
	var crouch_active := Input.is_action_pressed("sh_crouch") and guard_active
	if ability_machine != null:
		if guard_active:
			ability_machine.set_state("guard")
		elif crouch_active:
			ability_machine.set_state("crouch")
		elif ability_machine.current_state in ["guard", "crouch"]:
			ability_machine.set_state("idle")
	if crouch_active and player != null:
		player.play_pose("guard", 0.12)
	if salto_pressed:
		jump_buffer = JUMP_BUFFER
	if ataque_pressed:
		attack_buffer = ATTACK_BUFFER
	if dash_pressed:
		dash_buffer = DASH_BUFFER

	# --- Especial "Lluvia de Brasas" (U con la barra Brasa llena) -----------
	if especial_pressed and _can_start_special():
		especial_buffer = 0.0
		_cancel_for_new_action()
		_start_special()
	if special_active:
		# Haniko queda clavada en el suelo (vel = 0), invulnerable e inmune a
		# knockback; solo se permite abrir el panel de equipo.
		player.motion = Vector2.ZERO
		player.moving = false
		player.running = false
		if Input.is_action_just_pressed("sh_equipment"):
			_toggle_equipment()
		jump_buffer = maxf(0.0, jump_buffer - delta)
		attack_buffer = maxf(0.0, attack_buffer - delta)
		dash_buffer = maxf(0.0, dash_buffer - delta)
		especial_buffer = 0.0
		return

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	# Normal movement is a walk. Running is opt-in while Shift is held.
	var in_air := player.en_el_aire
	var running := Input.is_action_pressed("sh_run") and direction.length_squared() > 0.0 and dash_time <= 0.0
	var actor_speed := player.speed * (1.0 if running else 0.58)
	if in_air:
		# Control aéreo parcial: ~0.75x de la velocidad normal.
		actor_speed *= AIRE_CONTROL
		if air_dive_active:
			actor_speed *= 0.30
	if dash_time > 0.0:
		dash_time -= delta
		direction = dash_direction
		actor_speed *= 3.2
	player.running = running
	if direction.length_squared() > 0.001:
		var dir := direction.normalized()
		# Fase 1: eje Y más lento (perspectiva inclinada) + velocity del CharacterBody2D.
		var move := Vector2(dir.x, dir.y * player.y_perspective_factor) * actor_speed * delta
		player.position += move
		player.velocity = move / maxf(delta, 0.0001)
		player.motion = dir * actor_speed
		player.moving = true
		if absf(direction.x) > 0.12:
			player.flip_to(direction.x)
	else:
		player.velocity = Vector2.ZERO
		player.motion = Vector2.ZERO
		player.moving = false
	player.position = _clamp_point_to_lane(player.position)
	_update_footsteps(delta, running)

	if in_air:
		# Inclinación leve según la dirección de movimiento aéreo.
		var lean_k := 0.00035 if air_dive_active else 0.00045
		var lean_max := 0.10 if air_dive_active else 0.16
		player.visual_lean_target = clampf(player.motion.x * lean_k, -lean_max, lean_max)
		# --- Ataque aéreo / Picada de Brasa --------------------------------
		if weapon_pressed and not air_dive_active and not air_dive_used and (not attack_busy or attack_cancelable):
			if attack_busy:
				_cancel_attack_recovery()
			attack_buffer = 0.0
			_start_ember_dive()
		elif attack_buffer > 0.0:
			_try_air_action()
	else:
		# --- Acciones de suelo: salto > esquiva > ataque > habilidad -------
		var can_act := dash_time <= 0.0 and (not attack_busy or attack_cancelable) and (not weapon_skill_active or _weapon_skill_cancelable())
		if can_act and jump_buffer > 0.0:
			jump_buffer = 0.0
			_cancel_for_new_action()
			# Fase 3: Salto + Agacharse = Salto Alto (combinación de movimiento).
			var high_jump := false
			if Input.is_action_pressed("sh_crouch"):
				var salto_alto := SHAbilityData.for_id("salto_alto")
				if salto_alto != null:
					high_jump = true
					if ability_machine != null:
						ability_machine.set_state(salto_alto.state_id)
						ability_machine.ability_triggered.emit(salto_alto.id, salto_alto.display_name)
			_start_jump(direction, high_jump, true)
		elif can_act and dash_buffer > 0.0 and dash_cd <= 0.0:
			dash_buffer = 0.0
			_cancel_for_new_action()
			_dash(direction)
		elif can_act and attack_buffer > 0.0:
			attack_buffer = 0.0
			_cancel_for_new_action()
			_basic_attack(Input.is_action_pressed("sh_heavy"))
		if innate_pressed and innate_cd <= 0.0 and dash_time <= 0.0 and (not attack_busy or attack_cancelable) and (not weapon_skill_active or _weapon_skill_cancelable()):
			_cancel_for_new_action()
			_use_innate()
		if weapon_pressed and weapon_cd <= 0.0 and (not attack_busy or attack_cancelable) and (not weapon_skill_active or _weapon_skill_cancelable()):
			_cancel_for_new_action()
			_use_weapon_skill()
	if Input.is_action_just_pressed("sh_equipment"):
		_toggle_equipment()
	if Input.is_action_just_pressed("sh_stats"):
		_toggle_stats()
	# Cofre manual (auto_open=false): J / Espacio / Enter cerca del cofre listo.
	if reward_chest != null and is_instance_valid(reward_chest) and not reward_chest.auto_open:
		if (ataque_pressed or salto_pressed or Input.is_physical_key_pressed(KEY_ENTER)) \
				and reward_chest.try_interact(player.position):
			attack_buffer = 0.0
			jump_buffer = 0.0
	# Los buffers se descuentan al final: así un input pulsado justo antes de
	# aterrizar sigue vivo el fotograma en que Haniko toca el suelo.
	jump_buffer = maxf(0.0, jump_buffer - delta)
	attack_buffer = maxf(0.0, attack_buffer - delta)
	dash_buffer = maxf(0.0, dash_buffer - delta)
	especial_buffer = maxf(0.0, especial_buffer - delta)


# -----------------------------------------------------------------------------
# Brasa y especial "Lluvia de Brasas" (tecla U)
# -----------------------------------------------------------------------------

func _add_brasa(amount: float) -> void:
	if amount <= 0.0:
		return
	# Bloqueada durante la especial y 0.8 s después de terminar.
	if special_active or brasa_lock_timer > 0.0:
		return
	var gained := amount * (build.special_power() if build != null else 1.0)
	brasa_actual = clampf(brasa_actual + gained, 0.0, BRASA_MAX)


func _can_start_special() -> bool:
	if player == null or not is_instance_valid(player) or special_active:
		return false
	if brasa_actual < BRASA_MAX - 0.001 or brasa_lock_timer > 0.0:
		return false
	if player.en_el_aire or dash_time > 0.0:
		return false
	if attack_busy and not attack_cancelable:
		return false
	if weapon_skill_active and not _weapon_skill_cancelable():
		return false
	return true


## Evasión real de un ataque enemigo: esquiva con Ctrl o salto por altura.
## Deduplica por ataque para que una misma onda no dé Brasa dos veces.
func _on_attack_evaded(kind: String, attack_id: String) -> void:
	if special_active or brasa_lock_timer > 0.0:
		return
	var now := Time.get_ticks_msec()
	if not attack_id.is_empty():
		var key := kind + ":" + attack_id
		if _evade_tokens.has(key):
			return
		if _evade_tokens.size() > 64:
			_evade_tokens.clear()
		_evade_tokens[key] = true
	else:
		if now - int(_evade_ms.get(kind, -10000)) < 350:
			return
		_evade_ms[kind] = now
	_add_brasa(BRASA_ESQUIVA)


func _start_special() -> void:
	if player == null or not is_instance_valid(player):
		return
	special_serial += 1
	special_active = true
	special_elapsed = 0.0
	special_estallido_done = false
	special_remate_done = false
	special_recup_done = false
	special_fan_hit_done = false
	special_rapidos_done = [false, false, false]
	special_vibration_x = 0.0
	special_facing = 1.0 if player.facing >= 0.0 else -1.0
	special_impact_origin = _clamp_point_to_lane(player.position + Vector2(special_facing * ESPECIAL_IMPACTO_X, 0.0))
	brasa_actual = 0.0
	# Pose de carga: misma línea de botas que el idle, sin arma en las manos.
	player.special_pose_active = true
	player.special_pose_texture = SHData.tex(SHBrasaData.POSE_CARGA)
	player.special_pose_cell = SHBrasaData.POSE_CELL
	player.special_pose_ground = SHBrasaData.POSE_GROUND
	player.special_pose_modulate = Color.WHITE
	player.key_pose_name = ""
	player.visual_squash = Vector2(1.08, 0.90)
	player.visual_lean = 0.0
	player.visual_lean_target = 0.0
	player.visual_pivot.position.x = 0.0
	player.motion = Vector2.ZERO
	player.moving = false
	player.knockback = Vector2.ZERO
	player.invuln = maxf(player.invuln, 0.2)
	# Nodos de la estructura de carga.
	if special_circulo != null:
		special_circulo.visible = true
		special_circulo.position = Vector2(0.0, 12.0)
		special_circulo.rotation = 0.0
		special_circulo.scale = Vector2.ONE * ESPECIAL_CIRCULO_ESCALA * 0.35
		special_circulo.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if special_lineas_back != null:
		special_lineas_back.visible = true
		special_lineas_back.position = Vector2(-4.0, -64.0)
		special_lineas_back.scale = Vector2.ONE * ESPECIAL_LINEAS_ESCALA * 1.12
		special_lineas_back.modulate = Color(1.0, 1.0, 1.0, 0.85)
	if special_lineas_front != null:
		special_lineas_front.visible = true
		special_lineas_front.position = Vector2(4.0, -52.0)
		special_lineas_front.scale = Vector2.ONE * ESPECIAL_LINEAS_ESCALA * 0.88
		special_lineas_front.flip_h = true
		special_lineas_front.modulate = Color(1.0, 1.0, 1.0, 0.72)
	if special_particles != null:
		special_particles.emitting = true
		# Las brasas siguen subiendo aunque el árbol esté congelado.
		special_particles.process_mode = Node.PROCESS_MODE_ALWAYS
	_set_special_vignette(0.0)
	_show_banner("Lluvia de Brasas", 0.9)
	# Pausa total: se congela TODO el combate (jefe, bestias, proyectiles,
	# telegraphs, VFX, cámara, HUD). Solo el reloj de la especial sigue vivo.
	if is_inside_tree() and not get_tree().paused:
		get_tree().paused = true
		_special_paused_tree = true
	if camera != null:
		camera.offset = Vector2.ZERO
	_special_apply_pose()


## Pinta la pose de carga directamente en el sprite (el actor está congelado).
func _special_apply_pose() -> void:
	if player == null or not is_instance_valid(player) or player.sprite == null:
		return
	var tex: Texture2D = player.special_pose_texture
	if tex != null and player.sprite.texture != tex:
		player.sprite.texture = tex
	var cell_h := player.special_pose_cell.y
	player.sprite.position.y = 24.0 - (player.special_pose_ground - cell_h * 0.5) * player.sprite_scale
	player.sprite.scale = Vector2.ONE * player.sprite_scale
	player.sprite.rotation = 0.0
	player.sprite.modulate = player.special_pose_modulate
	if player.visual_pivot != null:
		player.visual_pivot.position = Vector2(special_vibration_x, -player.z_height)
		var flip := 1.0 if player.facing >= 0.0 else -1.0
		player.visual_pivot.scale = Vector2(flip * player.visual_squash.x, player.visual_squash.y)
		player.visual_pivot.rotation = player.visual_lean
	if player.weapon_sprite != null:
		player.weapon_sprite.visible = false


## Restaura la tira animada y el cuchillo sin esperar a que el actor se
## descongele (el árbol sigue pausado durante la recuperación).
func _restore_player_pose_visual() -> void:
	if player == null or not is_instance_valid(player):
		return
	player.special_pose_active = false
	player.special_pose_modulate = Color.WHITE
	player.visual_squash = Vector2.ONE
	player.visual_lean = 0.0
	player.visual_lean_target = 0.0
	special_vibration_x = 0.0
	if player.visual_pivot != null:
		player.visual_pivot.position = Vector2(0.0, -player.z_height)
		player.visual_pivot.rotation = 0.0
		var flip := 1.0 if player.facing >= 0.0 else -1.0
		player.visual_pivot.scale = Vector2(flip, 1.0)
	player.current_anim = "idle_side"
	player.anim_frame = 0
	player.anim_clock = 0.0
	player.forced_frame = -1
	player.air_anim_frame = -1
	player.key_pose_name = ""
	# La pose de carga se restaura para la próxima activación de la especial.
	var carga := SHKeyPoseData.POSES.get("haniko_lanzamiento_especial", {}) as Dictionary
	if not carga.is_empty():
		player.special_pose_texture = SHData.tex(SHBrasaData.POSE_CARGA)
		player.special_pose_cell = SHBrasaData.POSE_CELL
		player.special_pose_ground = SHBrasaData.POSE_GROUND
	player._apply_pose_texture()


func _resume_tree_after_special() -> void:
	if _special_paused_tree and is_inside_tree() and get_tree().paused:
		get_tree().paused = false
	_special_paused_tree = false
	if camera != null:
		camera.offset = Vector2.ZERO


func _set_special_vignette(k: float) -> void:
	special_vignette_alpha = clampf(k, 0.0, 1.0)
	if special_vignette != null:
		special_vignette.visible = special_vignette_alpha > 0.001
	if special_dim != null:
		special_dim.color = Color(0.10, 0.035, 0.015, 0.28 * special_vignette_alpha)
	if special_vignette_rect != null:
		special_vignette_rect.modulate = Color(1.0, 1.0, 1.0, 0.62 * special_vignette_alpha)


## Avanza la línea de tiempo de 1.30 s. El árbol está PAUSADO durante toda la
## ejecución: el jefe no actúa, los telegraphs no avanzan y la pantalla queda
## congelada salvo la cinemática de la especial (alimentada por EspecialClock).
func _update_special(delta: float) -> void:
	if not special_active or player == null or not is_instance_valid(player):
		return
	special_elapsed += delta
	var t := special_elapsed
	# Invulnerable e inmune a knockback durante toda la especial (i-frames
	# activos hasta 1.30 s; al terminar queda un residuo breve).
	player.invuln = maxf(player.invuln, 0.12)
	player.knockback = Vector2.ZERO

	if t < ESPECIAL_CARGA_FIN:
		_special_charge_visuals(t)
	elif not special_estallido_done:
		special_estallido_done = true
		_special_start_estallido()
		_special_charge_visuals(t)

	# Tajo del abanico: golpe rápido inicial en el área frontal.
	if t >= ESPECIAL_FAN_HIT_T and not special_fan_hit_done:
		special_fan_hit_done = true
		_special_golpe_abanico()

	# Los meteoros tocan el suelo: explosión de impacto por cada uno.
	for i: int in ESPECIAL_IMPACTOS_METEORO.size():
		if t >= float(ESPECIAL_IMPACTOS_METEORO[i]) and not bool(special_rapidos_done[i]):
			special_rapidos_done[i] = true
			_special_impacto_meteoro(i)

	if t >= ESPECIAL_REMATE_T and not special_remate_done:
		special_remate_done = true
		_special_remate()

	if t >= ESPECIAL_RECUP_INICIO:
		if not special_recup_done:
			special_recup_done = true
			_special_begin_recovery()
		var rk := clampf((t - ESPECIAL_RECUP_INICIO) / maxf(0.001, ESPECIAL_DURACION - ESPECIAL_RECUP_INICIO), 0.0, 1.0)
		_special_recovery_visuals(rk)

	if t >= ESPECIAL_DURACION:
		_finish_special()


func _special_charge_visuals(t: float) -> void:
	var charge_k := clampf(t / ESPECIAL_CARGA_FIN, 0.0, 1.0)
	var pico_k := clampf((t - ESPECIAL_PICO_INICIO) / maxf(0.001, ESPECIAL_CARGA_FIN - ESPECIAL_PICO_INICIO), 0.0, 1.0)
	# CirculoBrasa: crece de 0.35 a 1.0, rota y pulsa suave; alpha 0 -> 0.95.
	if special_circulo != null:
		var eased := 1.0 - pow(1.0 - charge_k, 2.2)
		var grow := lerpf(0.35, 1.0, eased)
		var pulse := 1.0 + 0.025 * sin(t * 17.0)
		special_circulo.visible = true
		special_circulo.rotation = t * 0.42
		special_circulo.scale = Vector2.ONE * ESPECIAL_CIRCULO_ESCALA * grow * pulse
		var circle_alpha := clampf(t / 0.16, 0.0, 1.0) * 0.95
		if t >= ESPECIAL_CARGA_FIN:
			circle_alpha = 0.95 * (0.90 + 0.10 * sin(t * 22.0))
		special_circulo.modulate = Color(1.0, 1.0, 1.0, circle_alpha)
	# Líneas de carga: suben en loop desfasado y se comprimen/destellan en el pico.
	if special_lineas_back != null and special_lineas_front != null:
		if t >= ESPECIAL_CARGA_FIN:
			special_lineas_back.visible = false
			special_lineas_front.visible = false
		else:
			var squeeze := 1.0 - 0.28 * pico_k
			var bright := 1.0 + 0.10 * sin(t * 22.0)
			var flash_r := lerpf(1.0, 1.45, pico_k)
			var flash_g := lerpf(1.0, 1.35, pico_k)
			var fb := fposmod(t / 0.46, 1.0)
			special_lineas_back.visible = true
			special_lineas_back.position = Vector2(-4.0, -42.0 - 45.0 * fb)
			special_lineas_back.scale = Vector2(
				ESPECIAL_LINEAS_ESCALA * 1.12 * squeeze, ESPECIAL_LINEAS_ESCALA * 1.12
			)
			special_lineas_back.modulate = Color(
				flash_r * bright, flash_g * bright, lerpf(1.0, 1.0, pico_k),
				0.88 * (0.50 + 0.50 * sin(fb * PI))
			)
			var ff := fposmod(t / 0.38 + 0.35, 1.0)
			special_lineas_front.visible = true
			special_lineas_front.position = Vector2(4.0, -17.0 - 70.0 * ff)
			special_lineas_front.scale = Vector2(
				ESPECIAL_LINEAS_ESCALA * 0.88 * squeeze, ESPECIAL_LINEAS_ESCALA * 0.88
			)
			special_lineas_front.modulate = Color(
				flash_r * bright, flash_g * bright, 1.0,
				0.72 * (0.50 + 0.50 * sin(ff * PI))
			)
	# Pose de carga: escala (1.08, 0.90) -> (1.03, 0.96), modulate cálido y
	# vibración ±1.5 px. Al liberar, la estocada en tierra queda limpia (sin
	# squash ni vibración de carga).
	if t < ESPECIAL_CARGA_FIN:
		var warm_k := clampf(t / 0.28, 0.0, 1.0)
		player.visual_squash = Vector2(lerpf(1.08, 1.03, charge_k), lerpf(0.90, 0.96, charge_k))
		player.visual_lean = 0.0
		player.special_pose_modulate = Color(
			lerpf(1.0, 1.18, warm_k) + 0.10 * pico_k,
			lerpf(1.0, 1.08, warm_k) + 0.08 * pico_k,
			lerpf(1.0, 0.88, warm_k)
		)
		special_vibration_x = sin(t * 58.0) * 1.5
	else:
		player.visual_squash = Vector2.ONE
		player.visual_lean = 0.0
		player.special_pose_modulate = Color.WHITE
		special_vibration_x = 0.0
	# Viñeta cálida: entra en 0.16 s y se mantiene durante el estallido.
	_set_special_vignette(clampf(t / 0.16, 0.0, 1.0))
	# El actor está congelado: pintamos su pose directamente cada fotograma.
	_special_apply_pose()


func _special_tween() -> Tween:
	if special_relay != null and is_instance_valid(special_relay):
		return special_relay.create_tween()
	return create_tween()


func _special_start_estallido() -> void:
	if special_lineas_back != null:
		special_lineas_back.visible = false
	if special_lineas_front != null:
		special_lineas_front.visible = false
	special_vibration_x = 0.0
	if player.visual_pivot != null:
		player.visual_pivot.position.x = 0.0
	# Fase de liberación: sustituye la pose de carga por la estocada en tierra,
	# calibrada a la misma línea de botas (el cuchillo sigue oculto: el especial
	# es un ataque de onda/brasas y respeta el diseño actual).
	var lanz := SHKeyPoseData.POSES.get("haniko_lanzamiento_especial", {}) as Dictionary
	if not lanz.is_empty() and player != null and is_instance_valid(player):
		player.special_pose_texture = SHData.tex(str(lanz.get("texture", "")))
		player.special_pose_cell = lanz.get("cell", SHBrasaData.POSE_CELL) as Vector2
		player.special_pose_ground = float(lanz.get("ground", SHBrasaData.POSE_GROUND))
		player.special_pose_modulate = Color.WHITE
		player.visual_squash = Vector2.ONE
		player.visual_lean = 0.0
		_special_apply_pose()
	var facing := special_facing
	# 1) Abanico de fuego al frente: avanza ~110 px en 0.26 s (MIX: conserva
	#    las motas de ceniza oscura).
	var abanico_tex := SHData.tex(str(SHBrasaData.VFX["vfx_abanico_fuego"]["texture"]))
	if abanico_tex != null:
		var fan := Sprite2D.new()
		fan.name = "VfxAbanicoFuego"
		fan.texture = abanico_tex
		fan.position = player.position + Vector2(facing * 24.0, -56.0)
		fan.flip_h = facing < 0.0
		fan.scale = Vector2.ONE * ESPECIAL_ABANICO_ESCALA * 0.66
		fan.z_index = 15
		fan.process_mode = Node.PROCESS_MODE_ALWAYS
		fx_layer.add_child(fan)
		var start_pos := fan.position
		var tw := _special_tween().set_parallel(true)
		tw.tween_property(fan, "position", start_pos + Vector2(facing * 110.0, -6.0), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(fan, "scale", Vector2.ONE * ESPECIAL_ABANICO_ESCALA * 1.30, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(fan, "modulate:a", 0.0, 0.20).set_delay(0.20)
		tw.chain().tween_callback(fan.queue_free)
	# 2) Lluvia de brasas: cae en diagonal (-60,-240) -> (+140,0) en 0.33 s.
	var lluvia_tex := SHData.tex(str(SHBrasaData.VFX["vfx_lluvia_brasas"]["texture"]))
	if lluvia_tex != null:
		var rain := Sprite2D.new()
		rain.name = "VfxLluviaBrasas"
		rain.texture = lluvia_tex
		rain.position = special_impact_origin + Vector2(facing * -60.0, -240.0)
		rain.flip_h = facing < 0.0
		rain.scale = Vector2.ONE * ESPECIAL_LLUVIA_ESCALA * 0.88
		rain.modulate = Color(1.0, 1.0, 1.0, 0.0)
		rain.z_index = 16
		rain.process_mode = Node.PROCESS_MODE_ALWAYS
		rain.material = _add_material()
		fx_layer.add_child(rain)
		var rain_end := special_impact_origin + Vector2(facing * 140.0, 0.0)
		var tw := _special_tween().set_parallel(true)
		tw.tween_property(rain, "position", rain_end, 0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(rain, "scale", Vector2.ONE * ESPECIAL_LLUVIA_ESCALA * 1.08, 0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(rain, "modulate:a", 0.95, 0.06)
		tw.tween_property(rain, "modulate:a", 0.0, 0.10).set_delay(0.24)
		tw.chain().tween_callback(rain.queue_free)
	# 3) Meteoros individuales: tres brasas grandes caen hacia los puntos de
	#    impacto; cada una explota al tocar el suelo (_special_impacto_meteoro).
	var offsets := [Vector2(-62.0, 8.0), Vector2(46.0, -6.0), Vector2(-8.0, 14.0)]
	for i: int in 3:
		var target := _clamp_point_to_lane(special_impact_origin + Vector2(facing * (offsets[i] as Vector2).x, (offsets[i] as Vector2).y))
		var meteor := Sprite2D.new()
		meteor.name = "MeteoroBrasa%d" % i
		meteor.texture = _make_spark_texture()
		meteor.position = target + Vector2(facing * -44.0, -190.0 - float(i) * 12.0)
		meteor.scale = Vector2.ONE * (1.4 + 0.2 * float(i))
		meteor.modulate = Color(1.0, 0.72, 0.28, 0.0)
		meteor.z_index = 17
		meteor.process_mode = Node.PROCESS_MODE_ALWAYS
		meteor.material = _add_material()
		fx_layer.add_child(meteor)
		var fall := float(ESPECIAL_IMPACTOS_METEORO[i]) - 0.65 - 0.03
		var mt := _special_tween().set_parallel(true)
		mt.tween_property(meteor, "position", target + Vector2(0.0, -6.0), fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		mt.tween_property(meteor, "modulate:a", 1.0, 0.05)
		mt.tween_property(meteor, "modulate:a", 0.0, 0.05).set_delay(maxf(0.0, fall - 0.05))
		mt.chain().tween_callback(meteor.queue_free)
	camera_shake = maxf(camera_shake, 3.2)


## Tajo inicial del abanico: golpe rápido en el área frontal.
func _special_golpe_abanico() -> void:
	var weapon := _current_weapon_def()
	var damage := (float(weapon.damage) * _weapon_scale()) * ESPECIAL_GOLPE_MULT * (build.special_power() if build != null else 1.0)
	_spawn_fx(
		special_impact_origin + Vector2(0.0, -48.0), "slash", Color("ffb45a"),
		0.28, 14.0, 158.0, 0.0, 1.0, true
	)
	_hit_enemies(special_impact_origin, 158.0, damage, player, 0.12, 0.0, 0.0, PI, damage * 0.22, 0.80)
	camera_shake = maxf(camera_shake, 3.0)


## Un meteoro toca el suelo: explosión circular + chispas + polvo y daño área.
func _special_impacto_meteoro(index: int) -> void:
	var facing := special_facing
	var weapon := _current_weapon_def()
	var damage := (float(weapon.damage) * _weapon_scale()) * 0.60
	var offsets := [Vector2(-62.0, 8.0), Vector2(46.0, -6.0), Vector2(-8.0, 14.0)]
	var at := _clamp_point_to_lane(special_impact_origin + Vector2(facing * (offsets[index] as Vector2).x, (offsets[index] as Vector2).y))
	# Explosión de impacto (MIX: se ven las volutas de humo).
	_spawn_especial_burst(at + Vector2(0.0, -18.0), 0.30, 0.68, 0.34, 15, 0.18, 0.04)
	_spawn_fx(at + Vector2(0.0, 6.0), "wave", Color("ff9a4a"), 0.42, 24.0, 120.0, 0.0, PICADA_ACHATAMIENTO, true)
	_spawn_fx(at, "spark", Color("ffcf7a"), 0.32, 12.0, 52.0, 0.0, 1.0, true)
	_spawn_fx(at, "dust", Color("d8c9a8"), 0.44, 12.0, 70.0, 0.0, 1.0, true)
	_hit_enemies(at, 118.0, damage, player, 0.12, 0.0, 0.0, PI, damage * 0.25, 0.85)
	camera_shake = maxf(camera_shake, 3.6 + 0.4 * float(index))



func _special_remate() -> void:
	var facing := special_facing
	var weapon := _current_weapon_def()
	var ember_boost := ember_edge_timer > 0.0
	var damage := (float(weapon.damage) * _weapon_scale()) * ESPECIAL_REMATE_MULT * (build.special_power() if build != null else 1.0)
	var at := special_impact_origin
	# vfx_estallido_brasa en la zona de impacto principal: scale 0.35 -> 1.15,
	# alpha 1 -> 0. MIX obligatorio para conservar las volutas de humo oscuras.
	_spawn_especial_burst(at + Vector2(0.0, -22.0), 0.35, 1.15, 0.36, 17, 0.24, 0.05)
	_spawn_fx(at + Vector2(0.0, 6.0), "wave", Color("ff8f4a"), 0.50, 30.0, 205.0, 0.0, PICADA_ACHATAMIENTO, true)
	_spawn_fx(at + Vector2(0.0, 4.0), "dust", Color("d8c9a8"), 0.50, 14.0, 90.0, 0.0, 1.0, true)
	for i: int in 10:
		var ang := TAU * float(i) / 10.0 + rng.randf_range(-0.18, 0.18)
		var dirv := Vector2(cos(ang), sin(ang) * 0.42)
		_spawn_fx(at + dirv * 40.0, "spark", Color("ffcf7a"), 0.36, 10.0, 54.0, ang, 1.0, true)
	hitstop(ESPECIAL_HITSTOP)
	camera_shake = maxf(camera_shake, ESPECIAL_SHAKE)
	_special_hitstop_jitter()
	# Daño final pesado; x1.5 stagger si el jefe está cargando o marcado por K.
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		var to_enemy: Vector2 = enemy.position - at
		var planar := Vector2(to_enemy.x, to_enemy.y * 0.80)
		if planar.length() > ESPECIAL_RADIO + 20.0 + enemy.radius:
			continue
		var dealt: float = enemy.take_damage(damage, player)
		if dealt <= 0.0:
			continue
		var en_carga: bool = enemy.has_method("esta_en_carga") and bool(enemy.esta_en_carga())
		var marcado_k: bool = ember_boost or float(enemy.marked) > 0.0
		var stagger_mult := 1.5 if (en_carga or marcado_k) else 1.0
		if enemy.has_method("add_stagger"):
			# take_damage del jefe ya sumó `damage` (x1.5 si cargaba) a su
			# medidor; se completa para que el stagger TOTAL del remate sea
			# exactamente x1.5 (1.0 base + 0.9 extra) cuando aplica el bonus.
			var already: float = damage * (1.5 if en_carga else 1.0)
			var extra: float = damage * 1.9 * stagger_mult - already
			if extra > 0.0:
				_add_stagger(enemy, extra)
		elif enemy is SHActor:
			(enemy as SHActor).stun = maxf((enemy as SHActor).stun, 0.5)
		_spawn_fx(enemy.position, "spark", Color("ffd9a0"), 0.28, 8.0, 40.0, 0.0, 1.0, true)
		_spawn_damage_number(
			enemy.position + Vector2(0.0, -enemy.radius * 2.0 - 20.0),
			dealt, Color("ff9a4a"), true
		)
	if ember_boost:
		_consume_ember_edge_if(true)


func _spawn_especial_burst(at: Vector2, from_scale: float, to_scale: float, life: float, z: int, grow_time: float = -1.0, fade_delay: float = -1.0) -> void:
	var texture := SHData.tex(str(SHBrasaData.VFX["vfx_estallido_brasa"]["texture"]))
	if texture == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = at
	sprite.scale = Vector2.ONE * ESPECIAL_ESTALLIDO_ESCALA * from_scale
	sprite.z_index = z
	# MIX (no Add): el humo oscuro y las volutas grises deben conservar fuerza.
	sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	fx_layer.add_child(sprite)
	var grow := grow_time if grow_time > 0.0 else life * 0.72
	var delay := fade_delay if fade_delay >= 0.0 else maxf(0.0, life - grow - 0.10)
	var tw := _special_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2.ONE * ESPECIAL_ESTALLIDO_ESCALA * to_scale, grow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "modulate:a", 0.0, life - delay).set_delay(delay)
	tw.chain().tween_callback(sprite.queue_free)


func _special_begin_recovery() -> void:
	# Restaura la tira animada y el cuchillo SIN esperar a que el actor se
	# descongele: el árbol sigue pausado hasta el final de la especial.
	_restore_player_pose_visual()
	if special_particles != null:
		special_particles.emitting = false


func _special_recovery_visuals(k: float) -> void:
	if special_circulo != null:
		special_circulo.visible = k < 0.999
		special_circulo.modulate = Color(1.0, 1.0, 1.0, 0.95 * (1.0 - k))
		special_circulo.scale = Vector2.ONE * ESPECIAL_CIRCULO_ESCALA * (1.0 + 0.08 * k)
	_set_special_vignette(1.0 - k)


func _finish_special() -> void:
	special_active = false
	special_elapsed = 0.0
	brasa_lock_timer = ESPECIAL_BLOQUEO
	brasa_actual = 0.0
	hitstop_timer = 0.0
	if player != null and is_instance_valid(player):
		player.invuln = maxf(player.invuln, 0.12)
		_restore_player_pose_visual()
	if special_circulo != null:
		special_circulo.visible = false
	if special_lineas_back != null:
		special_lineas_back.visible = false
	if special_lineas_front != null:
		special_lineas_front.visible = false
	if special_particles != null:
		special_particles.emitting = false
	_set_special_vignette(0.0)
	# La pantalla y TODA acción vuelven a correr justo al terminar la especial.
	_resume_tree_after_special()


## Corte limpio (cambio de zona, muerte, reinicio o pruebas). No otorga nada.
func _cancel_special() -> void:
	special_serial += 1
	special_active = false
	special_elapsed = 0.0
	special_estallido_done = false
	special_remate_done = false
	special_recup_done = false
	special_fan_hit_done = false
	special_rapidos_done = [false, false, false]
	hitstop_timer = 0.0
	special_vibration_x = 0.0
	_resume_tree_after_special()
	if special_circulo != null:
		special_circulo.visible = false
	if special_lineas_back != null:
		special_lineas_back.visible = false
	if special_lineas_front != null:
		special_lineas_front.visible = false
	if special_particles != null:
		special_particles.emitting = false
	_set_special_vignette(0.0)
	_restore_player_pose_visual()


func _current_weapon_def() -> Dictionary:
	var weapon_id := SHState.current_weapon()
	if not SHData.WEAPONS.has(weapon_id):
		weapon_id = WEAPON_IDS[0]
	return SHData.WEAPONS[weapon_id] as Dictionary

# -----------------------------------------------------------------------------
# Salto real, ataque aéreo y Picada de Brasa
# -----------------------------------------------------------------------------

func _weapon_skill_cancelable() -> bool:
	return weapon_skill_active and weapon_skill_elapsed >= weapon_skill_cancel_at


func _cancel_attack_recovery() -> void:
	if not attack_busy:
		return
	attack_busy = false
	attack_cancelable = false
	attack_recovery_timer = 0.0
	pending_attack = {}
	if player != null and is_instance_valid(player):
		player.cancel_attack()
	if slash_sprite != null:
		slash_sprite.visible = false
	if spin_sprite != null:
		spin_sprite.visible = false


func _cancel_weapon_skill() -> void:
	weapon_skill_serial += 1
	weapon_skill_active = false
	weapon_skill_elapsed = 0.0


func _cancel_for_new_action() -> void:
	if attack_busy and attack_cancelable:
		_cancel_attack_recovery()
	if weapon_skill_active and _weapon_skill_cancelable():
		_cancel_weapon_skill()


func _start_jump(direction: Vector2, high_jump: bool = false, from_input: bool = false) -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.en_el_aire and not (from_input and coyote_timer > 0.0):
		return
	coyote_timer = 0.0
	jump_from_input = from_input
	jump_cut_applied = false
	player.en_el_aire = true
	player.z_height = maxf(player.z_height, 0.5)
	# Fase 3: Salto Alto eleva la velocidad inicial (~1.35x, ápice ~1.8x).
	player.z_vel = VEL_SALTO * (1.35 if high_jump else 1.0)
	if high_jump:
		_spawn_floating_text(player.position + Vector2(0.0, -112.0), "Salto Alto", Color("7fe5cf"), 15)
	player.air_anim_frame = 0
	player.key_pose_name = "haniko_salto_subida"
	player.visual_squash = Vector2(0.86, 1.15)
	player.visual_lean_target = 0.0
	air_slash_used = false
	air_dive_used = false
	air_dive_active = false
	hang_timer = 0.0
	takeoff_anim_timer = 0.05
	land_timer = 0.0
	jump_buffer = 0.0
	if direction.length_squared() > 0.001 and absf(direction.x) > 0.12:
		player.flip_to(direction.x)
	var feet := player.position + Vector2(0.0, 6.0)
	_spawn_fx(feet, "dust", Color("d8c9a8"), 0.36, 6.0, 36.0)
	_spawn_fx(feet, "wave", Color("f0c27a"), 0.24, 8.0, 44.0, 0.0, PICADA_ACHATAMIENTO)
	for i: int in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		_spawn_fx(feet + Vector2(side * rng.randf_range(8.0, 22.0), rng.randf_range(-2.0, 4.0)), "spark", Color("ffcf7a"), 0.22, 4.0, 16.0, 0.0)
	camera_shake = maxf(camera_shake, 0.8)


func _update_jump_physics(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not player.en_el_aire:
		return
	if air_dive_active:
		player.z_vel = -VEL_PICADA
		player.z_height += player.z_vel * delta
		_spawn_dive_trail(delta)
	elif hang_timer > 0.0:
		# Hang-time del tajo aéreo: frena la caída ~0.10 s.
		hang_timer = maxf(0.0, hang_timer - delta)
		player.z_vel = 0.0
	else:
		# Fase 5: jump-cut — soltar Espacio durante el ascenso acorta el salto.
		if jump_from_input and not jump_cut_applied and player.z_vel > 0.0 \
				and not Input.is_action_pressed("salto"):
			player.z_vel *= JUMP_CUT_MULT
			jump_cut_applied = true
		player.z_vel -= GRAVEDAD_SALTO * delta
		player.z_height += player.z_vel * delta
	# Tira jump_side: 0 despegue, 1 ascenso, 2 ápice/caída, 3 aterrizaje.
	# Pose única calibrada: ascenso -> salto_subida, caída -> salto_caida,
	# picada -> haniko_picada (el ataque aéreo conserva su tira por prioridad).
	if takeoff_anim_timer > 0.0:
		takeoff_anim_timer = maxf(0.0, takeoff_anim_timer - delta)
		player.air_anim_frame = 0
		player.key_pose_name = "haniko_salto_subida"
	elif air_dive_active:
		player.air_anim_frame = 2
		player.key_pose_name = "haniko_picada"
	elif player.z_vel > 0.0:
		player.air_anim_frame = 1
		player.key_pose_name = "haniko_salto_subida"
	else:
		player.air_anim_frame = 2
		player.key_pose_name = "haniko_salto_caida"
	if player.z_height <= 0.0:
		_land_from_air()


func _land_from_air() -> void:
	var was_dive := air_dive_active
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	coyote_timer = COYOTE_TIME
	jump_from_input = false
	jump_cut_applied = false
	air_dive_active = false
	hang_timer = 0.0
	takeoff_anim_timer = 0.0
	player.visual_lean_target = 0.0
	player.visual_lean = 0.0
	player.visual_squash = Vector2(1.18, 0.82)
	land_timer = 0.12
	player.air_anim_frame = 3
	player.key_pose_name = ""
	if was_dive:
		_ember_dive_impact()
	else:
		var feet := player.position + Vector2(0.0, 6.0)
		_spawn_fx(feet, "dust", Color("d8c9a8"), 0.34, 6.0, 32.0)
		_spawn_fx(feet, "wave", Color("d8c9a8"), 0.22, 8.0, 40.0, 0.0, PICADA_ACHATAMIENTO)
		for i: int in 3:
			var side := -1.0 if i % 2 == 0 else 1.0
			_spawn_fx(feet + Vector2(side * rng.randf_range(8.0, 18.0), 0.0), "spark", Color("f0d9a0"), 0.18, 4.0, 14.0, 0.0)
		camera_shake = maxf(camera_shake, 1.2)


func _try_air_action() -> void:
	if player == null or not player.en_el_aire or air_dive_active:
		return
	if attack_busy and not attack_cancelable:
		return
	var want_dive := player.z_vel < 0.0 or Input.is_action_pressed("move_down")
	if want_dive and not air_dive_used:
		attack_buffer = 0.0
		if attack_busy:
			_cancel_attack_recovery()
		_start_ember_dive()
		return
	if not air_slash_used:
		attack_buffer = 0.0
		if attack_busy:
			_cancel_attack_recovery()
		_aerial_slash()


func _aerial_slash() -> void:
	if player == null or not is_instance_valid(player) or not player.en_el_aire or air_slash_used:
		return
	var weapon_id := SHState.current_weapon()
	if not SHData.WEAPONS.has(weapon_id):
		weapon_id = WEAPON_IDS[0]
	var weapon: Dictionary = SHData.WEAPONS[weapon_id]
	air_slash_used = true
	attack_busy = true
	attack_cancelable = false
	attack_recovery_timer = 0.0
	attack_cd = float(weapon.cooldown) / (build.attack_speed_mult() if build != null else 1.0) + COMBO_GAP
	_add_brasa(BRASA_J)
	pending_attack = {
		"weapon": weapon,
		"weapon_id": weapon_id,
		"stage": 0,
		"direction": _current_facing_vector(),
		"damage": (float(weapon.damage) * _weapon_scale()),
		"air": true,
	}
	last_attack_impact_frame = -1
	hang_timer = HANG_TIME
	if player.z_vel < 0.0:
		player.z_vel = 0.0
	player.visual_squash = Vector2(0.94, 1.06)
	camera_shake = maxf(camera_shake, 1.0)
	if player.sheet_anims:
		var angles: Array = weapon.get("attack_angles", [])
		player.start_attack(angles, "attack_side", 2)
	else:
		player.play_pose("windup", 0.12)
		_on_attack_impact()
		attack_busy = false
		pending_attack = {}


func _start_ember_dive() -> void:
	if player == null or not is_instance_valid(player) or not player.en_el_aire or air_dive_used:
		return
	air_dive_used = true
	air_dive_active = true
	air_slash_used = true
	hang_timer = 0.0
	player.z_vel = -VEL_PICADA
	player.air_anim_frame = 2
	player.key_pose_name = "haniko_picada"
	player.visual_squash = Vector2(0.84, 1.2)
	player.visual_lean_target = clampf(player.facing * 0.12, -0.12, 0.12)
	air_dive_trail_timer = 0.0
	camera_shake = maxf(camera_shake, 1.8)
	_spawn_fx(player.position + Vector2(0.0, -player.z_height - 20.0), "ember", Color("f2a24c"), 0.30, 10.0, 26.0, 0.0)
	_spawn_fx(player.position + Vector2(0.0, 4.0), "ring", Color("e0a24a"), 0.24, 8.0, 44.0)


func _spawn_dive_trail(delta: float) -> void:
	air_dive_trail_timer -= delta
	if air_dive_trail_timer > 0.0:
		return
	air_dive_trail_timer = 0.02
	var body := player.position + Vector2(0.0, -player.z_height)
	_spawn_fx(body + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-4.0, 12.0)), "ember", Color("f6a94f"), 0.26, 10.0, 24.0, rng.randf_range(-0.5, 0.5))
	_spawn_fx(player.position + Vector2(rng.randf_range(-16.0, 16.0), rng.randf_range(-4.0, 6.0)), "spark", Color("f0b060"), 0.16, 4.0, 16.0, 0.0)


func _ember_dive_impact() -> void:
	if player == null or not is_instance_valid(player):
		return
	var weapon_id := SHState.current_weapon()
	if not SHData.WEAPONS.has(weapon_id):
		weapon_id = WEAPON_IDS[0]
	var weapon: Dictionary = SHData.WEAPONS[weapon_id]
	var boosted := ember_edge_timer > 0.0
	var mult := PICADA_DANO_MULT * (EMBER_EDGE_MULT if boosted else 1.0)
	var damage := (float(weapon.damage) * _weapon_scale()) * mult
	if boosted:
		ember_edge_timer = 0.0
	var ground := player.position + Vector2(0.0, 4.0)
	# Onda de impacto circular achatada en las baldosas (perspectiva 2.5D).
	_spawn_fx(ground, "wave", Color("ff8f4a") if boosted else Color("f2a24a"), 0.50, 30.0, PICADA_RADIO, 0.0, PICADA_ACHATAMIENTO)
	_spawn_fx(ground, "wave", Color("ffe2a6"), 0.34, 14.0, PICADA_RADIO * 0.72, 0.0, PICADA_ACHATAMIENTO)
	_spawn_fx(ground, "dust", Color("d8c9a8"), 0.48, 12.0, 78.0)
	for i: int in 10:
		var ang := TAU * float(i) / 10.0 + rng.randf_range(-0.18, 0.18)
		var dirv := Vector2(cos(ang), sin(ang) * 0.42)
		_spawn_fx(ground + dirv * 34.0, "spark", Color("ffcf7a"), 0.36, 10.0, 48.0, ang)
	_spawn_hit_burst(ground + Vector2(0.0, -8.0), true)
	hitstop(0.05)
	camera_shake = maxf(camera_shake, 5.6)
	if player.sheet_anims:
		# Pose de impacto breve para leer la picada; luego vuelve a idle/walk.
		player.play_pose("impact", 0.16)
		player.air_anim_frame = -1
		land_timer = 0.0
	# Daño en área con tolerancia de profundidad razonable.
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		var to_enemy: Vector2 = enemy.position - player.position
		var planar := Vector2(to_enemy.x, to_enemy.y * 0.75)
		if planar.length() > PICADA_RADIO + enemy.radius:
			continue
		var dealt: float = enemy.take_damage(damage, player)
		if dealt <= 0.0:
			continue
		# Multiplicador de interrupción si el jefe estaba cargando el ataque.
		var en_carga: bool = enemy.has_method("esta_en_carga") and bool(enemy.esta_en_carga())
		_add_stagger(enemy, damage * 0.8 * (1.5 if en_carga else 1.0))
		_spawn_fx(enemy.position, "spark", Color("ffd9a0"), 0.26, 8.0, 34.0)
		_spawn_damage_number(
			enemy.position + Vector2(0.0, -enemy.radius * 2.0 - 18.0),
			dealt, Color("ff7a4a") if boosted else Color("ffb14a"), true
		)


func _update_footsteps(delta: float, running: bool) -> void:
	if player == null or not player.moving or dash_time > 0.0 or attack_busy or player.en_el_aire or air_dive_active:
		footstep_timer = 0.0
		return
	footstep_timer -= delta
	if footstep_timer > 0.0:
		return
	footstep_timer = 0.21 if running else 0.36
	var side := -player.facing * (10.0 if rng.randf() < 0.5 else -10.0)
	var at := player.position + Vector2(side, 16.0)
	_spawn_fx(at, "dust", Color("d8c9a8"), 0.42 if running else 0.32, 4.0, 20.0 if running else 13.0)
	if running and rng.randf() < 0.5:
		_spawn_fx(player.position + Vector2(-player.facing * 26.0, -18.0), "spark", Color("e8d9b0"), 0.28, 5.0, 22.0)


func _advance_actor(actor: SHActor, intent: Vector2, speed: float, delta: float, allow_transition: bool) -> void:
	if not actor.path_locked or paths.is_empty():
		return
	var path_index := clampi(actor.path_id, 0, paths.size() - 1)
	var path: SHPath = paths[path_index]
	var tangent := path.tangent(actor.path_distance)
	var axis := intent.dot(tangent)
	# Perpendicular input cannot slide the actor off the trail; it only brakes.
	if intent.length() > 0.1 and absf(axis) < 0.18:
		axis = 0.0
	var desired_speed := axis * speed
	actor.path_speed = lerpf(actor.path_speed, desired_speed, clampf(delta * 11.0, 0.0, 1.0))
	actor.path_distance += actor.path_speed * delta

	if actor.path_distance > path.length and allow_transition and actor.path_id < paths.size() - 1:
		actor.path_id += 1
		actor.path_distance = 0.0
		actor.path_speed *= 0.55
		path = paths[actor.path_id]
	elif actor.path_distance < 0.0 and allow_transition and actor.path_id > 0:
		actor.path_id -= 1
		path = paths[actor.path_id]
		actor.path_distance = path.length
		actor.path_speed *= 0.55
	actor.path_distance = clampf(actor.path_distance, 0.0, path.length)

	tangent = path.tangent(actor.path_distance)
	actor.position = path.sample(actor.path_distance)
	actor.motion = tangent * actor.path_speed
	actor.moving = absf(actor.path_speed) > 12.0
	if actor == player:
		player_moving = actor.moving
	if absf(actor.path_speed) > 8.0:
		actor.flip_to(tangent.x * signf(actor.path_speed))


func enemy_path_step(enemy: SHActor, delta: float) -> void:
	if enemy == null or not is_instance_valid(enemy) or not enemy.alive:
		return
	if player == null or not is_instance_valid(player) or not player.alive:
		return
	var def: Dictionary = SHData.ENEMIES.get(enemy.actor_id, {})
	# --- Rol: conejo salta de retirada antes de soltar el token --------------
	if enemy.retreat_timer > 0.0:
		enemy.retreat_timer -= delta
		var away := (enemy.position - player.position)
		if away.length_squared() < 1.0:
			away = Vector2(-enemy.facing, 0.0)
		away = away.normalized()
		enemy.position += away * enemy.speed * 1.5 * delta
		var rt := clampf(enemy.retreat_timer / 0.35, 0.0, 1.0)
		enemy.z_height = 4.0 * 26.0 * rt * (1.0 - rt)
		enemy.moving = true
		enemy.flip_to(away.x)
		if enemy.retreat_timer <= 0.0:
			enemy.z_height = 0.0
			director.tokens.release(enemy)
		enemy.position = _clamp_point_to_lane(enemy.position)
		return
	# --- Rol: jabali queda vulnerable (recuperacion) antes de soltar token ---
	if enemy.recover_timer > 0.0:
		enemy.recover_timer -= delta
		enemy.moving = false
		enemy.path_speed = 0.0
		if enemy.recover_timer <= 0.0:
			director.tokens.release(enemy)
		return
	if enemy.attacking:
		enemy.attack_timer -= delta
		enemy.position += enemy.attack_dir * enemy.attack_speed * delta
		if enemy.attack_kind == "leap":
			var t := 1.0 - clampf(enemy.attack_timer / maxf(enemy.attack_duration, 0.01), 0.0, 1.0)
			enemy.z_height = 4.0 * 36.0 * t * (1.0 - t)
		if not enemy.attack_hit_done and enemy.position.distance_to(player.position) <= enemy.radius + player.radius + 18.0:
			enemy.attack_hit_done = true
			_apply_enemy_hit(enemy, enemy.base_damage, enemy.attack_dir * 170.0)
		if enemy.attack_timer <= 0.0:
			enemy.attacking = false
			enemy.z_height = 0.0
			enemy.attack_hit_done = false
			enemy.cooldown = float(def.get("attack_cooldown", 1.2))
			# El token se suelta tras el gesto de rol (retirada / recuperacion).
			if enemy.attack_kind == "leap":
				enemy.retreat_timer = 0.35
			else:
				enemy.recover_timer = 0.6
		enemy.position = _clamp_point_to_lane(enemy.position)
		return
	if enemy.telegraph > 0.0:
		enemy.path_speed = 0.0
		return
	var diff := player.position - enemy.position
	var dist := diff.length()
	var range_x := float(def.get("attack_range_x", 130.0))
	var align_y := float(def.get("attack_align_y", 30.0))
	# Aggro acotado al area: fuera de el, patrulla su hogar en calma.
	var aggro := enemy.aggro_radius if enemy.has_home else 99999.0
	if dist > aggro:
		_patrol_home(enemy, delta)
		return
	var sep := _separation(enemy)
	var in_range := absf(diff.x) <= range_x and absf(diff.y) <= align_y
	if enemy.cooldown <= 0.0 and in_range:
		if director.tokens.request(enemy):
			var tele := float(def.get("telegraph", 0.4))
			enemy.telegraph = tele
			enemy.telegraph_duration = tele
			enemy.path_speed = 0.0
			_spawn_fx(enemy.position, "ring", SHData.PALETTE.coral, tele, 8.0, enemy.radius + 24.0)
			return
		# Sin token: rodea / mantiene distancia media sin apilarse.
		_circle_player(enemy, diff, dist, sep, delta)
		return
	if dist > range_x * 0.8:
		var dir := diff / maxf(dist, 0.01)
		enemy.position += (Vector2(dir.x, dir.y * 0.8).normalized() + sep) * enemy.speed * delta
		enemy.motion = dir
		enemy.moving = true
		if absf(diff.x) > 2.0:
			enemy.flip_to(diff.x)
	else:
		_circle_player(enemy, diff, dist, sep, delta)
	enemy.position = _clamp_point_to_lane(enemy.position)


func _patrol_home(enemy: SHActor, delta: float) -> void:
	enemy.patrol_angle += delta * 0.6
	var target := enemy.home_position + Vector2(cos(enemy.patrol_angle), sin(enemy.patrol_angle) * 0.4) * enemy.home_radius * 0.5
	var to := target - enemy.position
	if to.length() > 6.0:
		enemy.position += to.normalized() * enemy.speed * 0.4 * delta
		enemy.moving = true
		enemy.flip_to(to.x)
	else:
		enemy.moving = false
	enemy.position = _clamp_point_to_lane(enemy.position)


func _separation(enemy: SHActor) -> Vector2:
	var push := Vector2.ZERO
	for other in enemies:
		if other == enemy or not is_instance_valid(other) or not other.alive:
			continue
		var away: Vector2 = enemy.position - other.position
		var d := away.length()
		var min_d: float = enemy.radius + float(other.radius) + 12.0
		if d < min_d and d > 0.01:
			push += away.normalized() * (1.0 - d / min_d)
	return push * 0.9


func _circle_player(enemy: SHActor, diff: Vector2, dist: float, sep: Vector2, delta: float) -> void:
	# Mantiene una distancia media y orbita lentamente (steering basico).
	var desired := clampf(dist, 90.0, 150.0)
	var radial := diff / maxf(dist, 0.01)
	var tangent := Vector2(-radial.y, radial.x)
	var move := tangent * 0.6 + radial * (desired - dist) * 0.02 + sep
	enemy.position += move.normalized() * enemy.speed * 0.6 * delta
	enemy.moving = true
	if absf(diff.x) > 2.0:
		enemy.flip_to(diff.x)


func _update_camera(delta: float) -> void:
	# Fase 5: anticipación suave de cámara hacia la dirección de marcha.
	var desired_look := clampf(player.motion.x * CAMERA_LOOKAHEAD, -CAMERA_LOOKAHEAD_MAX, CAMERA_LOOKAHEAD_MAX)
	camera_look_offset = lerpf(camera_look_offset, desired_look, clampf(delta * 6.0, 0.0, 1.0))
	var target := player.position + Vector2(camera_look_offset, 0.0)
	# La viñeta de la especial sigue al centro real de la vista (con límites).
	if special_vignette != null:
		var half := Vector2(640.0, 360.0)
		var view_center := Vector2(
			clampf(target.x, float(camera.limit_left) + half.x, float(camera.limit_right) - half.x),
			clampf(target.y, float(camera.limit_top) + half.y, float(camera.limit_bottom) - half.y)
		)
		special_vignette.position = view_center - half
	if camera_shake > 0.0:
		camera_shake = maxf(0.0, camera_shake - delta * 22.0)
		target += Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * camera_shake
	camera.position = target


func _update_spawning(delta: float) -> void:
	# El spawn continuo por tiempo fue reemplazado por oleadas finitas del
	# EncounterDirector (zona despejada al terminar, sin acoso infinito).
	if director != null:
		director.update(delta)


## El cofre aparece ~1.5 s despues de que el Guardian cae en pose_muerte.
func _update_reward_chest(delta: float) -> void:
	if _boss_death_clock < 0.0:
		return
	_boss_death_clock += delta
	if not _chest_spawned and _boss_death_clock >= 1.5:
		_spawn_reward_chest()


func _clamp_point_to_lane(point: Vector2) -> Vector2:
	if zone_walk_rects.is_empty():
		return point
	var best := point
	var best_dist := 1.0e20
	for item in zone_walk_rects:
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


func _spawn_for_entry(def: Dictionary, entry: String) -> Vector2:
	var spawns: Dictionary = def.get("spawns", {})
	if spawns.has(entry):
		return spawns[entry] as Vector2
	if not zone_walk_rects.is_empty():
		return (zone_walk_rects[0] as Rect2).get_center()
	return zone_world_size * 0.5


func _opposite_dir(direction: String) -> String:
	match direction:
		"west": return "east"
		"east": return "west"
		"north": return "south"
		"south": return "north"
	return "west"


func _portal_rect(direction: String) -> Rect2:
	var b := zone_walk_rect
	match direction:
		"west": return Rect2(b.position.x, b.position.y, 30.0, b.size.y)
		"east": return Rect2(b.end.x - 30.0, b.position.y, 30.0, b.size.y)
		"north": return Rect2(b.position.x, b.position.y, b.size.x, 38.0)
		"south": return Rect2(b.position.x, b.end.y - 38.0, b.size.x, 38.0)
	return Rect2()


func _check_portals() -> void:
	if transitioning or player == null or not is_instance_valid(player):
		return
	var def: Dictionary = SHData.ZONES[zone]
	var exits: Dictionary = def.get("exits", {})
	for direction: String in exits.keys():
		if _portal_rect(direction).has_point(player.position):
			_try_exit(direction)
			return


func _try_exit(direction: String) -> void:
	if transitioning:
		return
	var def: Dictionary = SHData.ZONES[zone]
	var exits: Dictionary = def.get("exits", {})
	if not exits.has(direction):
		return
	if bool(def.get("lock_exits", false)) and boss_alive:
		_show_banner("El Ciervo Guardián bloquea la salida.", 1.2)
		return
	var target := int(exits[direction])
	if target < 0 or target >= SHData.ZONES.size():
		_show_banner("Ese sendero todavía duerme entre la niebla.", 1.2)
		return
	_change_zone(target, direction)


func _change_zone(target: int, exit_dir: String = "east") -> void:
	if transitioning:
		return
	transitioning = true
	if fade_rect != null:
		var out_tween := create_tween()
		out_tween.tween_property(fade_rect, "modulate:a", 1.0, 0.25)
		await out_tween.finished
	_clear_enemies()
	_set_zone(target, true)
	var target_def: Dictionary = SHData.ZONES[zone]
	if player != null and is_instance_valid(player):
		player.position = _spawn_for_entry(target_def, _opposite_dir(exit_dir))
		player.lane_rect = zone_walk_rect
		player.lane_rects = zone_walk_rects.duplicate()
		player.path_speed = 0.0
		player.moving = false
		# Cambio de zona: Haniko aterriza limpia, sin salto ni ataque colgado.
		player.z_height = 0.0
		player.z_vel = 0.0
		player.en_el_aire = false
		player.air_anim_frame = -1
		player.visual_squash = Vector2.ONE
		player.visual_lean = 0.0
		player.visual_lean_target = 0.0
		_cancel_attack_recovery()
		attack_busy = false
		pending_attack = {}
		_reset_player_action_state()
		camera.position = player.position
		camera.reset_smoothing()
	_populate_zone()
	await get_tree().process_frame
	if fade_rect != null:
		var in_tween := create_tween()
		in_tween.tween_property(fade_rect, "modulate:a", 0.0, 0.25)
		await in_tween.finished
	transitioning = false


func _populate_zone() -> void:
	var def: Dictionary = SHData.ZONES[zone]
	if bool(def.get("boss", false)):
		_spawn_boss()
		return
	if director != null:
		director.start_zone(zone, self)


func _set_zone(index: int, announce: bool) -> void:
	zone = clampi(index, 0, SHData.ZONES.size() - 1)
	var def: Dictionary = SHData.ZONES[zone]
	zone_world_size = def.get("world_size", Vector2(1280, 720)) as Vector2
	zone_walk_rects = []
	var bounds := Rect2()
	var first := true
	for item in def.get("walk_rects", []):
		var r: Rect2 = item
		zone_walk_rects.append(r)
		if first:
			bounds = r
			first = false
		else:
			bounds = bounds.merge(r)
	if first:
		bounds = Rect2(24.0, 560.0, zone_world_size.x - 48.0, 130.0)
		zone_walk_rects.append(bounds)
	zone_walk_rect = bounds
	var zone_terrain := SHData.tex(str(def.backdrop))
	if backdrop_sprite != null and zone_terrain != null:
		backdrop_sprite.texture = zone_terrain
		backdrop_sprite.flip_h = false
		backdrop_sprite.scale = Vector2.ONE * (zone_world_size.y / float(zone_terrain.get_height()))
		backdrop_sprite.position = zone_world_size * 0.5
	if camera != null:
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(zone_world_size.x)
		camera.limit_bottom = int(zone_world_size.y)
		camera.reset_smoothing()
	backdrop_tint.color = def.tint + Color(0.0, 0.0, 0.0, 0.10)
	if player != null and is_instance_valid(player):
		player.lane_enabled = true
		player.lane_rect = zone_walk_rect
		player.lane_rects = zone_walk_rects.duplicate()
	if ambient != null:
		ambient.set_theme(str(def.get("id", "sendero")))
	SHState.set_zone(zone)
	queue_redraw()
	if announce:
		region_card_label.text = str(def.name)
		region_card.visible = true
		region_card.modulate.a = 1.0
		region_card_timer = 2.4
		_show_banner("Nueva zona: " + str(def.name), 1.2)


func _draw() -> void:
	# The trail is intentionally invisible: movement stays path-locked, but the
	# painted terrain is the only visual guide.
	return


# -----------------------------------------------------------------------------
# Combat actions
# -----------------------------------------------------------------------------

func _current_facing_vector() -> Vector2:
	return Vector2.RIGHT if player.facing >= 0.0 else Vector2.LEFT


func _basic_attack(heavy: bool = false) -> void:
	if attack_busy or player == null or not is_instance_valid(player) or player.en_el_aire:
		return
	var weapon_id := SHState.current_weapon()
	if not SHData.WEAPONS.has(weapon_id):
		weapon_id = WEAPON_IDS[0]
	var weapon: Dictionary = SHData.WEAPONS[weapon_id]
	var stage := combo_stage
	# Fase 2: paso de combo data-driven (ataque fuerte lento = strong_combo).
	var step: SHComboStep = null
	if heavy and weapon_class_data != null and not weapon_class_data.strong_combo.is_empty():
		step = weapon_class_data.strong_combo[0]
	attack_busy = true
	attack_cancelable = false
	attack_recovery_timer = 0.0
	attack_cd = float(weapon.cooldown) / (build.attack_speed_mult() if build != null else 1.0) + COMBO_GAP
	if step != null:
		attack_cd *= step.cooldown_mult
	if not heavy:
		combo_stage = (stage + 1) % COMBO_ANIMS.size()
	combo_reset = 1.4
	_add_brasa(BRASA_J if not heavy else BRASA_L * 0.5)
	pending_attack = {
		"weapon": weapon,
		"weapon_id": weapon_id,
		"stage": stage,
		"direction": _current_facing_vector(),
		"damage": (float(weapon.damage) * _weapon_scale()) * (step.damage_mult if step != null else 1.0),
		"combo_step": step,
		"heavy": heavy,
	}
	last_attack_impact_frame = -1
	camera_shake = maxf(camera_shake, 1.4 if heavy else 0.8)
	if player.sheet_anims:
		# Each combo stage uses its own strip. The recorded fist anchors move
		# the WeaponPivot to the far hand on the rising cross and to the
		# extended hand on the spinning finisher.
		var angles: Array = weapon.get("attack_angles", [])
		var anim_id := str(COMBO_ANIMS[stage])
		var impact_frame := int(COMBO_IMPACTS[stage])
		if step != null:
			anim_id = step.anim_id
			impact_frame = step.impact_frame
		elif COMBO_ANGLES.has(stage):
			angles = COMBO_ANGLES[stage]
		player.start_attack(angles, anim_id, impact_frame)
	else:
		player.play_pose("windup", 0.12)
		_on_attack_impact()
		attack_busy = false
		pending_attack = {}


func _on_actor_anim_event(event: Dictionary) -> void:
	if not gameplay_active or player == null or not is_instance_valid(player):
		return
	if event.get("actor") != player:
		return
	match str(event.get("type", "")):
		"attack_frame":
			_update_attack_vfx(int(event.get("frame", 0)))
		"attack_impact":
			last_attack_impact_frame = int(event.get("frame", -1))
			attack_cancelable = false
			attack_recovery_timer = ATTACK_RECOVERY_DELAY
			# Fase 1: la Hitbox Area2D se activa SOLO en el frame de impacto.
			if not pending_attack.is_empty():
				var w: Dictionary = pending_attack.get("weapon", {})
				var cstep: SHComboStep = pending_attack.get("combo_step") as SHComboStep
				var range_mult := cstep.range_mult if cstep != null else 1.0
				var reach := float(w.get("range", 90.0)) * 0.9 * range_mult
				player.activate_hitbox(0.10, reach, reach * 0.5)
			_on_attack_impact()
		"attack_end":
			player.deactivate_hitbox()
			attack_busy = false
			attack_cancelable = false
			attack_recovery_timer = 0.0
			pending_attack = {}
			if slash_sprite != null:
				slash_sprite.visible = false
			if spin_sprite != null:
				spin_sprite.visible = false


func _pulse_vfx(sprite: Sprite2D, from: float, to: float, life: float) -> void:
	"""Escala y desvanecido suaves para los arcos de ataque (sin cortes secos)."""
	sprite.scale = Vector2.ONE * from
	sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2.ONE * to, life * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "modulate:a", 0.0, life * 0.45).set_delay(life * 0.45)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(sprite):
			sprite.visible = false
	)


func _spawn_slash_embers(origin: Vector2, direction: Vector2, reach: float, color: Color) -> void:
	"""Chispas cálidas que siguen el arco del corte, en perspectiva 2.5D."""
	for i: int in 5:
		var k := float(i) / 4.0
		var point := origin + direction * (reach * (0.24 + 0.62 * k))
		point.y -= 8.0 + 13.0 * sin(k * PI)
		_spawn_fx(point, "ember", color, 0.20 + 0.03 * float(i), 6.0, 17.0, rng.randf_range(-0.3, 0.3))


func _update_attack_vfx(frame: int) -> void:
	if slash_sprite == null or spin_sprite == null or pending_attack.is_empty():
		return
	var stage := clampi(int(pending_attack.get("stage", 0)), 0, 2)
	if stage == 2:
		# 360° ring: arc -> full ring -> breaking ring -> sparks, child of
		# VisualPivot so it mirrors with the body.
		spin_sprite.texture = SHData.vfx_frame("spin_slash", clampi(frame, 0, 3))
		spin_sprite.visible = frame >= 1
		slash_sprite.visible = false
		if frame == 1:
			_pulse_vfx(spin_sprite, 0.28, 0.33, 0.34)
		return
	if frame == 2:
		slash_sprite.texture = SHData.vfx_frame("combo_slashes", stage)
		slash_sprite.visible = true
		slash_timer = 0.22
		_pulse_vfx(slash_sprite, 0.22, 0.27, 0.22)


func _on_attack_impact() -> void:
	if pending_attack.is_empty() or player == null or not is_instance_valid(player):
		return
	var weapon: Dictionary = pending_attack.get("weapon", {})
	var direction: Vector2 = pending_attack.get("direction", Vector2.RIGHT)
	var stage := clampi(int(pending_attack.get("stage", 0)), 0, 2)
	var is_air := bool(pending_attack.get("air", false))
	var cstep: SHComboStep = pending_attack.get("combo_step") as SHComboStep
	var damage := float(pending_attack.get("damage", 0.0))
	if cstep == null:
		damage *= float(COMBO_DAMAGE[stage])
	var reach := float(weapon.range) * (float(COMBO_RANGE[stage]) if cstep == null else 1.0)
	if cstep != null:
		reach *= cstep.range_mult
	var weapon_id := str(pending_attack.get("weapon_id", ""))
	var bonus_stun := 0.12 if stage > 0 else 0.0
	if is_air:
		# Tajo aéreo: arco visible a la altura del cuerpo y alcance con
		# tolerancia de profundidad para castigar astas/cabeza desde el salto.
		reach *= 1.12
		camera_shake = maxf(camera_shake, 2.2)
		var air_arc := direction.angle() - 0.55
		var visual_at := player.position + Vector2(0.0, -player.z_height * 0.55)
		_spawn_fx(visual_at + direction * 40.0, "slash", Color("f6c26a"), 0.28, 10.0, reach, air_arc)
		_spawn_slash_embers(visual_at, direction, reach, Color("ffd08a"))
		_hit_enemies(player.position, reach, damage, player, 0.12, 0.0, air_arc, 1.0, damage * 0.35)
		_spawn_hit_burst(visual_at + direction * reach * 0.55, false)
		return
	var stagger := 0.0
	if cstep != null:
		stagger = damage * 0.55 * cstep.stagger_mult
		if cstep.hitstop > 0.0:
			hitstop_timer = maxf(hitstop_timer, cstep.hitstop)
	else:
		if stage == 2:
			# Remate: leve paso adelante hacia delante y más stagger.
			player.position.x += direction.x * COMBO_STEP
			player.position = _clamp_point_to_lane(player.position)
			stagger = damage * 0.55
		elif stage == 1:
			stagger = damage * 0.2
	camera_shake = maxf(camera_shake, 2.4 + float(stage) * 0.6)
	# Polvo de contacto: ancla el golpe en el plano de las baldosas.
	_spawn_fx(player.position + Vector2(0.0, 8.0), "dust", Color("d8c9a8"), 0.26, 5.0, 24.0)
	match str(weapon.get("kind", "slash")):
		"slash":
			var half := 0.65 if weapon_id == "claw_gauntlet" else 0.95
			var stun := (0.12 if weapon_id == "hunting_knife" else 0.0) + bonus_stun
			var arc_angle := direction.angle() - 0.7 if stage == 1 else direction.angle()
			_spawn_fx(
				player.position + direction * 42.0, "slash", weapon.color, 0.3,
				12.0, reach, arc_angle
			)
			_spawn_slash_embers(player.position, direction, reach, Color("ffd08a"))
			_hit_enemies(player.position, reach, damage, player, stun, 0.0, arc_angle, half, stagger)
		"thrust":
			_spawn_fx(
				player.position + direction * 56.0, "slash", weapon.color, 0.28,
				8.0, reach, direction.angle()
			)
			_hit_enemies(player.position, reach, damage, player, bonus_stun, 0.0, direction.angle(), 0.34, stagger)
		"bolt":
			var bolt := SHProjectile.new()
			projectile_layer.add_child(bolt)
			bolt.configure(self, player.position + direction * 28.0, direction * 540.0, damage, weapon.color, "player", 8.0, 1.3, 1)
			_spawn_fx(player.position + direction * 22.0, "slash", weapon.color, 0.22, 8.0, 42.0, direction.angle())
		"smash":
			_spawn_fx(player.position, "ring", weapon.color, 0.38, 12.0, reach)
			_hit_enemies(player.position, reach, damage, player, 0.28 + bonus_stun, 0.0, 0.0, PI, stagger)
	# The spinning finisher adds a separate circular SlashVFX on top of the
	# body strip, never baked into the pixel art.
	if stage == 2:
		_spawn_fx(player.position, "ring", weapon.color, 0.42, 18.0, reach * 0.9)
		# Onda plana del remate: lee la perspectiva 2.5D en las baldosas.
		_spawn_fx(player.position + Vector2(0.0, 6.0), "wave", Color("f0c27a"), 0.32, 12.0, 76.0, 0.0, PICADA_ACHATAMIENTO)
		hitstop(0.04)
	_spawn_hit_burst(player.position + direction * reach * 0.55, stage == 2)


func _spawn_hit_burst(pos: Vector2, big: bool) -> void:
	# Sprite version of the hit flash, with additive blending and fade tween.
	var texture := SHData.vfx_frame("trails_hitburst", 1)
	if texture == null:
		return
	var fx := Sprite2D.new()
	fx.texture = texture
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.position = pos
	fx.rotation = rng.randf_range(-0.35, 0.35)
	fx.scale = Vector2.ONE * (0.32 if big else 0.24)
	fx.z_index = 12
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = material
	fx_layer.add_child(fx)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(fx, "scale", fx.scale * 1.35, 0.13)
	tween.tween_property(fx, "modulate:a", 0.0, 0.13)
	tween.chain().tween_callback(fx.queue_free)


func _use_innate() -> void:
	var char_id := SHState.current_character()
	var def: Dictionary = SHData.CHARACTERS[char_id]
	# Fase 3: dispara la habilidad del slot A (o la combinación A+B si procede).
	var trigger := ability_machine.trigger_action("sh_innate") if ability_machine != null else {}
	var combo_name := str(trigger.get("combo_name", ""))
	if not combo_name.is_empty():
		_spawn_floating_text(player.position + Vector2(0.0, -112.0), combo_name, Color("7fe5cf"), 16)
	innate_cd = float(def.innate_cooldown)
	player.play_pose("impact", 0.32)
	camera_shake = maxf(camera_shake, 4.0)
	var origin := player.position
	var signum := 1.0 if player.facing >= 0.0 else -1.0
	var tangent := Vector2(signum, 0.0)
	player.position.x = clampf(player.position.x + 170.0 * signum, zone_walk_rect.position.x + 18.0, zone_walk_rect.end.x - 18.0)
	_spawn_fx(origin, "trail", def.color, 0.36, 20.0, 120.0)
	_spawn_fx(origin, "wave", Color("ff9a4a"), 0.30, 16.0, 96.0, 0.0, PICADA_ACHATAMIENTO)
	_spawn_fx(player.position, "arc", def.color, 0.3, 16.0, 110.0, tangent.angle())
	var innate_hits := _hit_enemies(player.position, 130.0, 44.0 * _weapon_scale(), player, 0.0, 0.0, tangent.angle(), 1.25, 20.0)
	if innate_hits > 0:
		_add_brasa(BRASA_K)
	# Sinergia K: deja un filo de brasa unos segundos para el siguiente L o Picada.
	ember_edge_timer = EMBER_EDGE_TIME
	ember_edge_fx_timer = 0.0
	_show_banner(str(def.innate) + " · filo de brasa", 0.9)


func _use_weapon_skill() -> void:
	if player == null or not is_instance_valid(player) or player.en_el_aire:
		return
	var weapon_id := SHState.current_weapon()
	if not SHData.WEAPONS.has(weapon_id):
		weapon_id = WEAPON_IDS[0]
	var weapon: Dictionary = SHData.WEAPONS[weapon_id]
	# Fase 3: dispara la habilidad del slot B (o la combinación si procede).
	var trigger := ability_machine.trigger_action("sh_weapon") if ability_machine != null else {}
	var combo_name := str(trigger.get("combo_name", ""))
	if not combo_name.is_empty():
		_spawn_floating_text(player.position + Vector2(0.0, -112.0), combo_name, Color("7fe5cf"), 16)
	weapon_cd = float(weapon.skill_cooldown)
	_add_brasa(BRASA_L)
	var boosted := ember_edge_timer > 0.0
	var damage := (float(weapon.damage) * _weapon_scale()) * 2.0 * (EMBER_EDGE_MULT if boosted else 1.0)
	var stagger_mult := 1.35 if boosted else 1.0
	var direction := _current_facing_vector()
	var kind := str(weapon.get("kind", "slash"))
	var hits := 1
	var step := 0.0
	match kind:
		"slash":
			hits = 4 if weapon_id == "claw_gauntlet" else 3
			step = 0.11
		"thrust":
			hits = 3
			step = 0.13
		"bolt":
			hits = 5
			step = 0.055
		"smash":
			hits = 1
			step = 0.0
	weapon_skill_serial += 1
	var my_serial := weapon_skill_serial
	weapon_skill_active = true
	weapon_skill_elapsed = 0.0
	weapon_skill_cancel_at = 0.08 + float(maxi(0, hits - 1)) * step + 0.02
	var ember_col: Color = Color("ffb45a") if boosted else (weapon.color as Color)
	player.play_pose("windup", 0.20)
	camera_shake = maxf(camera_shake, 1.2)
	await get_tree().create_timer(0.08).timeout
	if my_serial != weapon_skill_serial or not gameplay_active or player == null or not is_instance_valid(player):
		return
	player.play_pose("impact", 0.30)
	camera_shake = maxf(camera_shake, 3.4)
	var first_hit := true
	match kind:
		"slash":
			# Claw chains four fast rakes; the other blades spin through three.
			for i: int in hits:
				if my_serial != weapon_skill_serial or not gameplay_active or player == null or not is_instance_valid(player):
					return
				var angle := direction.angle() + (float(i) - float(hits - 1) * 0.5) * 0.38
				_spawn_fx(player.position, "slash", ember_col, 0.3, 14.0, float(weapon.range) + 22.0, angle)
				_hit_enemies(
					player.position, float(weapon.range) + 22.0, damage * (0.42 if weapon_id != "claw_gauntlet" else 0.32),
					player, 0.0, 0.0, angle, 1.3, damage * 0.14 * stagger_mult
				)
				if first_hit:
					first_hit = false
					hitstop(0.04)
					_consume_ember_edge_if(boosted)
				await get_tree().create_timer(step).timeout
		"thrust":
			for i: int in 3:
				if my_serial != weapon_skill_serial or not gameplay_active or player == null or not is_instance_valid(player):
					return
				var angle := direction.angle() + (float(i) - 1.0) * 0.12
				var aim := Vector2.RIGHT.rotated(angle)
				_spawn_fx(player.position + aim * 60.0, "slash", ember_col, 0.25, 8.0, 210.0, angle)
				_hit_enemies(player.position, 210.0, damage * 0.5, player, 0.0, 0.0, angle, 0.3, damage * 0.16 * stagger_mult)
				if first_hit:
					first_hit = false
					hitstop(0.04)
					_consume_ember_edge_if(boosted)
				await get_tree().create_timer(0.13).timeout
		"bolt":
			for i: int in 5:
				if my_serial != weapon_skill_serial or not gameplay_active or player == null or not is_instance_valid(player):
					return
				var angle := direction.angle() + (float(i) - 2.0) * 0.17
				var aim := Vector2.RIGHT.rotated(angle)
				var bolt := SHProjectile.new()
				projectile_layer.add_child(bolt)
				bolt.configure(self, player.position, aim * 470.0, damage * 0.44, ember_col, "player", 9.0, 1.5, 2)
				if first_hit:
					first_hit = false
					hitstop(0.04)
					_consume_ember_edge_if(boosted)
				await get_tree().create_timer(0.055).timeout
		"smash":
			_spawn_fx(player.position, "ring", ember_col, 0.65, 18.0, 190.0)
			_hit_enemies(player.position, 190.0, damage * 1.25, player, 1.7, 1.2, 0.0, PI, damage * 0.4 * stagger_mult)
			hitstop(0.04)
			_consume_ember_edge_if(boosted)
	if my_serial == weapon_skill_serial:
		weapon_skill_active = false
	_show_banner(str(weapon.skill), 1.0)


func _consume_ember_edge_if(boosted: bool) -> void:
	if not boosted or ember_edge_timer <= 0.0:
		return
	ember_edge_timer = 0.0
	_spawn_fx(player.position + Vector2(0.0, -58.0), "ember", Color("ff9a4a"), 0.36, 12.0, 34.0, 0.0, 1.0, special_active)
	_spawn_fx(player.position + Vector2(0.0, 4.0), "wave", Color("ff9a4a"), 0.30, 12.0, 70.0, 0.0, PICADA_ACHATAMIENTO, special_active)
	_spawn_floating_text(player.position + Vector2(0.0, -108.0), "FILO DE BRASA", Color("ffb45a"), 15)


func _dash(direction: Vector2) -> void:
	if direction.length_squared() > 0.01:
		dash_direction = direction.normalized()
	else:
		dash_direction = Vector2(player.facing, 0.0)
	# Fase 3: Rodar de Niebla (slot B) o Retirada del Zorro si se combina.
	if ability_machine != null:
		var trigger := ability_machine.trigger_action("sh_dash")
		var combo_name := str(trigger.get("combo_name", ""))
		if not combo_name.is_empty():
			_spawn_floating_text(player.position + Vector2(0.0, -112.0), combo_name, Color("7fe5cf"), 16)
	dash_time = 0.16
	dash_cd = 1.5 * (build.dash_cd_mult() if build != null else 1.0)
	player.invuln = maxf(player.invuln, 0.24)
	player.play_pose("dash", 0.2)
	camera_shake = maxf(camera_shake, 2.2)
	player.flip_to(dash_direction.x)
	if dash_trail_sprite != null:
		dash_trail_sprite.texture = SHData.vfx_frame("trails_hitburst", 0)
		dash_trail_sprite.rotation = dash_direction.angle()
		dash_trail_sprite.visible = true
		dash_trail_timer = dash_time + 0.08
		_pulse_vfx(dash_trail_sprite, 0.30, 0.42, 0.24)
	_spawn_fx(player.position, "trail", SHData.PALETTE.jade, 0.3, 18.0, 70.0)
	_spawn_fx(player.position + Vector2(-dash_direction.x * 20.0, 16.0), "dust", Color("d8c9a8"), 0.45, 6.0, 28.0)
	# Estela direccional: chispas desfasadas hacia atrás, sin hoja nueva.
	for i: int in 3:
		var p := player.position - dash_direction * float(i + 1) * 22.0 + Vector2(0.0, -30.0 + float(i) * 8.0)
		_spawn_fx(p, "spark", Color("f6d7a0"), 0.24 - 0.04 * float(i), 6.0, 22.0, dash_direction.angle())


func _hit_enemies(
	origin: Vector2,
	radius: float,
	damage: float,
	source: SHActor,
	stun: float = 0.0,
	slow: float = 0.0,
	arc_center: float = 0.0,
	arc_half: float = PI,
	stagger: float = 0.0,
	depth_scale: float = -1.0
) -> int:
	var hits := 0
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		var to_enemy: Vector2 = enemy.position - origin
		# Tolerancia de profundidad: el eje Y (profundidad 2.5D) cuenta algo
		# menos que X para que un tajo visualmente cercano conecte. Desde el
		# aire se amplía un poco más para alcanzar astas/cabeza del ciervo.
		var scale_y := depth_scale
		if scale_y <= 0.0:
			scale_y = 0.85
			if source == player and player != null and player.en_el_aire:
				scale_y = 0.72
		var distance: float = Vector2(to_enemy.x, to_enemy.y * scale_y).length()
		if distance > radius + enemy.radius:
			continue
		if arc_half < PI - 0.01 and absf(_angle_delta(to_enemy.angle(), arc_center)) > arc_half:
			continue
		var hit_damage := damage
		var is_crit := false
		if source == player and build != null and rng.randf() < build.crit_chance():
			hit_damage *= build.crit_mult()
			is_crit = true
		var dealt: float = enemy.take_damage(hit_damage, source)
		if dealt <= 0.0:
			continue
		hits += 1
		if stun > 0.0:
			enemy.stun = maxf(enemy.stun, stun)
		if slow > 0.0:
			enemy.slow = maxf(enemy.slow, slow)
		if stagger > 0.0:
			_add_stagger(enemy, stagger)
		_spawn_fx(enemy.position, "spark", Color("efe2c4"), 0.22, 6.0, 26.0)
		_spawn_damage_number(
			enemy.position + Vector2(0.0, -enemy.radius * 2.0 - 14.0),
			dealt, Color("ff7a4a") if is_crit else (Color("ffb14a") if stagger > 0.0 and damage >= 15.0 else Color("fff1cf")), is_crit
		)
	return hits


## Aplica stagger al objetivo: los jefes llevan medidor propio (add_stagger);
## las bestias normales reciben un aturdimiento breve.
func _add_stagger(enemy: Node, amount: float) -> void:
	if enemy == null or not is_instance_valid(enemy) or amount <= 0.0:
		return
	if enemy.has_method("add_stagger"):
		enemy.add_stagger(amount)
	elif enemy is SHActor:
		var actor: SHActor = enemy
		actor.stun = maxf(actor.stun, 0.55)


func _angle_delta(a: float, b: float) -> float:
	return atan2(sin(a - b), cos(a - b))


func _nearest_enemy(origin: Vector2, max_distance: float) -> SHActor:
	var best: SHActor = null
	var best_distance := max_distance
	for enemy in enemies:
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		var distance := origin.distance_to(enemy.position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _spawn_fx(position: Vector2, shape: String, color: Color, lifetime: float, start_radius: float, end_radius: float, direction: float = 0.0, flatten_y: float = 1.0, always: bool = false) -> void:
	var fx := SHFx.new()
	if always:
		# Durante la especial el mundo está congelado: estos VFX siguen vivos.
		fx.process_mode = Node.PROCESS_MODE_ALWAYS
	fx_layer.add_child(fx)
	fx.configure(position, shape, color, lifetime, start_radius, end_radius, direction, flatten_y)


## Números de daño flotantes (suben y se desvanecen; no pausan nada).
func _spawn_damage_number(at: Vector2, amount: float, color: Color, big: bool = false) -> void:
	var label := Label.new()
	label.text = "%d" % int(round(amount))
	label.add_theme_font_size_override("font_size", 26 if big else 19)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("2a1a10"))
	label.add_theme_constant_override("outline_size", 5 if big else 4)
	label.z_index = 42
	label.position = at + Vector2(rng.randf_range(-18.0, -6.0), -18.0)
	if special_active:
		label.process_mode = Node.PROCESS_MODE_ALWAYS
	fx_layer.add_child(label)
	var tw := _special_tween().set_parallel(true) if special_active else create_tween().set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y - (42.0 if big else 30.0), 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.58).set_delay(0.22)
	tw.chain().tween_callback(label.queue_free)


## Texto flotante breve ("SALTO", "FILO DE BRASA") sin pausar el combate.
func _spawn_floating_text(at: Vector2, text: String, color: Color, size: int = 16) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("2a1a10"))
	label.add_theme_constant_override("outline_size", 4)
	label.z_index = 41
	label.position = at + Vector2(-44.0, -size)
	if special_active:
		label.process_mode = Node.PROCESS_MODE_ALWAYS
	fx_layer.add_child(label)
	var tw := _special_tween().set_parallel(true) if special_active else create_tween().set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y - 26.0, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.62).set_delay(0.28)
	tw.chain().tween_callback(label.queue_free)


## Micro-hitstop sin pausar el árbol: congela la simulación de juego unos
## fotogramas (remate/L 0.04 s, picada 0.05 s, stagger 0.08 s).
func hitstop(duration: float) -> void:
	hitstop_timer = maxf(hitstop_timer, duration)


func en_hitstop() -> bool:
	return hitstop_timer > 0.0


## Aviso único por ataque cuando Haniko libra una onda saltable por altura.
func _notify_air_dodge(attack_id: String, at: Vector2) -> void:
	var token := attack_id
	if token.is_empty():
		var now := Time.get_ticks_msec()
		if now - _dodge_feedback_ms < 350:
			return
		_dodge_feedback_ms = now
	else:
		if token == _dodge_feedback_token:
			return
		_dodge_feedback_token = token
	# Salto sobre un ataque: carga Brasa (+15) una sola vez por ataque.
	_on_attack_evaded("salto", token)
	var ground := Vector2(at.x, at.y + 4.0)
	_spawn_fx(ground, "wave", Color("9fe0c8"), 0.30, 10.0, 58.0, 0.0, PICADA_ACHATAMIENTO)
	_spawn_fx(ground, "spark", Color("f4e2a8"), 0.22, 8.0, 34.0)
	var top := at.y - (player.z_height if player != null and is_instance_valid(player) else 0.0) - 88.0
	_spawn_floating_text(Vector2(at.x, top), "SALTO", Color("f4f0d8"), 17)


func _spawn_enemy(type_id: String = "") -> void:
	var zone_def: Dictionary = SHData.ZONES[zone]
	var types: Array = zone_def.get("enemies", ["rabbit"])
	if type_id.is_empty() or not SHData.ENEMIES.has(type_id):
		type_id = str(types[rng.randi_range(0, types.size() - 1)])
	if not SHData.ENEMIES.has(type_id):
		return
	var def: Dictionary = SHData.ENEMIES[type_id]
	var enemy := SHActor.new()
	actor_layer.add_child(enemy)
	var frame0 := SHData.enemy_frame(type_id, 0)
	var frame1 := SHData.enemy_frame(type_id, 1)
	enemy.configure(
		self, "enemy", type_id, str(def.name), frame0,
		float(def.hp), float(def.speed), float(def.damage), float(def.scale), def.color
	)
	enemy.enemy_frames = [frame0, frame1]
	var enemy_cell: Vector2 = (SHEnemyAnim.ANIMS.get(type_id, {}) as Dictionary).get("cell", Vector2(400, 400)) as Vector2
	enemy.sprite.position.y = -(enemy_cell.y * 0.5 - 28.0) * float(def.scale)
	enemy.path_locked = false
	enemy.lane_enabled = true
	enemy.lane_rect = zone_walk_rect
	enemy.lane_rects = zone_walk_rects.duplicate()
	enemy.attack_kind = str(def.get("attack_kind", ""))
	enemy.attack_speed = float(def.get("attack_speed", 300.0))
	enemy.attack_duration = float(def.get("attack_duration", 0.4))
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var spawn_point := _clamp_point_to_lane(player.position + Vector2(side * rng.randf_range(360.0, 520.0), rng.randf_range(-20.0, 20.0)))
	if spawn_point.distance_to(player.position) < 150.0:
		spawn_point = _clamp_point_to_lane(player.position + Vector2(-side * 260.0, 0.0))
	enemy.position = spawn_point
	enemy.target = player
	enemies.append(enemy)


func _spawn_boss() -> void:
	if boss_alive:
		return
	boss_spawned = true
	var arena := zone_walk_rect
	var spawn_at := Vector2(arena.end.x - 120.0, arena.position.y + arena.size.y * 0.55)
	var guardian := SHBoss.new()
	actor_layer.add_child(guardian)
	guardian.setup(self, player, spawn_at)
	guardian.capa_telegraphs = capa_telegraphs
	boss = guardian
	boss_alive = true
	boss_hp_prev_ratio = 1.0
	if boss_hp_trail != null:
		boss_hp_trail.set_size(Vector2(408, 28))
	enemies.append(guardian)
	_show_banner("El Ciervo Guardián de la Cascada despierta.", 2.8)
	_spawn_fx(spawn_at + Vector2(0, -30), "ring", SHData.PALETTE.coral, 0.7, 20.0, 170.0)
	_fade_intro_to_boss_hud()


func _fade_intro_to_boss_hud() -> void:
	await get_tree().create_timer(2.2, true, false, true).timeout
	if boss == null or not is_instance_valid(boss) or not boss.alive or boss_hud == null:
		return
	if banner != null:
		var out_tween := create_tween()
		out_tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	boss_hud.visible = true
	var in_tween := create_tween()
	in_tween.tween_property(boss_hud, "modulate:a", 1.0, 0.35)


func on_boss_defeated(guardian: Node) -> void:
	boss_alive = false
	boss_spawned = false
	boss = null
	_boss_death_clock = 0.0
	_chest_spawned = false
	enemies.erase(guardian)
	kills += 1
	SHState.record_kill()
	SHState.save()
	_notify_combat_end_for_st()
	_spawn_hit_burst(guardian.position + Vector2(0, -60), true)
	# La barra del Guardián se apaga con calma mientras su cuerpo se purifica.
	if boss_hud != null:
		var hud_tw := create_tween()
		hud_tw.tween_property(boss_hud, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		hud_tw.tween_callback(func() -> void: boss_hud.visible = false)
	_show_banner("El Ciervo Guardián se disuelve en luz. La salida Sur queda libre.", 3.0)


func enemy_strike(enemy: SHActor, target: SHActor) -> void:
	if not is_instance_valid(enemy) or not is_instance_valid(target):
		return
	enemy.telegraph = 0.0
	var def: Dictionary = SHData.ENEMIES.get(enemy.actor_id, {})
	if def.has("attack_kind"):
		# Reusable beast AI: leap (rabbit) or low charge (boar).
		enemy.attacking = true
		enemy.attack_timer = float(def.get("attack_duration", 0.4))
		enemy.attack_duration = float(def.get("attack_duration", 0.4))
		enemy.attack_speed = float(def.get("attack_speed", 300.0))
		enemy.attack_hit_done = false
		var diff := target.position - enemy.position
		enemy.attack_dir = Vector2(signf(diff.x) if absf(diff.x) > 1.0 else enemy.facing, clampf(diff.y / 140.0, -0.45, 0.45)).normalized()
		enemy.flip_to(enemy.attack_dir.x)
		enemy.cooldown = float(def.get("attack_cooldown", 1.2))
		return
	_apply_enemy_hit(enemy, enemy.base_damage, Vector2.ZERO)


## Golpe enemigo sobre Haniko. Verifica AMBAS condiciones: solape en el plano
## X/Y (lo hace quien llama) y z_height < z_max_impacto. Devuelve true si el
## golpe se resolvió (daño aplicado). Si Haniko está por encima del ataque,
## dispara el aviso de "SALTO" una sola vez por ataque.
func _apply_enemy_hit(
	enemy: Node,
	amount: float,
	knockback: Vector2,
	z_max_impacto: float = 9999.0,
	attack_id: String = ""
) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	# Durante Lluvia de Brasas: invulnerable e inmune a knockback.
	if special_active:
		return false
	if dash_time > 0.0:
		_on_attack_evaded("esquiva", attack_id)
		return false
	if player.z_height >= z_max_impacto:
		_notify_air_dodge(attack_id, player.position)
		return false
	if player.invuln > 0.0:
		return false
	var mitigated := amount * (1.0 - build.mitigation()) if build != null else amount
	# Fase 3: Guardia de Raíz reduce el daño entrante y no aplica knockback.
	var guarding := guard_active and dash_time <= 0.0
	if guarding:
		mitigated *= 0.45
		var dealt_guard := player.take_damage(mitigated, enemy)
		if dealt_guard > 0.0:
			player.invuln = maxf(player.invuln, IFRAMES_TRAS_GOLPE * 0.6)
			_add_brasa(BRASA_DANO * 1.5)
			_spawn_floating_text(player.position + Vector2(0.0, -90.0), "GUARDIA", Color("7fe5cf"), 14)
			_spawn_fx(player.position + Vector2(0.0, -34.0), "ring", Color("7fe5cf"), 0.28, 8.0, 44.0)
		return dealt_guard > 0.0
	var dealt := player.take_damage(mitigated, enemy)
	if dealt <= 0.0:
		return false
	# I-frames breves tras recibir golpe: evita daño múltiple instantáneo.
	player.invuln = maxf(player.invuln, IFRAMES_TRAS_GOLPE)
	_add_brasa(BRASA_DANO)
	_spawn_fx(player.position + Vector2(0.0, -player.z_height - 26.0), "spark", SHData.PALETTE.coral, 0.24, 8.0, 38.0)
	player.play_pose("hurt", 0.28)
	if knockback.length_squared() > 0.0:
		player.position += knockback.normalized() * 14.0
		player.position = _clamp_point_to_lane(player.position)
	camera_shake = maxf(camera_shake, 4.2)
	_spawn_damage_number(player.position + Vector2(0.0, -player.z_height - 82.0), dealt, Color("ff8f7a"), false)
	return true


func resolve_projectile(projectile: SHProjectile) -> void:
	if not is_instance_valid(projectile):
		return
	if projectile.faction == "player":
		for enemy in enemies:
			if not is_instance_valid(enemy) or not enemy.alive:
				continue
			var id: int = enemy.get_instance_id()
			if projectile.has_hit(id):
				continue
			if projectile.position.distance_to(enemy.position) <= projectile.radius + enemy.radius:
				var dealt: float = enemy.take_damage(projectile.damage, player)
				if dealt > 0.0:
					_spawn_damage_number(enemy.position + Vector2(0.0, -enemy.radius * 2.0 - 14.0), dealt, Color("fff1cf"), false)
				if projectile.slow_on_hit > 0.0:
					enemy.slow = maxf(enemy.slow, projectile.slow_on_hit)
				if projectile.stun_on_hit > 0.0:
					enemy.stun = maxf(enemy.stun, projectile.stun_on_hit)
				_spawn_fx(projectile.position, "spark", projectile.color, 0.25, 6.0, 30.0)
				projectile.register_hit(id)
				if not is_instance_valid(projectile):
					return
	elif is_instance_valid(player) and projectile.position.distance_to(player.position) <= projectile.radius + player.radius:
		# Proyectiles rúnicos a altura de pecho/cabeza: no se saltan.
		if player.z_height >= projectile.z_max_impacto:
			if not projectile.dodge_notified:
				projectile.dodge_notified = true
				_notify_air_dodge(projectile.attack_id, player.position)
		else:
			_apply_enemy_hit(null, projectile.damage, Vector2.ZERO, projectile.z_max_impacto, projectile.attack_id)
			projectile.queue_free()


func on_actor_died(actor: SHActor) -> void:
	if actor == player:
		# Keep the same actor instance alive: the knock-down frame plays, then
		# the hunter gets back up on the trail. Freeing the player used to stop
		# _process permanently and soft-lock the run.
		actor.alive = true
		actor.hp = actor.max_hp
		actor.position = Vector2(zone_walk_rect.position.x + 110.0, zone_walk_rect.position.y + zone_walk_rect.size.y * 0.55)
		actor.invuln = 1.6
		# Vuelve al suelo limpia: sin z_height, sin picada y sin ataque colgado.
		actor.z_height = 0.0
		actor.z_vel = 0.0
		actor.en_el_aire = false
		actor.air_anim_frame = -1
		actor.visual_squash = Vector2.ONE
		actor.visual_lean = 0.0
		actor.visual_lean_target = 0.0
		actor.play_pose("down", 0.75)
		attack_busy = false
		pending_attack = {}
		_reset_player_action_state()
		_show_banner("La voz vuelve al claro. Sigue peleando.", 2.2)
		return
	if actor.kind != "enemy":
		return
	enemies.erase(actor)
	if director != null:
		director.notify_death(actor)
	_spawn_loot(actor)
	SHState.record_kill()
	kills += 1
	if kills % 5 == 0:
		SHState.save()
	_spawn_fx(actor.position, "spark", actor.accent, 0.5, 10.0, 80.0)
	if actor.actor_id == "king":
		_show_banner("El Rey Hueco perdió su última palabra.", 3.2)


# -----------------------------------------------------------------------------
# HUD / overlays
# -----------------------------------------------------------------------------

func _show_banner(text: String, duration: float) -> void:
	if banner == null:
		return
	banner.text = text
	banner.visible = true
	banner.modulate.a = 1.0
	banner_timer = duration


func _refresh_hud() -> void:
	if player == null:
		return
	var char_id := SHState.current_character()
	var char_def: Dictionary = SHData.CHARACTERS[char_id]
	var weapon_id := SHState.current_weapon()
	var weapon_def: Dictionary = SHData.WEAPONS[weapon_id]

	if char_id == "haniko":
		character_portrait.texture = SHData.haniko_idle_frame()
	else:
		character_portrait.texture = SHData.tex(str(char_def.texture))
	character_name.text = str(char_def.name)
	character_title.text = str(char_def.title)
	hp_bar.max_value = player.max_hp
	hp_bar.value = player.hp
	hp_label.text = "%d / %d" % [ceili(player.hp), ceili(player.max_hp)]
	# Barra fina de Brasa bajo la vida + tarjeta U de la especial.
	var brasa_ratio := clampf(brasa_actual / BRASA_MAX, 0.0, 1.0)
	var especial_lista := brasa_actual >= BRASA_MAX - 0.001 and brasa_lock_timer <= 0.0 and not special_active
	if brasa_bar != null:
		brasa_bar.value = brasa_ratio * 100.0
	if brasa_caption != null:
		if especial_lista:
			brasa_caption.text = "Brasa %d / %d  ·  U lista" % [int(round(brasa_actual)), int(BRASA_MAX)]
		else:
			brasa_caption.text = "Brasa %d / %d" % [int(round(brasa_actual)), int(BRASA_MAX)]
		brasa_caption.add_theme_color_override("font_color", Color("b34a1e") if especial_lista else Color("7a4a22"))
	if brasa_bar_fill != null:
		brasa_bar_fill.bg_color = Color("ff8a3a") if especial_lista else Color("e0a24a")
	if cd_especial != null:
		var special_name := str(char_def.get("special", "Lluvia de Brasas"))
		if special_active:
			cd_especial.text = "U: %s — ¡activa!" % special_name
		elif brasa_lock_timer > 0.0:
			cd_especial.text = "U: %s — recarga %.1fs" % [special_name, brasa_lock_timer]
		elif especial_lista:
			cd_especial.text = "U: %s — lista" % special_name
		else:
			cd_especial.text = "U: %s — %d%%" % [special_name, int(brasa_actual)]
		cd_especial.add_theme_color_override("font_color", Color("b34a1e") if especial_lista else Color("4b382d"))
	if especial_bar != null:
		especial_bar.value = (1.0 if special_active else brasa_ratio) * 100.0
	if especial_bar_fill != null:
		especial_bar_fill.bg_color = Color("ff8a3a") if (especial_lista or special_active) else Color("e0a24a")

	weapon_icon.texture = SHData.tex(str(weapon_def.icon))
	weapon_name.text = str(weapon_def.name)
	weapon_skill.text = "L: " + str(weapon_def.skill)
	cd_weapon.text = _cooldown_text(weapon_cd)

	zone_label.text = "%s  ·  %d/%d" % [str(SHData.ZONES[zone].name), zone + 1, SHData.ZONES.size()]
	kills_label.text = "Espíritus devueltos: %d" % kills

	if ember_edge_timer > 0.0:
		cd_innate.text = "K: %s — filo %.1fs" % [str(char_def.innate), ember_edge_timer]
	else:
		cd_innate.text = "K: %s — %s" % [str(char_def.innate), _cooldown_text(innate_cd)]
	cd_run.text = "Shift: correr" if player.running else "Shift: correr (caminando)"
	cd_dash.text = "Ctrl: esquiva — %s" % _cooldown_text(dash_cd)
	# Barrido de recarga en las tarjetas K y L (lleno = listo). El texto se mantiene.
	if innate_cd_bar != null:
		var k_total := maxf(0.01, float(char_def.innate_cooldown))
		innate_cd_bar.value = clampf(1.0 - innate_cd / k_total, 0.0, 1.0) * 100.0
	if weapon_cd_bar != null:
		var l_total := maxf(0.01, float(weapon_def.skill_cooldown))
		weapon_cd_bar.value = clampf(1.0 - weapon_cd / l_total, 0.0, 1.0) * 100.0
	if innate_bar_fill != null:
		innate_bar_fill.bg_color = Color("ff9a4a") if ember_edge_timer > 0.0 else Color("e0a24a")
	if weapon_bar_fill != null:
		weapon_bar_fill.bg_color = Color("ffb45a") if ember_edge_timer > 0.0 else Color("7fbf9a")
	if boss_hud != null and boss_hud.visible and boss != null and is_instance_valid(boss):
		var ratio := clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		var target_tex := SHData.tex(SHData.ART + ("ui/barra_jefe_fase2_turquesa.png" if boss.phase2 else "ui/barra_jefe_fase1_roja.png"))
		if boss_hp_bar.texture != target_tex:
			boss_hp_bar.texture = target_tex
			boss_hp_trail.texture = target_tex
			boss_hp_trail.modulate = Color(0.75, 1.0, 1.0, 0.85) if boss.phase2 else Color(1.0, 0.86, 0.65, 0.85)
			var pulse := create_tween()
			pulse.tween_property(boss_hud_emblem, "scale", Vector2(1.45, 1.45), 0.16)
			pulse.tween_property(boss_hud_emblem, "scale", Vector2.ONE, 0.35)
		boss_hp_bar.set_size(Vector2(408.0 * ratio, 28.0))
		if ratio < boss_hp_prev_ratio - 0.001:
			if boss_hp_tween != null and boss_hp_tween.is_valid():
				boss_hp_tween.kill()
			boss_hp_tween = create_tween()
			boss_hp_tween.tween_interval(0.18)
			boss_hp_tween.tween_property(boss_hp_trail, "size:x", 408.0 * ratio, 0.38)
			if boss_hp_prev_ratio - ratio >= 0.05:
				boss_hp_tween.parallel().tween_property(boss_hp_bar, "position:x", 432.0, 0.05)
				boss_hp_tween.parallel().tween_property(boss_hp_bar, "position:x", 436.0, 0.12).set_delay(0.05)
		elif ratio > boss_hp_prev_ratio + 0.001:
			boss_hp_trail.set_size(Vector2(408.0 * ratio, 28.0))
		boss_hp_prev_ratio = ratio


func _cooldown_text(value: float) -> String:
	return "lista" if value <= 0.0 else "%.1fs" % value


func _toggle_equipment() -> void:
	equipment_overlay.visible = not equipment_overlay.visible
	if equipment_overlay.visible:
		_refresh_equipment()


func _refresh_equipment() -> void:
	_clear_container(equipment_list)
	var current_weapon := SHState.current_weapon()
	for id: String in WEAPON_IDS:
		var def: Dictionary = SHData.WEAPONS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := _texture_rect(SHData.tex(str(def.icon)), Vector2(52, 52))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)
		var info := VBoxContainer.new()
		info.add_child(_label(str(def.name) + ("  ·  EQUIPADA" if id == current_weapon else ""), 17, Color("4b382d")))
		info.add_child(_label("Ataque: " + str(def.description), 12, Color("6b6558")))
		info.add_child(_label("Habilidad L: " + str(def.skill), 12, Color("7f6550")))
		row.add_child(info)
		var button := _button("Equipar", 140)
		button.set_meta("weapon_id", id)
		button.pressed.connect(_on_equip_weapon.bind(button))
		row.add_child(button)
		equipment_list.add_child(row)

	var slots := ["amulet", "mantle", "greaves"]
	for slot: String in slots:
		var current_item := SHState.equipped(slot)
		var label_text := slot.capitalize() + ": "
		if current_item.is_empty():
			label_text += "vacío"
		else:
			var item: Dictionary = SHData.EQUIPMENT[current_item]
			label_text += str(item.name) + "  (" + str(item.bonus) + ")"
		var row := HBoxContainer.new()
		row.add_child(_label(label_text, 14, Color("4b382d")))
		var button := _button("Cambiar", 140)
		button.set_meta("slot", slot)
		button.pressed.connect(_on_cycle_equipment.bind(button))
		row.add_child(button)
		equipment_list.add_child(row)


func _on_equip_weapon(button: Button) -> void:
	var id := str(button.get_meta("weapon_id"))
	SHState.set_weapon(id)
	_apply_weapon_visuals()
	_refresh_equipment()
	_refresh_hud()
	_show_banner(str(SHData.WEAPONS[id].name) + " lista.", 1.2)


func _on_cycle_equipment(button: Button) -> void:
	var slot := str(button.get_meta("slot"))
	var options: Array = [""]
	for id: String in SHData.EQUIPMENT:
		options.append(id)
	var current := SHState.equipped(slot)
	var index := options.find(current)
	var next_item := str(options[(index + 1) % options.size()])
	SHState.set_equipment(slot, next_item)
	_refresh_equipment()
	if player != null:
		var bonuses: Dictionary = SHState.equipment_bonuses()
		var ratio := clampf(player.hp / player.max_hp, 0.0, 1.0)
		player.max_hp = SHData.CHARACTERS[SHState.current_character()].hp + float(bonuses.hp)
		player.hp = player.max_hp * ratio
		player.speed = SHData.CHARACTERS[SHState.current_character()].speed * float(bonuses.speed)
	_show_banner("Equipo actualizado.", 1.1)


func _clear_container(container: VBoxContainer) -> void:
	while container.get_child_count() > 0:
		var child := container.get_child(0)
		container.remove_child(child)
		child.queue_free()
