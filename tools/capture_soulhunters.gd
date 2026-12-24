extends SceneTree

## Native renderer capture for the SoulAnimals prototype (review artefact only).

func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var capture_path := OS.get_environment("SH_CAPTURE_PATH")
	if capture_path.is_empty():
		push_error("SH_CAPTURE_PATH must name an output PNG")
		quit(1)
		return
	var packed: PackedScene = load("res://scenes/soulhunters/main.tscn") as PackedScene
	var game: Node2D = packed.instantiate() as Node2D
	root.add_child(game)
	var state: Node = root.get_node("SHState")
	state.reset_progress()
	await process_frame
	await process_frame
	if OS.get_environment("SH_CAPTURE_GAME") == "1":
		game.start_hunt()
		var weapon_id := OS.get_environment("SH_CAPTURE_WEAPON")
		if not weapon_id.is_empty() and SHData.WEAPONS.has(weapon_id):
			state.set_weapon(weapon_id)
			game._apply_weapon_visuals()
		for _frame: int in 8:
			await process_frame
		# Escenarios de verificación del salto / combate aéreo (a, b, c).
		var scene := OS.get_environment("SH_CAPTURE_SCENE")
		if not scene.is_empty():
			await _capture_scene(game, scene, capture_path)
			return
		var boss_mode := OS.get_environment("SH_CAPTURE_BOSS_STATE")
		var zone_env := int(OS.get_environment("SH_CAPTURE_ZONE"))
		if zone_env > 0 and zone_env < SHData.ZONES.size():
			game._clear_enemies()
			game._set_zone(zone_env, false)
			game._populate_zone()
			var pose_mode := OS.get_environment("SH_CAPTURE_POSE")
			if game.boss != null and is_instance_valid(game.boss) and pose_mode != "":
				game.boss.aplicar_pose(pose_mode, false)
			if game.boss != null and is_instance_valid(game.boss) and boss_mode != "intro":
				game.boss.state = SHBoss.State.CHASE
				game.boss.cooldown = 99.0
				game.boss.anim_player.play("idle")
				if game.banner != null:
					game.banner.visible = false
				if game.boss_hud != null:
					game.boss_hud.visible = true
					game.boss_hud.modulate.a = 1.0
				if boss_mode.begins_with("charge_"):
					var attack_name := boss_mode.substr(7)
					game.boss._iniciar_ataque_con_carga(attack_name)
				elif boss_mode == "attack":
					game.boss._start_attack("attack_embestida")
				elif boss_mode == "geiser":
					game.boss.phase2 = true
					game.boss._start_attack("attack_geiser")
				elif boss_mode == "rafaga":
					game.boss.phase2 = true
					game.boss._start_attack("attack_rafaga_runas")
				elif boss_mode == "fase2":
					game.boss.phase2 = true
					game.boss.hp = game.boss.max_hp * 0.45
					game.boss_hp_bar.texture = SHData.tex(SHData.ART + "ui/barra_jefe_fase2_turquesa.png")
				elif boss_mode == "bruma":
					game.boss.aplicar_pose("idle", false)
					game.boss.paso_de_bruma(game.boss._destino_bruma_fase2())
		var hp_override := int(OS.get_environment("SH_CAPTURE_HP"))
		if hp_override > 0 and game.player != null:
			game.player.hp = float(hp_override)
		var boss_ratio := OS.get_environment("SH_CAPTURE_BOSS_HP_RATIO")
		if boss_ratio != "" and game.boss != null and is_instance_valid(game.boss):
			game.boss.state = SHBoss.State.CHASE
			game.boss.hp = game.boss.max_hp * 0.5 + 1.0
			game.boss.take_damage(2.0)
		var lane: Rect2 = game.zone_walk_rect
		game.player.position = Vector2(lane.position.x + lane.size.x * 0.48, lane.position.y + lane.size.y * 0.58)
		if bool(SHData.ZONES[game.zone].get("boss", false)):
			game.player.position = Vector2(lane.position.x + 250.0, lane.end.y - 70.0)
			game.player.flip_to(1.0)
		game.camera.position = game.player.position
		game.camera.reset_smoothing()
		var idx := 0
		for enemy in game.enemies:
			if not is_instance_valid(enemy) or enemy == game.boss:
				continue
			var side := 1.0 if idx % 2 == 0 else -1.0
			enemy.position = game.player.position + Vector2(side * (190.0 + 70.0 * idx), 8.0 if idx % 2 == 0 else -14.0)
			idx += 1
		for _frame: int in 4:
			await process_frame
		if boss_mode.begins_with("charge_"):
			# The fan charge is the shortest (0.50 s); freeze it earlier.
			var charge_wait := 0.26 if boss_mode == "charge_attack_bramido_marea" else 0.42
			await create_timer(charge_wait, true, false, true).timeout
			if game.boss != null and is_instance_valid(game.boss):
				var z = game.boss._telegraphs_activos[0] if not game.boss._telegraphs_activos.is_empty() else null
				print("[charge-after] state=", game.boss.state, " zonas=", game.boss._telegraphs_activos.size(), " z=", z != null, " pos=", z.global_position if z != null else Vector2.ZERO)
			# Freeze mid-charge so the telegraph is still on screen when the
			# screenshot is taken (the charge would otherwise finish first).
			paused = true
		elif boss_mode == "geiser":
			await create_timer(1.35, true, false, true).timeout
		elif boss_mode in ["attack", "rafaga"]:
			for _frame: int in (48 if boss_mode == "rafaga" else 26):
				await process_frame
		var walk_dir := OS.get_environment("SH_CAPTURE_WALK_DIR")
		var pose := OS.get_environment("SH_CAPTURE_POSE")
		if pose == "attack":
			var stage := clampi(int(OS.get_environment("SH_CAPTURE_STAGE")), 0, 2)
			game.combo_stage = stage
			game.attack_busy = false
			game.attack_cd = 0.0
			game._basic_attack()  # sets pending_attack so the VFX handler runs
			game.player._animate_sprite(0.14)  # frame 3: impact
		elif pose == "hurt":
			game.player.play_pose("hurt", 2.0)
		elif pose == "down":
			game.player.play_pose("down", 2.0)
		elif not walk_dir.is_empty():
			game.player.moving = true
			game.player.motion = Vector2(
				-1.0 if walk_dir == "left" else (1.0 if walk_dir == "right" else 0.0),
				-1.0 if walk_dir == "up" else (1.0 if walk_dir == "down" else 0.0)
			)
			game.player.flip_to(game.player.motion.x if not is_zero_approx(game.player.motion.x) else 1.0)
			game.player._animate_sprite(0.12)
		else:
			game.player.play_pose("impact", 0.6)
			game._basic_attack()
		game._spawn_fx(game.player.position, "arc", Color("7fbf9a"), 0.35, 20.0, 120.0)
		game._refresh_hud()
	for _frame: int in 10:
		await process_frame
	await create_timer(0.35).timeout
	# Keep transient VFX alive for the screenshot (the game hides them
	# after 0.2 s, but capture waits 0.35 s before grabbing the frame).
	if OS.get_environment("SH_CAPTURE_POSE") == "attack":
		var stage := clampi(int(OS.get_environment("SH_CAPTURE_STAGE")), 0, 2)
		if stage == 2:
			if game.spin_sprite != null:
				game.spin_sprite.visible = true
				game.spin_sprite.texture = SHData.vfx_frame("spin_slash", 1)
		else:
			if game.slash_sprite != null:
				game.slash_sprite.visible = true
				game.slash_sprite.texture = SHData.vfx_frame("combo_slashes", stage)
			game.slash_timer = 5.0
	await process_frame
	await process_frame
	paused = false
	var image := root.get_texture().get_image()
	var error := image.save_png(capture_path)
	print("[capture] %s (%s)" % [capture_path, error_string(error)])
	quit(0 if error == OK else 1)


## Prepara el duelo del Santuario: Haniko a la izquierda, Guardián a la derecha,
## HUD de jefe visible y sin banner. Idéntico al montaje de las capturas del jefe.
func _prepare_duel(game: Node2D) -> void:
	game._clear_enemies()
	game._set_zone(4, false)
	game._populate_zone()
	var boss = game.boss
	boss.state = SHBoss.State.CHASE
	boss.cooldown = 99.0
	boss.anim_player.play("idle")
	if game.banner != null:
		game.banner.visible = false
	if game.boss_hud != null:
		game.boss_hud.visible = true
		game.boss_hud.modulate.a = 1.0
	var lane: Rect2 = game.zone_walk_rect
	game.player.position = Vector2(lane.position.x + 250.0, lane.end.y - 70.0)
	game.player.flip_to(1.0)
	game.camera.position = game.player.position
	game.camera.reset_smoothing()
	for _i: int in 4:
		await process_frame


func _snap(capture_path: String) -> void:
	await process_frame
	await process_frame
	var image := root.get_texture().get_image()
	var error := image.save_png(capture_path)
	print("[capture] %s (%s)" % [capture_path, error_string(error)])
	paused = false
	quit(0 if error == OK else 1)


## Escenarios reales de verificación (renderer nativo, sin headless):
##  jump_apex    (a) ápice del salto con sombra clavada/reducida y panel con Espacio
##  jump_pisoton (b) salto por encima de la onda de attack_pisoton sin daño
##  aerial_slash (c1) tajo aéreo impactando al ciervo desde el salto
##  ember_dive   (c2) Picada de Brasa impactando en las baldosas
func _capture_scene(game: Node2D, scene: String, capture_path: String) -> void:
	await _prepare_duel(game)
	var player = game.player
	var boss = game.boss
	match scene:
		"jump_apex":
			game._start_jump(Vector2.ZERO)
			var guard := 0
			while player.en_el_aire and player.z_vel > 0.0 and guard < 300:
				await process_frame
				guard += 1
			paused = true
			print("[scene] jump_apex z=%.1f visual_y=%.1f ground_y=%.1f shadow_scale=%.2f shadow_alpha=%.2f en_aire=%s" % [
				player.z_height, player.visual_pivot.position.y, player.position.y,
				player.shadow.scale.x / player.shadow_base_scale.x, player.shadow.modulate.a,
				str(player.en_el_aire)
			])
			await _snap(capture_path)
		"jump_pisoton":
			boss.flip_to(-1.0)
			var impact: Vector2 = boss.position + Vector2(-62.0, 0.0)
			# Dentro del radio 175 del pisotón pero delante del ciervo (Y mayor)
			# para que Haniko se lea saltando por encima de la onda.
			player.position = Vector2(impact.x - 150.0, impact.y + 62.0)
			player.flip_to(1.0)
			game.camera.position = player.position
			game.camera.reset_smoothing()
			for _i: int in 3:
				await process_frame
			var hp_before: float = player.hp
			boss.cooldown = 99.0
			boss._start_attack("attack_pisoton")
			var total: float = float(SHBoss.DURATIONS["attack_pisoton"])
			var jumped := false
			var guard := 0
			while guard < 400:
				await process_frame
				guard += 1
				if not jumped and boss.state == SHBoss.State.ATTACK:
					var elapsed: float = total - boss._timer
					if elapsed >= 0.19:
						game._start_jump(Vector2.ZERO)
						jumped = true
				if boss._attack_fired:
					break
			# La onda se expande unos frames con Haniko todavía por encima de 42 px.
			for _i: int in 4:
				await process_frame
			paused = true
			print("[scene] jump_pisoton hp_before=%.1f hp_after=%.1f z=%.1f fired=%s" % [hp_before, player.hp, player.z_height, str(boss._attack_fired)])
			await _snap(capture_path)
		"aerial_slash":
			boss.flip_to(-1.0)
			player.position = Vector2(boss.position.x - 122.0, boss.position.y + 26.0)
			player.flip_to(1.0)
			game.camera.position = player.position
			game.camera.reset_smoothing()
			for _i: int in 3:
				await process_frame
			var boss_hp_before: float = boss.hp
			game._start_jump(Vector2.ZERO)
			var guard := 0
			while player.z_height < 55.0 and player.en_el_aire and guard < 120:
				await process_frame
				guard += 1
			# J real en ascenso -> tajo aéreo con hang-time y arco visible.
			Input.action_press("sh_attack")
			await process_frame
			Input.action_release("sh_attack")
			guard = 0
			while game.last_attack_impact_frame != 2 and guard < 120:
				await process_frame
				guard += 1
			# El destello del ciervo (0.12 s) termina y el arco de corte sigue visible.
			await create_timer(0.13).timeout
			paused = true
			print("[scene] aerial_slash z=%.1f boss_hp=%.1f->%.1f air_slash_used=%s" % [player.z_height, boss_hp_before, boss.hp, str(game.air_slash_used)])
			await _snap(capture_path)
		"ember_dive":
			boss.flip_to(-1.0)
			player.position = Vector2(boss.position.x - 104.0, boss.position.y + 22.0)
			player.flip_to(1.0)
			game.camera.position = player.position
			game.camera.reset_smoothing()
			for _i: int in 3:
				await process_frame
			var boss_hp_before: float = boss.hp
			game._start_jump(Vector2.ZERO)
			var guard := 0
			while player.en_el_aire and player.z_vel > 0.0 and guard < 120:
				await process_frame
				guard += 1
			# J real en descenso -> Picada de Brasa.
			Input.action_press("sh_attack")
			await process_frame
			Input.action_release("sh_attack")
			guard = 0
			while player.en_el_aire and guard < 120:
				await process_frame
				guard += 1
			# La onda achatada, las chispas y el número flotante se expanden.
			await create_timer(0.16).timeout
			paused = true
			print("[scene] ember_dive boss_hp=%.1f->%.1f z=%.1f dive_used=%s" % [boss_hp_before, boss.hp, player.z_height, str(game.air_dive_used)])
			await _snap(capture_path)
		"key_subida", "key_caida", "key_picada":
			boss.flip_to(-1.0)
			player.position = Vector2(boss.position.x - 150.0, boss.position.y + 26.0)
			player.flip_to(float(OS.get_environment("SH_CAPTURE_FLIP")) if OS.get_environment("SH_CAPTURE_FLIP") != "" else 1.0)
			game.camera.position = player.position
			game.camera.reset_smoothing()
			for _i: int in 3:
				await process_frame
			game._start_jump(Vector2.ZERO)
			var guard := 0
			if scene == "key_subida":
				while player.en_el_aire and player.z_height < 42.0 and guard < 200:
					await process_frame
					guard += 1
			else:
				while player.en_el_aire and player.z_vel > 0.0 and guard < 200:
					await process_frame
					guard += 1
				if scene == "key_caida":
					for _i: int in 3:
						await process_frame
				else:
					# J en descenso -> Picada de Brasa con pose haniko_picada.
					Input.action_press("sh_attack")
					await process_frame
					Input.action_release("sh_attack")
					for _i: int in 4:
						await process_frame
			paused = true
			print("[scene] %s key=%s z=%.1f vel=%.1f tex=%s weapon=%s angle=%.2f flip=%.0f" % [
				scene, player.key_pose_name, player.z_height, player.z_vel,
				(player.sprite.texture.resource_path.get_file() if player.sprite.texture is Texture2D and not (player.sprite.texture is AtlasTexture) else "<strip>"),
				str(player.weapon_sprite.visible), player.weapon_pivot.rotation, player.visual_pivot.scale.x
			])
			await _snap(capture_path)
		"boss_muerte":
			boss.flip_to(-1.0)
			for _i: int in 3:
				await process_frame
			boss.state = SHBoss.State.CHASE
			boss.take_damage(9999.0)
			await create_timer(0.95).timeout
			paused = true
			print("[scene] boss_muerte pose=%s alive=%s state=%s tex=%s valid=%s alpha=%.2f" % [
				boss._pose_actual, str(boss.alive), str(boss.state),
				(boss.cuerpo_completo.texture.resource_path.get_file() if boss.cuerpo_completo.texture != null else "<null>"),
				str(is_instance_valid(boss)), boss.visual_pivot.modulate.a
			])
			await _snap(capture_path)
		"reward_chest_closed", "reward_chest_open", "reward_chest_victory":
			# Purificación real del Guardián -> cofre a 1.5 s -> apertura -> reliquia -> panel.
			var wait_t := 2.15
			if scene == "reward_chest_open":
				wait_t = 2.90
			elif scene == "reward_chest_victory":
				wait_t = 4.25
			boss.state = SHBoss.State.CHASE
			boss.take_damage(9999.0)
			await create_timer(wait_t).timeout
			paused = true
			var chest: SHRewardChest = game.reward_chest as SHRewardChest
			var info := "scene=%s chest=%s state=%s tex=%s victory=%s" % [
				scene, str(chest != null and is_instance_valid(chest)),
				(str(chest.state) if chest != null else "<null>"),
				((chest._sprite.texture.resource_path.get_file() if chest._sprite.texture != null else "<null>") if chest != null else "<null>"),
				str(game.victory_panel != null and game.victory_panel.visible)
			]
			if chest != null and is_instance_valid(chest):
				info += " pos=%s" % str(chest.position)
			print("[scene] " + info)
			await _snap(capture_path)
		"especial_carga", "especial_carga_ataque", "especial_estallido", "especial_meteoros", "especial_remate", "key_lanzamiento":
			boss.flip_to(-1.0)
			player.position = Vector2(boss.position.x - 150.0, boss.position.y + 26.0)
			player.flip_to(1.0)
			game.camera.position = player.position
			game.camera.reset_smoothing()
			for _i: int in 3:
				await process_frame
			var hp_before: float = player.hp
			var boss_hp_before: float = boss.hp
			var telegraph_before: float = -1.0
			if scene == "especial_carga_ataque" or scene == "especial_remate":
				# El jefe carga un pisotón justo antes de la especial: su
				# telegraph queda congelado en pantalla mientras Haniko carga.
				boss._iniciar_ataque_con_carga("attack_pisoton")
				boss.cooldown = 99.0
				await create_timer(0.24).timeout
				await process_frame
				if not boss._telegraphs_activos.is_empty() and is_instance_valid(boss._telegraphs_activos[0]):
					telegraph_before = float(boss._telegraphs_activos[0]._progreso)
			game.brasa_actual = game.BRASA_MAX
			game._refresh_hud()
			Input.action_press("sh_especial")
			await process_frame
			await process_frame
			Input.action_release("sh_especial")
			var target_t := 0.45
			if scene == "especial_carga_ataque":
				target_t = 0.50
			elif scene == "especial_estallido":
				target_t = 0.76
			elif scene == "especial_meteoros":
				target_t = 0.94
			elif scene == "especial_remate":
				target_t = 1.08
			elif scene == "key_lanzamiento":
				target_t = 0.74
			var guard := 0
			while game.special_elapsed < target_t and guard < 900:
				await process_frame
				guard += 1
			paused = true
			var info := "scene=%s t=%.3f active=%s paused=%s pose=%s circle=%s lines=%s/%s vignette=%.2f" % [
				scene, game.special_elapsed, str(game.special_active), str(paused),
				str(player.special_pose_active),
				str(game.special_circulo != null and game.special_circulo.visible),
				str(game.special_lineas_back != null and game.special_lineas_back.visible),
				str(game.special_lineas_front != null and game.special_lineas_front.visible),
				game.special_vignette_alpha,
			]
			if scene == "key_lanzamiento":
				info += " key=%s tex=%s weapon=%s angle=%.2f" % [
					player.key_pose_name,
					(player.special_pose_texture.resource_path.get_file() if player.special_pose_texture != null else "<null>"),
					str(player.weapon_sprite.visible), player.weapon_pivot.rotation
				]
			if scene == "especial_carga_ataque" or scene == "especial_remate":
				info += " hp=%.1f->%.1f boss_state=%s telegraph=%.3f->%.3f boss_hp=%.1f->%.1f" % [
					hp_before, player.hp, str(boss.state), telegraph_before,
					(boss._telegraphs_activos[0]._progreso if not boss._telegraphs_activos.is_empty() and is_instance_valid(boss._telegraphs_activos[0]) else -1.0),
					boss_hp_before, boss.hp
				]
			print("[scene] " + info)
			await _snap(capture_path)
		"haniko_combo_fx", "haniko_dash_fx":
			game._clear_enemies()
			game._set_zone(4, false)
			game._populate_zone()
			if game.banner != null:
				game.banner.visible = false
			player.position = Vector2(game.zone_walk_rect.position.x + 420.0, game.zone_walk_rect.end.y - 80.0)
			player.flip_to(1.0)
			game.camera.position = player.position
			game.camera.reset_smoothing()
			for _i: int in 4:
				await process_frame
			if scene == "haniko_combo_fx":
				var stage := clampi(int(OS.get_environment("SH_CAPTURE_STAGE")), 0, 2)
				game.combo_stage = stage
				game.attack_busy = false
				game.attack_cd = 0.0
				game.combo_reset = 0.0
				Input.action_press("sh_attack")
				await process_frame
				await process_frame
				Input.action_release("sh_attack")
				var guard := 0
				while game.last_attack_impact_frame != 2 and guard < 200:
					await process_frame
					guard += 1
				await create_timer(0.05).timeout
				paused = true
				print("[scene] combo_fx stage=%d slash_visible=%s slash_scale=%.2f spin_visible=%s" % [
					stage, str(game.slash_sprite.visible), game.slash_sprite.scale.x, str(game.spin_sprite.visible)
				])
			else:
				game.dash_cd = 0.0
				Input.action_press("sh_dash")
				await process_frame
				await process_frame
				Input.action_release("sh_dash")
				await create_timer(0.05).timeout
				paused = true
				print("[scene] dash_fx dash_time=%.3f trail_visible=%s trail_scale=%.2f" % [
					game.dash_time, str(game.dash_trail_sprite.visible), game.dash_trail_sprite.scale.x
				])
			await _snap(capture_path)
		"stats_panel":
			game.build.stats.add_xp(150.0, 1.0)
			game._toggle_stats()
			paused = true
			print("[scene] stats_panel lvl=%d pts=%d visible=%s" % [
				game.build.stats.level, game.build.stats.unspent_points, str(game.stats_panel.visible)
			])
			await _snap(capture_path)
		"fase5_gamefeel":
			# Salto real + anticipación de cámara + Hitbox de ataque en un solo plano.
			game._start_jump(Vector2.RIGHT, false, true)
			for _i: int in 8:
				game._update_jump_physics(1.0 / 60.0)
				game._update_camera(1.0 / 60.0)
			game.player.motion = Vector2(260.0, 0.0)
			for _i: int in 12:
				game._update_camera(1.0 / 60.0)
			paused = true
			print("[scene] fase5_gamefeel z=%.1f look=%.1f coyote=%.2f cut=%s body=%s" % [
				game.player.z_height, game.camera_look_offset, game.coyote_timer,
				str(game.jump_cut_applied), str(game.player is CharacterBody2D)
			])
			await _snap(capture_path)
		_:
			push_error("SH_CAPTURE_SCENE desconocido: " + scene)
			paused = false
			quit(1)
