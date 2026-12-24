extends SceneTree

## Headless smoke test for the 2.5D lane build: boots the real game, checks
## walk/Shift-run, lane clamping, real jump (ground plane vs z_height),
## height-classified boss attacks, aerial slash / Ember Dive, buffered combo
## with recovery cancels, portals and enemy sheets.

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("SMOKE_FAIL: " + message)
		quit(1)


func _in_lane(actor, game: Node2D) -> bool:
	var r: Rect2 = game.zone_walk_rect
	return (
		actor.position.x >= r.position.x - 1.0 and actor.position.x <= r.end.x + 1.0
		and actor.position.y >= r.position.y - 1.0 and actor.position.y <= r.end.y + 1.0
	)


## Steppa manual y determinista del bucle real de juego (sin avanzar frames).
func _manual_frame(game, dt: float) -> void:
	game._process(dt)
	if game.player != null and is_instance_valid(game.player):
		game.player._process(dt)


## Steppa manual de la simulación del jefe y sus proyectiles/VFX (sin bucle de juego).
func _manual_step(game, dt: float) -> void:
	game.hitstop_timer = maxf(0.0, game.hitstop_timer - dt)
	game._update_jump_physics(dt)
	if game.player != null and is_instance_valid(game.player):
		game.player._process(dt)
	if game.boss != null and is_instance_valid(game.boss):
		game.boss._process(dt)
	for child in game.projectile_layer.get_children():
		if is_instance_valid(child) and child.get_script() != null and child.has_method("_process"):
			child._process(dt)
	for child in game.fx_layer.get_children():
		if is_instance_valid(child) and child.get_script() != null and child.has_method("_process"):
			child._process(dt)


## Steppa manual del bucle real de juego + jefe + proyectiles + VFX (sin avanzar
## frames de motor). Se usa para la línea de tiempo de la especial.
func _manual_frame_full(game, dt: float) -> void:
	_manual_frame(game, dt)
	if game.boss != null and is_instance_valid(game.boss):
		game.boss._process(dt)
	for child in game.projectile_layer.get_children():
		if is_instance_valid(child) and child.get_script() != null and child.has_method("_process"):
			child._process(dt)
	for child in game.fx_layer.get_children():
		if is_instance_valid(child) and child.get_script() != null and child.has_method("_process"):
			child._process(dt)


func _reset_duel(game, boss, boss_pos: Vector2, player_pos: Vector2, phase2: bool = false) -> void:
	var player = game.player
	game._reset_player_action_state()
	game.attack_busy = false
	game.pending_attack = {}
	game.attack_cd = 0.0
	game.combo_stage = 0
	game.combo_reset = 0.0
	game.dash_time = 0.0
	game.camera_shake = 0.0
	game.last_attack_impact_frame = -1
	player.cancel_attack()
	player.position = player_pos
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	player.air_anim_frame = -1
	player.visual_squash = Vector2.ONE
	player.visual_lean = 0.0
	player.visual_lean_target = 0.0
	player.moving = false
	player.motion = Vector2.ZERO
	player.invuln = 0.0
	player.flash = 0.0
	player.alive = true
	player.hp = player.max_hp
	player.flip_to(1.0)
	boss.position = boss_pos
	boss.hp = boss.max_hp
	boss.phase2 = phase2
	boss.alive = true
	boss.state = SHBoss.State.CHASE
	boss._cargando = false
	boss._hit_done = false
	boss._attack_fired = false
	boss._hitstop_timer = 0.0
	boss._stagger_meter = 0.0
	boss.anim_player.speed_scale = 1.0
	boss.flip_to(-1.0)
	boss.cooldown = 99.0
	# Limpia proyectiles y VFX del escenario anterior (sin esperar frames).
	for child in game.projectile_layer.get_children():
		game.projectile_layer.remove_child(child)
		child.queue_free()
	for child in game.fx_layer.get_children():
		game.fx_layer.remove_child(child)
		child.queue_free()


## Ejecuta un ataque del jefe contra Haniko que solo salta (sin moverse en Y
## ni usar Ctrl). mode: "timed" (salta en jump_lead), "projectile" (salta
## cuando el proyectil está a <=130 px) o "geiser" (sube a la columna y salta).
func _run_boss_attack(game, boss, attack_name: String, jump_lead: float, mode: String, max_t: float, phase2: bool = false) -> Dictionary:
	var player = game.player
	boss.phase2 = phase2
	boss._start_attack(attack_name)
	boss.cooldown = 99.0
	var dt := 1.0 / 60.0
	var t := 0.0
	var hp_before: float = player.hp
	var hit := false
	var z_at_hit := -1.0
	var z_at_fire := -1.0
	var jumped := false
	var pending_jump_at := -1.0
	var geyser_placed := false
	while t < max_t:
		t += dt
		if mode == "timed" and not jumped and t >= jump_lead:
			game._start_jump(Vector2.ZERO)
			jumped = true
		elif mode == "projectile" and not jumped:
			for child in game.projectile_layer.get_children():
				if is_instance_valid(child) and child.get("z_max_impacto") != null and child.position.distance_to(player.position) <= 130.0:
					game._start_jump(Vector2.ZERO)
					jumped = true
					break
		_manual_step(game, dt)
		if mode == "geiser" and boss._attack_fired and not geyser_placed:
			geyser_placed = true
			var g = null
			for child in game.fx_layer.get_children():
				if is_instance_valid(child) and child.get_script() != null and child.get("z_max_impacto") != null:
					g = child
					break
			if g != null:
				player.position = g.position
				pending_jump_at = t + 0.06
		if pending_jump_at > 0.0 and not jumped and t >= pending_jump_at:
			game._start_jump(Vector2.ZERO)
			jumped = true
		if boss._attack_fired and z_at_fire < 0.0:
			z_at_fire = player.z_height
		if player.hp < hp_before - 0.001:
			hit = true
			z_at_hit = player.z_height
			break
	return {
		"hit": hit, "hp_before": hp_before, "hp_after": player.hp,
		"z_at_hit": z_at_hit, "z_at_fire": z_at_fire, "t": t,
		"token": game._dodge_feedback_token,
	}


## Ejecuta la especial hasta el remate y devuelve daño y stagger del remate.
## charge_boss: el jefe está en CARGA al llegar el remate; ember: filo de K activo.
func _run_special_to_remate(game, boss, boss_pos: Vector2, player_pos: Vector2, charge_boss: bool, ember: bool) -> Dictionary:
	_reset_duel(game, boss, boss_pos, player_pos)
	game.set_process(false)
	game.brasa_actual = 100.0
	game.brasa_lock_timer = 0.0
	game._start_special()
	# Aísla el remate de la línea de tiempo: así los meteoros previos no
	# contaminan la medida de daño/stagger del golpe final.
	game.ember_edge_timer = 4.0 if ember else 0.0
	boss.state = SHBoss.State.CARGA if charge_boss else SHBoss.State.CHASE
	boss._cargando = charge_boss
	boss._timer = 99.0
	boss._stagger_meter = 0.0
	var hp_before: float = boss.hp
	game._special_remate()
	var result := {
		"dealt": hp_before - boss.hp,
		"stagger": boss._stagger_meter,
		"ember_left": game.ember_edge_timer,
	}
	game._cancel_special()
	return result


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/soulhunters/main.tscn") as PackedScene
	_check(packed != null, "No se pudo cargar la escena principal")
	var game: Node2D = packed.instantiate() as Node2D
	root.add_child(game)
	var state: Node = root.get_node("SHState")
	state.reset_progress()
	await process_frame
	game.start_hunt()
	await process_frame
	await process_frame

	var player = game.player
	_check(player != null, "No se creó el jugador")
	# Fase 1: Player = CharacterBody2D + Area2D Hitbox/Hurtbox + Y-sort.
	_check(player is CharacterBody2D, "El jugador no es CharacterBody2D")
	_check(player.body_shape != null and player.body_shape is CollisionShape2D, "Falta CollisionShape2D del body")
	_check(player.hurtbox != null and player.hurtbox is Area2D and player.hurtbox.monitoring, "Falta Hurtbox (Area2D) activa")
	_check(player.hitbox != null and player.hitbox is Area2D and not player.hitbox.monitoring, "La Hitbox debe estar apagada fuera del impacto")
	_check(player.anim_player != null and player.anim_player is AnimationPlayer, "Falta AnimationPlayer del jugador")
	_check(player.weapon_pivot != null and player.weapon_pivot.name == "WeaponAnchor", "Falta WeaponAnchor (Marker2D)")
	_check(player.shadow != null and player.shadow.get_parent() == player, "La sombra debe ser hija directa del CharacterBody2D (suelo)")
	_check(player.visual_pivot != null and player.visual_pivot.get_parent() == player, "Falta VisualPivot separado del suelo")
	_check(player.hurtbox.collision_layer != player.hitbox.collision_layer, "Hurtbox y Hitbox deben estar en capas físicas distintas")
	_check(player.y_perspective_factor > 0.0 and player.y_perspective_factor < 1.0, "El factor de perspectiva Y debe ser < 1")
	_check(game.actor_layer.y_sort_enabled, "El contenedor de entidades no tiene Y Sort Enabled")
	_check(ResourceLoader.exists("res://scenes/player/player.tscn"), "Falta la escena reutilizable scenes/player/player.tscn")
	_check(player.sheet_anims, "Haniko no usa el sistema de tiras animadas")
	# Fase 1: la Hitbox Area2D se enciende en el frame de impacto y se apaga al terminar.
	game.attack_busy = false
	game.attack_cd = 0.0
	game._basic_attack()
	game.player._animate_sprite(0.14)  # frame 3 = impacto
	_check(player.hitbox.monitoring, "La Hitbox no se activó en el frame de impacto")
	_check(player.hitbox_timer > 0.0, "La Hitbox no tiene ventana de impacto temporizada")
	game._on_actor_anim_event({"actor": player, "type": "attack_end", "frame": 4})
	_check(not player.hitbox.monitoring, "La Hitbox no se apagó al finalizar el ataque")
	player.deactivate_hitbox()
	# Fase 2: 11 clases de arma, combos débil/fuerte y ST por clase.
	_check(SHWeaponData.WeaponClass.size() == 11, "Deben existir 11 clases de arma Legend of Mana")
	var class_keys := ["espada", "espada_dos_manos", "hacha", "hacha_dos_manos", "martillo", "lanza", "baston", "guantes", "mangual", "daga", "arco"]
	var st_seen := {}
	for cls_i: int in SHWeaponData.WeaponClass.size():
		var cls_data: SHWeaponData = SHWeaponData.for_class(cls_i as SHWeaponData.WeaponClass)
		_check(cls_data != null, "Falta el .tres de la clase %d (%s)" % [cls_i, class_keys[cls_i]])
		_check(not cls_data.weak_combo.is_empty() and not cls_data.strong_combo.is_empty(), "La clase %s no define combo débil/fuerte" % class_keys[cls_i])
		_check(not cls_data.st_ids.is_empty(), "La clase %s no asocia una Técnica Especial" % class_keys[cls_i])
		_check(cls_data.strong_combo[0].is_heavy and cls_data.strong_combo[0].damage_mult > 1.0, "El ataque fuerte de %s no es más potente" % class_keys[cls_i])
		st_seen[cls_data.st_id()] = true
	_check(st_seen.size() >= 10, "Faltan Técnicas Especiales únicas por clase (%d)" % st_seen.size())
	# Fase 3: State Machine de 2 Abilities equipables + combinaciones.
	var am: SHAbilityStateMachine = game.ability_machine
	_check(am != null, "Falta SHAbilityStateMachine")
	_check(am.slot_a != null and am.slot_b != null, "Deben haber 2 Abilities equipadas")
	_check(am.slot_a.id == "paso_de_brasa" and am.slot_b.id == "tajo_de_la_cazadora", "Slots A/B por defecto incorrectos")
	_check(am.available_combos().size() >= 1, "No hay combinaciones disponibles con los slots equipados")
	# Combinación A+B: activar K (innate) y luego L (weapon) dentro de la ventana.
	am._clock = 10.0
	am.set_state("idle")
	var a_trig: Dictionary = am.trigger_action("sh_innate")
	_check(not bool(a_trig.get("combo", false)), "La primera habilidad no debe activar combo")
	var b_trig: Dictionary = am.trigger_action("sh_weapon")
	_check(bool(b_trig.get("combo", false)), "A+B no disparó la combinación Embestida de Colmillo")
	var merged: SHAbilityData = b_trig.get("ability")
	_check(merged != null and merged.id == "embestida_de_colmillo", "La combinación A+B resolvió a %s" % (merged.id if merged != null else "null"))
	_check(am.current_state == "lunge", "El estado tras la combinación A+B no es lunge")
	# Combo simultáneo Salto + Agacharse = Salto Alto.
	am.set_state("idle")
	var high := SHAbilityData.for_id("salto_alto")
	_check(high != null and high.state_id == "high_jump", "Falta el resource Salto Alto")
	# Guardia de Raíz reduce el daño recibido.
	game.guard_active = true
	player.invuln = 0.0
	var hp_before_guard: float = player.hp
	game._apply_enemy_hit(null, 20.0, Vector2.ZERO)
	var guard_dmg: float = hp_before_guard - player.hp
	game.guard_active = false
	player.invuln = 0.0
	_check(guard_dmg > 0.0 and guard_dmg < 20.0 * (1.0 - game.build.mitigation()), "Guardia de Raíz no mitigó el daño (%.2f)" % guard_dmg)
	player.hp = player.max_hp
	am.set_state("idle")
	_check(game.current_weapon_data != null, "No se cargó SHWeaponData del arma equipada")
	# Fase 4: ST desbloqueables por weapon_xp + ability_xp, y Land Creation.
	_check(SHSTData.all().size() == 11, "Deben existir 11 ST desbloqueables (%d)" % SHSTData.all().size())
	state.reset_progress()
	var espada_st: SHSTData = null
	for st: SHSTData in SHSTData.all():
		if st.id == "st_iai_del_alba":
			espada_st = st
	_check(espada_st != null, "Falta st_iai_del_alba")
	_check(not espada_st.is_unlocked(state.data["weapon_xp"], state.data["ability_xp"]), "La ST no debe estar desbloqueada al inicio")
	# 10 combates con espada + Embestida de Colmillo -> desbloquea Iai del Alba.
	game.current_weapon_data = SHWeaponData.for_class(SHWeaponData.WeaponClass.ESPADA)
	var just_unlocked: Array[String] = []
	for _i: int in 10:
		just_unlocked = state.record_combat_end(SHWeaponData.WeaponClass.ESPADA, ["embestida_de_colmillo", "tajo_de_la_cazadora"])
	_check(just_unlocked.has("st_iai_del_alba"), " weapon_xp/ability_xp no desbloqueó Iai del Alba (%s)" % str(just_unlocked))
	_check(state.weapon_xp("espada") >= 10 and state.ability_xp("embestida_de_colmillo") >= 5, "Contadores de uso incorrectos")
	_check((state.data.get("unlocked_st", []) as Array).has("st_iai_del_alba"), "La ST no quedó persistida en unlocked_st")
	# Land Creation: parcelas editables y adds/clona.
	var lm: SHLandManager = game.land_manager
	_check(lm != null and lm.plot_count() == SHData.ZONES.size(), "Faltan parcelas por defecto en LandManager")
	var base_plot: SHLandPlot = lm.current_plot()
	_check(base_plot != null and base_plot.biome == SHLandPlot.Biome.PRADERA, "La primera parcela no es PRADERA")
	var custom := SHLandPlot.new()
	custom.id = "land_prueba"
	custom.display_name = "Pradera de Prueba"
	var added: SHLandPlot = lm.add_plot(custom, 0)
	_check(added != null and lm.plot_count() == SHData.ZONES.size() + 1, "No se pudo añadir una parcela clonada")
	_check(added.backdrop == base_plot.backdrop and added.walk_rects.size() == base_plot.walk_rects.size(), "La parcela clonada no heredó el bioma base")
	_check(lm.select(1) == lm.plots[1], "No se pudo seleccionar una parcela")
	state.reset_progress()
	game._apply_weapon_visuals()
	print("stage: st-unlock-land-ok st=%s lands=%d" % [str(just_unlocked), lm.plot_count()])
	_check(game.weapon_class_data != null, "No se cargó la clase del arma equipada")
	_check(player.weapon_data != null, "SHActor no recibió weapon_data")
	player.deactivate_hitbox()
	_check(player.lane_enabled, "Haniko no está en el carril 2.5D")
	_check(player.sprite.texture is AtlasTexture, "Los fotogramas de Haniko no son AtlasTexture")
	_check(SHData.WEAPONS.size() == 3, "Deben existir tres cuchillos con sprite propio")
	_check(SHData.ZONES.size() == 5, "Deben existir cinco zonas conectadas")
	_check(SHBossUnified.PARTS.size() == 7, "El ciervo debe usar 7 sprites unificados")
	_check(SHBossUnified.PARTS["cabeza_cuello"].size.x > 100.0, "Falta la pieza unificada de cabeza y cuello")
	_check(SHVfxAnim.ANIMS.size() == 3, "Faltan las tres animaciones de VFX")
	_check(SHEnemyAnim.ANIMS.has("rabbit") and SHEnemyAnim.ANIMS.has("boar"), "Faltan las bestias nuevas")
	_check(SHData.enemy_frame("rabbit", 0) != null and SHData.enemy_frame("boar", 1) != null, "No se generan cuadros de enemigo")
	_check(not game.has_method("_create_companion"), "Queda lógica de mascota en el juego")
	_check(not InputMap.has_action("sh_capture") and not InputMap.has_action("sh_bond"), "Quedan acciones de captura/vínculo")
	_check(InputMap.has_action("sh_run") and InputMap.has_action("sh_dash"), "Faltan acciones de correr/esquivar")

	# Espacio = salto; J = ataque. Espacio ya no dispara el ataque básico.
	var space_event := InputEventKey.new()
	space_event.keycode = KEY_SPACE
	_check(InputMap.has_action("salto"), "Falta la acción 'salto'")
	_check(InputMap.action_has_event("salto", space_event), "Espacio no está mapeado a 'salto'")
	_check(not InputMap.action_has_event("sh_attack", space_event), "Espacio sigue mapeado a 'sh_attack'")

	# HUD: panel de controles con Espacio, en dos líneas y sin salirse del panel.
	_check(game.hints_label != null and game.hints_label.text.contains("Espacio saltar (J aire: ataque/picada)"), "El panel de controles no muestra el salto con Espacio")
	var hint_lines: PackedStringArray = game.hints_label.text.split("\n")
	_check(hint_lines.size() == 2, "El panel de controles debe seguir en dos líneas")
	var hint_font: Font = game.hints_label.get_theme_font("font")
	var hint_fs: int = game.hints_label.get_theme_font_size("font_size")
	var hint_max_w := 0.0
	for line: String in hint_lines:
		hint_max_w = maxf(hint_max_w, hint_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_fs).x)
	_check(hint_max_w <= 596.0, "El texto del panel de controles no cabe en 600 px (%.1f)" % hint_max_w)
	_check(game.innate_cd_bar != null and game.weapon_cd_bar != null, "Faltan las barras de cooldown de K y L")
	_check(game.cd_innate != null and game.cd_weapon != null, "Faltan los textos de las tarjetas K y L")
	print("stage: hud-hints-ok max_width=%.1f" % hint_max_w)

	# Walk by default; Shift makes Haniko run faster.
	var start_x: float = player.position.x
	Input.action_press("move_right")
	game._handle_input(0.25)
	var walk_delta: float = player.position.x - start_x
	_check(walk_delta > 10.0, "Haniko no avanza caminando")
	_check(not player.running, "No debería correr sin Shift")
	Input.action_press("sh_run")
	start_x = player.position.x
	game._handle_input(0.25)
	var run_delta: float = player.position.x - start_x
	_check(player.running, "Shift no activa la carrera")
	_check(run_delta > walk_delta * 1.4, "La carrera no es claramente más rápida que la caminata")
	Input.action_release("sh_run")
	Input.action_release("move_right")
	game._handle_input(0.02)

	# Lane clamp: cannot leave the walkable band.
	player.position.y = game.zone_walk_rect.end.y + 200.0
	await process_frame
	_check(player.position.y <= game.zone_walk_rect.end.y + 1.0, "Haniko salió del carril por abajo")
	player.position.y = game.zone_walk_rect.position.y - 200.0
	await process_frame
	_check(player.position.y >= game.zone_walk_rect.position.y - 1.0, "Haniko salió del carril por arriba")
	player.position = Vector2(game.zone_walk_rect.position.x + 300.0, game.zone_walk_rect.get_center().y)
	await process_frame
	print("stage: lane-ok")

	# -------------------------------------------------------------------------
	# Salto real: plano de suelo X/Y separado de z_height, sombra fija, física.
	# -------------------------------------------------------------------------
	game.set_process(false)
	game.spawn_timer = 999.0
	game._reset_player_action_state()
	game.attack_busy = false
	game.combo_stage = 0
	game.attack_cd = 0.0
	var dt := 1.0 / 60.0
	player.position = Vector2(500.0, 625.0)
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	player.air_anim_frame = -1
	player.visual_squash = Vector2.ONE
	player.visual_lean = 0.0
	player.visual_lean_target = 0.0
	var ground_pos: Vector2 = player.position
	var ground_y: float = player.position.y
	game._start_jump(Vector2.ZERO)
	_check(player.en_el_aire, "El salto no marcó en_el_aire")
	_check(player.z_height > 0.0 and player.z_vel > 0.0, "El salto no inició z_height/z_vel")
	_check(player.visual_squash.x < 0.9 and player.visual_squash.y > 1.1, "El despegue no aplicó squash & stretch (0.86, 1.15)")
	var apex_z := 0.0
	var apex_visual_y := 0.0
	var apex_shadow_scale := 1.0
	var apex_shadow_alpha := 1.0
	var air_time := 0.0
	var ground_moved := 0.0
	var apex_anim_frame := -1
	while player.en_el_aire and air_time < 2.0:
		_manual_frame(game, dt)
		air_time += dt
		ground_moved = maxf(ground_moved, player.position.distance_to(ground_pos))
		if player.z_height > apex_z:
			apex_z = player.z_height
			apex_visual_y = player.visual_pivot.position.y
			apex_shadow_scale = player.shadow.scale.x / player.shadow_base_scale.x
			apex_shadow_alpha = player.shadow.modulate.a
			apex_anim_frame = player.air_anim_frame
	_check(ground_moved < 0.01, "El salto movió la posición de suelo X/Y (%.2f px)" % ground_moved)
	_check(absf(player.position.y - ground_y) < 0.01, "La Y de suelo cambió durante el salto")
	_check(air_time >= 0.55 and air_time <= 0.67, "Duración de salto fuera de rango: %.3f s" % air_time)
	_check(apex_z >= 72.0 and apex_z <= 90.0, "Ápice de salto fuera de rango: %.1f px" % apex_z)
	_check(absf(apex_visual_y + apex_z) < 0.8, "El nodo visual no se desplazó -z_height (%.1f vs %.1f)" % [apex_visual_y, -apex_z])
	_check(apex_shadow_scale <= 0.62 and apex_shadow_scale >= 0.54, "La sombra no se encogió en el ápice: %.2f" % apex_shadow_scale)
	_check(apex_shadow_alpha <= 0.30 and apex_shadow_alpha >= 0.22, "La sombra no se aclaró en el ápice: %.2f" % apex_shadow_alpha)
	_check(absf(player.shadow.position.y - 20.0) < 0.01, "La sombra no quedó clavada en el plano del suelo")
	_check(player.z_index == 0 and is_equal_approx(player.position.y, ground_y), "El z_index/Y-sort cambió con la altura")
	_check(apex_anim_frame == 2 or apex_anim_frame == 1, "El salto no usó la tira aérea jump_side (frame %d)" % apex_anim_frame)
	_check(not player.en_el_aire and is_zero_approx(player.z_height), "Haniko no aterrizó")
	_check(game.coyote_timer > 0.0, "Fase 5: no se activó coyote time al aterrizar")
	# Fase 5: jump-cut — soltar Espacio en ascenso acorta el ápice del salto.
	# En headless no hay input activo, así que un salto from_input=true corta
	# el ascenso en el primer fotograma exactly como al soltar la tecla.
	game._start_jump(Vector2.ZERO, false, true)
	var cut_apex := 0.0
	var cut_seen := false
	var guard_t := 0.0
	while player.en_el_aire and guard_t < 2.0:
		_manual_frame(game, dt)
		guard_t += dt
		cut_apex = maxf(cut_apex, player.z_height)
		cut_seen = cut_seen or game.jump_cut_applied
	_check(cut_seen, "Fase 5: no se aplicó jump-cut con input real")
	_check(cut_apex < apex_z * 0.85, "Fase 5: jump-cut no acortó el salto (%.1f vs %.1f)" % [cut_apex, apex_z])
	_check(game.coyote_timer >= 0.0, "Fase 5: coyote_timer negativo")
	# Cámara: anticipación hacia la dirección de marcha (sin pulsar teclas).
	player.motion = Vector2(300.0, 0.0)
	for _i: int in 20:
		game._update_camera(dt)
	_check(game.camera_look_offset > 5.0, "Fase 5: la cámara no anticipó la marcha (%.2f)" % game.camera_look_offset)
	player.motion = Vector2.ZERO
	_check(player.visual_squash.x > 1.05 and player.visual_squash.y < 0.95, "El aterrizaje no aplicó squash & stretch (1.18, 0.82)")
	# Tras el aterrizaje la escala vuelve a su tamaño base.
	for _i: int in 30:
		_manual_frame(game, dt)
	_check(player.visual_squash.distance_to(Vector2.ONE) < 0.03, "La escala base no volvió a 1.0 tras aterrizar")
	print("stage: jump-physics-ok apex=%.1f air=%.3fs shadow=%.2f/%.2f" % [apex_z, air_time, apex_shadow_scale, apex_shadow_alpha])

	# Control aéreo parcial (~0.75x) con WASD.
	Input.action_press("move_right")
	player.position = Vector2(500.0, 625.0)
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	var ground_start_x: float = player.position.x
	_manual_frame(game, 0.1)
	var ground_step: float = player.position.x - ground_start_x
	game._start_jump(Vector2.ZERO)
	player.position = Vector2(500.0, 625.0)
	_manual_frame(game, 0.1)
	var air_step: float = player.position.x - 500.0
	Input.action_release("move_right")
	_check(ground_step > 10.0, "No se pudo medir el paso a pie")
	_check(absf((air_step / ground_step) - 0.75) < 0.06, "El control aéreo no es ~0.75x: %.2f" % (air_step / ground_step))
	player.moving = false
	game._handle_input(0.02)
	var guard := 0
	while player.en_el_aire and guard < 200:
		_manual_frame(game, dt)
		guard += 1

	# Buffer de salto (0.12 s): pulsar justo antes de aterrizar re-salta al tocar suelo.
	game._reset_player_action_state()
	player.position = Vector2(500.0, 625.0)
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	game._start_jump(Vector2.ZERO)
	guard = 0
	while player.en_el_aire and (player.z_vel > 0.0 or player.z_height > 14.0) and guard < 200:
		_manual_frame(game, dt)
		guard += 1
	_check(player.en_el_aire, "El buffer de salto se probó ya en el suelo")
	game.jump_buffer = game.JUMP_BUFFER
	guard = 0
	while player.en_el_aire and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_check(not player.en_el_aire, "No aterrizó antes de consumir el buffer de salto")
	_manual_frame(game, dt)
	_check(player.en_el_aire and player.z_vel > 0.0, "El salto bufferizado (0.12 s) no se ejecutó al aterrizar")
	guard = 0
	while player.en_el_aire and guard < 200:
		_manual_frame(game, dt)
		guard += 1
	# Buffer de J (0.15 s) pulsado justo antes de aterrizar -> ataque al tocar suelo.
	# (Si la picada siguiera disponible, J en descenso se convierte en Picada de
	# Brasa, que también impacta al tocar suelo; aquí se prueba la ruta de buffer
	# pura con las dos acciones aéreas del salto ya gastadas.)
	game._reset_player_action_state()
	game.attack_busy = false
	game.combo_stage = 0
	game.attack_cd = 0.0
	player.position = Vector2(500.0, 625.0)
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	game._start_jump(Vector2.ZERO)
	game.air_slash_used = true
	game.air_dive_used = true
	guard = 0
	while player.en_el_aire and (player.z_vel > 0.0 or player.z_height > 14.0) and guard < 200:
		_manual_frame(game, dt)
		guard += 1
	game.attack_buffer = game.ATTACK_BUFFER
	guard = 0
	while player.en_el_aire and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_manual_frame(game, dt)
	_check(game.attack_busy and player.attack_anim == "attack_side", "El buffer de J al aterrizar no ejecutó el ataque")
	guard = 0
	while game.attack_busy and guard < 180:
		_manual_frame(game, dt)
		guard += 1
	# Buffer de Ctrl (0.12 s) pulsado justo antes de aterrizar -> esquiva al tocar suelo.
	game._reset_player_action_state()
	game.attack_busy = false
	game.dash_cd = 0.0
	game.dash_time = 0.0
	player.position = Vector2(500.0, 625.0)
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	game._start_jump(Vector2.ZERO)
	guard = 0
	while player.en_el_aire and (player.z_vel > 0.0 or player.z_height > 14.0) and guard < 200:
		_manual_frame(game, dt)
		guard += 1
	game.dash_buffer = game.DASH_BUFFER
	guard = 0
	while player.en_el_aire and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_manual_frame(game, dt)
	_check(game.dash_time > 0.0, "El buffer de Ctrl al aterrizar no ejecutó la esquiva")
	for _i: int in 24:
		_manual_frame(game, dt)
	print("stage: jump-control-buffer-ok air_ratio=%.2f" % (air_step / ground_step))

	# -------------------------------------------------------------------------
	# Poses clave: subida -> caída -> picada, espejo izq/der y lanzamiento especial.
	# -------------------------------------------------------------------------
	game._reset_player_action_state()
	game.attack_busy = false
	player.position = Vector2(500.0, 625.0)
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	player.flip_to(1.0)
	game._start_jump(Vector2.ZERO)
	_manual_frame(game, dt)
	_check(player.key_pose_name == "haniko_salto_subida", "El ascenso no activó haniko_salto_subida (%s)" % player.key_pose_name)
	var subida_tex: Texture2D = SHData.tex(str(SHKeyPoseData.POSES["haniko_salto_subida"]["texture"]))
	_check(player.sprite.texture == subida_tex, "El sprite de ascenso no usa la textura haniko_salto_subida")
	# Al cruzar el ápice pasa a caída.
	guard = 0
	while player.en_el_aire and player.z_vel > 0.0 and guard < 120:
		_manual_frame(game, dt)
		guard += 1
	_manual_frame(game, dt)
	_check(player.key_pose_name == "haniko_salto_caida", "La caída no activó haniko_salto_caida (%s)" % player.key_pose_name)
	var caida_tex: Texture2D = SHData.tex(str(SHKeyPoseData.POSES["haniko_salto_caida"]["texture"]))
	_check(player.sprite.texture == caida_tex, "El sprite de caída no usa la textura haniko_salto_caida")
	# En caída las manos están abiertas: el cuchillo no flota.
	_check(not player.weapon_sprite.visible, "El cuchillo quedó visible en la pose de caída (manos abiertas)")
	# Picada en descenso.
	game.attack_buffer = game.ATTACK_BUFFER
	guard = 0
	while not game.air_dive_active and guard < 30:
		_manual_frame(game, dt)
		guard += 1
	_check(game.air_dive_active and player.key_pose_name == "haniko_picada", "La picada no activó haniko_picada (%s)" % player.key_pose_name)
	var picada_tex: Texture2D = SHData.tex(str(SHKeyPoseData.POSES["haniko_picada"]["texture"]))
	_check(player.sprite.texture == picada_tex, "El sprite de picada no usa la textura haniko_picada")
	_check(player.weapon_sprite.visible, "La picada no mostró el cuchillo en el puño delantero")
	var picada_cfg: Dictionary = SHKeyPoseData.POSES["haniko_picada"]
	_check(absf(player.weapon_pivot.rotation - float(picada_cfg["weapon_angle"])) < 0.01, "La picada no rotó el cuchillo en diagonal")
	# Espejo: al mirar a la izquierda el pivote visual invierte scale.x.
	player.flip_to(-1.0)
	_manual_frame(game, dt)
	_check(player.visual_pivot.scale.x < 0.0, "La pose clave no respetó el volteo a la izquierda")
	player.flip_to(1.0)
	_manual_frame(game, dt)
	_check(player.visual_pivot.scale.x > 0.0, "La pose clave no volvió a mirar a la derecha")
	# Aterrizaje limpio.
	guard = 0
	while player.en_el_aire and guard < 90:
		_manual_frame(game, dt)
		guard += 1
	_manual_frame(game, dt)
	_check(player.key_pose_name == "", "Al aterrizar no se limpió la pose clave aérea")
	print("stage: key-poses-air-ok")

	# Lanzamiento especial: la pose de estocada sustituye a la carga al liberar.
	game._reset_player_action_state()
	player.position = Vector2(500.0, 625.0)
	game.brasa_actual = 100.0
	game.brasa_lock_timer = 0.0
	game._start_special()
	game._special_clock_tick(game.ESPECIAL_CARGA_FIN + 0.01)
	var lanz_tex: Texture2D = SHData.tex(str(SHKeyPoseData.POSES["haniko_lanzamiento_especial"]["texture"]))
	_check(player.special_pose_texture == lanz_tex, "La liberación de la especial no cambió a haniko_lanzamiento_especial")
	_check(player.sprite.texture == lanz_tex, "El sprite no pinta haniko_lanzamiento_especial durante la liberación")
	_check(not player.weapon_sprite.visible, "El lanzamiento especial no respetó el cuchillo oculto")
	game._special_clock_tick(game.ESPECIAL_DURACION + 0.01)
	await process_frame
	_check(not game.special_active and not player.special_pose_active, "La especial de prueba no terminó")
	_check(player.special_pose_texture == SHData.tex(SHBrasaData.POSE_CARGA), "La pose de carga no se restauró tras la especial")
	print("stage: key-pose-special-release-ok")

	# -------------------------------------------------------------------------
	# Combo J1 -> J2 -> J3 con buffering (0.15 s) y cancelación de recuperación.
	# -------------------------------------------------------------------------
	game._reset_player_action_state()
	game.attack_busy = false
	game.combo_stage = 0
	game.attack_cd = 0.0
	player.position = Vector2(500.0, 625.0)
	player.z_height = 0.0
	player.z_vel = 0.0
	player.en_el_aire = false
	player.air_anim_frame = -1
	player.flip_to(1.0)
	game.attack_buffer = game.ATTACK_BUFFER
	_manual_frame(game, dt)
	_check(game.attack_busy and player.attack_anim == "attack_side", "J1 no arrancó desde el buffer")
	_check(game.combo_stage == 1, "El combo no avanzó tras J1")
	guard = 0
	while not game.attack_cancelable and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_check(game.attack_cancelable, "La recuperación de J1 no se volvió cancelable")
	game.attack_buffer = game.ATTACK_BUFFER
	_manual_frame(game, dt)
	_check(game.attack_busy and player.attack_anim == "combo2_side", "J2 no encadenó con buffering")
	_check(game.combo_stage == 2, "El combo no avanzó tras J2")
	guard = 0
	while not game.attack_cancelable and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_check(game.attack_cancelable, "La recuperación de J2 no se volvió cancelable")
	game.attack_buffer = game.ATTACK_BUFFER
	_manual_frame(game, dt)
	_check(game.attack_busy and player.attack_anim == "combo3_side", "J3 no encadenó con buffering")
	_check(game.combo_stage == 0, "El combo no volvió a J1 tras J3")
	# J3: leve paso adelante, hitstop 0.04 y más stagger.
	var x_before_j3: float = player.position.x
	guard = 0
	while not player.attack_impact_fired and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_check(player.attack_impact_fired, "J3 no disparó impacto")
	_check(player.position.x - x_before_j3 > 8.0, "J3 no dio el leve paso adelante (%.1f px)" % (player.position.x - x_before_j3))
	_check(game.hitstop_timer > 0.0 and game.hitstop_timer <= 0.05, "J3 no disparó hitstop de 0.04 s (%.3f)" % game.hitstop_timer)
	guard = 0
	while not game.attack_cancelable and guard < 90:
		_manual_frame(game, dt)
		guard += 1
	_check(game.attack_cancelable, "J3 no llegó a recuperación cancelable")
	# Cancelar recuperación de J3 con Espacio (salto).
	game.jump_buffer = game.JUMP_BUFFER
	_manual_frame(game, dt)
	_check(not game.attack_busy, "Espacio no canceló la recuperación de J3")
	_check(player.en_el_aire, "Espacio no inició el salto tras cancelar J3")
	_check(not player.attack_active, "La pose de ataque quedó colgada tras cancelar con Espacio")
	guard = 0
	while player.en_el_aire and guard < 200:
		_manual_frame(game, dt)
		guard += 1
	# Cancelar recuperación de J con Ctrl (esquiva).
	game.dash_cd = 0.0
	game.combo_stage = 0
	game.attack_buffer = game.ATTACK_BUFFER
	_manual_frame(game, dt)
	guard = 0
	while not game.attack_cancelable and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	game.dash_buffer = game.DASH_BUFFER
	_manual_frame(game, dt)
	_check(game.dash_time > 0.0 and not game.attack_busy, "Ctrl no canceló la recuperación de J")
	_check(not player.attack_active, "La pose de ataque quedó colgada tras cancelar con Ctrl")
	for _i: int in 24:
		_manual_frame(game, dt)
	# Cancelar recuperación de J con K (Paso de Brasa) y ganar filo de brasa.
	game.innate_cd = 0.0
	game.combo_stage = 0
	game.attack_buffer = game.ATTACK_BUFFER
	_manual_frame(game, dt)
	guard = 0
	while not game.attack_cancelable and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	game._cancel_for_new_action()
	game._use_innate()
	_check(not game.attack_busy and not player.attack_active, "K no canceló la recuperación de J")
	_check(game.ember_edge_timer > 0.0, "K no dejó el filo de brasa activo")
	game._refresh_hud()
	_check(game.innate_cd_bar.value < 100.0, "La barra de K no refleja el cooldown tras usarla")
	print("stage: combo-buffer-cancel-ok")

	# Existing direct combo check (frame 3 impact per stage).
	game._reset_player_action_state()
	game.attack_busy = false
	state.set_weapon("iron_knife")
	game._apply_weapon_visuals()
	game.combo_stage = 0
	for expected_anim: String in ["attack_side", "combo2_side", "combo3_side"]:
		game.attack_cd = 0.0
		game.attack_busy = false
		game.hitstop_timer = 0.0
		game._basic_attack()
		_check(player.attack_anim == expected_anim, "El combo no usa " + expected_anim)
		for _step: int in 5:
			player._animate_sprite(0.06)
		_check(game.last_attack_impact_frame == 2, "El impacto del combo no cayó en el cuadro 3")
		player._animate_sprite(0.3)
	# Fase 2: ataque fuerte (H+J) usa strong_combo de la clase y hace más daño.
	game.set_process(false)
	game.weapon_class_data = SHWeaponData.for_class(SHWeaponData.WeaponClass.HACHA)
	game.combo_stage = 0
	game.attack_cd = 0.0
	game.attack_busy = false
	game.hitstop_timer = 0.0
	game._basic_attack(false)
	var weak_dmg: float = float(game.pending_attack.get("damage", 0.0))
	var weak_anim: String = player.attack_anim
	game.attack_cd = 0.0
	game.attack_busy = false
	game.hitstop_timer = 0.0
	game._basic_attack(true)
	var strong_dmg: float = float(game.pending_attack.get("damage", 0.0))
	var strong_step: SHComboStep = game.pending_attack.get("combo_step") as SHComboStep
	_check(strong_step != null and strong_step.is_heavy, "El ataque fuerte no usa un SHComboStep pesado")
	_check(strong_dmg > weak_dmg, "El ataque fuerte no supera al débil (%.1f vs %.1f)" % [strong_dmg, weak_dmg])
	_check(strong_step.hitstop > 0.0 and strong_step.stagger_mult > 0.0, "El ataque fuerte no aplica hitstop/stagger extra")
	# Restaura la clase del arma equipada y limpia el estado de ataque.
	game._apply_weapon_visuals()
	game.combo_stage = 0
	game.set_process(true)
	await process_frame
	await process_frame
	print("stage: attacks-ok weak=%.1f strong=%.1f" % [weak_dmg, strong_dmg])

	# Innate + weapon skill + equipment overlay keep running.
	game.innate_cd = 0.0
	game._use_innate()
	await process_frame
	game.weapon_cd = 0.0
	game._use_weapon_skill()
	for _i: int in 14:
		await process_frame
	_check(game.innate_cd_bar.value < 100.0, "La barra de K no bajó tras usar Paso de Brasa")
	game._toggle_equipment()
	for _i: int in 4:
		await process_frame
	game._toggle_equipment()
	_check(not game.equipment_overlay.visible, "El panel de equipo no se cerró")
	print("stage: systems-ok")

	# Enemy sheets and lane AI.
	game._clear_enemies()
	game._spawn_enemy("rabbit")
	game._spawn_enemy("boar")
	_check(game.enemies.size() == 2, "No se crearon las bestias")
	for enemy in game.enemies:
		_check(enemy.lane_enabled and enemy.enemy_frames.size() == 2, "Bestia sin lane o sin 2 cuadros")
		_check(_in_lane(enemy, game), "Bestia fuera del carril al aparecer")
		enemy.position = player.position + Vector2(110.0, 0.0)
	for _i: int in 90:
		await process_frame
	for enemy in game.enemies:
		if is_instance_valid(enemy):
			_check(_in_lane(enemy, game), "Bestia salió del carril")
	print("stage: enemies-ok")

	# Portal transitions: Zone 1 east -> Zone 2 (Claro del Arroyo).
	await game._change_zone(1, "east")
	_check(game.zone == 1, "El portal Este no cambió a la zona 2")
	_check(_in_lane(player, game), "Haniko apareció fuera del carril tras el portal")
	_check(game.backdrop_sprite.texture.resource_path.contains("zone2_arroyo"), "La zona 2 no usa Claro del Arroyo")
	_check(game.zone_walk_rects.size() == 2, "La zona 2 debe tener carril horizontal + brazo Norte")
	# Zone 2 north -> Subida de la Cascada (vertical).
	await game._change_zone(3, "north")
	_check(game.zone == 3, "El portal Norte no cambió a la Subida de la Cascada")
	_check(game.zone_world_size.y > 1600.0, "La zona vertical no tiene altura panorámica 3:4")
	_check(game.zone_walk_rects.size() >= 4, "La subida vertical necesita varios tramos caminables")
	_check(_in_lane(player, game), "Haniko apareció fuera del sendero vertical")
	# North -> Santuario (boss) and locked exit until the guardian falls.
	await game._change_zone(4, "north")
	_check(game.zone == 4 and game.boss_alive, "No apareció el Ciervo Guardián en el Santuario")
	_check(game.enemies.size() == 1, "El Santuario debe contener solo al jefe")
	_check(game.boss.anim_player.has_animation("idle") and game.boss.anim_player.has_animation("attack_embestida"), "Faltan animaciones del jefe")
	game.boss.state = SHBoss.State.CHASE
	game._try_exit("south")
	await process_frame
	_check(game.zone == 4, "La salida Sur debía estar bloqueada por el jefe")

	# -------------------------------------------------------------------------
	# Clasificación por altura de los ataques del Guardián de la Cascada.
	# -------------------------------------------------------------------------
	var boss = game.boss
	game.set_process(false)
	game.spawn_timer = 999.0
	var boss_pos := Vector2(850.0, 520.0)
	# (1) SALTABLES: onda baja del pisotón y ola rasante del bramido.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-82.0, 0.0))
	var r_pisoton: Dictionary = _run_boss_attack(game, boss, "attack_pisoton", 0.19, "timed", 1.15)
	_check(not r_pisoton.hit, "attack_pisoton golpeó a Haniko en el aire (z=%.1f, z_max=%.0f)" % [r_pisoton.z_at_fire, SHBoss.Z_MAX_PISOTON])
	_check(is_equal_approx(r_pisoton.hp_after, r_pisoton.hp_before), "attack_pisoton bajó el HP al saltar")
	_check(String(r_pisoton.token).begins_with("attack_pisoton"), "No se disparó el aviso de SALTO una vez para el pisotón")
	_check(SHBoss.Z_MAX_PISOTON >= 38.0 and SHBoss.Z_MAX_PISOTON <= 44.0, "z_max_impacto del pisotón fuera de 38-44 px")
	# Repetir el aviso en el mismo ataque no duplica el feedback.
	var token_before: String = game._dodge_feedback_token
	game._notify_air_dodge(token_before, player.position)
	_check(game._dodge_feedback_token == token_before, "El aviso de SALTO no es único por ataque")
	print("stage: pisoton-jumpable-ok hp=%.0f z_fire=%.1f" % [r_pisoton.hp_after, r_pisoton.z_at_fire])

	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-100.0, 0.0))
	var r_bramido: Dictionary = _run_boss_attack(game, boss, "attack_bramido_marea", 0.18, "timed", 1.0)
	_check(not r_bramido.hit, "attack_bramido_marea golpeó a Haniko en el ápice (z_fire=%.1f)" % r_bramido.z_at_fire)
	_check(is_equal_approx(r_bramido.hp_after, r_bramido.hp_before), "attack_bramido_marea bajó el HP al saltar")
	_check(SHBoss.Z_MAX_BRAMIDO >= 46.0 and SHBoss.Z_MAX_BRAMIDO <= 52.0, "z_max_impacto del bramido fuera de 46-52 px")
	# En el suelo (sin saltar) el pisotón sí golpea.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-82.0, 0.0))
	var r_pisoton_ground: Dictionary = _run_boss_attack(game, boss, "attack_pisoton", 9.0, "timed", 1.15)
	_check(r_pisoton_ground.hit and r_pisoton_ground.hp_after < r_pisoton_ground.hp_before, "attack_pisoton en el suelo no golpeó (el daño enemigo está roto)")
	print("stage: bramido-jumpable-ok hp=%.0f z_fire=%.1f" % [r_bramido.hp_after, r_bramido.z_at_fire])

	# (2) NO SALTABLES: embestida, geiser, runas y ráfaga golpean aunque Haniko salte.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-95.0, 0.0))
	var r_embestida: Dictionary = _run_boss_attack(game, boss, "attack_embestida", 0.22, "timed", 1.0)
	_check(r_embestida.hit and r_embestida.hp_after < r_embestida.hp_before, "attack_embestida no golpeó a Haniko saltando (z=%.1f)" % r_embestida.z_at_hit)
	_check(r_embestida.z_at_hit > 30.0, "La embestida se probó sin Haniko en el aire (z=%.1f)" % r_embestida.z_at_hit)
	_check(SHBoss.Z_MAX_EMBESTIDA >= 160.0, "z_max_impacto de la embestida debe ser >= 160")
	print("stage: embestida-hits-airborne-ok hp=%.0f z_hit=%.1f" % [r_embestida.hp_after, r_embestida.z_at_hit])

	_reset_duel(game, boss, boss_pos, Vector2(700.0, 520.0), true)
	var r_geiser: Dictionary = _run_boss_attack(game, boss, "attack_geiser", 0.0, "geiser", 2.4, true)
	_check(r_geiser.hit and r_geiser.hp_after < r_geiser.hp_before, "attack_geiser no golpeó a Haniko saltando sobre la columna")
	_check(r_geiser.z_at_hit > 5.0, "El géiser se probó con Haniko en el suelo (z=%.1f)" % r_geiser.z_at_hit)
	_check(SHBoss.Z_MAX_GEISER >= 220.0, "z_max_impacto del géiser debe ser >= 220")
	print("stage: geiser-hits-airborne-ok hp=%.0f z_hit=%.1f" % [r_geiser.hp_after, r_geiser.z_at_hit])

	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-140.0, 0.0))
	var r_runas: Dictionary = _run_boss_attack(game, boss, "attack_runas", 0.0, "projectile", 2.4)
	_check(r_runas.hit and r_runas.hp_after < r_runas.hp_before, "attack_runas no golpeó a Haniko saltando")
	_check(r_runas.z_at_hit > 30.0, "El proyectil runa se probó sin Haniko en el aire (z=%.1f)" % r_runas.z_at_hit)
	_check(SHBoss.Z_MAX_RUNAS >= 160.0, "z_max_impacto de runas debe ser >= 160")
	print("stage: runas-hits-airborne-ok hp=%.0f z_hit=%.1f" % [r_runas.hp_after, r_runas.z_at_hit])

	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-140.0, 0.0), true)
	var r_rafaga: Dictionary = _run_boss_attack(game, boss, "attack_rafaga_runas", 0.0, "projectile", 2.4, true)
	_check(r_rafaga.hit and r_rafaga.hp_after < r_rafaga.hp_before, "attack_rafaga_runas no golpeó a Haniko saltando")
	_check(r_rafaga.z_at_hit > 30.0, "La ráfaga se probó sin Haniko en el aire (z=%.1f)" % r_rafaga.z_at_hit)
	print("stage: rafaga-hits-airborne-ok hp=%.0f z_hit=%.1f" % [r_rafaga.hp_after, r_rafaga.z_at_hit])

	# -------------------------------------------------------------------------
	# Tajo aéreo + Picada de Brasa (1 de cada por salto), daño, hitstop y sinergia.
	# -------------------------------------------------------------------------
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-120.0, 25.0))
	game._start_jump(Vector2.ZERO)
	guard = 0
	while player.z_height < 50.0 and player.en_el_aire and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	game.attack_buffer = game.ATTACK_BUFFER
	guard = 0
	while game.last_attack_impact_frame != 2 and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_check(game.last_attack_impact_frame == 2, "El tajo aéreo no disparó impacto en el cuadro 3")
	_check(game.air_slash_used, "El tajo aéreo no se marcó como usado")
	_check(player.z_height > 20.0 and player.visual_pivot.position.y < -20.0, "El tajo aéreo no se ejecutó en el aire (z=%.1f)" % player.z_height)
	_check(boss.hp < boss.max_hp, "El tajo aéreo no alcanzó al jefe desde el aire")
	_check(game.pending_attack.get("air", false), "El impacto aéreo no quedó marcado como aéreo")
	var hp_after_slash: float = boss.hp
	# Segundo J en el mismo salto (ya en descenso) -> Picada de Brasa.
	guard = 0
	while not game.attack_cancelable and player.en_el_aire and guard < 40:
		_manual_frame(game, dt)
		guard += 1
	_check(player.en_el_aire, "Haniko aterrizó antes de probar la picada")
	game.attack_buffer = game.ATTACK_BUFFER
	guard = 0
	while not game.air_dive_active and guard < 30:
		_manual_frame(game, dt)
		guard += 1
	_check(game.air_dive_active, "J en descenso no activó la Picada de Brasa")
	guard = 0
	while player.en_el_aire and guard < 60:
		_manual_frame(game, dt)
		guard += 1
	_check(not player.en_el_aire and is_zero_approx(player.z_height), "La picada no aterrizó")
	_check(boss.hp < hp_after_slash, "La Picada de Brasa no dañó al jefe")
	_check(game.hitstop_timer > 0.0 and game.hitstop_timer <= 0.06, "La picada no disparó micro-hitstop de 0.05 s (%.3f)" % game.hitstop_timer)
	_check(game.air_dive_used, "La picada no quedó marcada como usada")
	print("stage: aerial-slash-dive-ok boss_hp=%.1f->%.1f" % [hp_after_slash, boss.hp])

	# Sinergia K: Picada de Brasa x1.35 daño + extra de stagger al consumir el filo.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-90.0, 20.0))
	var hp0: float = boss.hp
	game.ember_edge_timer = 0.0
	game._ember_dive_impact()
	var dmg_plain: float = hp0 - boss.hp
	_check(dmg_plain >= 13.0 * 1.45 and dmg_plain <= 13.0 * 1.6, "Daño de la picada fuera de 1.45x-1.6x: %.2f" % dmg_plain)
	_check(game.hitstop_timer > 0.0 and game.hitstop_timer <= 0.06, "La picada directa no disparó hitstop 0.05")
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-90.0, 20.0))
	game.ember_edge_timer = 4.0
	hp0 = boss.hp
	game._ember_dive_impact()
	var dmg_boosted: float = hp0 - boss.hp
	_check(is_zero_approx(game.ember_edge_timer), "La picada no consumió el filo de brasa")
	_check(absf((dmg_boosted / dmg_plain) - 1.35) < 0.02, "La sinergia K no multiplicó la picada x1.35 (%.2f)" % (dmg_boosted / dmg_plain))

	# Interrupción x1.5 de stagger si el jefe está cargando el ataque.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-90.0, 20.0))
	boss.state = SHBoss.State.CARGA
	boss._cargando = true
	boss._stagger_meter = 0.0
	game._ember_dive_impact()
	var stagger_charge: float = boss._stagger_meter
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-90.0, 20.0))
	boss._stagger_meter = 0.0
	game._ember_dive_impact()
	var stagger_plain: float = boss._stagger_meter
	_check(stagger_plain > 0.0 and stagger_charge > stagger_plain * 1.4, "La picada no sumó el multiplicador de interrupción en carga (%.1f vs %.1f)" % [stagger_charge, stagger_plain])
	print("stage: dive-ember-synergy-ok dmg=%.2f boosted=%.2f stagger=%.1f/%.1f" % [dmg_plain, dmg_boosted, stagger_plain, stagger_charge])

	# I-frames breves tras recibir golpe: un segundo golpe inmediato no aplica.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-80.0, 0.0))
	player.invuln = 0.0
	player.hp = player.max_hp
	var hit1: bool = game._apply_enemy_hit(boss, 10.0, Vector2.ZERO, 9999.0, "test#1")
	var hp_after_1: float = player.hp
	var hit2: bool = game._apply_enemy_hit(boss, 10.0, Vector2.ZERO, 9999.0, "test#2")
	_check(hit1 and not hit2 and is_equal_approx(player.hp, hp_after_1), "Los i-frames no evitaron daño múltiple instantáneo")
	_check(player.invuln > 0.2, "No se concedieron i-frames tras el golpe")
	# La altura manda: con z_height por encima del ataque, no hay daño.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-80.0, 0.0))
	player.invuln = 0.0
	player.z_height = 70.0
	var hp_high: float = player.hp
	var hit_high: bool = game._apply_enemy_hit(boss, 10.0, Vector2.ZERO, SHBoss.Z_MAX_PISOTON, "test#3")
	_check(not hit_high and is_equal_approx(player.hp, hp_high), "Un ataque bajo golpeó a Haniko por encima de z_max_impacto")
	print("stage: iframes-height-ok")

	# Sinergia K -> L (Doble Tajo) x1.35 con el flujo real de frames.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-80.0, 20.0))
	game.set_process(true)
	game.weapon_cd = 0.0
	game.ember_edge_timer = 0.0
	var hp_a: float = boss.hp
	game._use_weapon_skill()
	await create_timer(0.8).timeout
	var dmg_l_plain: float = hp_a - boss.hp
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-80.0, 20.0))
	game.weapon_cd = 0.0
	game.ember_edge_timer = 4.0
	var hp_b: float = boss.hp
	game._use_weapon_skill()
	await create_timer(0.8).timeout
	var dmg_l_boosted: float = hp_b - boss.hp
	_check(dmg_l_plain > 0.0, "Doble Tajo no hizo daño al jefe")
	_check(absf((dmg_l_boosted / dmg_l_plain) - 1.35) < 0.04, "La sinergia K no potenció L x1.35 (%.2f vs %.2f)" % [dmg_l_boosted, dmg_l_plain])
	_check(is_zero_approx(game.ember_edge_timer), "L no consumió el filo de brasa")
	_check(game.weapon_cd_bar != null and game.weapon_cd_bar.value < 100.0, "La barra de L no refleja el cooldown tras usarla")
	print("stage: l-ember-synergy-ok dmg=%.2f boosted=%.2f" % [dmg_l_plain, dmg_l_boosted])

	# -------------------------------------------------------------------------
	# Brasa y especial "Lluvia de Brasas" (tecla U)
	# -------------------------------------------------------------------------
	_check(InputMap.has_action("sh_especial"), "Falta la acción 'sh_especial'")
	var u_event := InputEventKey.new()
	u_event.keycode = KEY_U
	_check(InputMap.action_has_event("sh_especial", u_event), "La tecla U no está mapeada a 'sh_especial'")
	_check(game.hints_label.text.contains("U especial"), "El panel de controles no menciona 'U especial'")
	_check(game.brasa_bar != null and game.brasa_caption != null, "Falta la barra fina de Brasa bajo la vida")
	_check(game.cd_especial != null and game.especial_bar != null, "Falta el indicador U en la tarjeta inferior derecha")
	_check(SHBrasaData.POSE_CELL == Vector2(580, 520) and is_equal_approx(SHBrasaData.POSE_GROUND, 492.0), "Metadatos de la pose de carga inesperados")
	_check(SHData.tex(SHBrasaData.POSE_CARGA) != null, "No carga la textura de la pose de carga")
	for vfx_id: String in ["vfx_circulo_brasa", "vfx_lineas_carga", "vfx_abanico_fuego", "vfx_lluvia_brasas", "vfx_estallido_brasa"]:
		_check(SHBrasaData.VFX.has(vfx_id) and SHData.tex(str(SHBrasaData.VFX[vfx_id]["texture"])) != null, "Falta el VFX de la especial: " + vfx_id)

	# (1) Ganancias de Brasa por acción.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-90.0, 20.0))
	game.set_process(false)
	game.brasa_actual = 0.0
	game.brasa_lock_timer = 0.0
	game.attack_busy = false
	game.combo_stage = 0
	game.attack_cd = 0.0
	game.attack_buffer = game.ATTACK_BUFFER
	_manual_frame(game, dt)
	_check(absf(game.brasa_actual - 8.0) < 0.01, "J no sumó +8 de Brasa (%.1f)" % game.brasa_actual)
	guard = 0
	while game.attack_busy and guard < 120:
		_manual_frame(game, dt)
		guard += 1
	# K al impactar (+10); K al aire (sin impacto) no carga. El paso de 170 px
	# debe terminar delante del jefe para que el arco conecte.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-260.0, 20.0))
	game.set_process(false)
	game.brasa_actual = 0.0
	game.brasa_lock_timer = 0.0
	var brasa_before_k: float = game.brasa_actual
	game.innate_cd = 0.0
	game._use_innate()
	_check(absf((game.brasa_actual - brasa_before_k) - 10.0) < 0.01, "K al impactar no sumó +10 de Brasa (%.1f)" % (game.brasa_actual - brasa_before_k))
	_reset_duel(game, boss, boss_pos, Vector2(400.0, 600.0))
	game.brasa_actual = 0.0
	game.innate_cd = 0.0
	game._use_innate()
	_check(is_zero_approx(game.brasa_actual), "K sin impactar no debe dar Brasa (%.1f)" % game.brasa_actual)
	# Daño recibido (+6).
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-80.0, 0.0))
	game.brasa_actual = 0.0
	player.invuln = 0.0
	var brasa_hit: bool = game._apply_enemy_hit(boss, 10.0, Vector2.ZERO, 9999.0, "brasa#1")
	_check(brasa_hit and absf(game.brasa_actual - 6.0) < 0.01, "El daño recibido no sumó +6 de Brasa (%.1f)" % game.brasa_actual)
	# Esquiva con Ctrl (+15), una sola vez por ataque.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-80.0, 0.0))
	game.brasa_actual = 0.0
	player.invuln = 0.0
	game.dash_time = 0.16
	var brasa_dodge: bool = game._apply_enemy_hit(boss, 10.0, Vector2.ZERO, 9999.0, "dodge#1")
	_check(not brasa_dodge and absf(game.brasa_actual - 15.0) < 0.01, "La esquiva (Ctrl) no sumó +15 de Brasa (%.1f)" % game.brasa_actual)
	game._apply_enemy_hit(boss, 10.0, Vector2.ZERO, 9999.0, "dodge#1")
	_check(absf(game.brasa_actual - 15.0) < 0.01, "La misma esquiva dio Brasa dos veces")
	game.dash_time = 0.0
	# Salto sobre un ataque (+15), una sola vez por ataque.
	game.brasa_actual = 0.0
	game._notify_air_dodge("jump#1", player.position)
	_check(absf(game.brasa_actual - 15.0) < 0.01, "El salto sobre ataque no sumó +15 de Brasa (%.1f)" % game.brasa_actual)
	game._notify_air_dodge("jump#1", player.position)
	_check(absf(game.brasa_actual - 15.0) < 0.01, "El salto sobre el mismo ataque dio Brasa dos veces")
	# Tope en 100.
	game.brasa_actual = 96.0
	game._add_brasa(8.0)
	_check(is_equal_approx(game.brasa_actual, 100.0), "La Brasa no se limita a 100 (%.1f)" % game.brasa_actual)
	# L (+18) con el flujo real de frames.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-80.0, 20.0))
	game.set_process(true)
	game.brasa_actual = 0.0
	game.brasa_lock_timer = 0.0
	game.weapon_cd = 0.0
	game._use_weapon_skill()
	_check(absf(game.brasa_actual - 18.0) < 0.01, "L no sumó +18 de Brasa (%.1f)" % game.brasa_actual)
	await create_timer(0.8).timeout
	game.set_process(false)
	print("stage: brasa-gains-ok")

	# (2) U requiere Brasa >= 100.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-150.0, 26.0))
	game.brasa_actual = 99.0
	_check(not game._can_start_special(), "La especial no debe iniciar con Brasa < 100")
	game.brasa_actual = 100.0
	game.brasa_lock_timer = 0.0
	_check(game._can_start_special(), "La especial debe poder iniciar con Brasa 100")

	# (3) Línea de tiempo completa (1.30 s) con un ataque real del jefe durante la carga.
	var special_pos := boss_pos + Vector2(-150.0, 26.0)
	_reset_duel(game, boss, boss_pos, special_pos)
	game.set_process(false)
	game.brasa_actual = 100.0
	game.attack_busy = false
	game.hitstop_timer = 0.0
	var hp_start: float = player.hp
	var boss_hp_start: float = boss.hp
	# Pisotón del jefe durante la carga: solapa en X/Y pero Haniko es invulnerable.
	boss._start_attack("attack_pisoton")
	boss.cooldown = 99.0
	game.especial_buffer = 0.15
	_manual_frame_full(game, dt)
	_check(game.special_active, "U con Brasa 100 no inició Lluvia de Brasas")
	_check(game.get_tree().paused, "La especial no pausó el árbol: toda acción debe quedar congelada")
	_check(player.special_pose_active and player.sprite.texture.resource_path == SHBrasaData.POSE_CARGA, "La pose de carga no sustituyó al sprite")
	_check(player.visual_squash.x > 1.05 and player.visual_squash.y < 0.92, "La pose de carga no arrancó con escala (1.08, 0.90)")
	_check(is_zero_approx(game.brasa_actual), "La especial no consumió la barra Brasa")
	_check(game.special_circulo.visible and game.special_lineas_back.visible and game.special_lineas_front.visible, "Faltan nodos de carga visibles (círculo/líneas)")
	_check(game.special_particles.emitting, "Las partículas de brasas no están emitiendo")
	_check(game.special_lineas_back.scale.x > game.special_lineas_front.scale.x, "LineasCargaBack (1.12) debe ser mayor que Front (0.88)")
	_check(game.special_lineas_front.flip_h, "LineasCargaFront debe estar invertida horizontalmente")
	_check(game.special_circulo.z_index < 0 and game.special_lineas_back.z_index < 0 and game.special_lineas_front.z_index > 0, "Orden de capas de la estructura de carga incorrecto")
	_check(game.special_circulo.z_index < player.visual_pivot.z_index, "CirculoBrasa debe quedar detrás de Visuals")
	_check(player.weapon_sprite != null and not player.weapon_sprite.visible, "El cuchillo no debe flotar durante la pose de carga")
	# ~0.30 s: sigue en carga, Haniko clavada, viñeta activa.
	guard = 0
	while game.special_elapsed < 0.30 and guard < 200:
		_manual_frame_full(game, dt)
		guard += 1
	_check(game.special_active and not game.special_estallido_done, "La carga terminó antes de tiempo")
	_check(player.position.distance_to(special_pos) < 0.01, "Haniko se movió durante la carga")
	_check(game.special_vignette_alpha > 0.95 and game.special_vignette.visible, "La viñeta cálida no está activa en la carga")
	_check(game.special_vignette.z_index < 0 and game.special_vignette.z_index > -20, "La viñeta debe quedar sobre el fondo (z -20) y bajo telegraphs/actores")
	_check(absf(game.special_circulo.modulate.a - 0.95) < 0.06, "CirculoBrasa no alcanzó alpha ~0.95")
	# 0.55-0.65 s: pico (líneas comprimidas y destello amarillo-blanco).
	guard = 0
	while game.special_elapsed < 0.63 and guard < 200:
		_manual_frame_full(game, dt)
		guard += 1
	var line_base: float = game.ESPECIAL_LINEAS_ESCALA * 1.12
	_check(game.special_lineas_back.visible and game.special_lineas_back.scale.x / line_base < 0.82, "Las líneas no se comprimen en el pico (%.2f)" % (game.special_lineas_back.scale.x / line_base))
	_check(game.special_lineas_back.modulate.r > 1.2 and game.special_lineas_back.modulate.g > 1.1, "Las líneas no destellan en amarillo-blanco en el pico")
	# ~0.70 s: estallido iniciado; líneas ocultas, abanico + lluvia instanciados.
	guard = 0
	while game.special_elapsed < 0.70 and guard < 200:
		_manual_frame_full(game, dt)
		guard += 1
	_check(game.special_estallido_done and not game.special_lineas_back.visible and not game.special_lineas_front.visible, "El estallido no ocultó las líneas de carga")
	_check(game.special_vignette_alpha > 0.95, "La viñeta se apagó antes de tiempo")
	_check(player.invuln > 0.0, "Los i-frames cayeron durante la especial")
	var vfx_names: Array = []
	for child in game.fx_layer.get_children():
		if is_instance_valid(child) and child is Sprite2D and (child as Sprite2D).texture != null:
			vfx_names.append((child as Sprite2D).texture.resource_path.get_file())
	_check(vfx_names.has("vfx_abanico_fuego.png") and vfx_names.has("vfx_lluvia_brasas.png"), "No se instanciaron abanico y lluvia en el estallido (%s)" % str(vfx_names))
	# El ataque del jefe durante la carga se disparó y NO bajó el HP.
	_check(boss._attack_fired, "El ataque del jefe durante la carga no llegó a dispararse")
	_check(is_equal_approx(player.hp, hp_start), "Un ataque del jefe durante Lluvia de Brasas bajó el HP (%.1f -> %.1f)" % [hp_start, player.hp])
	_check(boss.hp < boss_hp_start, "Los golpes rápidos de la especial no dañaron al jefe")
	# ~0.95 s: remate (estallido, hitstop 0.045 s, shake 8 px, daño final pesado).
	guard = 0
	while game.special_elapsed < 0.90 and guard < 300:
		_manual_frame_full(game, dt)
		guard += 1
	var hp_before_remate: float = boss.hp
	guard = 0
	while not game.special_remate_done and guard < 40:
		_manual_frame_full(game, dt)
		guard += 1
	_check(game.special_remate_done, "La especial no llegó al remate")
	_check(game.special_fan_hit_done, "El abanico no dio su golpe rápido")
	_check(game.special_rapidos_done[0] and game.special_rapidos_done[1] and game.special_rapidos_done[2], "Los 3 meteoros no impactaron contra el suelo")
	_check(game.hitstop_timer > 0.0 and game.hitstop_timer <= 0.05, "El remate no disparó hitstop de 0.045 s (%.3f)" % game.hitstop_timer)
	_check(game.camera_shake >= 7.2, "El remate no disparó screen shake de 8 px (%.1f)" % game.camera_shake)
	_check(boss.hp < hp_before_remate - 20.0, "El remate de la especial no hizo daño final pesado (%.1f)" % (hp_before_remate - boss.hp))
	var remate_bursts := 0
	for child in game.fx_layer.get_children():
		if is_instance_valid(child) and child is Sprite2D and (child as Sprite2D).texture != null and (child as Sprite2D).texture.resource_path.ends_with("vfx_estallido_brasa.png"):
			remate_bursts += 1
	_check(remate_bursts >= 4, "Faltan explosiones de impacto de meteoros + remate (%d)" % remate_bursts)
	# ~1.20 s: recuperación (pose normal, círculo y viñeta desvaneciéndose).
	guard = 0
	while game.special_elapsed < 1.20 and guard < 300:
		_manual_frame_full(game, dt)
		guard += 1
	_check(game.special_active and game.special_recup_done, "La especial no entró en recuperación")
	_check(not player.special_pose_active, "La pose de carga no se restauró en la recuperación")
	_check(game.special_circulo.modulate.a < 0.6, "CirculoBrasa no se está desvaneciendo en la recuperación")
	_check(game.special_vignette_alpha < 0.6, "La viñeta no se está desvaneciendo en la recuperación")
	guard = 0
	while game.special_active and guard < 200:
		_manual_frame_full(game, dt)
		guard += 1
	_check(not game.special_active, "La especial no terminó a los 1.30 s")
	_check(game.brasa_lock_timer > 0.6, "No se bloqueó la carga de Brasa 0.8 s tras la especial")
	_check(not game.special_circulo.visible and not game.special_lineas_back.visible and not game.special_vignette.visible, "Quedaron nodos de la especial visibles al terminar")
	_check(absf(player.visual_squash.x - 1.0) < 0.05 and absf(player.visual_squash.y - 1.0) < 0.05, "La escala de Haniko no volvió a 1.0 tras la especial")
	_check(player.sprite.texture is AtlasTexture, "El sprite de Haniko no volvió a la tira animada")
	_check(player.weapon_sprite.visible, "El cuchillo no volvió a mostrarse tras la especial")
	# Bloqueo de 0.8 s: ninguna ganancia cuenta.
	game._add_brasa(50.0)
	_check(is_zero_approx(game.brasa_actual), "La Brasa subió durante el bloqueo de 0.8 s")
	game.brasa_lock_timer = 0.0
	game._add_brasa(8.0)
	_check(absf(game.brasa_actual - 8.0) < 0.01, "La Brasa no vuelve a cargar tras el bloqueo")
	print("stage: especial-timeline-ok boss_hp=%.1f->%.1f hp=%.1f" % [boss_hp_start, boss.hp, player.hp])

	# (4) Remate: ×1.5 stagger si el jefe está cargando o marcado por K.
	var remate_plain := _run_special_to_remate(game, boss, boss_pos, special_pos, false, false)
	var remate_k := _run_special_to_remate(game, boss, boss_pos, special_pos, false, true)
	var remate_charge := _run_special_to_remate(game, boss, boss_pos, special_pos, true, false)
	_check(remate_plain.dealt > 20.0, "Remate base sin daño (%.2f)" % remate_plain.dealt)
	_check(absf(remate_k.dealt - remate_plain.dealt) < 0.01, "La marca de K no debe cambiar el daño del remate, solo el stagger")
	_check(is_zero_approx(remate_k.ember_left), "El remate no consumió el filo de brasa de K")
	_check(absf(remate_k.stagger / remate_plain.stagger - 1.5) < 0.03, "La marca de K no multiplicó x1.5 el stagger del remate (%.2f)" % (remate_k.stagger / remate_plain.stagger))
	_check(absf(remate_charge.stagger / remate_plain.stagger - 1.5) < 0.03, "La carga del jefe no multiplicó x1.5 el stagger del remate (%.2f)" % (remate_charge.stagger / remate_plain.stagger))
	print("stage: especial-remate-stagger-ok plain=%.2f k=%.2f charge=%.2f" % [remate_plain.stagger, remate_k.stagger, remate_charge.stagger])

	# -------------------------------------------------------------------------
	# Flujo en tiempo real con Input real (Espacio, J x3, cancelación, K, L, Ctrl).
	# -------------------------------------------------------------------------
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-90.0, 20.0))
	game.set_process(true)
	await process_frame
	await process_frame
	Input.action_press("salto")
	await process_frame
	await process_frame
	Input.action_release("salto")
	_check(player.en_el_aire, "Espacio real no inició el salto")
	guard = 0
	while player.en_el_aire and guard < 600:
		await process_frame
		guard += 1
	_check(not player.en_el_aire, "El salto real no aterrizó")
	# J real x3 encadenado con buffering.
	game._reset_player_action_state()
	game.attack_busy = false
	game.combo_stage = 0
	game.attack_cd = 0.0
	var real_anims := ["attack_side", "combo2_side", "combo3_side"]
	for i: int in 3:
		Input.action_press("sh_attack")
		await process_frame
		await process_frame
		Input.action_release("sh_attack")
		guard = 0
		while player.attack_anim != real_anims[i] and guard < 120:
			await process_frame
			guard += 1
		_check(player.attack_anim == real_anims[i], "Combo real: se esperaba %s y quedó %s" % [real_anims[i], player.attack_anim])
		# Espera por frames (no por timer) para pulsar al inicio del fotograma,
		# igual que un evento de teclado real.
		var t_wait := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t_wait < 240:
			await process_frame
	# Cancelar la recuperación de J3 con Espacio real.
	guard = 0
	while not game.attack_cancelable and guard < 200:
		await process_frame
		guard += 1
	Input.action_press("salto")
	await process_frame
	await process_frame
	Input.action_release("salto")
	_check(player.en_el_aire and not game.attack_busy, "Espacio real no canceló la recuperación de J3")
	guard = 0
	while player.en_el_aire and guard < 600:
		await process_frame
		guard += 1
	# Cancelar la recuperación de L (Doble Tajo) con Espacio real.
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-90.0, 20.0))
	game.weapon_cd = 0.0
	Input.action_press("sh_weapon")
	await process_frame
	await process_frame
	Input.action_release("sh_weapon")
	guard = 0
	while game.weapon_skill_active and not game._weapon_skill_cancelable() and guard < 300:
		await process_frame
		guard += 1
	_check(game.weapon_skill_active and game._weapon_skill_cancelable(), "La recuperación de L no llegó a ser cancelable")
	Input.action_press("salto")
	await process_frame
	await process_frame
	Input.action_release("salto")
	_check(player.en_el_aire and not game.weapon_skill_active, "Espacio real no canceló la recuperación de L")
	guard = 0
	while player.en_el_aire and guard < 600:
		await process_frame
		guard += 1
	# K real -> filo de brasa; L real -> habilidad; Ctrl real -> esquiva.
	game.innate_cd = 0.0
	Input.action_press("sh_innate")
	await process_frame
	await process_frame
	Input.action_release("sh_innate")
	_check(game.ember_edge_timer > 0.0 and game.innate_cd > 0.0, "K real no activó Paso de Brasa")
	game.weapon_cd = 0.0
	Input.action_press("sh_weapon")
	await process_frame
	await process_frame
	Input.action_release("sh_weapon")
	_check(game.weapon_cd > 0.0, "L real no activó la habilidad del cuchillo")
	await create_timer(0.55).timeout
	await process_frame
	game.dash_cd = 0.0
	game.attack_busy = false
	Input.action_press("sh_dash")
	await process_frame
	await process_frame
	Input.action_release("sh_dash")
	_check(game.dash_time > 0.0, "Ctrl real no activó la esquiva")
	await create_timer(0.3).timeout
	# U real con la barra llena -> inicia Lluvia de Brasas y devuelve el control a 1.30 s.
	await process_frame
	_reset_duel(game, boss, boss_pos, boss_pos + Vector2(-150.0, 26.0))
	game.set_process(true)
	# El jefe está cargando un pisotón: su temporizador y su telegraph deben
	# congelarse por completo mientras la especial se ejecuta e impacta.
	boss._iniciar_ataque_con_carga("attack_pisoton")
	game.brasa_actual = 100.0
	game.brasa_lock_timer = 0.0
	await process_frame
	await process_frame
	var boss_timer_before: float = boss._timer
	var telegraph_progress_before: float = -1.0
	if not boss._telegraphs_activos.is_empty() and is_instance_valid(boss._telegraphs_activos[0]):
		telegraph_progress_before = float(boss._telegraphs_activos[0]._progreso)
	var hp_before_special: float = player.hp
	Input.action_press("sh_especial")
	await process_frame
	await process_frame
	Input.action_release("sh_especial")
	_check(game.special_active, "U real no inició Lluvia de Brasas con la barra llena")
	_check(game.get_tree().paused, "La pantalla y toda acción no quedaron pausadas durante la especial")
	_check(player.special_pose_active and not player.weapon_sprite.visible, "La pose de carga real no ocultó el cuchillo")
	await create_timer(0.45).timeout
	await process_frame
	_check(is_equal_approx(boss._timer, boss_timer_before), "El jefe avanzó durante la pausa (%.3f -> %.3f)" % [boss_timer_before, boss._timer])
	if telegraph_progress_before >= 0.0 and not boss._telegraphs_activos.is_empty() and is_instance_valid(boss._telegraphs_activos[0]):
		_check(
			is_equal_approx(float(boss._telegraphs_activos[0]._progreso), telegraph_progress_before),
			"El telegraph avanzó durante la pausa (%.3f -> %.3f)" % [telegraph_progress_before, boss._telegraphs_activos[0]._progreso]
		)
	_check(is_equal_approx(player.hp, hp_before_special), "Haniko recibió daño durante la especial pausada")
	await create_timer(1.1).timeout
	await process_frame
	_check(not game.special_active and not player.special_pose_active, "La especial real no terminó a tiempo")
	_check(not game.get_tree().paused, "El árbol no se reanudó al terminar la especial")
	_check(boss._timer < boss_timer_before - 0.02, "El jefe no reanudó su ataque tras la especial (%.3f -> %.3f)" % [boss_timer_before, boss._timer])
	_check(player.sprite.texture is AtlasTexture, "El sprite no volvió a la tira animada tras la especial real")
	_check(is_zero_approx(game.brasa_actual) and game.brasa_lock_timer >= 0.0, "Estado de Brasa inesperado tras la especial real")
	print("stage: realtime-input-ok")

	# El jefe muere con el daño de prueba y se libera la salida.
	game.set_process(false)
	game._reset_player_action_state()
	game.attack_busy = false
	boss.state = SHBoss.State.CHASE
	boss.take_damage(9999.0)
	game.set_process(true)
	await process_frame
	_check(not game.boss_alive, "El jefe no murió con el daño de prueba")
	# Muerte del Guardián: cae en pose_muerte sin desaparecer de golpe, con los
	# VFX de combate apagados y el cuerpo apoyado en el piso durante la purificación.
	_check(is_instance_valid(boss), "El Guardián desapareció de golpe al morir (queue_free inmediato)")
	if is_instance_valid(boss):
		_check(boss.state == SHBoss.State.DEAD and not boss.alive, "El Guardián no quedó en estado DEAD")
		_check(boss._pose_actual == "muerte", "El Guardián no aplicó la pose muerte (pose=%s)" % boss._pose_actual)
		_check(boss.cuerpo_completo.texture == boss.tex_pose_muerte, "El sprite del Guardián no es pose_muerte.png")
		_check(boss.cuerpo_completo.visible and boss.cuerpo_completo.modulate.a > 0.99, "El cuerpo del Guardián no quedó visible al morir")
		_check(boss.runa_particulas == null or not boss.runa_particulas.emitting, "Las partículas rúnicas siguieron emitiendo tras la muerte")
		_check(boss.orbe_carga == null or not boss.orbe_carga.visible, "El orbe de carga siguió visible tras la muerte")
		var all_shadows_off := true
		for contacto: Sprite2D in boss._contactos:
			if contacto.modulate.a > 0.01:
				all_shadows_off = false
		_check(all_shadows_off, "Las huellas de pezuña siguieron visibles en pose_muerte")
		# No recibe más daño ni ataca estando caído.
		var hp_dead: float = boss.hp
		boss.take_damage(50.0)
		_check(is_equal_approx(boss.hp, hp_dead), "El Guardián caído siguió recibiendo daño")
		_check(boss._telegraphs_activos.is_empty(), "Quedaron telegraphs activos tras la muerte del Guardián")
	# La purificación dura ~2.85 s: el cuerpo debe seguir en pantalla un instante
	# y luego liberarse solo.
	await create_timer(1.2).timeout
	_check(is_instance_valid(boss), "El Guardián se liberó antes de terminar la purificación")
	await create_timer(2.2).timeout
	_check(not is_instance_valid(boss), "El Guardián no se liberó tras la purificación")
	print("stage: boss-muerte-purificacion-ok")
	player.position = Vector2(game.zone_walk_rect.get_center().x, game.zone_walk_rect.position.y + 80.0)
	game.camera.position = player.position
	print("stage: zones-ok")

	# --- 1) Cofre de recompensa tras la purificacion -------------------------
	# El cofre aparece a 1.5 s y tarda ~2.5 s más en abrir y sostener la reliquia.
	await create_timer(1.0).timeout
	_check(game.reward_chest != null and is_instance_valid(game.reward_chest), "No apareció el cofre tras la purificación del Guardián")
	if is_instance_valid(game.reward_chest):
		var chest: Node = game.reward_chest
		var closed_tex: Texture2D = chest.get("tex_closed")
		var open_tex: Texture2D = chest.get("tex_open")
		_check(closed_tex != null and open_tex != null, "Faltan texturas cerrado/abierto del cofre")
		_check(closed_tex.get_size() == open_tex.get_size(), "Los sprites del cofre no comparten lienzo (sin salto de píxel)")
		_check(closed_tex.get_size() == Vector2(344, 318), "Tamaño inesperado del lienzo del cofre (%s)" % str(closed_tex.get_size()))
		# ~3.4 s tras la muerte: materialización 0.5 + anticipación 0.6 + apertura 0.22 + reliquia 1.2 ya terminaron.
		_check(chest.get("state") == SHRewardChest.State.DONE, "El cofre no completó la secuencia cerrado->abierto->reliquia")
		_check(open_tex.get_size() == closed_tex.get_size(), "El cofre abierto cambió de tamaño")
		_check(game.victory_panel != null and game.victory_panel.visible, "No se abrió el panel narrativo de cierre tras la reliquia")
		print("stage: reward-chest-ok state=%s canvas=%s" % [str(chest.get("state")), str(closed_tex.get_size())])
	# Reintentar desde el panel: sin cofres duplicados ni estados trabados.
	var chests_before := 0
	for child: Node in game.actor_layer.get_children():
		if child is SHRewardChest:
			chests_before += 1
	game._on_victory_retry()
	await process_frame
	_check(not game.victory_panel.visible, "El panel de cierre quedó abierto tras Reintentar")
	var chests_after := 0
	for child: Node in game.actor_layer.get_children():
		if child is SHRewardChest:
			chests_after += 1
	_check(chests_after == 0, "Quedaron cofres duplicados tras Reintentar (%d -> %d)" % [chests_before, chests_after])
	_check(game.zone == 0 and game.gameplay_active and is_instance_valid(game.player), "Reintentar no reinició la partida limpiamente")
	print("stage: victory-retry-ok")

	# --- 2) EncounterDirector / oleadas / tokens (sin spawn infinito) --------
	var director: SHEncounterDirector = game.director
	_check(director != null and director.zone != null, "No hay zona de encuentro activa tras reiniciar")
	if director != null and director.zone != null:
		var zone_node: SHEncounterZone = director.zone
		_check(zone_node.waves.size() >= 2, "La zona no tiene oleadas configurables")
		_check(zone_node.state == SHEncounterZone.State.FIGHT and zone_node.wave_index == 0, "La primera oleada no apareció presente")
		var wave0: SHWave = zone_node.waves[0]
		_check(zone_node.spawned.size() == wave0.count, "La primera oleada no coincidió con count (@export)")
		for e in zone_node.spawned:
			_check(e.has_home and e.home_radius > 0.0 and e.aggro_radius > 0.0, "Los enemigos no patrullan un hogar con aggro acotado")
		# Varias actualizaciones de spawn NO deben generar enemigos nuevos.
		var count_before: int = game.enemies.size()
		for _i: int in 10:
			game._update_spawning(1.0)
		_check(game.enemies.size() == count_before, "Sigue habiendo spawn continuo por tiempo (%d -> %d)" % [count_before, game.enemies.size()])
		# Derrotar cada oleada -> pausa ~1.5 s -> siguiente, hasta despejar la zona.
		var total_waves: int = zone_node.waves.size()
		var w: int = 0
		while w < total_waves:
			_check(zone_node.state == SHEncounterZone.State.FIGHT and zone_node.wave_index == w, "La oleada %d no apareció en orden" % w)
			for e in zone_node.spawned.duplicate():
				if is_instance_valid(e):
					e.invuln = 0.0
					e.take_damage(99999.0)
			if w + 1 < total_waves:
				_check(zone_node.state == SHEncounterZone.State.PAUSE, "Al limpiar la oleada %d no entró en pausa" % w)
				_check(absf(zone_node.pause_timer - 1.5) < 0.01, "La pausa entre oleadas no es ~1.5 s (%.2f)" % zone_node.pause_timer)
				zone_node.update(1.6)
			w += 1
		_check(zone_node.state == SHEncounterZone.State.CLEARED, "La zona no quedó despejada al completar la última oleada")
		var cleared_count: int = game.enemies.size()
		for _i: int in 10:
			game._update_spawning(1.0)
		_check(game.enemies.size() == cleared_count, "La zona despejada volvió a spawnear enemigos")
		print("stage: encounter-waves-ok waves=%d no-infinite-spawn=true" % total_waves)
	# AttackTokenManager: cupo configurable y turnos exclusivos.
	var tokens := SHAttackTokenManager.new()
	tokens.set_max(1)
	var dummy_a := Node.new()
	var dummy_b := Node.new()
	_check(tokens.request(dummy_a), "No concedió token al primero")
	_check(not tokens.request(dummy_b), "Concedió dos tokens con max_attack_tokens=1 (atacan todos a la vez)")
	tokens.release(dummy_a)
	_check(tokens.request(dummy_b), "No liberó el token al terminar el turno")
	dummy_a.free()
	dummy_b.free()
	tokens.free()
	print("stage: attack-tokens-ok")

	# --- 3) Cristales de XP, Level Up y escalado de armas -------------------
	var stats: SHCharacterStats = game.build.stats
	var lv_before: int = stats.level
	var pts_before: int = stats.unspent_points
	stats.add_xp(150.0, 1.0)
	_check(stats.level > lv_before, "La recolección de XP no subió de nivel")
	_check(stats.unspent_points >= pts_before + 3 * (stats.level - lv_before), "No dio +3 puntos libres por nivel")
	# Prueba comparativa: STR/VIT vs AGI/LCK en dos armas de arquetipos opuestos.
	var hacha: SHWeaponData = SHWeaponData.for_id("hacha_str_vit")
	var arco: SHWeaponData = SHWeaponData.for_id("arco_agi_lck")
	_check(hacha != null and arco != null, "Faltan los Resources de ejemplo de armas")
	# Perfil STR/VIT: 12 puntos de cada uno sobre la base.
	stats.from_dict({"level": 5, "str": 17, "vit": 17, "agi": 5, "lck": 3, "sol": 3})
	var dmg_hacha_str: float = game.build.weapon_damage(hacha)
	var dmg_arco_str: float = game.build.weapon_damage(arco)
	_check(dmg_hacha_str > dmg_arco_str, "Con STR/VIT el hacha no supera al arco (%.1f vs %.1f)" % [dmg_hacha_str, dmg_arco_str])
	# Perfil AGI/LCK: 12 puntos de cada uno sobre la base.
	stats.from_dict({"level": 5, "str": 5, "vit": 5, "agi": 17, "lck": 15, "sol": 3})
	var dmg_hacha_agi: float = game.build.weapon_damage(hacha)
	var dmg_arco_agi: float = game.build.weapon_damage(arco)
	_check(dmg_arco_agi > dmg_hacha_agi, "Con AGI/LCK el arco no supera al hacha (%.1f vs %.1f)" % [dmg_arco_agi, dmg_hacha_agi])
	_check(dmg_arco_agi > dmg_arco_str and dmg_hacha_str > dmg_hacha_agi, "El escalado por atributo no varía el daño real entre perfiles")
	print("stage: level-weapon-scaling-ok hacha_str=%.1f arco_str=%.1f hacha_agi=%.1f arco_agi=%.1f" % [
		dmg_hacha_str, dmg_arco_str, dmg_hacha_agi, dmg_arco_agi
	])
	# Cristales de XP con rebote/imán y recolección automática al cerrar oleada.
	var crystal := SHXPCrystal.new()
	crystal.setup(game, 12.0)
	crystal.collected.connect(game._on_crystal_collected)
	game.actor_layer.add_child(crystal)
	crystal.force_collect()
	game._on_crystal_collected(12.0)
	game.on_wave_cleared(0, 0)
	print("stage: xp-crystals-ok")

	# `Reintentar` reconstruyó a Haniko: refrescamos la referencia local.
	player = game.player
	for _i: int in 120:
		await process_frame
	_check(_in_lane(player, game), "Haniko terminó fuera del carril")
	print(
		"SMOKE_OK zone=", game.zone,
		" enemies=", game.enemies.size(),
		" kills=", game.kills,
		" hero=" + (player.sprite.texture as AtlasTexture).atlas.resource_path.get_file(),
		" world=", game.zone_world_size
	)
	state.reset_progress()
	quit(0)
