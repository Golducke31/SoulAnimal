extends SceneTree

func _initialize() -> void:
	var strip := SHData.haniko_idle_frame() as AtlasTexture
	print("strip=", strip)
	print("strip atlas=", strip.atlas)
	print("strip atlas path=", strip.atlas.resource_path if strip.atlas else "null")
	print("strip region=", strip.region)
	print("weapon path=", SHData.tex(str(SHData.WEAPONS.iron_knife.texture)).resource_path)
	print("anims=", SHHanikoAnim.ANIMS.keys())
	quit(0)
