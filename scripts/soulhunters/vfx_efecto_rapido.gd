extends Node2D

## One-shot VFX: texture is assigned after instancing; scales and fades out.
var lifetime: float = 0.6
var start_scale: float = 0.4
var end_scale: float = 1.0

func play(at: Vector2, texture: Texture2D, dur: float = 0.6, from_scale: float = 0.4, to_scale: float = 1.0) -> void:
	position = at
	lifetime = dur
	start_scale = from_scale
	end_scale = to_scale
	var sprite: Sprite2D = get_node_or_null("Sprite2D")
	if sprite != null:
		sprite.texture = texture
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ONE * end_scale, dur * 0.55).from(Vector2.ONE * start_scale)
	tween.tween_property(self, "modulate:a", 0.0, dur).set_delay(dur * 0.35)
	tween.chain().tween_callback(queue_free)
