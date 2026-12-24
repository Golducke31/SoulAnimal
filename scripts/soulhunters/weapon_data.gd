class_name SHWeaponData
extends Resource

## Datos de arma desacoplados del arte (Fase 2: 11 clases Legend of Mana).
## El daño real se calcula en SHCharacterBuild.weapon_damage() sumando
## atributos * multiplicadores; los combos débil/fuerte y la ST asociada
## viven aquí en Resources editables desde el Inspector.

## Las 11 clases canónicas de Legend of Mana.
enum WeaponClass {
	ESPADA,             # Espada
	ESPADA_DOS_MANOS,   # Espada a dos manos
	HACHA,              # Hacha
	HACHA_DOS_MANOS,    # Hacha a dos manos
	MARTILLO,           # Martillo
	LANZA,              # Lanza
	BASTON,             # Bastón
	GUANTES,            # Guantes
	MANGUAL,            # Mangual (Flail)
	DAGA,               # Daga
	ARCO,               # Arco
}

## Categoría visual legacy (conservada para compatibilidad con .tres existentes).
enum Category { ESPADA, HACHA, MARTILLO, CUCHILLO, ARCO, BALLESTA, PISTOLA, ESPIRITUAL }

@export var id: String = "iron_knife"
@export var display_name: String = "Cuchillo de hierro"
@export var weapon_class: WeaponClass = WeaponClass.DAGA
@export var category: Category = Category.CUCHILLO
@export var sprite_texture: Texture2D = null
@export var base_damage: float = 13.0
@export var attack_speed_mult: float = 1.0
@export var crit_bonus: float = 0.0
@export var scale_str: float = 0.6
@export var scale_vit: float = 0.0
@export var scale_agi: float = 0.4
@export var scale_lck: float = 0.2
@export var scale_sol: float = 0.0
## Alcance y ritmo base de la clase (en px y multiplicador de fps de tira).
@export var reach: float = 90.0
@export var combo_fps_mult: float = 1.0
## Combo básico: ataque débil rápido (J) y ataque fuerte lento (H / J mantenido).
@export var weak_combo: Array[SHComboStep] = []
@export var strong_combo: Array[SHComboStep] = []
## Técnicas Especiales (ST) asociadas a la clase (nombres de resource id).
@export var st_ids: Array[String] = []


static func for_id(weapon_id: String) -> SHWeaponData:
	var path := "res://data/weapons/%s.tres" % weapon_id
	if ResourceLoader.exists(path):
		var res := load(path) as SHWeaponData
		if res != null:
			return res
	# Fallback limpio derivado del catálogo legacy para no romper armas viejas.
	var w := SHWeaponData.new()
	w.id = weapon_id
	if SHData.WEAPONS.has(weapon_id):
		var def: Dictionary = SHData.WEAPONS[weapon_id]
		w.display_name = str(def.get("name", weapon_id))
		w.base_damage = float(def.get("damage", 10.0))
		w.reach = float(def.get("range", 90.0))
	return w


static func for_class(cls: WeaponClass) -> SHWeaponData:
	var path := "res://data/weapon_classes/%s.tres" % _class_key(cls)
	if ResourceLoader.exists(path):
		var res := load(path) as SHWeaponData
		if res != null:
			return res
	return null


static func _class_key(cls: WeaponClass) -> String:
	match cls:
		WeaponClass.ESPADA: return "espada"
		WeaponClass.ESPADA_DOS_MANOS: return "espada_dos_manos"
		WeaponClass.HACHA: return "hacha"
		WeaponClass.HACHA_DOS_MANOS: return "hacha_dos_manos"
		WeaponClass.MARTILLO: return "martillo"
		WeaponClass.LANZA: return "lanza"
		WeaponClass.BASTON: return "baston"
		WeaponClass.GUANTES: return "guantes"
		WeaponClass.MANGUAL: return "mangual"
		WeaponClass.DAGA: return "daga"
		WeaponClass.ARCO: return "arco"
	return "daga"


static func class_key(cls: WeaponClass) -> String:
	return _class_key(cls)


func combo_steps(heavy: bool) -> Array[SHComboStep]:
	return strong_combo if heavy and not strong_combo.is_empty() else weak_combo


func st_id() -> String:
	return st_ids[0] if not st_ids.is_empty() else ""