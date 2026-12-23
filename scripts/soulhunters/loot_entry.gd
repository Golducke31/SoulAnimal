class_name SHLootEntry
extends Resource

## Una entrada de la tabla de loot: peso relativo, rango de cantidad y XP.

@export var item_id: String = "xp_crystal"
@export_range(0.0, 100.0, 0.1) var weight: float = 10.0
@export var min_count: int = 1
@export var max_count: int = 3
@export var xp_value: int = 6