class_name SHSTData
extends Resource

## Técnica Especial desbloqueable (Fase 4). Define los requisitos de uso de
## clase de arma y de habilidades para aprender la ST, estilo Legend of Mana
## (ej. Espada + Lunge -> Iai Strike).

@export var id: String = "st_iai_del_alba"
@export var display_name: String = "Iai del Alba"
@export var weapon_class: SHWeaponData.WeaponClass = SHWeaponData.WeaponClass.ESPADA
@export var req_weapon_xp: int = 10
@export var req_ability_id: String = "embestida_de_colmillo"
@export var req_ability_xp: int = 5
@export var description: String = ""


func is_unlocked(weapon_xp: Dictionary, ability_xp: Dictionary) -> bool:
	var key := SHWeaponData.class_key(weapon_class)
	return int(weapon_xp.get(key, 0)) >= req_weapon_xp \
		and int(ability_xp.get(req_ability_id, 0)) >= req_ability_xp


static func all() -> Array[SHSTData]:
	var out: Array[SHSTData] = []
	var dir := DirAccess.open("res://data/st")
	if dir == null:
		return out
	for file: String in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var res := load("res://data/st/" + file) as SHSTData
		if res != null:
			out.append(res)
	return out