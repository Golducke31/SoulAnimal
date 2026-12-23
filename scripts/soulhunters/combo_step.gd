class_name SHComboStep
extends Resource

## Un paso de combo data-driven (Fase 2). Permite definir por clase de arma el
## ataque débil rápido (weak_combo) y el ataque fuerte lento (strong_combo)
## sin tocar código: animación, multiplicadores de daño/alcance/stagger,
## fotograma de impacto, cooldown y micro-hitstop.

@export var anim_id: String = "attack_side"
@export var damage_mult: float = 1.0
@export var range_mult: float = 1.0
@export var impact_frame: int = 2
@export var stagger_mult: float = 1.0
@export var cooldown_mult: float = 1.0
@export var hitstop: float = 0.0
@export var is_heavy: bool = false