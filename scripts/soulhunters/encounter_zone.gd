class_name SHEncounterZone
extends Node2D

## Zona de encuentro rejugable. Reemplaza el spawn continuo por oleadas finitas.
## Al entrar, la primera oleada aparece presente y en calma (patrulla su hogar).
## Al limpiar una oleada hay ~1.5 s de pausa con indicador antes de la siguiente;
## al terminar la ultima la zona queda despejada hasta reiniciar / re-entrar.

signal wave_cleared(wave_index: int)
signal encounter_cleared

enum State { IDLE, FIGHT, PAUSE, CLEARED }

@export var waves: Array[SHWave] = []
@export var home_radius: float = 150.0
@export var aggro_radius: float = 320.0
@export var pause_between: float = 1.5

var state: State = State.IDLE
var wave_index: int = -1
var pause_timer: float = 0.0
var spawned: Array = [] # SHActor vivos de la oleada actual
var _game: Node = null


func begin(game: Node) -> void:
	_game = game
	spawned.clear()
	wave_index = -1
	state = State.IDLE
	_next_wave()


func _next_wave() -> void:
	wave_index += 1
	if wave_index >= waves.size():
		state = State.CLEARED
		encounter_cleared.emit()
		return
	state = State.FIGHT
	var wave: SHWave = waves[wave_index]
	spawned.clear()
	for i: int in wave.count:
		var point: Vector2
		if i < wave.spawn_points.size():
			point = wave.spawn_points[i]
		else:
			point = _auto_point(i, wave.count)
		var actor: Node = _game.call("spawn_encounter_enemy", wave.enemy_type, point, home_radius, aggro_radius)
		if actor != null:
			spawned.append(actor)


func _auto_point(i: int, count: int) -> Vector2:
	# Reparte los puntos en un arco frente al jugador, dentro del carril.
	var lane: Rect2 = _game.get("zone_walk_rect") as Rect2
	var center := Vector2(lane.get_center().x, lane.position.y + lane.size.y * 0.55)
	var angle := TAU * float(i) / maxf(1.0, float(count))
	var offset := Vector2(cos(angle), sin(angle) * 0.35) * home_radius
	return _game.call("clamp_point_to_lane_public", center + offset + Vector2(180.0, 0.0))


func on_enemy_died(actor: Node) -> void:
	spawned.erase(actor)
	if state == State.FIGHT and spawned.is_empty():
		if wave_index + 1 >= waves.size():
			state = State.CLEARED
			wave_cleared.emit(wave_index)
			encounter_cleared.emit()
		else:
			state = State.PAUSE
			pause_timer = pause_between
			wave_cleared.emit(wave_index)


func update(delta: float) -> void:
	if state == State.PAUSE:
		pause_timer -= delta
		if pause_timer <= 0.0:
			_next_wave()


func reset() -> void:
	for a in spawned:
		if is_instance_valid(a):
			a.queue_free()
	spawned.clear()
	state = State.IDLE
	wave_index = -1