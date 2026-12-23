class_name SHEncounterDirector
extends Node

## Orquesta las zonas de encuentro y los tokens de ataque. Sustituye al spawn
## infinito por tiempo. Mantiene el conjunto de zonas ya despejadas para no
## volver a spawnear hasta reiniciar la partida o (segun modo) re-entrar.

signal encounter_cleared(zone_index: int)

@export var mode: SHGameModeConfig = null

var tokens: SHAttackTokenManager
var zone: SHEncounterZone = null
var zone_index: int = -1
var _cleared: Dictionary = {} # zone_index -> true
var _game: Node = null


func _ready() -> void:
	if mode == null:
		mode = SHGameModeConfig.load_mode("exploracion")
	tokens = SHAttackTokenManager.new()
	tokens.name = "AttackTokens"
	add_child(tokens)
	tokens.set_max(mode.max_attack_tokens)


func apply_mode(new_mode: SHGameModeConfig) -> void:
	mode = new_mode
	if tokens != null:
		tokens.set_max(mode.max_attack_tokens)


func start_zone(index: int, game: Node) -> void:
	_game = game
	if zone != null:
		zone.reset()
		zone.queue_free()
		zone = null
	zone_index = index
	tokens.clear()
	var def: Dictionary = SHData.ZONES[index]
	if bool(def.get("boss", false)) or int(def.get("max_enemies", 0)) <= 0:
		return
	if _cleared.has(index) and not mode.respawn_on_reenter:
		return
	zone = SHEncounterZone.new()
	zone.name = "EncounterZone"
	add_child(zone)
	zone.waves = default_waves(index)
	zone.wave_cleared.connect(_on_wave_cleared)
	zone.encounter_cleared.connect(_on_encounter_cleared)
	zone.begin(game)


func _on_wave_cleared(wave_index: int) -> void:
	if _game != null and _game.has_method("on_wave_cleared"):
		_game.call("on_wave_cleared", zone_index, wave_index)


func _on_encounter_cleared() -> void:
	_cleared[zone_index] = true
	encounter_cleared.emit(zone_index)
	if _game != null and _game.has_method("on_encounter_cleared"):
		_game.call("on_encounter_cleared", zone_index)


func notify_death(actor: Node) -> void:
	tokens.release(actor)
	if zone != null:
		zone.on_enemy_died(actor)


func update(delta: float) -> void:
	if zone != null:
		zone.update(delta)


func reset_run() -> void:
	_cleared.clear()
	if zone != null:
		zone.reset()
	tokens.clear()


## Oleadas por defecto editables: si se coloca una EncounterZone en la escena con
## waves propias, el director puede usarlas; aqui se siembran las de cada zona.
static func default_waves(index: int) -> Array[SHWave]:
	var out: Array[SHWave] = []
	var plan: Array = []
	match index:
		0: plan = [["rabbit", 3], ["rabbit", 2, "boar", 1]]
		1: plan = [["rabbit", 2, "boar", 1], ["boar", 2]]
		2: plan = [["boar", 2, "rabbit", 2], ["boar", 3]]
		3: plan = [["rabbit", 2, "boar", 2], ["boar", 2, "rabbit", 1]]
		_: plan = [["rabbit", 3]]
	for group: Array in plan:
		var i := 0
		while i + 1 < group.size():
			var w := SHWave.new()
			w.enemy_type = str(group[i])
			w.count = int(group[i + 1])
			out.append(w)
			i += 2
	return out