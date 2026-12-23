extends Node

## Reloj de la especial "Lluvia de Brasas".
##
## Se procesa con PROCESS_MODE_ALWAYS: avanza la línea de tiempo y las tweens de
## la cinemática mientras el árbol está PAUSADO. Todo lo demás (jefe, bestias,
## proyectiles, telegraphs, partículas del mundo, HUD, cámara) queda congelado
## durante la ejecución y el impacto de la especial, sin perder ni un fotograma.

@export var game: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)


func _process(delta: float) -> void:
	if game != null and is_instance_valid(game) and game.has_method("_special_clock_tick"):
		game._special_clock_tick(delta)
