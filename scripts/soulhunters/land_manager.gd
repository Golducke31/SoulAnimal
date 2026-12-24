class_name SHLandManager
extends Node

## Gestor de parcelas de "Land Creation" (Fase 4). Mantiene un mapa de parcelas
## editables y permite añadir, seleccionar y clonar tierras en tiempo real sin
## reiniciar el combate. Las parcelas por defecto se siembran desde SHData.ZONES.

signal plot_added(plot: SHLandPlot)
signal plot_selected(plot: SHLandPlot)

@export var plots: Array[SHLandPlot] = []
@export var active_index: int = 0


func _ready() -> void:
	if plots.is_empty():
		seed_default_lands()


func seed_default_lands() -> void:
	plots.clear()
	for i: int in SHData.ZONES.size():
		plots.append(SHLandPlot.from_zone(i))
	active_index = 0


func current_plot() -> SHLandPlot:
	if active_index < 0 or active_index >= plots.size():
		return null
	return plots[active_index]


func select(index: int) -> SHLandPlot:
	if index < 0 or index >= plots.size():
		return null
	active_index = index
	var plot := current_plot()
	if plot != null:
		plot_selected.emit(plot)
	return plot


func add_plot(plot: SHLandPlot, from_preset: int = -1) -> SHLandPlot:
	if plot == null:
		return null
	if from_preset >= 0 and from_preset < plots.size():
		# Clona la configuración de una parcela base (bioma/walk_rects/tinte).
		var base := plots[from_preset]
		plot.backdrop = base.backdrop
		plot.tint = base.tint
		plot.world_size = base.world_size
		plot.walk_rects = base.walk_rects.duplicate()
		plot.exits = base.exits.duplicate()
		plot.waves = base.waves.duplicate()
	plots.append(plot)
	plot_added.emit(plot)
	return plot


func plot_count() -> int:
	return plots.size()