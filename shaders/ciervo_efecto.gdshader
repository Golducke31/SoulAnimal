shader_type canvas_item;
// --- Fragment parameters (kept intact) ---
uniform float contraste : hint_range(0.8, 1.4) = 1.08;
uniform float saturacion : hint_range(0.7, 1.4) = 1.05;
uniform vec4 rim_color : source_color = vec4(0.42, 0.96, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.24;
uniform float rim_width : hint_range(0.5, 4.0) = 1.8;
uniform vec2 rim_direction = vec2(0.55, -0.84);
uniform vec4 flash_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
// --- Subtle living-breath parameters (vertex) ---
uniform float anim_vivo : hint_range(0.0, 2.0) = 1.0;
uniform float breath_speed : hint_range(0.5, 6.0) = 2.1;
uniform float breath_amp_px : hint_range(0.0, 12.0) = 3.5;
uniform float sway_amp_px : hint_range(0.0, 10.0) = 2.2;

void vertex() {
	float ancla_pies = 1.0 - smoothstep(0.76, 0.94, UV.y);
	float onda_resp = sin(TIME * breath_speed);
	float zona_pecho = smoothstep(0.22, 0.55, UV.y) * (1.0 - smoothstep(0.55, 0.88, UV.y));
	VERTEX.y -= onda_resp * breath_amp_px * (zona_pecho + 0.35 * ancla_pies) * anim_vivo;
	float zona_alta = 1.0 - smoothstep(0.0, 0.45, UV.y);
	VERTEX.x += sin(TIME * (breath_speed * 0.65) + 0.8) * sway_amp_px * zona_alta * anim_vivo;
	float zona_panuelo = (1.0 - smoothstep(0.05, 0.42, UV.x))
		* smoothstep(0.42, 0.62, UV.y) * (1.0 - smoothstep(0.68, 0.86, UV.y));
	VERTEX.x += sin(TIME * (breath_speed * 1.35) + 1.4) * (sway_amp_px * 1.3) * zona_panuelo * anim_vivo;
}

void fragment() {
	vec4 col = COLOR;
	if (col.a <= 0.01) discard;
	vec3 rgb = clamp((col.rgb - 0.5) * contraste + 0.5, 0.0, 1.0);
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	rgb = mix(vec3(luma), rgb, saturacion);
	vec2 dir = normalize(rim_direction);
	float neighbor_alpha = texture(TEXTURE, UV + dir * TEXTURE_PIXEL_SIZE * rim_width).a;
	float edge = clamp(1.0 - neighbor_alpha, 0.0, 1.0);
	rgb += rim_color.rgb * edge * rim_strength;
	rgb = mix(rgb, flash_color.rgb, flash_amount);
	COLOR = vec4(clamp(rgb, 0.0, 1.0), col.a);
}
