extends SceneTree

func _initialize() -> void:
	var packed := load("res://scenes/soulhunters/main.tscn") as PackedScene
	var game: Node2D = packed.instantiate()
	root.add_child(game)
	var state: Node = root.get_node("SHState")
	state.reset_progress()
	await process_frame
	game.start_hunt()
	await process_frame
	game.combo_stage = 0
	game.attack_busy = false
	game.attack_cd = 0.0
	game._basic_attack()
	game.player._animate_sprite(0.14)
	print("slash=", game.slash_sprite)
	print("slash visible=", game.slash_sprite.visible)
	print("slash tex=", game.slash_sprite.texture)
	print("slash tex region=", (game.slash_sprite.texture as AtlasTexture).region if game.slash_sprite.texture is AtlasTexture else "none")
	print("slash pos=", game.slash_sprite.position, " scale=", game.slash_sprite.scale)
	print("slash material=", game.slash_sprite.material)
	print("slash global=", game.slash_sprite.global_position)
	print("slash canvas=", game.slash_sprite.get_global_transform_with_canvas().origin)
	print("slash tex size=", game.slash_sprite.texture.get_size())
	print("visual scale=", game.player.visual_pivot.scale, " pos=", game.player.visual_pivot.position)
	print("player pos=", game.player.position, " camera=", game.camera.position)
	print("pending=", game.pending_attack)
	quit(0)
