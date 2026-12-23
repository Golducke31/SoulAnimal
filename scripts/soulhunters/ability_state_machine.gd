class_name SHAbilityStateMachine
extends Node

## Máquina de estados de habilidades (Fase 3). Dos slots equipables (A/B) y
## combinaciones en tiempo real: si el jugador activa dos habilidades
## combinables dentro de `combo_window`, se dispara la variante avanzada.
## Sincroniza el estado con game.gd mediante señales limpias; no pausa el
## combate ni sustituye la física/carriles existentes.

signal state_changed(from_state: String, to_state: String)
signal ability_triggered(ability_id: String, combo_name: String)
signal combo_unlocked(ability_id: String)

@export var slot_a: SHAbilityData = null
@export var slot_b: SHAbilityData = null
@export var combo_window: float = 0.28

var current_state: String = "idle"
var last_ability: SHAbilityData = null
var last_trigger_time: float = -100.0
var _clock: float = 0.0


func _process(delta: float) -> void:
	_clock += delta


func set_state(next_state: String) -> void:
	if next_state == current_state:
		return
	var prev := current_state
	current_state = next_state
	state_changed.emit(prev, next_state)


func equip(slot: SHAbilityData.Slot, ability: SHAbilityData) -> void:
	if ability == null:
		return
	if slot == SHAbilityData.Slot.A:
		slot_a = ability
	else:
		slot_b = ability


func equipped() -> Array[SHAbilityData]:
	var out: Array[SHAbilityData] = []
	if slot_a != null:
		out.append(slot_a)
	if slot_b != null:
		out.append(slot_b)
	return out


## Devuelve la lista de combinaciones disponibles con las dos habilidades equipadas.
func available_combos() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: SHAbilityData in equipped():
		if a.combine_with.is_empty() or a.combined_ability_id.is_empty():
			continue
		var partner := _find_equipped(a.combine_with)
		if partner != null:
			var combo := SHAbilityData.for_id(a.combined_ability_id)
			if combo != null:
				out.append({"ability": combo, "sources": [a.id, partner.id]})
	return out


## Combo simultáneo (ambas habilidades equipadas): devuelve la variante
## combinada declarada por `a_id` si su pareja `combine_with` está equipada.
func combo_active(a_id: String, b_id: String) -> SHAbilityData:
	var a := _find_equipped(a_id)
	if a == null or a.combine_with != b_id or a.combined_ability_id.is_empty():
		return null
	if _find_equipped(b_id) == null:
		return null
	var merged := SHAbilityData.for_id(a.combined_ability_id)
	if merged != null:
		combo_unlocked.emit(merged.id)
		set_state(merged.state_id)
		ability_triggered.emit(merged.id, merged.display_name)
	return merged


func _find_equipped(ability_id: String) -> SHAbilityData:
	if slot_a != null and slot_a.id == ability_id:
		return slot_a
	if slot_b != null and slot_b.id == ability_id:
		return slot_b
	return null


## Activa una habilidad por action del InputMap. Si hay una combinación válida
## dentro de la ventana, devuelve la habilidad combinada; si no, la habilidad
## normal. `effective` siempre es un SHAbilityData (o null si el action no está
## asignado a ninguno de los dos slots).
func trigger_action(action: String) -> Dictionary:
	var ability := _ability_for_action(action)
	if ability == null:
		return {}
	var combined := _try_combine(ability)
	var effective: SHAbilityData = combined if combined != null else ability
	var combo_name := effective.display_name if combined != null else ""
	last_ability = effective
	last_trigger_time = _clock
	set_state(effective.state_id)
	ability_triggered.emit(effective.id, combo_name)
	return {"ability": effective, "combo": combined != null, "combo_name": combo_name}


func _ability_for_action(action: String) -> SHAbilityData:
	if slot_a != null and slot_a.input_action == action:
		return slot_a
	if slot_b != null and slot_b.input_action == action:
		return slot_b
	return null


func _try_combine(ability: SHAbilityData) -> SHAbilityData:
	# 1) Combinación definida en los datos (A+B within combo_window).
	if last_ability != null and not ability.combine_with.is_empty() \
			and last_ability.id == ability.combine_with \
			and _clock - last_trigger_time <= combo_window:
		var merged := SHAbilityData.for_id(ability.combined_ability_id)
		if merged != null:
			combo_unlocked.emit(merged.id)
			return merged
	# 2) Combinación simétrica: la habilidad previa declaraba combinarse con esta.
	if last_ability != null and _clock - last_trigger_time <= combo_window \
			and last_ability.combine_with == ability.id \
			and not last_ability.combined_ability_id.is_empty():
		var merged := SHAbilityData.for_id(last_ability.combined_ability_id)
		if merged != null:
			combo_unlocked.emit(merged.id)
			return merged
	return null