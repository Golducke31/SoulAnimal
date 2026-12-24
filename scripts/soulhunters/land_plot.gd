class_name SHLandPlot
extends Resource

## Parcela editable de "Land Creation" (Fase 4). Permite definir desde el
## Inspector un bioma, sus rectángulos de marcha, salidas, oleadas y tinte,
## reutilizando el sistema de encuentros existente sin tocar código.

enum Biome { PRADERA, BOSQUE, RIBERA, RUINAS, CENIZA, SANTUARIO }

@export var id: String = "land_pradera"
@export var display_name: String = "Pradera de Musgo"
@export var biome: Biome = Biome.PRADERA
@export var backdrop: Texture2D = null
@export var tint: Color = Color(1, 1, 1, 0)
@export var world_size: Vector2 = Vector2(1680, 720)
@export var walk_rects: Array[Rect2] = [Rect2(24, 560, 1632, 135)]
@export var exits: Dictionary = {}
@export var waves: Array[SHWave] = []
@export var is_boss_arena: bool = false


static func from_zone(zone_index: int) -> SHLandPlot:
	if zone_index < 0 or zone_index >= SHData.ZONES.size():
		return SHLandPlot.new()
	var z: Dictionary = SHData.ZONES[zone_index]
	var plot := SHLandPlot.new()
	plot.id = str(z.get("id", "land_%d" % zone_index))
	plot.display_name = str(z.get("name", plot.id))
	plot.backdrop = SHData.tex(str(z.get("backdrop", "")))
	plot.tint = z.get("tint", Color(1, 1, 1, 0)) as Color
	plot.world_size = z.get("world_size", Vector2(1680, 720)) as Vector2
	plot.exits = (z.get("exits", {}) as Dictionary).duplicate()
	plot.is_boss_arena = bool(z.get("boss", false))
	var rects: Array = z.get("walk_rects", [])
	for item in rects:
		plot.walk_rects.append(item as Rect2)
	plot.waves = SHEncounterDirector.default_waves(zone_index)
	match zone_index:
		0: plot.biome = Biome.PRADERA
		1: plot.biome = Biome.RIBERA
		2: plot.biome = Biome.BOSQUE
		3: plot.biome = Biome.RUINAS
		_: plot.biome = Biome.SANTUARIO
	return plot