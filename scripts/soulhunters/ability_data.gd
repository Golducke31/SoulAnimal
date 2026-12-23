class_name SHAbilityData
extends Resource

## Habilidad equipable (Fase 3: 2 slots + combinaciones estilo Legend of Mana).
## Cada habilidad define a qué botón responde, su estado en la máquina, su
## coste/cooldown y con qué otra habilidad se combina para desbloquear una
## variante avanzada (ej. Salto + Agacharse = Salto Alto).

enum Slot { A, B }
enum Kind { LOCOMOTION, DEFENSE, OFFENSE, COMBO }

@export var id: String = "paso_de_brasa"
@export var display_name: String = "Paso de Brasa"
@export var description: String = ""
@export var slot: Slot = Slot.A
@export var kind: Kind = Kind.OFFENSE
@export var input_action: String = "sh_innate"
@export var state_id: String = "innate"
## Si se define, al pulsar esta habilidad junto con `combine_with` en la
## ventana de combinación se ejecuta `combined_ability_id`.
@export var combine_with: String = ""
@export var combined_ability_id: String = ""
@export var cooldown: float = 0.0
@export var key_pose: String = ""
@export var brasa_gain: float = 0.0


static func for_id(ability_id: String) -> SHAbilityData:
	var path := "res://data/abilities/%s.tres" % ability_id
	if ResourceLoader.exists(path):
		var res := load(path) as SHAbilityData
		if res != null:
			return res
	return null