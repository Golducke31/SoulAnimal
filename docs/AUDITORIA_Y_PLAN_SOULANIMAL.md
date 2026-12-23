# SoulAnimal: Hunters — Auditoría, Plan, Nombres y Prompts

**Fecha:** 2026-12-23 · **Stack:** Godot 4.8 · GDScript · `res://scenes/soulhunters/main.tscn` · autoload `SHState`
**Estado:** Fase 1 implementada (`CharacterBody2D` + `Area2D` Hitbox/Hurtbox + Y-sort). `--import` limpio, `SMOKE_OK` sin leaks.

---

## 1) Auditoría del proyecto

| Categoría | Cant. | Detalle |
|---|---|---|
| Tiras de animación Haniko | 10 | `idle_side`, `walk_side`, `walk_up`, `walk_down`, `run_side`, `attack_side` (5f), `combo2_side`, `combo3_side`, `jump_side`, `react_side` — `SHHanikoAnim.ANIMS` |
| Poses clave Haniko | 5 | `haniko_pose_carga` (580×520), `haniko_salto_subida`, `haniko_salto_caida`, `haniko_picada`, `haniko_lanzamiento_especial` (860×640) |
| Armas en mano | 8 | `iron_knife`, `bone_blade`, `spirit_fang`, `hunting_knife`, `short_sword`, `hunting_spear`, `light_axe`, `claw_gauntlet` |
| Enemigos | 3 | `bramble_wolf`, `rabbit` (2f), `boar` (2f) |
| Ciervo Guardián | 5 poses + 8 piezas | `ciervo_completo`, `pose_embestida`, `pose_encabritado`, `pose_stagger`, `pose_muerte`; `cuerpo_base`, `cabeza_cuello`, `collar`, `panuelo`, `anillo_runico`, `runas_glow`, `sombra`, `contact_shadow` |
| VFX | 16 | `spin_slash`, `combo_slashes`, `trails_hitburst`, `vfx_onda_pisoton`, `vfx_ola_bramido`, `vfx_lanza_runica`, `vfx_geiser_agua`, `vfx_tajo_embestida`, `vfx_espiral_carga`, `vfx_chorro_cascada`, `vfx_halo_portal`, `vfx_circulo_brasa`, `vfx_lineas_carga`, `vfx_abanico_fuego`, `vfx_lluvia_brasas`, `vfx_estallido_brasa` |
| Fondos / mapa | 8 | `zone1_sendero`, `zone2_arroyo`, `zone3_crepusculo`, `zone_north_cascada`, `zone_boss_santuario` + `forest_clearing`, `forest_glade`, `ruins_gate` |
| Props | 6 | `mossy_rock`, `stump`, `glowing_ferns`, `bush`, `cofre_cerrado`, `cofre_abierto` (mismo lienzo 344×318, base `ground=294`) |
| UI | 8 | `panel_pergamino`, `panel_controles`, `barra_jefe_fase1_roja`, `barra_jefe_fase2_turquesa`, `esquinero_piedra`, `emblema_rombo_fase`, `barra_haniko_fondo`, `marco_barra_jefe` |
| Cast legacy (pintado) | ~47 | `characters/neri*`, `haniko.png`, `kael`, `ixchel`, `brom`; `soulanimals/{mossi,brasa,nilo}`; `icons/*` — no usados por el build Haniko |
| Scripts | 38 `.gd` | `game.gd`, `actor.gd` (CharacterBody2D), `boss_deer.gd`, `data.gd`, `state.gd` + sistemas modulares |
| Data / Escenas / Tools / Docs | 13 `.tres` · 7 `.tscn` · 21 `.py` · 6 `.md` | `data/{modes,weapons,loot}/`, `scenes/player/player.tscn`, `scenes/props/reward_chest.tscn` |
| **Total PNG runtime** | **143** | **66.4 MB**, manifiesto `index.json` (83 entradas) |

**5 zonas (`SHData.ZONES`):** Sendero de Musgo → Claro del Arroyo → Arboleda del Crepúsculo → Subida de la Cascada → Santuario de la Cascada (jefe).

**Brechas frente al modelo Legend of Mana (post-Fase 1):** ya resueltas la raíz `CharacterBody2D`, `Area2D` Hitbox/Hurtbox, capas físicas, `WeaponAnchor`, `AnimationPlayer`, Y-sort y eje Y ralentizado. Pendientes: State Machine de 2 Abilities equipables, tabla de desbloqueo de ST por XP, 11 clases de arma, movimiento libre 8-dir (hoy bloqueado a 3 carriles por diseño), *Land Creation* (parcelas editables).

---

## 2) Nombres de habilidades (inventados)

**Dos slots equipables (A / B):**

| Slot | Habilidad | Tecla | Efecto / combinación |
|---|---|---|---|
| A | **Paso de Brasa** | K/Q | Impulso envolvente en llamas + *Filo de Brasa* 4 s |
| A | **Salto de Viento** | Espacio | Salto 2.5D (`z_height`), control aéreo ×0.75 |
| B | **Tajo de la Cazadora** | L/E | Habilidad específica del arma equipada |
| B | **Rodar de Niebla** | Ctrl | Esquiva con i-frames y estela |
| B | **Guardia de Raíz** | bloqueo | Defensa frontal, reduce daño y genera Brasa |
| B | **Embestida de Colmillo** | A+B | Lunge larga con stagger |
| B | **Retirada del Zorro** | A+B | Salto atrás con i-frames |
| B | **Agacharse** | S+B | Baja el perfil; esquiva ataques altos |
| Combo | **Salto Alto** | Salto + Agacharse | Doble altura de salto |
| Combo | **Picada de Brasa** | Salto + Ataque (descenso) | Implementada (1500 px/s, ×1.5) |
| Combo | **Tajo del Cielo** | Salto + Ataque (ascenso) | Implementada (hang 0.10 s) |

**Técnicas Especiales (ST) por clase de arma** (desbloqueables por `weapon_xp` + `ability_xp`):

| Clase | ST | Requisito |
|---|---|---|
| Cuchillo | **Danza de Brasa** (≡ Lluvia de Brasas) | `knife_xp ≥ 0` (inicial) |
| Espada | **Iai del Alba** | `sword_xp ≥ 10` + `lunge_xp ≥ 5` |
| Hacha | **Henderrocas** | `axe_xp ≥ 12` + `guard_xp ≥ 4` |
| Martillo | **Corazón de Piedra** | `hammer_xp ≥ 12` + `guard_xp ≥ 6` |
| Lanza | **Aguja de la Cascada** | `spear_xp ≥ 10` + `lunge_xp ≥ 6` |
| Bastón | **Susurro de Musgo** | `staff_xp ≥ 10` + `retreat_xp ≥ 4` |
| Guantes | **Puño del Trueno** | `glove_xp ≥ 14` + `crouch_xp ≥ 5` |
| Mangual | **Órbita de Chispas** | `flail_xp ≥ 12` + `jump_xp ≥ 6` |
| Daga | **Sombra Gemela** | `dagger_xp ≥ 10` + `retreat_xp ≥ 6` |
| Arco | **Lluvia de Saetas** | `bow_xp ≥ 12` + `high_jump_xp ≥ 4` |
| Ballesta | **Certero del Viento** | `crossbow_xp ≥ 12` + `crouch_xp ≥ 5` |
| Pistola | **Chispa Final** | `pistol_xp ≥ 14` + `lunge_xp ≥ 5` |

---

## 3) Plan de implementación (fluidez total)

| Fase | Acción | Archivos |
|---|---|---|
| **0. Fundamentos** | `WeaponClass` (11 clases), `AbilityData`, `STData`, `ST_UNLOCKS` | `scripts/soulhunters/{weapon_data,ability_data,st_data}.gd`, `data/abilities/*.tres` |
| **1. Player ✅** | `SHActor extends CharacterBody2D` + `CollisionShape2D` + `Hurtbox`/`Hitbox` (`Area2D`) + `AnimationPlayer` + `WeaponAnchor` + `y_perspective_factor=0.72`; Hitbox activa solo en frame de impacto; capas en `project.godot`; escena reutilizable | `actor.gd`, `game.gd`, `project.godot`, `scenes/player/player.tscn`, `smoke_soulhunters.gd` |
| **2. Armas** | `WeaponData` + `combos[]` + `st_list[]`; tira por categoría, cambiar solo textura | `weapon_data.gd`, `data/weapons/*.tres`, `game.gd:_apply_weapon_visuals` |
| **3. Abilities** | State Machine (`Idle/Move/Jump/Guard/Lunge/BackRoll/Crouch/Attack/ST`), 2 slots, combinaciones | `scripts/soulhunters/{state_machine,ability_state}.gd`, `game.gd:_handle_input` |
| **4. ST + Tierras** | Contadores `weapon_xp`/`ability_xp` en `SHState`, `check_unlocks()`; `LandPlot` (`Resource`) + `LandManager` conectado a `EncounterZone` | `state.gd`, `scripts/soulhunters/{land_plot,land_manager}.gd`, `stats_panel.gd` |
| **5. Fluidez** | Input buffer (ya), coyote time 0.10 s, jump-cut, cancelación (ya), hitstop por peso, squash & stretch, camera look-ahead, `SfxManager` | `game.gd`, `actor.gd`, `sfx_manager.gd` |
| **6. Verificación** | Smoke 8-dir / Hitbox / Abilities / ST / land creation; capturas reales | `tools/smoke_soulhunters.gd`, `tools/capture_soulhunters.gd` |

---

## 4) Prompts ultradetallados

### 4.A — Bloque de estilo compartido (adjuntar a TODO prompt de Haniko)
> *"Pixel art 2D de alta artesanía, estilo acuarela/gouache sobre pergamino cálido con contornos de tinta fina y proporciones folclóricas, paleta salvia/jade/coral/ámbar, iluminación cálida difusa. Protagonista: **Haniko**, cazadora de brasas, capucha y capa color arcilla/carmesí, cabello oscuro, piel clara, botas de cuero, cuchillo de hierro en la mano derecha. Llano de fondo **transparente (alfa real, sin fondo blanco ni cuadrícula)**, sin sombra pintada dentro del PNG (la sombra la dibuja el motor). Todas las poses miran a la **DERECHA** por defecto (el espejo lo hace el motor con `flip_h`). Línea de suelo coherente: suelas de botas exactamente en la fila `ground` indicada, centro de masa alineado al centro de la celda. Sin texto, sin marcos, sin líneas divisorias, sin halos blancos. Entrega como hoja horizontal de N celdas equiespaciadas con gaps vacíos reales, resolución por celda indicada, ancla de mano consistente."*

**Negative prompt:** `white background, solid backdrop, drop shadow baked in, text, watermark, border lines, grid, extra limbs, duplicated weapon, inconsistent character height, out-of-frame cropping, blurry upscale, halos, JPEG artifacts, left-facing pose`.

### 4.B — Animaciones de Haniko (existentes + nuevas)
**Ya existentes (usar como calibración):** `idle_side` (4f, 341×485, ground=457, 6fps), `walk_side/up/down` (4f, 9fps), `run_side` (4f, 14fps), `attack_side` (5f, 15fps, impacto f3), `combo2_side` (4f, 12fps), `combo3_side` (4f, 11fps), `jump_side` (4f, 12fps), `react_side` (4f, 10fps), `haniko_pose_carga` (580×520), `haniko_salto_subida/caida/picada/lanzamiento_especial` (860×640).

**Nuevas — Abilities:**
1. `guard_side` — Guardia de Raíz · 4f, 480×490, ground=462, 10fps, sin bucle. *"Postura defensiva de frente-derecha: cuchillo en alto protegiendo el rostro, hombro adelantado, rodillas flexionadas, capa recogida contra el cuerpo; frame 2 con destello de chispa verde salvia en la hoja; peso bajo y estable."*
2. `lunge_side` — Embestida de Colmillo · 5f, 560×490, ground=462, 16fps. *"Arranque explosivo a la derecha: frames 1-2 carga con cuerpo inclinado y cuchillo atrás, frame 3 extendido en línea con la hoja punzante y capa estirada en horizontal, frames 4-5 frenada con polvo. Ancla de mano consistente en el puño extendido del frame 3."*
3. `backroll_side` — Retirada del Zorro · 6f, 500×490, ground=462, 18fps. *"Voltereta ágil hacia la IZQUIERDA (cuerpo mirando derecha, desplazamiento atrás): enrollamiento compacto, capa envolvente, aterrizaje en cuclillas con mano apoyada; sin sombra pintada."*
4. `crouch_side` — Agacharse · 3f, 420×440, ground=440, 8fps. *"Agachada de perfil bajo, rodillas dobladas, capa pegada al suelo, cuchillo recogido; silueta claramente más baja que `idle_side` para leer el esquivado de ataques altos."*
5. `highjump_side` — Salto Alto · 4f, 460×540, ground=468, 12fps. *"Impulso vertical más alto que `jump_side`: rodillas recogidas, capa izada, ambas manos arriba, sensación de elevación; usar la misma línea de cinturón que `haniko_salto_subida`."*

**Nuevas — ST (2 frames cada una, celda 860×640, ground=612):**
`st_iai_del_alba` (estocada de espada con arco ámbar), `st_henderrocas` (hacha a dos manos con onda sísmica), `st_corazon_de_piedra` (martillo con aura turquesa), `st_aguja_de_la_cascada` (lanza en diagonal con estela de agua), `st_susurro_de_musgo` (bastón con espiral de esporas), `st_puno_del_trueno` (puño con chispa coral), `st_orbita_de_chispas` (mangual girando con estela de brasas), `st_sombra_gemela` (daga con afterimage translúcido), `st_lluvia_de_saetas` (arco con abanico de flechas), `st_certero_del_viento` (ballesta con ráfaga horizontal), `st_chispa_final` (pistola con fogonazo azul-blanco). `st_danza_de_brasa` reutiliza `haniko_lanzamiento_especial`.

**Nuevas — Transición:** `chest_interact_side` (3f: agachada extendiendo la mano al cofre, destello turquesa), `levelup_side` (4f: se endereza, aura turquesa/dorada sube, puño alzado).

### 4.C — Escenas del mapa
**Bloque de estilo compartido:** *"Fondo pintado a mano en acuarela/gouache sobre pergamino, sin personajes ni UI, perspectiva 2.5D inclinada con plano de suelo visible en la franja inferior, paleta salvia/jade/coral/ámbar, contornos de tinta suaves, luz cálida difusa, sin texto ni marcos. Resolución 1680×720 (vertical 1280×1706), franja de suelo alineada con `walk_rects`, sin obstáculos que tapen al personaje."*

**5 zonas existentes:** `zone1_sendero` (Sendero de Musgo), `zone2_arroyo` (Claro del Arroyo), `zone3_crepusculo` (Arboleda del Crepúsculo), `zone_north_cascada` (Subida de la Cascada, 5 terrazas), `zone_boss_santuario` (arena circular con anillo rúnico y pozo de luz dorada).

**Nuevas parcelas de Land Creation (512×512, mosaico sin costuras, borde superior de transición suave, suelo inferior despejado):** `land_pradera`, `land_bosque`, `land_ribera`, `land_ruinas`, `land_ceniza`, `land_santuario`.

---

## 5) GitHub
Remote: `https://github.com/Golducke31/SoulAnimal.git` · rama `main`.
