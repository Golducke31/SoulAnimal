class_name SHCharacterStats
extends Resource

## Progresion de Haniko: nivel, XP y atributos base. Los puntos libres se
## reparten desde el panel de stats; respec() los devuelve todos.

signal stats_changed
signal leveled_up(new_level: int)

const ATTRS := ["str", "vit", "agi", "lck", "sol"]

@export var level: int = 1
@export var current_xp: float = 0.0
@export var xp_to_next_level: float = 60.0
@export var unspent_points: int = 0
@export var str: int = 5
@export var vit: int = 5
@export var agi: int = 5
@export var lck: int = 3
@export var sol: int = 3


func attr(name: String) -> int:
	match name:
		"str": return str
		"vit": return vit
		"agi": return agi
		"lck": return lck
		"sol": return sol
	return 0


func add_xp(amount: float, xp_mult: float = 1.0) -> int:
	var levels := 0
	current_xp += maxf(0.0, amount) * maxf(0.0, xp_mult)
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		level += 1
		levels += 1
		# Crecimiento automatico base pequeno + 3 puntos libres por nivel.
		str += 1
		vit += 1
		unspent_points += 3
		xp_to_next_level = 60.0 + float(level - 1) * 30.0
	if levels > 0:
		leveled_up.emit(level)
	stats_changed.emit()
	return levels


func spend_point(name: String) -> bool:
	if unspent_points <= 0 or not ATTRS.has(name):
		return false
	unspent_points -= 1
	match name:
		"str": str += 1
		"vit": vit += 1
		"agi": agi += 1
		"lck": lck += 1
		"sol": sol += 1
	stats_changed.emit()
	return true


func respec() -> void:
	# Devuelve todo lo repartido (y el crecimiento automatico) al nivel 1.
	var spent := (str - 5) + (vit - 5) + (agi - 5) + (lck - 3) + (sol - 3)
	unspent_points += maxi(0, spent)
	str = 5
	vit = 5
	agi = 5
	lck = 3
	sol = 3
	stats_changed.emit()


func to_dict() -> Dictionary:
	return {
		"level": level, "current_xp": current_xp, "xp_to_next_level": xp_to_next_level,
		"unspent_points": unspent_points, "str": str, "vit": vit, "agi": agi,
		"lck": lck, "sol": sol,
	}


func from_dict(d: Dictionary) -> void:
	level = int(d.get("level", 1))
	current_xp = float(d.get("current_xp", 0.0))
	xp_to_next_level = float(d.get("xp_to_next_level", 60.0))
	unspent_points = int(d.get("unspent_points", 0))
	str = int(d.get("str", 5))
	vit = int(d.get("vit", 5))
	agi = int(d.get("agi", 5))
	lck = int(d.get("lck", 3))
	sol = int(d.get("sol", 3))
	stats_changed.emit()