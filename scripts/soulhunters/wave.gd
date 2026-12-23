class_name SHWave
extends Resource

## Una oleada configurable desde el Inspector: tipo, cantidad y puntos de spawn.
## Si spawn_points esta vacio, el director los genera alrededor del hogar.

@export var enemy_type: String = "rabbit"
@export_range(1, 12, 1) var count: int = 3
@export var spawn_points: Array[Vector2] = []