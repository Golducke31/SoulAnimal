extends SceneTree

func _initialize() -> void:
	call_deferred("_draw_test")

func _draw_test() -> void:
	var sprite := Sprite2D.new()
	sprite.texture = SHData.vfx_frame("combo_slashes", 0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * 0.5
	sprite.position = Vector2(640, 360)
	root.add_child(sprite)
	await process_frame
	await create_timer(0.1).timeout
	var image := root.get_texture().get_image()
	var err := image.save_png("C:/Users/emanu/WorkBuddy AI/2026-12-18-12-34-33/_tmp_hanikodos/vfx_direct.png")
	print("[vfx-direct] ", error_string(err))
	quit(0)
