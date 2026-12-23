class_name SHLootTable
extends Resource

## Tabla de loot asignable a cada enemigo. roll() devuelve los drops y el XP
## total respetando drop_mult del GameModeConfig y el multiplicador de raro (lck).

@export var entries: Array[SHLootEntry] = []
@export var guaranteed_xp: int = 8


func roll(rng: RandomNumberGenerator, drop_mult: float = 1.0, rare_mult: float = 1.0) -> Dictionary:
	var drops: Array[Dictionary] = []
	var total_xp := float(guaranteed_xp)
	var total_weight := 0.0
	for e: SHLootEntry in entries:
		if e != null:
			total_weight += maxf(0.0, e.weight)
	if total_weight > 0.0 and drop_mult > 0.0:
		# Numero de tiradas escalado por drop_mult (minimo 1 si hay tabla).
		var rolls := maxi(1, int(round(drop_mult)))
		for _r: int in rolls:
			var pick := rng.randf() * total_weight
			var acc := 0.0
			for e: SHLootEntry in entries:
				if e == null:
					continue
				acc += maxf(0.0, e.weight)
				if pick <= acc:
					var count := rng.randi_range(e.min_count, maxi(e.min_count, e.max_count))
					count = maxi(1, int(round(float(count) * rare_mult)))
					drops.append({"item_id": e.item_id, "count": count, "xp_value": e.xp_value})
					total_xp += float(e.xp_value * count)
					break
	return {"drops": drops, "xp": total_xp}