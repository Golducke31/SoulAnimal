class_name SHCharacterBuild
extends Resource

## Puente entre los atributos (SHCharacterStats) y el combate. Todos los valores
## derivados se leen en tiempo real; no se cachean, asi repartir puntos o cambiar
## de arma se refleja al instante sin reconstruir nada.
## Los calculos usan DELTAS sobre los valores base de nivel 1, de modo que un
## personaje recien creado conserva exactamente el equilibrio de combate previo
## (dano base del arma, HP, velocidad, critico base) y solo crece al invertir
## puntos o subir de nivel.

signal weapon_changed(weapon_id: String)

const BASE_STR := 5
const BASE_VIT := 5
const BASE_AGI := 5
const BASE_LCK := 3
const BASE_SOL := 3

@export var stats: SHCharacterStats = null
@export var equipped_weapon_id: String = "iron_knife"
@export var use_persistent_build: bool = true


func _init() -> void:
	if stats == null:
		stats = SHCharacterStats.new()


func weapon_data() -> SHWeaponData:
	return SHWeaponData.for_id(equipped_weapon_id)


func set_weapon(weapon_id: String) -> void:
	if weapon_id == equipped_weapon_id:
		return
	equipped_weapon_id = weapon_id
	weapon_changed.emit(weapon_id)


## base_damage + d_str*scale_str + d_vit*scale_vit + d_agi*scale_agi + d_lck*scale_lck + d_sol*scale_sol
func weapon_damage(w: SHWeaponData = null) -> float:
	if w == null:
		w = weapon_data()
	var s := stats
	return w.base_damage \
		+ float(s.str - BASE_STR) * w.scale_str \
		+ float(s.vit - BASE_VIT) * w.scale_vit \
		+ float(s.agi - BASE_AGI) * w.scale_agi \
		+ float(s.lck - BASE_LCK) * w.scale_lck \
		+ float(s.sol - BASE_SOL) * w.scale_sol


func max_hp(base_hp: float) -> float:
	return base_hp + float(stats.vit - BASE_VIT) * 6.0


func mitigation() -> float:
	return clampf(float(stats.vit - BASE_VIT) * 0.004, 0.0, 0.5)


func move_speed_mult() -> float:
	return 1.0 + float(stats.agi - BASE_AGI) * 0.012


func attack_speed_mult(w: SHWeaponData = null) -> float:
	if w == null:
		w = weapon_data()
	return w.attack_speed_mult * (1.0 + float(stats.agi - BASE_AGI) * 0.010)


func dash_cd_mult() -> float:
	return 1.0 / (1.0 + float(stats.agi - BASE_AGI) * 0.012)


func crit_chance(w: SHWeaponData = null) -> float:
	if w == null:
		w = weapon_data()
	return clampf(float(stats.lck - BASE_LCK) * 0.010 + w.crit_bonus, 0.0, 0.6)


func crit_mult() -> float:
	return 1.5 + float(stats.lck - BASE_LCK) * 0.004


func rare_drop_mult() -> float:
	return 1.0 + float(stats.lck - BASE_LCK) * 0.02


func special_power() -> float:
	return 1.0 + float(stats.sol - BASE_SOL) * 0.02