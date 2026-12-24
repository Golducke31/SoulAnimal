# SoulAnimals: Hunters

Prototipo jugable de action-RPG 2D en **Godot 4.8**. Combate continuo, **Haniko como única cazadora**, tres cuchillos con sprite propio y combo de tres golpes, sin mascotas, y movimiento restringido a caminos predefinidos.

## Abrir y ejecutar

1. Abre Godot 4.8 o superior.
2. Importa esta carpeta (`project.godot`).
3. Ejecuta la escena principal `res://scenes/soulhunters/main.tscn` (ya está configurada como escena de arranque).

Desde terminal:

```bash
godot --headless --path . --import
godot --path .
```

En esta máquina también existe `C:/Users/emanu/Desktop/Godot_v4.8-stable_win64_console.exe`, que puede usarse en lugar de `godot`.

## Controles

| Tecla | Acción |
| --- | --- |
| WASD / flechas | Caminar por el carril 2.5D (en el aire: control parcial ×0.75) |
| Shift (mantener) | Correr mientras se mantenga pulsada la tecla |
| Espacio | Salto real (la sombra queda clavada en las baldosas) |
| J | Ataque básico: cadena de tres golpes de cuchillo. En el aire: tajo aéreo (ascenso) o Picada de Brasa (descenso) |
| S + J en el aire, o L en el aire | Picada de Brasa (caída rápida con estela de brasas y onda achatada al aterrizar) |
| K o Q | Paso de Brasa (deja un filo de brasa que potencia el siguiente L o la Picada ×1.35) |
| L o E | Habilidad del cuchillo equipado (Doble Tajo) |
| U | **Lluvia de Brasas**: especial con la barra Brasa llena (carga inmóvil e invulnerable, abanico de fuego, lluvia de brasas y estallido final) |
| Ctrl | Esquiva invulnerable; cancela la recuperación de J/L y se puede bufferizar antes de aterrizar |
| I | Armas y equipo |

**Regla de diseño:** el panel de equipo se abre sobre la batalla. El juego nunca pone `get_tree().paused` durante el combate.

## Movimiento en carril 2.5D y mapa de 5 zonas

Haniko y las bestias se mueven libremente dentro de carriles caminables (X + profundidad Y):

| Zona | Tamaño | Salidas |
| --- | --- | --- |
| 1. **Sendero de Musgo** | 1680×720 | Este → Claro del Arroyo; Oeste bloqueado |
| 2. **Claro del Arroyo** | 1680×720 | Oeste → Zona 1, Este → Arboleda, Norte → Subida, Sur bloqueado |
| 3. **Arboleda del Crepúsculo** | 1680×720 | Oeste → Claro del Arroyo |
| 4. **Subida de la Cascada** | 1280×1706 (vertical) | Sur → Claro del Arroyo, Norte → Santuario |
| 5. **Santuario de la Cascada** | 1280×720 | Sur → Subida (bloqueada hasta vencer al Ciervo) |

- Cada zona define `walk_rects` (uno o varios rectángulos que forman el carril; la subida vertical encadena 5 tramos en S) y un grafo `exits` con `spawns` por dirección. Las puertas disparan `_change_zone` con fundido y colocan a Haniko dentro del lado opuesto; ya no hay cambios automáticos.
- Todo lo que pisa el carril cuelga de `Entities` con `y_sort_enabled = true`. La cámara usa los límites reales de cada zona y cada fondo es una pintura asimétrica única, sin espejo.
- **Santuario:** arena de jefe con salida Sur bloqueada hasta derrotar al **Ciervo Guardián de la Cascada**, armado con 7 sprites unificados (`boss/unified/`): cuerpo sólido con 4 patas, cola y montura; cabeza+cuello; collar; pañuelo; anillo rúnico; runas glow y sombra. Un solo `AnimationPlayer` controla `RESET`, `intro_despertar`, `idle`, `attack_embestida`, `attack_pisoton`, `attack_runas`, `attack_rafaga_runas`, `attack_geiser`, `attack_bramido_marea`, `stagger` y `transicion_fase2`; la IA elige ataque según distancia y activa Fase 2 al 50 % de vida.
- **Proporciones y hechizos del Guardián:** `ciervo_completo.png` (idle) y `pose_embestida.png` se reemplazaron por versiones redibujadas junto a `pose_encabritado.png` y `pose_stagger.png`, todas con la misma anatomía, escala de cabeza/asta y línea de pezuñas (`prepare_boss_idle_embestida.py` normaliza al lienzo `CONTENT_H=331`/`CANVAS_H=333`, orig calculado desde los 14 px inferiores opacos). `POSE_CONFIG` afina el tamaño aparente de las 4 poses (`body_scale`: idle 1.00, embestida 1.00, encabritado 1.10, stagger 1.02; las 4 quedan dentro de ~3.5 % en el render real) compensando posición y escala de `AnilloRunico` para que el anillo no cambie de tamaño ni de altura; el orden de capas del anillo y el marco de la barra de vida no se tocan. Las pistas de `AnimationPlayer` solo animan `CuerpoContainer` (squash/stretch), nunca `PoseFx.scale`, así que la normalización se mantiene en todos los estados. El **geiser** usa los dos assets dedicados (`vfx_chorro_cascada.png` como columna vertical que erupciona desde el suelo + `vfx_geiser_agua.png` como salpicadura de base, además de onda achatada y gotas), en lugar del marcador celeste; en Fase 2 puede elegir `attack_geiser` o `attack_rafaga_runas`. Los impactos de embestida, pisotón, bramido y runas suman polvo, ondas y chispas coherentes con la paleta.

## Animaciones y pulido de combate

Haniko usa **tiras de píxel art con celdas de igual ancho** (`Hframes`, una tira por animación):

| Animación | Cuadros | Uso |
| --- | --- | --- |
| `haniko/idle_side.png` | 4 | Respiración, puño derecho libre |
| `haniko/walk_side.png` | 4 | Caminata lateral |
| `haniko/walk_up.png` | 4 | Espalda |
| `haniko/walk_down.png` | 4 | Frente |
| `haniko/run_side.png` | 4 | Carrera (ciclo 1 → 2 → 3 corregido → 4 aéreo) |
| `haniko/attack_side.png` | 5 | Golpe 1: preparación → cruce → **impacto (cuadro 3)** → seguimiento → recuperación |
| `haniko/combo2_side.png` | 4 | Golpe 2: carga baja → barrido ascendente → extensión → recuperación |
| `haniko/combo3_side.png` | 4 | Golpe 3: torsión → medio giro → **estocada final** → guardia |
| `haniko/jump_side.png` | 4 | Salto de la esquiva |
| `haniko/react_side.png` | 4 | Guardia, dash bajo, golpe y derribo |

- Cada fotograma se expone como un `AtlasTexture` cacheado; la base de las botas y el eje de la capucha están alineados, y el PNG conserva **alfa real**. Cada celda tiene 28 px de margen y el centrado se limita a la celda: ningún trozo de capa atraviesa el borde ni toca al sprite vecino. Filtro `Nearest` en sprite, arma, iconos y retratos de pixel art.
- **Cadena de tres golpes:** al pulsar ataque se encadenan `attack_side` → `combo2_side` → `combo3_side`; se reinicia tras 1.4 s sin atacar. Cada fase aumenta daño y alcance, y dispara Hitbox + `SlashVFX` en el **cuadro 3**. Hay un respiro de **0.10 s** entre golpes (`COMBO_GAP`) y los combos 2 y 3 bajan a 12 y 11 FPS para que la cadena no se sienta acelerada.
- **Caminar / correr:** la velocidad base es caminata (58 % de la velocidad máxima) y solo se corre mientras se mantiene **Shift**; el dash pasó a **Ctrl**.
- El **WeaponPivot** sigue anclas por cuadro en el **puño cerrado real** (no en el antebrazo): la mano derecha en los golpes 1 y 3, y la mano **lejana/izquierda** en el barrido ascendente del golpe 2. En el derribo el arma se oculta para que no flote.
- Los tres cuchillos están reescalados a ~40 % de la altura del cuerpo (vecino más cercano), orientados a la derecha con la empuñadura libre a la izquierda, y se montan sin redibujar a Haniko. Equipar cambia ataque, habilidad, VFX y cooldowns.
- **Anclaje del cuchillo:** `tools/prepare_haniko_sheets.py` ya no depende de anclas leídas a mano: `detect_fist()` busca por fotograma el blob de piel del puño (excluye la cara) y ajusta `WeaponPivot` al centro real de la mano en las 10 tiras. Las tiras PNG no cambian; `haniko_anim_data.gd` y `haniko/manifest.json` se regeneran con las nuevas anclas. Además `WEAPON_REST_ANGLES` (`game.gd`) da a cada animación un ángulo de reposo natural (idle 0.62 rad, camina 0.55, corre 0.78, salto 0.70, reacción 0.25) con balanceo suave al caminar/correr; durante el ataque se usan `attack_angles`.
- **VFX de ataques y dash:** arcos `combo_slashes` y `spin_slash` reescalados (0.26 / 0.30) con escala y alpha animados (`_pulse_vfx`, sin cortes secos), estela de brasas a lo largo del arco (`_spawn_slash_embers`), polvo de contacto en el suelo, onda achatada en el remate J3 y estela direccional con chispas desfasadas en el dash (`_dash`).
- Los enemigos dibujan un **anillo coral de telegraph** antes de golpear (0.42 s el conejo, 0.60 s el jabalí) y usan IA reutilizable por tipo: **Conejo Salvaje** (`leap`: salto con z_height) y **Jabalí Musgoso** (`charge`: embestida con baja resistencia al empuje). Sus hojas son tiras de 2 cuadros (`enemies/rabbit.png`, `enemies/boar.png`, `Hframes = 2`): cuadro 0 patrulla, cuadro 1 ataque.
- El fondo es una **pintura asimétrica única por zona** con lavado de luz cálido; la profundidad se refuerza con luciérnagas, hojas, niebla baja y polvo de pasos procedurales. Al entrar en una zona aparece una cartela de región estilo libro.
- El análisis completo de la referencia está en `docs/LEGEND_OF_MANA_REFERENCE.md`.

## Salto real, ataque aéreo y clasificación por altura

- **Salto real (Espacio):** `position` (X/Y) sigue siendo SIEMPRE los pies/sombra en las baldosas; la altura vive aparte en `z_height`, `z_vel` y `en_el_aire`. Solo `visual_pivot.position.y = -z_height` sube el sprite (tira `jump_side`: despegue, ascenso, ápice/caída, aterrizaje). Física calibrada: `VEL_SALTO = 540`, `GRAVEDAD_SALTO = 1800` → **0.60 s en el aire y ápice ≈ 81 px** (medido 77–80 px a 60 fps). El Y-sort y el `z_index` se calculan con la posición de suelo.
- **Sombra:** la sombra ovalada es hija directa del actor (nunca de `VisualPivot`): permanece en el plano del suelo (y local fija) y se encoge/aclara con `z_height` (escala ×1.0→×0.58, alfa 0.55→0.25).
- **Control aéreo y buffers:** WASD en el aire mueve a ×0.75; el salto se puede bufferizar 0.12 s antes de aterrizar; J se bufferiza 0.15 s y Ctrl 0.12 s. Al despegar/aterrizar hay squash & stretch (0.86,1.15 → 1.18,0.82) que vuelve a la escala base, inclinación leve según el movimiento aéreo, polvo y chispas.
- **Tajo aéreo (J en ascenso/ápice):** 1 por salto, corte rápido con arco visible a la altura del cuerpo, hang-time de 0.10 s y tolerancia de profundidad para alcanzar al ciervo sin exigir `z_height == 0`.
- **Picada de Brasa (J en descenso, S+J o L en el aire):** 1 por salto; caída a 1500 px/s con estela de brasas. Al tocar el suelo: onda circular achatada (`flatten_y = 0.36`), daño ×1.5 del golpe básico J, buen stagger, micro-hitstop 0.05 s, screen shake y chispas direccionales. Si el jefe está cargando el ataque, el stagger extra lleva ×1.5. Con el filo de brasa de K activo: ×1.35 daño y más stagger (se consume).
- **Clasificación por altura del Guardián de la Cascada:** cada ataque lleva `z_max_impacto`; el daño exige solape X/Y **y** `player.z_height < z_max_impacto`:

| Ataque | `z_max_impacto` | ¿Salto con Espacio? |
| --- | --- | --- |
| `attack_pisoton` (onda baja) | 42 px | Sí (100 % con buen timing) |
| `attack_bramido_marea` (ola rasante) | 50 px | Sí, en el ápice |
| `attack_embestida` | 180 px | No |
| `attack_runas` / `attack_rafaga_runas` | 170 px | No (proyectiles a pecho/cabeza) |
| `attack_geiser` | 240 px | No (columna vertical) |

  Si Haniko libra una onda saltable por altura, se dispara una sola vez por ataque un aviso limpio: anillo achatado, chispa y texto flotante «SALTO», sin pausar el combate.
- **Pulido de combate:** cadena J1→J2→J3 con buffering (0.15 s) y cancelación de recuperación tras el impacto hacia Espacio, Ctrl o K; J3 da un paso adelante de 16 px y más stagger. K deja un filo de brasa de 4 s que potencia el siguiente L (Doble Tajo) o la Picada. Micro-hitstop: 0.04 s remate/L, 0.05 s picada, 0.08 s stagger; números de daño flotantes; tolerancia de profundidad Y en cuerpo a cuerpo; i-frames de 0.45 s tras recibir golpe. Las tarjetas K y L del HUD muestran una barra de recarga (llena = lista) sin quitar el texto.
- **Panel de controles:** el panel oscuro inferior izquierdo mantiene dos líneas y el mismo tamaño (620×100), ahora con «Espacio saltar (J aire: ataque/picada)» y «U especial».

## Lluvia de Brasas (especial de Haniko, tecla U)

- **Barra Brasa (0–100):** barra fina bajo la vida de Haniko + tarjeta «U» con su propia barra en el panel inferior derecho. Carga por acción: **J +8**, **L +18**, **K al impactar +10**, **esquiva con Ctrl o salto sobre un ataque +15** (una vez por ataque) y **daño recibido +6**. Se bloquea durante la especial y **0.8 s** después.
- **Requisito:** `brasa_actual >= 100`, en el suelo, sin ataque/habilidad en curso (o en su recuperación cancelable). Al lanzarla la barra se consume a 0.
- **Estructura alrededor de Haniko** (`_build_special_nodes`): `Sombra` (ya existía) · `CirculoBrasa` (Sprite2D detrás de las botas, apoyado en el suelo 2.5D, `z_index = -2`) · `LineasCargaBack` (detrás de `Visuals`, escala 1.12) · `Visuals/SpriteHaniko` (cambia a `haniko_pose_carga.png`) · `LineasCargaFront` (copia con `flip_h = true`, escala 0.88, alpha 0.72, por delante) · `GPUParticlesBrasas` (chispas amarillas/naranjas subiendo desde el suelo).
- **Pose de carga:** `haniko_pose_carga.png` está calibrada a la tira idle: misma altura de capucha a botas (421.8 px de celda), misma línea de botas (`ground = 492`, `cell = 580×520`) y centro de botas en el eje de la celda; se dibuja con el mismo `sprite_scale = 0.42`. El cuchillo se oculta durante la pose.
- **Línea de tiempo (1.30 s, pausa total durante ejecución e impacto):** al pulsar U se congela el árbol entero (`get_tree().paused = true`): el jefe, las bestias, sus telegraphs, proyectiles, partículas del mundo, cámara y HUD dejan de avanzar. Solo `EspecialClock` (`scripts/soulhunters/especial_clock.gd`, `PROCESS_MODE_ALWAYS`) alimenta la cinemática, sus tweens, las brasas y la viñeta; al terminar se reanuda todo.
  - `0.00–0.65 s` **Carga:** Haniko clavada en el suelo (`vel = 0`), invulnerable e inmune a knockback (i-frames activos). `CirculoBrasa` crece de 0.35 a 1.0, rota y pulsa; ambas capas de `vfx_lineas_carga` suben en loop desfasado (45 px y 70 px) con alpha pulsante; vibración de ±1.5 px en `Visuals`; `SpriteHaniko` pasa a modulate cálido (1.18, 1.08, 0.88) y escala (1.08, 0.90) → (1.03, 0.96). En `0.55–0.65 s` las líneas se comprimen (`scale.x` → 0.72) y destellan en amarillo-blanco. Una viñeta cálida (capa del mundo `z_index = -15`, sobre el fondo y **por debajo** de telegraphs `z = 1`, actores `z = 2`, VFX y HUD) oscurece el fondo ~28 %.
  - `0.65–1.10 s` **Estallido:** se ocultan las líneas; `vfx_abanico_fuego` avanza ~110 px en 0.26 s hacia delante (`flip_h` si mira a la izquierda, blend MIX para conservar las cenizas oscuras) y da un golpe rápido a 0.70 s; `vfx_lluvia_brasas` cae en diagonal de (-60, -240) a (+140, 0) en 0.33 s (blend Add) con 3 meteoros individuales que **explosionan al tocar el suelo** en 0.82 / 0.90 / 0.98 s (`_special_impacto_meteoro`: `vfx_estallido_brasa` a escala media, onda achatada, chispas, polvo y daño en área); hacia `1.00 s` **remate**: `vfx_estallido_brasa` grande en el punto principal (scale 0.35 → 1.15, alpha 1 → 0, blend MIX para conservar las volutas de humo), micro-hitstop 0.045 s, screen shake 8 px y daño ×2.4 del arma; el stagger del remate es ×1.5 si el jefe está cargando o marcado por K (el filo de brasa se consume).
  - `1.10–1.30 s` **Recuperación:** fade-out de `CirculoBrasa` y de la viñeta, se restaura la tira animada y el cuchillo, `brasa_actual = 0`, el control vuelve al jugador y quedan i-frames residuales breves.
- **Assets:** `tools/prepare_haniko_especial.py` importa los 6 PNG (copia en `art-source/raw/especial/`), ejecuta un flood fill contiguo desde el borde **solo si hay fondo blanco opaco** (los 6 ya traían alfa real: 0 px recortados), hace *color bleed* en los píxeles transparentes para evitar halos grises al escalar, calibra la pose y escribe `assets/soulhunters/haniko/haniko_pose_carga.png`, `assets/soulhunters/vfx/vfx_{circulo_brasa,lineas_carga,abanico_fuego,lluvia_brasas,estallido_brasa}.png`, `assets/soulhunters/vfx/manifest_especial.json`, `scripts/soulhunters/brasa_data.gd` y la hoja de revisión sobre magenta `tools/shots/brasa_assets_review.png`.

## Sistemas incluidos

- **Combate en tiempo real:** las bestias persiguen por el carril 2.5D, telegrafían y atacan (salto o embestida); pueden ser aturdidas, ralentizadas y marcadas. Proyectiles, arcos, ondas y partículas dibujadas.
- **Una cazadora:** Haniko (viento), con su habilidad Paso de Brasa.
- **Tres cuchillos:** cuchillo de hierro, hoja curva de hueso y daga de colmillo espiritual. Cada uno con daño, cadencia y habilidad propios.
- **Equipo:** amuleto (+12 vida), mantelo (+30 vida) y grebas (+12% velocidad).
- **Sin mascotas:** se eliminó por completo el sistema de SoulAnimals, captura, Enlace, Códex y XP de compañero. El guardado se versionó a v3 para descartar partidas antiguas con colección.
- **Pulido de escena:** luciérnagas, hojas a la deriva y niebla baja procedurales; polvo de pasos al caminar/correr/esquivar; ordenamiento por profundidad; la tarjeta de zona muestra el progreso (1/3).
- **Mapas/zonas:** tres zonas con fondo asimétrico, límites de cámara reales, carril caminable y puertas con fundido; cada zona tiene su tabla de bestias.
- **Progreso guardado:** `user://soulhunters_save.json`.

## Arte y documentación

- Assets runtime: `assets/soulhunters/` (manifiesto: `index.json`). Tiras en `haniko/`, armas en `weapons/`, constantes de frame en `scripts/soulhunters/haniko_anim_data.gd`.
- Fuentes generadas: `art-source/raw/` y `art-source/raw/haniko/` (copias de las 10 hojas originales; los originales en `Desktop/haniko` no se modificaron).
- Pipelines reproducibles: `python tools/prepare_soulhunters_art.py`, `python tools/combine_hanikodos.py` (une las partes de 2 cuadros), `python tools/prepare_haniko_sheets.py` (recorta, alinea, filtra islotes de capa, reescala los cuchillos y genera constantes), `python tools/prepare_haniko_vfx.py` (importa las 4 hojas de efectos) y `python tools/prepare_key_poses.py` (poses clave de Haniko y `pose_muerte` del Guardián).
- Revisión de hojas y anclas: `tools/shots/haniko_sheets_review.png` (círculos cian = mano que sostiene el arma; celdas separadas sin líneas que toquen el modelo).
- Biblia visual: `docs/ART_BIBLE.md`.
- Lore y personajes: `docs/SOULANIMALS_LORE.md`.
- Referencia analizada: `docs/LEGEND_OF_MANA_REFERENCE.md`.
- Capturas de revisión: `tools/shots/soulhunters_title.png`, `soulhunters_sabre.png`, `soulhunters_staff.png`, `soulhunters_maul.png`, `soulhunters_walk.png`.

## Verificación

```bash
godot --headless --path . --import
godot --headless --path . --script res://tools/smoke_soulhunters.gd
```

El smoke test comprueba avance por el camino, rechazo de movimiento perpendicular, transición entre tramos, los tres cuchillos y sus grips, el **impacto en el cuadro 3**, el fin del combo, poses de animación, combate, captura y que **todo personaje sigue dentro de su camino** al finalizar. Desde esta versión también valida: mapeo Espacio→salto (y que Espacio ya no ataca), física del salto (0.60 s, ápice 72–90 px), sombra fija escalada, control aéreo ×0.75, buffers de salto/J/Ctrl al aterrizar, cadena J1→J2→J3 con buffering y cancelación con Espacio/Ctrl/K, cancelación de L con Espacio, tajo aéreo y Picada de Brasa (1 de cada por salto), sinergia K→L/Picada ×1.35, multiplicador de interrupción ×1.5, i-frames, barras K/L y que `attack_pisoton`/`attack_bramido_marea` se saltan mientras `attack_embestida`, `attack_geiser`, `attack_runas` y `attack_rafaga_runas` siguen golpeando a Haniko aunque salte. Imprime `SMOKE_OK` y restablece el progreso de prueba.

Para capturas de revisión (renderer real, no headless):

```bash
SH_CAPTURE_GAME=1 SH_CAPTURE_WEAPON=iron_knife SH_CAPTURE_POSE=attack \
SH_CAPTURE_PATH=ruta/captura.png godot --path . --script res://tools/capture_soulhunters.gd
```

Escenarios de salto/combate aéreo (`SH_CAPTURE_SCENE`): `jump_apex`, `jump_pisoton`, `aerial_slash` y `ember_dive`. Capturas de referencia en `tools/shots/`: `soulhunters_haniko_jump_apex.png`, `soulhunters_haniko_jump_pisoton.png`, `soulhunters_haniko_aerial_slash.png` y `soulhunters_haniko_ember_dive.png`.

Escenarios de la especial (`SH_CAPTURE_SCENE`): `especial_carga` (a, ~0.45 s), `especial_carga_ataque` (pisotón del jefe congelado en carga, HP 116/116 y telegraph sin avanzar), `especial_estallido` (b, abanico + lluvia), `especial_meteoros` (explosiones de los meteoros) y `especial_remate` (c, estallido + daño flotante). Escenarios de VFX de Haniko: `haniko_combo_fx` (`SH_CAPTURE_STAGE` 0–2) y `haniko_dash_fx`. Capturas en `tools/shots/`: `soulhunters_haniko_especial_*.png`, `soulhunters_haniko_combo_fx.png`, `soulhunters_haniko_dash_fx.png`, `soulhunters_boss_vfx_geiser_final.png` y `soulhunters_boss_pose_*.png`. El smoke test añade las etapas `brasa-gains-ok`, `especial-timeline-ok` (pausa del árbol, 3 impactos de meteoros, HP 116/116), `especial-remate-stagger-ok` y U real en `realtime-input-ok` (verifica que el temporizador del jefe y su telegraph no avanzan durante la pausa), y termina con `SMOKE_OK` sin warnings de `AnimationPlayer`.

## Poses clave (salto, picada, lanzamiento especial y muerte del Guardián)

- **Assets:** `python tools/prepare_key_poses.py` importa los 5 PNG (copia en `art-source/raw/key_poses/`), ejecuta un flood fill contiguo desde el borde **solo si hay fondo blanco opaco** (los 5 ya traían alfa real: 0 px recortados; nunca se borra blanco por color global, así se conservan pelaje crema, gotas celestes de las astas, hebillas y dientes), hace *color bleed* en píxeles transparentes y reescala en alfa premultiplicado. Genera:
  - `assets/soulhunters/haniko/haniko_salto_subida.png`, `haniko_salto_caida.png`, `haniko_picada.png` y `haniko_lanzamiento_especial.png` (celda 860×640; poses aéreas alineadas por torso/cinturón a `ground = 548` para que el sprite no salte entre ascenso y caída; lanzamiento con las botas en `ground = 612`).
  - `assets/soulhunters/boss/unified/pose_muerte.png` (343×333, `origin = (171.5, 331)`, misma línea de piso y proporciones de montura/astas que el ciervo de pie).
  - `scripts/soulhunters/key_pose_data.gd` (`SHKeyPoseData.POSES` con `texture`, `cell`, `ground`, `hand`, `weapon_angle`, `weapon_visible`; y `SHKeyPoseData.BOSS_MUERTE`), `assets/soulhunters/haniko/key_poses.json`, `tools/shots/key_poses_review.png` (revisión sobre magenta) y `tools/shots/boss_muerte_vs_idle.png`.
- **Sistema genérico:** `SHActor.key_pose_name` + `SHActor._apply_key_pose(cfg)`. La pose clave tiene prioridad sobre las tiras de aire pero **nunca** sobre un ataque activo (`attack_active`) ni sobre una pose de reacción (`pose_timer > 0` con `forced_frame >= 0`). `_apply_key_pose` fija textura, `sprite.position.y` con la misma fórmula que las tiras, espeja con `visual_pivot.scale.x = ±visual_squash.x` según `facing`, y coloca `WeaponPivot` con el ancla de mano de la pose: `(hand - cell/2) * sprite_scale + (0, sprite.position.y)`.
- **Cableado de estados (`game.gd`):**
  - Salto: `_start_jump` y ascenso (`z_vel > 0` o `takeoff_anim_timer > 0`) → `haniko_salto_subida` (cuchillo visible en el puño alzado, ángulo −0.55 rad).
  - Caída libre (`z_vel <= 0`) → `haniko_salto_caida` (manos abiertas, cuchillo oculto).
  - Picada (`air_dive_active`, J en descenso / S+J / L en aire) → `haniko_picada` (cuchillo visible en el puño adelantado, ángulo 0.85 rad ≈ 49°).
  - Aterrizaje (`_land_from_air`) y `_reset_player_action_state` limpian `key_pose_name`.
  - Lanzamiento especial: `_special_start_estallido()` cambia la pose de la especial a `haniko_lanzamiento_especial` (mismos `special_pose_texture/cell/ground`, sin cuchillo) y `_restore_player_pose_visual()` vuelve a dejar la pose de carga como textura de la especial.
- **Muerte del Guardián (`boss_deer.gd`):** `pose_muerte.png` se carga en `tex_pose_muerte` y se registra en `POSE_CONFIG["muerte"]` (`anim_vivo = 0`, sin respiración). `_die()` aplica `aplicar_pose("muerte", false)`, apaga partículas rúnicas, orbe, chispas y huellas de pezuña, limpia telegraphs y llama a `on_boss_defeated()`. El cuerpo **no** se libera de golpe: el anillo rúnico se disuelve (0.9 s), el cuerpo permanece ~0.85 s más y luego se desvanece en luz (1.1 s) antes de `queue_free()` (~2.85 s). `game.on_boss_defeated()` apaga la barra de jefe con un fade de 0.7 s y `_clear_actors()` libera al Guardián caído si se cambia de zona antes de terminar.
- **Escenarios de captura:** `key_subida`, `key_caida`, `key_picada`, `key_lanzamiento` (t ≈ 0.74) y `boss_muerte` (`SH_CAPTURE_FLIP=-1` espeja las poses de Haniko). Capturas en `tools/shots/`: `soulhunters_key_key_subida.png`, `soulhunters_key_subida_left.png`, `soulhunters_key_key_caida.png`, `soulhunters_key_key_picada.png`, `soulhunters_key_key_lanzamiento.png` y `soulhunters_key_boss_muerte.png`.
- **Etapas nuevas del smoke:** `key-poses-air-ok` (ascenso → caída → picada, texturas, cuchillo visible/oculto, ángulo de la picada y espejo izquierda/derecha), `key-pose-special-release-ok` (pose de lanzamiento en el estallido y restauración de la pose de carga) y `boss-muerte-purificacion-ok` (pose `muerte`, sprite y visibilidad, VFX de combate apagados, sin daño posterior, cuerpo presente a 1.2 s y liberado tras ~3.4 s).

## Cofre de recompensa, encuentros y progresión (2026-12-23)

### 1) Cofre de recompensa y cierre de la purificación
- **Assets:** `python tools/prepare_reward_chest.py` importa `cofre_cerrado.png` y `cofre_abierto.png` (copias en `art-source/raw/reward_chest/`), aplica **flood fill contiguo desde el borde** (los dos ya traían alfa real: 0 px recortados; nunca borrado global por color, así se conservan el brillo turquesa interior, la ranura y la gema celeste) y genera ambos sobre **el mismo lienzo 344×318 con la misma línea base (`ground = 294`)** para que cerrado → abierto no mueva ni un píxel. Hoja de revisión: `tools/shots/reward_chest_review.png`.
- **Escena reusable:** `scenes/props/reward_chest.tscn` + `scripts/soulhunters/reward_chest.gd` (`SHRewardChest`, `class_name`), con `@export var auto_open: bool = true`, `tex_closed`, `tex_open`, `reward_texture` (slot exportable con fallback geométrico `SHRewardRelic`), `reward_name`, `sprite_scale = 0.40` y señales `chest_spawned`, `chest_opened`, `reward_claimed`. Sombra ovalada de contacto dibujada en el nodo (no en el PNG), fija en la línea del suelo y bajo `actor_layer` (Y-sort con Haniko y el ciervo). `_set_sprite_scale()` ancla siempre la base de la caja en `y = 0` aunque haya squash & stretch.
- **Secuencia (`game.gd`):** ~1.5 s tras `pose_muerte` (`_update_reward_chest` → `_spawn_reward_chest()`), el cofre aparece en un claro despejado frente al ciervo sin encimarse con Haniko ni las astas: materialización descendente 0.5 s + squash al apoyar (1.12, 0.86 → 1, 1), anticipación 0.6 s con vibración ±2 px y brillo turquesa, apertura 0.22 s con micro squash & stretch (1.10, 0.88 → 0.96, 1.06 → 1, 1), ráfaga de motas y `SfxManager.play("chest_open")`, reliquia flotando ~1.2 s con vaivén y finalmente `victory_panel` («Guardián Purificado» + recompensa + Continuar / Reintentar). Con `auto_open = false`, Haniko abre con J / Espacio / Enter cerca del cofre. `Reintentar` llama a `start_hunt()` → `_clear_actors()` → `_clear_progression_actors()`, sin cofres duplicados ni estados trabados.
- **SfxManager opcional:** `scripts/soulhunters/sfx_manager.gd` sintetiza tonos cortos por código (sin assets de audio); si está desactivado, `play()` es un no-op seguro.

### 2) Encuentros rejugables (sin spawn infinito)
- **Sin spawn por tiempo:** `_update_spawning()` ya no invoca `_spawn_enemy()`; el spawn continuo fue reemplazado por `SHEncounterDirector` (`encounter_director.gd`) y `SHEncounterZone` (`encounter_zone.gd`), con `SHWave` (`wave.gd`) configurable desde el Inspector (`enemy_type`, `count`, `spawn_points`).
- **Oleadas:** al entrar, la primera oleada aparece presente y en calma (patrulla `home_position` dentro de `home_radius`, aggro acotado a `aggro_radius`). Al limpiar una oleada hay ~1.5 s de pausa antes de la siguiente; al completar la última, la zona queda despejada hasta reiniciar o re-entrar (`respawn_on_reenter`). Señales `wave_cleared` y `encounter_cleared` listas para drops garantizados o cofre.
- **`SHAttackTokenManager` (`attack_token_manager.gd`):** cupos de ataque en tiempo real (`max_attack_tokens` del `GameModeConfig`, 1 en oleadas / 2 en exploración). Conejo: salto rápido + retirada antes de soltar el token. Jabalí: telegraph, carga en línea recta y ventana vulnerable de recuperación antes de soltarlo. Mientras esperan, rodean o mantienen distancia media con separación (`_separation` / `_circle_player`).
- **`SHLootTable` / `SHXPCrystal`:** `loot_table.gd` + `loot_entry.gd` (peso, rango de cantidad, `xp_value`) en `data/loot/{rabbit,boar}_loot.tres`. Al morir, `SHXPCrystal` con rebote corto, imán suave y recolección automática al cerrar oleada; `LootTable.roll()` respeta `drop_mult` y `rare_drop_mult()` (LCK).

### 3) Nivel, atributos y escalado de armas
- **Resources:** `character_stats.gd` (`SHCharacterStats`: level, current_xp, xp_to_next_level, unspent_points, str/vit/agi/lck/sol), `character_build.gd` (`SHCharacterBuild`), `weapon_data.gd` (`SHWeaponData`: id, display_name, category, base_damage, attack_speed_mult, crit_bonus, scale_str/vit/agi/lck/sol) y `game_mode_config.gd` (`SHGameModeConfig`). Presets editables generados por `python tools/prepare_progression_data.py` en `data/modes/modo_{exploracion,oleadas}.tres`, `data/weapons/*.tres` (incluye hacha/martillo STR+VIT, arco/pistola AGI+LCK) y `data/loot/*.tres`.
- **Deltas sobre la base:** los cálculos usan `atributo − base_nivel_1` para que un personaje nuevo conserve el equilibrio previo y solo crezca al invertir puntos. Daño = `base_damage + Δstr*scale_str + Δvit*scale_vit + Δagi*scale_agi + Δlck*scale_lck + Δsol*scale_sol`; HP y mitigación desde VIT; velocidad/cooldown de ataque y esquiva desde AGI; crítico y drop raro desde LCK; carga/potencia de Brasa desde SOL.
- **Level Up:** XP de cristales → `stats.add_xp(xp, mode.xp_mult)` → crecimiento base pequeño + 3 puntos libres por nivel, anillo turquesa y texto flotante «Nivel N» sin pausar el combate, y persistencia condicionada a `use_persistent_build` / `persistent_progress` (`SHState.data["build"]`).
- **UI de prueba:** `SHStatsPanel` (`stats_panel.gd`, tecla **Tab/C** o `game._toggle_stats()`) muestra nivel, XP, atributos con botones +1, derivados, arma equipada y Respec; señales `stats_changed`, `leveled_up`, `weapon_changed`.
- **Cómo configurar una oleada nueva:** abre `scripts/soulhunters/encounter_director.gd` → `default_waves()` (o crea un `SHEncounterZone` en la escena) y añade un `SHWave.new()` con `enemy_type` (`rabbit`/`boar`), `count` y `spawn_points` (Vector2 en el carril); las zonas ya incluyen 3 oleadas de ejemplo. Para cambiar modo/dificultad, asigna `modo_exploracion.tres` o `modo_oleadas.tres` a `SHEncounterDirector.mode` (o `game.mode`).
- **Capturas y smoke:** `SH_CAPTURE_SCENE=reward_chest_closed|reward_chest_open|reward_chest_victory|stats_panel` → `tools/shots/soulhunters_reward_chest_*.png` y `soulhunters_stats_panel.png`. El smoke añade `reward-chest-ok`, `victory-retry-ok`, `encounter-waves-ok`, `attack-tokens-ok`, `level-weapon-scaling-ok` (hacha con STR/VIT 52.4 vs arco 17.4; arco con AGI/LCK 39.0 vs hacha 26.0) y `xp-crystals-ok`, terminando en `SMOKE_OK` sin leaks.

## Implementación Legend of Mana (Fase 1 y Fase 2, 2026-12-23)

Informe completo, plan de 6 fases, nombres de habilidades/ST y prompts ultradetallados: `docs/AUDITORIA_Y_PLAN_SOULANIMAL.md` (paquete descargable con hojas de contacto: `docs/ENTREGABLE_ASSETS_SOULANIMAL.zip`).

- **Fase 1 — Player:** `SHActor extends CharacterBody2D` + `CollisionShape2D` (`BodyShape`), `Hurtbox` (Area2D, capa 4/6), `Hitbox` (Area2D, capa 5/7, `monitoring=false` fuera del impacto), `AnimationPlayer` y `WeaponAnchor` (Marker2D); `y_perspective_factor=0.72` (eje Y más lento) y `velocity` del body; capas nombradas en `project.godot [layer_names]`, `actor_layer.y_sort_enabled=true`, escena reutilizable `scenes/player/player.tscn`. `activate_hitbox()`/`deactivate_hitbox()` sincronizados con `attack_impact`/`attack_end` (señales `hitbox_activated`/`hurtbox_damaged`). El daño sigue determinista por distancia para preservar el combate.
- **Fase 2 — Armas:** `SHWeaponData` ampliado con `enum WeaponClass` de **11 clases** (espada, espada a dos manos, hacha, hacha a dos manos, martillo, lanza, bastón, guantes, mangual, daga, arco), `sprite_texture`, `reach`, `combo_fps_mult`, `weak_combo`/`strong_combo` (`Array[SHComboStep]`) y `st_ids` (una Técnica Especial única por clase). `SHComboStep` (`combo_step.gd`) define por paso: `anim_id`, `damage_mult`, `range_mult`, `impact_frame`, `stagger_mult`, `cooldown_mult`, `hitstop`, `is_heavy`. 11 presets en `data/weapon_classes/*.tres` generados por `tools/prepare_progression_data.py`.
- **Combate débil/fuerte:** J = combo débil rápido (cadena J1→J2→J3 intacta); **H + J** = ataque fuerte lento usando `strong_combo[0]` de la clase (más daño, alcance, stagger, cooldown y micro-hitstop). `_apply_weapon_visuals()` resuelve `SHWeaponData.for_id()` + `SHWeaponData.for_class()` y aplica `combo_fps_mult` y `sprite_texture` sobre `WeaponAnchor`. `SHData.setup_input()` añade `sh_heavy = KEY_H`.
- **Fase 3 — State Machine de 2 Abilities + combinaciones:** `ability_data.gd` (`SHAbilityData`: `Slot {A,B}`, `Kind`, `input_action`, `state_id`, `combine_with`, `combined_ability_id`, `cooldown`, `key_pose`) y `ability_state_machine.gd` (`SHAbilityStateMachine`: `slot_a`/`slot_b`, `combo_window=0.28`, `current_state`, `trigger_action()`, `combo_active()`, `available_combos()`, señales `state_changed`/`ability_triggered`/`combo_unlocked`). 9 presets en `data/abilities/*.tres` generados por `tools/prepare_progression_data.py`. Slots por defecto: A = *Paso de Brasa* (K), B = *Tajo de la Cazadora* (L). **Combinaciones:** A+B → *Embestida de Colmillo* (K luego L en 0.28 s); **S+Espacio** → *Salto Alto* (z_vel ×1.35, ápice ~1.8×); **F** = *Guardia de Raíz* (mitiga 55 % del daño, sin knockback, +Brasa); **S+F** = *Agacharse*; **Ctrl** = *Rodar de Niebla* (combinable a *Retirada del Zorro*). `SHData.setup_input` añade `sh_guard = KEY_F`, `sh_crouch = KEY_S`; `SHStatsPanel` muestra slots, estado y combos.
- **Fase 4 — ST por uso + Land Creation:** `st_data.gd` (`SHSTData`: `weapon_class`, `req_weapon_xp`, `req_ability_id`, `req_ability_xp`, `is_unlocked()`, `all()`) y 11 presets en `data/st/*.tres` (una ST por clase, requisitos validados). `SHState` (VERSION 4) añade `weapon_xp`/`ability_xp`/`unlocked_st` y `record_combat_end(weapon_class, ability_ids)` → `check_st_unlocks()`; `game._notify_combat_end_for_st()` se llama al cerrar encuentro y al derrotar al Guardián, con banner/efecto al aprender una ST. `SHLandPlot` (`land_plot.gd`: `Biome` PRADERA/BOSQUE/RIBERA/RUINAS/CENIZA/SANTUARIO, `backdrop`, `tint`, `world_size`, `walk_rects`, `exits`, `waves`, `from_zone()`) y `SHLandManager` (`land_manager.gd`: `seed_default_lands()`, `select()`, `add_plot()` clonando bioma base, `plot_count()`), sembrado con 5 parcelas editables desde `SHData.ZONES`. `SHStatsPanel` muestra progreso de ST y número de parcelas.
- **Fase 5 — Fluidez (game feel):** `COYOTE_TIME=0.10` (gracia de salto al aterrizar), `JUMP_CUT_MULT=0.45` (soltar Espacio acorta el ascenso, solo para saltos iniciados por input real `jump_from_input`, sin alterar el salto determinista de pruebas), `CAMERA_LOOKAHEAD=0.16` / `CAMERA_LOOKAHEAD_MAX=46` (anticipación suave de cámara hacia `player.motion.x`). HUD de controles actualizado con `H+J fuerte` y `F guardia`.
- **Fase 6 — Verificación integral:** `--import` limpio, `SMOKE_OK` sin leaks con aserciones de Fase 1–5 (11 clases, combos débil/fuerte, 11 ST, `weak=13.0` vs `strong=26.6`, 2 Abilities, A+B→`embestida_de_colmillo`, Salto Alto, Guardia, desbloqueo de `st_iai_del_alba` por `weapon_xp`/`ability_xp`, LandManager con parcelas/clonado, coyote/jump-cut/camera look-ahead). Capturas con renderer real: `SH_CAPTURE_SCENE=fase5_gamefeel|reward_chest_closed|reward_chest_open|reward_chest_victory|stats_panel` → `tools/shots/soulhunters_*.png`, todas inspeccionadas visualmente.

## Nota sobre las referencias

Las imágenes proporcionadas se usaron solo como guía estética (acuarela folk, paleta cálida, follaje pintado). Todos los personajes, SoulAnimals, armas y escenarios son creaciones originales para este proyecto. Haniko fue generada desde el propio set del juego, no desde la referencia de Shiloh.
