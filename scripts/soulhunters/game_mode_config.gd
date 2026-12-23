class_name SHGameModeConfig
extends Resource

## Configuracion por modo de juego. Se asigna desde el Inspector o se carga
## uno de los presets en data/modes/. Controla tokens de ataque, multiplicadores
## de progresion y si el progreso / la build persisten entre sesiones.

@export var mode_id: String = "exploracion"
@export var max_attack_tokens: int = 2
@export var xp_mult: float = 1.0
@export var drop_mult: float = 1.0
@export var enemy_hp_mult: float = 1.0
@export var enemy_dmg_mult: float = 1.0
@export var respawn_on_reenter: bool = true
@export var persistent_progress: bool = true
@export var use_persistent_build: bool = true


static func load_mode(id: String) -> SHGameModeConfig:
	var path := "res://data/modes/modo_%s.tres" % id
	if ResourceLoader.exists(path):
		var res := load(path) as SHGameModeConfig
		if res != null:
			return res
	return SHGameModeConfig.new()