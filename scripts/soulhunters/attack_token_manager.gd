class_name SHAttackTokenManager
extends Node

## Cupos de ataque en tiempo real. Solo los enemigos con token pueden ejecutar
## ataques/embestidas; el resto rodea o mantiene distancia. Evita que todos se
## disparen a la vez (estilo Legend of Mana).

@export var max_attack_tokens: int = 2

var _holders: Dictionary = {} # instance_id -> true


func set_max(tokens: int) -> void:
	max_attack_tokens = maxi(1, tokens)
	# Si se reduce el cupo, suelta los sobrantes.
	while _holders.size() > max_attack_tokens:
		var id: int = _holders.keys()[0]
		_holders.erase(id)


func has_token(actor: Node) -> bool:
	return actor != null and _holders.has(actor.get_instance_id())


func request(actor: Node) -> bool:
	if actor == null:
		return false
	var id := actor.get_instance_id()
	if _holders.has(id):
		return true
	if _holders.size() >= max_attack_tokens:
		return false
	_holders[id] = true
	return true


func release(actor: Node) -> void:
	if actor != null:
		_holders.erase(actor.get_instance_id())


func clear() -> void:
	_holders.clear()


func active_count() -> int:
	return _holders.size()