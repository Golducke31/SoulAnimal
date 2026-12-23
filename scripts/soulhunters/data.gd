class_name SHData
extends RefCounted

## Central, read-only game data. Nothing here pauses gameplay; it is only a catalog.

const ART := "res://assets/soulhunters/"

const PALETTE := {
	"parchment": Color("efe2c4"),
	"ink": Color("4b382d"),
	"sage": Color("8fae77"),
	"moss": Color("6f8f5f"),
	"jade": Color("7fbf9a"),
	"coral": Color("d46a5a"),
	"amber": Color("e0a24a"),
	"violet": Color("7a5a9e"),
	"teal": Color("4f9aa8"),
	"bark": Color("6b6558"),
	"sky": Color("bcd3d0"),
	"cream": Color("e8d9b0"),
}

const CHARACTERS := {
	"haniko": {
		"name": "Haniko",
		"title": "Cazadora de Brasas",
		"texture": ART + "characters/haniko.png",
		"hp": 116.0,
		"speed": 270.0,
		"color": Color("d46a5a"),
		"innate": "Paso de Brasa",
		"innate_cooldown": 5.0,
		"special": "Lluvia de Brasas",
		"brasa_max": 100.0,
		"trait": "Ojo Carmesí: revela enemigos debilitados",
		"lore": "Cazadora de capucha naranja brasa, marcas en la mandíbula y un cuchillo robusto.",
	},
}

const WEAPONS := {
	"iron_knife": {
		"name": "Cuchillo de hierro",
		"icon": ART + "weapons/iron_knife.png",
		"texture": ART + "weapons/iron_knife.png",
		"damage": 13.0,
		"cooldown": 0.29,
		"range": 86.0,
		"skill": "Doble Tajo",
		"skill_cooldown": 4.4,
		"color": Color("d9d6c4"),
		"kind": "slash",
		"archetype": "knife",
		"attack_angles": [-2.1, -0.85, 0.0, 0.55, 0.15],
		"hitbox_size": Vector2(40.0, 24.0),
		"hitbox_offset": Vector2(28.0, -22.0),
		"description": "Hoja desgastada de acero y empuñadura de cuero. Rápido y fiable.",
	},
	"bone_blade": {
		"name": "Hoja curva de hueso",
		"icon": ART + "weapons/bone_blade.png",
		"texture": ART + "weapons/bone_blade.png",
		"damage": 16.0,
		"cooldown": 0.33,
		"range": 98.0,
		"skill": "Colmillo de Conejo",
		"skill_cooldown": 4.8,
		"color": Color("f2d9a1"),
		"kind": "slash",
		"archetype": "knife",
		"attack_angles": [-2.2, -0.9, 0.0, 0.65, 0.2],
		"hitbox_size": Vector2(46.0, 26.0),
		"hitbox_offset": Vector2(30.0, -24.0),
		"description": "Filo curvo de marfil con atadura de tela naranja brasa. Busca el flanco.",
	},
	"spirit_fang": {
		"name": "Daga de colmillo espiritual",
		"icon": ART + "weapons/spirit_fang.png",
		"texture": ART + "weapons/spirit_fang.png",
		"damage": 14.0,
		"cooldown": 0.31,
		"range": 108.0,
		"skill": "Colmillo Espiritual",
		"skill_cooldown": 5.2,
		"color": Color("7fe5cf"),
		"kind": "bolt",
		"archetype": "knife",
		"attack_angles": [-1.9, -0.75, 0.0, 0.5, 0.1],
		"hitbox_size": Vector2(44.0, 24.0),
		"hitbox_offset": Vector2(30.0, -24.0),
		"description": "Hoja translúcida turquesa con mango carmesí. Lanza una estela espectral.",
	},
}

const EQUIPMENT := {
	"amulet": {
		"name": "Amuleto de Hoja",
		"icon": ART + "icons/equipment_amulet.png",
		"bonus": "+12 vida",
		"hp": 12.0,
		"speed": 0.0,
	},
	"mantle": {
		"name": "Mantelo de Musgo",
		"icon": ART + "icons/equipment_amulet.png",
		"bonus": "+30 vida",
		"hp": 30.0,
		"speed": 0.0,
	},
	"greaves": {
		"name": "Grebas de Brisa",
		"icon": ART + "icons/equipment_amulet.png",
		"bonus": "+12% velocidad",
		"hp": 0.0,
		"speed": 1.12,
	},
}

const ENEMIES := {
	"bramble": {
		"name": "Espíritu de Espina",
		"texture": ART + "enemies/bramble_wolf.png",
		"hp": 72.0,
		"speed": 96.0,
		"damage": 9.0,
		"xp": 14,
		"radius": 22.0,
		"color": Color("4fb3a6"),
		"scale": 0.42,
	},
	"guardian": {
		"name": "Guardián de Raíz",
		"texture": ART + "enemies/bramble_wolf.png",
		"hp": 145.0,
		"speed": 72.0,
		"damage": 15.0,
		"xp": 28,
		"radius": 28.0,
		"color": Color("c39a5b"),
		"scale": 0.58,
	},
	"king": {
		"name": "Rey Hueco",
		"texture": ART + "enemies/bramble_wolf.png",
		"hp": 520.0,
		"speed": 82.0,
		"damage": 22.0,
		"xp": 140,
		"radius": 40.0,
		"color": Color("7a5a9e"),
		"scale": 0.78,
	},
	"rabbit": {
		"name": "Conejo Salvaje",
		"texture": ART + "enemies/rabbit.png",
		"hp": 35.0,
		"speed": 115.0,
		"damage": 10.0,
		"xp": 16,
		"radius": 22.0,
		"color": Color("c9b48a"),
		"scale": 0.42,
		"attack_kind": "leap",
		"attack_speed": 320.0,
		"attack_range_x": 150.0,
		"attack_align_y": 34.0,
		"telegraph": 0.42,
		"attack_duration": 0.40,
		"attack_cooldown": 1.15,
		"knockback_resist": 1.1,
	},
	"deer_guardian": {
		"name": "Ciervo Guardián de la Cascada",
		"texture": ART + "boss/torso.png",
		"hp": 460.0,
		"speed": 74.0,
		"damage": 18.0,
		"xp": 120,
		"radius": 56.0,
		"color": Color("c98f5a"),
		"scale": 0.24,
		"attack_kind": "charge",
		"attack_speed": 285.0,
		"attack_range_x": 190.0,
		"attack_align_y": 90.0,
		"telegraph": 0.70,
		"attack_duration": 0.55,
		"attack_cooldown": 1.5,
		"knockback_resist": 0.15,
	},
	"boar": {
		"name": "Jabalí Musgoso",
		"texture": ART + "enemies/boar.png",
		"hp": 90.0,
		"speed": 70.0,
		"damage": 15.0,
		"xp": 30,
		"radius": 30.0,
		"color": Color("8a6a4a"),
		"scale": 0.42,
		"attack_kind": "charge",
		"attack_speed": 270.0,
		"attack_range_x": 175.0,
		"attack_align_y": 30.0,
		"telegraph": 0.60,
		"attack_duration": 0.42,
		"attack_cooldown": 1.4,
		"knockback_resist": 0.4,
	},
}

const ZONES := [
	{
		"id": "sendero",
		"name": "Sendero de Musgo",
		"backdrop": ART + "environment/zone1_sendero.png",
		"tint": Color(1.0, 1.0, 1.0, 0.0),
		"world_size": Vector2(1680, 720),
		"walk_rects": [Rect2(24, 560, 1632, 135)],
		"exits": {"west": -1, "east": 1},
		"spawns": {"west": Vector2(100, 625), "east": Vector2(1580, 625)},
		"enemies": ["rabbit"],
		"max_enemies": 5,
		"spawn_interval": 1.6,
	},
	{
		"id": "arroyo",
		"name": "Claro del Arroyo",
		"backdrop": ART + "environment/zone2_arroyo.png",
		"tint": Color(0.96, 0.94, 0.86, 0.06),
		"world_size": Vector2(1680, 720),
		"walk_rects": [Rect2(24, 560, 1632, 135), Rect2(600, 250, 220, 390)],
		"exits": {"west": 0, "east": 2, "north": 3, "south": -1},
		"spawns": {
			"west": Vector2(100, 625), "east": Vector2(1580, 625),
			"north": Vector2(710, 335), "south": Vector2(710, 660),
		},
		"enemies": ["rabbit", "boar"],
		"max_enemies": 6,
		"spawn_interval": 1.7,
	},
	{
		"id": "crepusculo",
		"name": "Arboleda del Crepúsculo",
		"backdrop": ART + "environment/zone3_crepusculo.png",
		"tint": Color(0.95, 0.87, 0.84, 0.18),
		"world_size": Vector2(1680, 720),
		"walk_rects": [Rect2(24, 565, 1632, 130)],
		"exits": {"west": 1},
		"spawns": {"west": Vector2(100, 625), "east": Vector2(1580, 625)},
		"enemies": ["rabbit", "boar"],
		"max_enemies": 6,
		"spawn_interval": 1.7,
	},
	{
		"id": "cascada",
		"name": "Subida de la Cascada",
		"backdrop": ART + "environment/zone_north_cascada.png",
		"tint": Color(0.78, 0.90, 0.92, 0.14),
		"world_size": Vector2(1280, 1706),
		"walk_rects": [
			Rect2(430, 1520, 430, 170),
			Rect2(150, 1110, 640, 520),
			Rect2(380, 850, 540, 360),
			Rect2(540, 510, 580, 450),
			Rect2(500, 140, 470, 480),
		],
		"exits": {"south": 1, "north": 4},
		"spawns": {"south": Vector2(640, 1590), "north": Vector2(720, 250)},
		"enemies": ["rabbit", "boar"],
		"max_enemies": 5,
		"spawn_interval": 1.8,
	},
	{
		"id": "santuario",
		"name": "Santuario de la Cascada",
		"backdrop": ART + "environment/zone_boss_santuario.png",
		"tint": Color(1.0, 0.93, 0.82, 0.10),
		"world_size": Vector2(1280, 720),
		"walk_rects": [Rect2(150, 360, 980, 300)],
		"exits": {"south": 3},
		"spawns": {"south": Vector2(380, 610), "north": Vector2(640, 430)},
		"enemies": [],
		"max_enemies": 0,
		"spawn_interval": 999.0,
		"boss": true,
		"lock_exits": true,
	},
]

const WORLD_WIDTH := 4200.0
const WORLD_TOP := 250.0
const WORLD_BOTTOM := 700.0
const GATE_ONE := 2350.0
const GATE_TWO := 3450.0

static var PATHS: Array = []


## Three connected trails. Actors are locked to these polylines; there is no
## free 2D drifting and no possibility of walking off the designed route.
static func paths() -> Array:
	if PATHS.is_empty():
		PATHS = [
			SHPath.new("moss_trail", "Sendero de Musgo", [
				Vector2(60, 660), Vector2(360, 620), Vector2(660, 570),
				Vector2(960, 520), Vector2(1260, 500), Vector2(1560, 530),
				Vector2(1860, 570), Vector2(2160, 620),
			]),
			SHPath.new("root_gate", "Puerta de Raíces", [
				Vector2(2160, 620), Vector2(2460, 580), Vector2(2760, 540),
				Vector2(3060, 510), Vector2(3240, 500),
			]),
			SHPath.new("heart_oak", "Corazón del Roble", [
				Vector2(3240, 500), Vector2(3540, 530), Vector2(3840, 570),
				Vector2(4140, 620), Vector2(4200, 640),
			]),
		]
	return PATHS


static func tex(path: String) -> Texture2D:
	return load(path) as Texture2D


static var ANIM_ATLASES: Dictionary = {}
static var VFX_ATLASES: Dictionary = {}
static var ENEMY_ATLASES: Dictionary = {}


## Enemy sheets are Hframes=2 strips: frame 0 patrol/idle, frame 1 attack.
static func enemy_frame(enemy_id: String, frame: int) -> Texture2D:
	var key := "%s/%d" % [enemy_id, frame]
	if ENEMY_ATLASES.has(key):
		return ENEMY_ATLASES[key] as Texture2D
	var def: Dictionary = ENEMIES.get(enemy_id, {})
	if def.is_empty():
		return null
	var strip := tex(str(def.get("texture", "")))
	var anim: Dictionary = SHEnemyAnim.ANIMS.get(enemy_id, {})
	if strip == null or anim.is_empty():
		return null
	var cell := anim.get("cell", Vector2.ZERO) as Vector2
	var atlas := AtlasTexture.new()
	atlas.atlas = strip
	atlas.region = Rect2(Vector2(cell.x * float(frame), 0.0), cell)
	ENEMY_ATLASES[key] = atlas
	return atlas


## VFX frames use the same Hframes-strip + AtlasTexture approach as the body.
static func vfx_frame(anim_id: String, frame: int) -> Texture2D:
	var key := "%s/%d" % [anim_id, frame]
	if VFX_ATLASES.has(key):
		return VFX_ATLASES[key] as Texture2D
	var definition: Dictionary = SHVfxAnim.ANIMS.get(anim_id, {})
	if definition.is_empty():
		return null
	var strip := tex(ART + "vfx/" + anim_id + ".png")
	if strip == null:
		return null
	var cell := definition.get("cell", Vector2.ZERO) as Vector2
	var atlas := AtlasTexture.new()
	atlas.atlas = strip
	atlas.region = Rect2(Vector2(cell.x * float(frame), 0.0), Vector2(cell.x, strip.get_height()))
	VFX_ATLASES[key] = atlas
	return atlas


## One AtlasTexture per frame, cut from an Hframes strip. Cached so swapping
## frames never allocates a resource during combat and every cell keeps the
## identical size (no texture filter artefacts or drifting pivot).
static func haniko_anim_frame(anim_id: String, frame: int) -> Texture2D:
	var key := "%s/%d" % [anim_id, frame]
	if ANIM_ATLASES.has(key):
		return ANIM_ATLASES[key] as Texture2D
	var definition: Dictionary = SHHanikoAnim.ANIMS.get(anim_id, {})
	if definition.is_empty():
		return null
	var strip := tex(str(definition.get("texture", "")))
	if strip == null:
		return null
	var cell := definition.get("cell", Vector2.ZERO) as Vector2
	var atlas := AtlasTexture.new()
	atlas.atlas = strip
	atlas.region = Rect2(Vector2(cell.x * float(frame), 0.0), Vector2(cell.x, strip.get_height()))
	ANIM_ATLASES[key] = atlas
	return atlas


static func haniko_idle_frame() -> Texture2D:
	return haniko_anim_frame("idle_side", 0)


static func haniko_walk_frames() -> Dictionary:
	var result: Dictionary = {}
	for direction: String in ["side", "up", "down"]:
		var anim_id := "walk_" + direction
		var definition: Dictionary = SHHanikoAnim.ANIMS.get(anim_id, {})
		var frames: Array = []
		for frame: int in int(definition.get("frames", 4)):
			frames.append(haniko_anim_frame(anim_id, frame))
		result[direction] = frames
	return result


static func setup_input() -> void:
	var bindings := {
		# J ataca; Espacio queda reservado para el salto real de Haniko.
		"sh_attack": [KEY_J],
		"sh_heavy": [KEY_H],
		"sh_guard": [KEY_F],
		"sh_crouch": [KEY_S],
		"salto": [KEY_SPACE],
		"sh_innate": [KEY_K, KEY_Q],
		"sh_weapon": [KEY_L, KEY_E],
		"sh_especial": [KEY_U],
		"sh_run": [KEY_SHIFT],
		"sh_dash": [KEY_CTRL],
		"sh_equipment": [KEY_I],
		"sh_stats": [KEY_TAB, KEY_C],
	}
	for action: String in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.15)
		for code: int in bindings[action]:
			var event := InputEventKey.new()
			event.keycode = code
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	# Limpia el mapeo legado que usaba Espacio como ataque.
	var legacy_space := InputEventKey.new()
	legacy_space.keycode = KEY_SPACE
	if InputMap.action_has_event("sh_attack", legacy_space):
		InputMap.action_erase_event("sh_attack", legacy_space)
	_ensure_gamepad()


static func _ensure_gamepad() -> void:
	var pads := {
		"sh_attack": JOY_BUTTON_A,
		"salto": JOY_BUTTON_RIGHT_SHOULDER,
		"sh_dash": JOY_BUTTON_B,
		"sh_innate": JOY_BUTTON_X,
		"sh_weapon": JOY_BUTTON_Y,
		"sh_especial": JOY_BUTTON_LEFT_SHOULDER,
	}
	for action: String in pads:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.15)
		var event := InputEventJoypadButton.new()
		event.button_index = pads[action]
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
