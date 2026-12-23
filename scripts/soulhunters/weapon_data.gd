class_name SHWeaponData
extends Resource

## Datos de arma desacoplados del arte. El dano real se calcula en
## SHCharacterBuild.weapon_damage() sumando atributos * multiplicadores.

enum Category { ESPADA, HACHA, MARTILLO, CUCHILLO, ARCO, BALLESTA, PISTOLA, ESPIRITUAL }

@export var id: String = "iron_knife"
@export var display_name: String = "Cuchillo de hierro"
@export var category: Category = Category.CUCHILLO
@export var base_damage: float = 13.0
@export var attack_speed_mult: float = 1.0
@export var crit_bonus: float = 0.0
@export var scale_str: float = 0.6
@export var scale_vit: float = 0.0
@export var scale_agi: float = 0.4
@export var scale_lck: float = 0.2
@export var scale_sol: float = 0.0


static func for_id(weapon_id: String) -> SHWeaponData:
	var path := "res://data/weapons/%s.tres" % weapon_id
	if ResourceLoader.exists(path):
		var res := load(path) as SHWeaponData
		if res != null:
			return res
	# Fallback limpio derivado del catalogo legacy para no romper armas viejas.
	var w := SHWeaponData.new()
	w.id = weapon_id
	if SHData.WEAPONS.has(weapon_id):
		var def: Dictionary = SHData.WEAPONS[weapon_id]
		w.display_name = str(def.get("name", weapon_id))
		w.base_damage = float(def.get("damage", 10.0))
	return w