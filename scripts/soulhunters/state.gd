extends Node

## Persistent progression. Saving never pauses the simulation.
## No companion/collection state exists anymore: only Haniko, her weapon,
## equipment, kills and the current zone are stored.

const SAVE_PATH := "user://soulhunters_save.json"
const TEMP_PATH := "user://soulhunters_save.tmp"
const VERSION := 4

var data: Dictionary = {}


func _ready() -> void:
	_load()


func _default_data() -> Dictionary:
	return {
		"version": VERSION,
		"character": "haniko",
		"weapon": "iron_knife",
		"equipment": {"amulet": "", "mantle": "", "greaves": ""},
		"kills": 0,
		"zone": 0,
		"lore_seen": false,
		"weapon_xp": {},      # Fase 4: uso por clase de arma (class_key -> xp)
		"ability_xp": {},     # Fase 4: uso por habilidad (ability_id -> xp)
		"unlocked_st": [],    # Fase 4: ST aprendidas
	}


func _load() -> void:
	data = _default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return
	var candidate: Dictionary = parsed
	if int(candidate.get("version", 0)) != VERSION:
		return
	var character := str(candidate.get("character", "haniko"))
	if SHData.CHARACTERS.has(character):
		data.character = character
	var weapon := str(candidate.get("weapon", "iron_knife"))
	if SHData.WEAPONS.has(weapon):
		data.weapon = weapon
	var equipment: Variant = candidate.get("equipment", {})
	if equipment is Dictionary:
		for slot: String in (data.equipment as Dictionary).keys():
			var item := str(equipment.get(slot, ""))
			if item.is_empty() or SHData.EQUIPMENT.has(item):
				data.equipment[slot] = item
	data.kills = maxi(0, int(candidate.get("kills", 0)))
	data.zone = clampi(int(candidate.get("zone", 0)), 0, SHData.ZONES.size() - 1)
	data.lore_seen = bool(candidate.get("lore_seen", false))
	var build: Variant = candidate.get("build", {})
	if build is Dictionary and not (build as Dictionary).is_empty():
		data["build"] = build
	for key: String in ["weapon_xp", "ability_xp"]:
		var src: Variant = candidate.get(key, {})
		if src is Dictionary:
			data[key] = src
	var st: Variant = candidate.get("unlocked_st", [])
	if st is Array:
		data["unlocked_st"] = st


func save() -> void:
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "  "))
	file.close()
	var source := ProjectSettings.globalize_path(TEMP_PATH)
	var target := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		if DirAccess.remove_absolute(target) != OK:
			return
	DirAccess.rename_absolute(source, target)


func reset_progress() -> void:
	data = _default_data()
	save()


func current_character() -> String:
	return str(data.get("character", "haniko"))


func set_character(id: String) -> void:
	if SHData.CHARACTERS.has(id):
		data.character = id
		save()


func current_weapon() -> String:
	var weapon := str(data.get("weapon", "iron_knife"))
	if not SHData.WEAPONS.has(weapon):
		weapon = "iron_knife"
		data.weapon = weapon
	return weapon


func set_weapon(id: String) -> void:
	if SHData.WEAPONS.has(id):
		data.weapon = id
		save()


func equipped(slot: String) -> String:
	var equipment: Dictionary = data.get("equipment", {})
	return str(equipment.get(slot, ""))


func set_equipment(slot: String, item_id: String) -> void:
	var equipment: Dictionary = data.get("equipment", {})
	if not equipment.has(slot):
		return
	if item_id.is_empty() or SHData.EQUIPMENT.has(item_id):
		equipment[slot] = item_id
		data.equipment = equipment
		save()


func equipment_bonuses() -> Dictionary:
	var result := {"hp": 0.0, "speed": 1.0}
	var equipment: Dictionary = data.get("equipment", {})
	for slot: String in equipment:
		var item_id := str(equipment[slot])
		if not SHData.EQUIPMENT.has(item_id):
			continue
		var item: Dictionary = SHData.EQUIPMENT[item_id]
		result.hp += float(item.get("hp", 0.0))
		result.speed *= float(item.get("speed", 1.0))
	return result


func record_kill() -> void:
	data.kills = int(data.get("kills", 0)) + 1


func set_zone(zone: int) -> void:
	data.zone = clampi(zone, 0, SHData.ZONES.size() - 1)
	save()


## Fase 4: se llama al terminar un combate/encuentro. Suma +1 al contador de
## uso de la clase de arma equipada y de las dos Abilities equipadas, y
## devuelve las ST recién desbloqueadas (tabla de requisitos).
func record_combat_end(weapon_class: SHWeaponData.WeaponClass, ability_ids: Array) -> Array[String]:
	var wx: Dictionary = data.get("weapon_xp", {})
	var ax: Dictionary = data.get("ability_xp", {})
	var key := SHWeaponData.class_key(weapon_class)
	wx[key] = int(wx.get(key, 0)) + 1
	for aid: String in ability_ids:
		if aid.is_empty():
			continue
		ax[aid] = int(ax.get(aid, 0)) + 1
	data["weapon_xp"] = wx
	data["ability_xp"] = ax
	return check_st_unlocks()


func check_st_unlocks() -> Array[String]:
	var unlocked: Array = data.get("unlocked_st", [])
	var new_st: Array[String] = []
	for st: SHSTData in SHSTData.all():
		if unlocked.has(st.id):
			continue
		if st.is_unlocked(data.get("weapon_xp", {}), data.get("ability_xp", {})):
			unlocked.append(st.id)
			new_st.append(st.id)
	data["unlocked_st"] = unlocked
	if not new_st.is_empty():
		save()
	return new_st


func weapon_xp(class_key: String) -> int:
	return int((data.get("weapon_xp", {}) as Dictionary).get(class_key, 0))


func ability_xp(ability_id: String) -> int:
	return int((data.get("ability_xp", {}) as Dictionary).get(ability_id, 0))


func st_display_name(st_id: String) -> String:
	for st: SHSTData in SHSTData.all():
		if st.id == st_id:
			return st.display_name
	return st_id
