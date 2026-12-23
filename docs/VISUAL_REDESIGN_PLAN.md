# Plan de rediseño y pulimiento visual — SoulAnimals: Hunters

**Estado:** propuesta de producción
**Referencia principal:** *Legend of Mana* (Square, 1999; remaster 2021)
**Alcance:** escenas navegables, cámara, terrenos, sprite sheets, menú de inicio y selección inicial de personaje/arma.

> Los prompts de este documento están listos para copiar. **La generación de imágenes la hará el usuario por separado**; este plan no ejecuta generadores ni gasta créditos.

---

## 1. Resumen ejecutivo

El prototipo actual ya tiene combate continuo, tres armas, SoulAnimals y movimiento restringido. El siguiente salto es convertir el mundo en **escenas pintadas navegables**, con la lógica de *Legend of Mana*:

- cada zona es una **escena/room con identidad propia**, no un rectángulo reciclado;
- la cámara está **fija por pantalla** y cambia con una transición al cruzar un borde;
- el personaje se mueve dentro de un **área caminable pintada**, no sobre una línea visible;
- el fondo tiene **capas profundas**: cielo/lejano, medio, suelo caminable y primer plano;
- la selección de personaje y arma ocurre **antes de empezar**, en un menú de inicio claro.

La recomendación técnica es migrar de “mundo continuo con polilíneas” a **rooms con máscara caminable**. Si se desea conservar el sistema actual, el plan incluye una variante de transición.

---

## 2. Objetivos y no objetivos

### Objetivos

1. Escenas 100% navegables dentro de un área caminable coherente con el arte.
2. Cámara y composición inspiradas en *Legend of Mana*: vista cenital inclinada, pantalla fija, transiciones suaves.
3. Terrenos con capas parallax, luz direccional, partículas y oclusión de primer plano.
4. Sprite sheets profesionales y consistentes para personaje, aliados y enemigos.
5. Menú de inicio con selección de personaje y arma antes de la partida.
6. Mantener el combate continuo: los menús de pausa nunca detienen la batalla.

### No objetivos

- No copiar personajes, escenarios ni UI de *Legend of Mana*.
- No añadir un sendero dibujado sobre el terreno.
- No permitir dos armas equipadas a la vez.
- No pausar el combate para abrir el códice o el equipo.

---

## 3. Qué toma de Legend of Mana

| Elemento de LoM | Cómo se adapta |
| --- | --- |
| Perspectiva cenital inclinada | Cámara 2D fija por room, con suelo y profundidad fingida |
| Escenas pintadas a mano | Cada room tiene un fondo propio con capas |
| Pantalla autocontenida | `Room` con entradas/salidas y colisiones |
| Cartela de región | Panel de pergamino al entrar a una zona |
| Luz y partículas | Lavado cálido, polvo, hojas, luciérnagas |
| Combate en el campo | Enemigos y jugador comparten el mismo espacio |
| Arma = estilo | Cada arma tiene animaciones y VFX propios |
| Aviso de ataque | Anillo coral antes del golpe |

---

## 4. Arquitectura de escenas navegables

### 4.1 Room

Cada escena es un `Room` con:

- `Background` (Sprite2D o TextureRect en CanvasLayer)
- `Midground` (parallax lento)
- `WalkableArea` (polígono o máscara)
- `Foreground` (hojas, raíces, arcos que tapan al personaje)
- `Exits` (rectángulos de salida hacia otro room)
- `Spawns` (jugador, enemigos, NPCs, SoulAnimals)
- `RegionCard` (nombre de zona)
- `LightWash` (color/gradiente)
- `AmbientFx` (partículas)

### 4.2 Cámara

- Resolución de referencia: **1280×720**.
- Cámara **fija por room**, sin scroll libre dentro de la sala.
- Al cruzar un `Exit`, transición de **0.35 s** con paneo o fundido.
- Sin zoom durante el combate.
- La cámara nunca muestra zonas fuera del área caminable.

### 4.3 Navegación

Se recomienda reemplazar la polilínea estrecha por un **polígono caminable**:

- `WalkableArea` define dónde se puede caminar.
- El personaje se mueve libremente dentro del polígono.
- Las rocas, troncos y muros son colisiones.
- Los enemigos y SoulAnimals usan la misma máscara.
- No se dibuja ninguna línea: el terreno pintado es la guía visual.

Si se conserva el sistema actual, usar **corredores anchos invisibles** en lugar de una línea, para que el personaje no parezca desplazarse sobre un riel.

### 4.4 Capas de terreno

Cada room exporta:

1. `back` — cielo, montañas, arquitectura lejana.
2. `mid` — árboles medios, ruinas, columnas.
3. `ground` — suelo caminable con textura y claridad.
4. `front` — hojas, raíces y marcos que ocluyen.
5. `mask` — blanco = caminable, negro = bloqueado.

### 4.5 Iluminación y ambiente

- Lavado radial cálido desde una esquina.
- Partículas por zona: polvo, esporas, luciérnagas, brasas.
- Tinte por zona: verde jade, ámbar, violeta.
- Viñeta suave para enfocar el centro.

---

## 5. Especificación de assets

### 5.1 Terrenos

- Formato: PNG con capas separadas.
- Tamaño sugerido: **1536×1024** por capa; escalar a 1280×720 en el juego.
- `ground` debe dejar una banda caminable clara entre **55% y 92%** de la altura.
- `front` debe tener transparencia y no tapar la cara del personaje.
- `mask` debe coincidir exactamente con `ground`.

### 5.2 Sprite sheets

- Personaje: **4 direcciones × 4 fotogramas de caminata** + idle + hurt.
- Ataque: **3 columnas × 2 filas** por arma (idle, windup, impact, hurt, cast, special).
- Enemigos: **4 direcciones × 2 fotogramas** + attack + hurt.
- SoulAnimals: **4 direcciones × 2 fotogramas** + attack.
- Escala de referencia: el personaje mide **~200 px de alto** en la hoja; se escala a 0.42 en el juego.
- Misma línea de pies en todas las celdas.
- Sin texto, sin marcos, sin checkerboard.

---

## 6. Prompts de terrenos

> Usar como imagen de referencia (`image1`) el asset actual:
> `assets/soulhunters/environment/forest_clearing.png`
> o `assets/soulhunters/environment/ruins_gate.png`.
> Mantener el mismo estilo: acuarela/gouache, líneas de tinta oscura, papel cálido, proporciones folk.

### 6.1 Claro de Zafiro — capa ground

```text
Keep the EXACT rendering style of the reference image: hand-painted watercolor and gouache on warm parchment, dark brown ink outlines, soft gouache shading, folk proportions, sage/jade/amber palette, no photorealism.

REPLACE the composition with a navigable ground layer for a 2D top-down adventure scene. A broad, clear dirt-and-grass clearing occupies the band from 55% to 92% of the image height; the top 45% is distant forest and sky; the bottom 8% is a soft grass edge. The clearing must be wide and readable, with no characters, no text, no UI, no path stripe, no drawn trail line. Leave generous empty walkable space in the center. Accent colours jade #7fbf9a, amber #e0a24a, parchment #efe2c4.
```

### 6.2 Claro de Zafiro — capa mid

```text
Keep the EXACT rendering style of the reference image: same hand-painted watercolor/gouache, same ink line weight, same warm parchment, same sage/jade/amber palette.

REPLACE with a transparent midground layer: medium-distance trees, mossy rocks and a few ruined stones arranged around the edges, leaving the center empty for gameplay. No characters, no ground plane, no text, no frames. Soft desaturated edges, slightly lighter than the ground layer.
```

### 6.3 Claro de Zafiro — capa front

```text
Keep the EXACT rendering style of the reference image: same watercolor/gouache, same dark ink outlines, same warm parchment.

REPLACE with a transparent foreground layer: leafy branches, hanging vines and mossy root edges only at the bottom corners and lower frame. Leave the center completely empty. No characters, no ground, no text, no frames.
```

### 6.4 Claro de Zafiro — máscara caminable

```text
Create a clean grayscale walkable mask for a 2D top-down adventure scene. Pure white = walkable ground, pure black = blocked. The white area is a broad connected clearing matching the lower two-thirds of the image, with smooth organic edges. No text, no characters, no gradients, no noise, no frames.
```

### 6.5 Sendero de Musgo — ground

```text
Keep the EXACT rendering style of the reference image: hand-painted watercolor and gouache, dark ink outlines, warm parchment, folk proportions.

REPLACE with a navigable ground layer for a humid moss forest. A winding but broad clear corridor crosses the image from lower-left to upper-right, surrounded by mossy rocks and wide tree roots. The walkable band stays between 52% and 92% of the height. No characters, no text, no UI, no path stripe, no drawn trail line. Accent colours deep jade #4f8f73, moss #8fae6b, amber #d99a4a.
```

### 6.6 Puerta de Raíces — ground

```text
Keep the EXACT rendering style of the reference image: hand-painted watercolor and gouache, dark ink outlines, warm parchment.

REPLACE with a navigable ground layer for ancient ruins overtaken by roots. A broad stone-and-dirt clearing leads to a large broken arch; fallen columns and root walls frame the sides. Walkable band from 55% to 92% of the height, center clear. No characters, no text, no UI, no path stripe. Accent colours amber #d9a35a, violet #7a5a9e, jade #7fbf9a.
```

### 6.7 Corazón del Roble — ground

```text
Keep the EXACT rendering style of the reference image: hand-painted watercolor and gouache, dark ink outlines, warm parchment.

REPLACE with a navigable ground layer for the hollow interior of an ancient oak. A wide root floor forms a natural arena, with glowing sap veins and a dark central hollow. Walkable band from 58% to 92% of the height, center clear for a boss fight. No characters, no text, no UI, no path stripe. Accent colours violet #6f5a9e, jade #6fbf9a, ember #e0a24a.
```

---

## 7. Prompts de sprite sheets

> Regla común para todos los prompts de personajes:
> usar como `image1` el sprite actual del personaje (`haniko_sabre_idle.png`, `ixchel.png`, `brom.png`).
> Indicar siempre **una sola arma** y prohibir la segunda.

### 7.1 Haniko — hoja de caminata con sable

```text
Keep the EXACT rendering style and character design of the reference image: Haniko, short dark braids, teal hood with brass ring, cropped indigo poncho, amber vest, brass compass at belt, red woven wrist wraps, hand-painted watercolor and gouache, dark ink outlines.

REPLACE with a professional 4-column by 4-row walk sprite sheet. Row 1: facing down, four consecutive walk frames. Row 2: facing left, four frames. Row 3: facing right, four frames. Row 4: facing up, four frames. She carries ONLY a slim thorn sabre; absolutely NO staff, NO orb, NO second weapon. Same scale, proportions and foot baseline in every cell. Transparent background, no text, no frames, no checkerboard. Accent colours indigo #3f5f7a, jade #7fbf9a, amber #e0a24a.
```

### 7.2 Haniko — hoja de ataque con sable

```text
Keep the EXACT rendering style and character design of the reference image: same Haniko, teal hood, indigo poncho, amber vest, brass compass, red wrist wraps.

REPLACE with a 3-column by 2-row attack sheet: idle, windup with sabre raised, impact with sabre arcing forward, hurt, cast, special guard. ONLY the sabre; NO staff, NO second weapon. Same scale and foot baseline. Transparent background, no text, no frames, no checkerboard.
```

### 7.3 Haniko — hoja de caminata con bastón

```text
Keep the EXACT rendering style and character design of the reference image: same Haniko.

REPLACE with a professional 4-column by 4-row walk sprite sheet. Row 1: facing down. Row 2: facing left. Row 3: facing right. Row 4: facing up. Four consecutive walk frames per row. She carries ONLY a slender firefly staff with a small amber orb; absolutely NO sabre, NO blade, NO second weapon. Same scale, proportions and foot baseline. Transparent background, no text, no frames, no checkerboard.
```

### 7.4 Haniko — hoja de caminata con maza

```text
Keep the EXACT rendering style and character design of the reference image: same Haniko.

REPLACE with a professional 4-column by 4-row walk sprite sheet. Row 1: facing down. Row 2: facing left. Row 3: facing right. Row 4: facing up. Four consecutive walk frames per row. She carries ONLY a knotted root maul; absolutely NO sabre, NO staff, NO orb, NO second weapon. Same scale, proportions and foot baseline. Transparent background, no text, no frames, no checkerboard.
```

### 7.5 Ixchel — hoja de caminata

```text
Keep the EXACT rendering style and character design of the reference image: Ixchel, violet hood, amber lantern, hand-painted watercolor and gouache, dark ink outlines.

REPLACE with a professional 4-column by 4-row walk sprite sheet. Row 1: facing down. Row 2: facing left. Row 3: facing right. Row 4: facing up. Four consecutive walk frames per row. She carries ONLY the lantern staff; no second weapon. Same scale, proportions and foot baseline. Transparent background, no text, no frames, no checkerboard.
```

### 7.6 Brom — hoja de caminata

```text
Keep the EXACT rendering style and character design of the reference image: Brom, round shield, square shoulders, hand-painted watercolor and gouache, dark ink outlines.

REPLACE with a professional 4-column by 4-row walk sprite sheet. Row 1: facing down. Row 2: facing left. Row 3: facing right. Row 4: facing up. Four consecutive walk frames per row. He carries ONLY the round shield and a short hammer; no second weapon. Same scale, proportions and foot baseline. Transparent background, no text, no frames, no checkerboard.
```

### 7.7 Enemigos y SoulAnimals

```text
Keep the EXACT rendering style of the reference image: hand-painted watercolor and gouache, dark ink outlines, warm parchment.

REPLACE with a compact 4-column by 2-row enemy sheet: walk frame A, walk frame B, attack windup, attack impact, hurt, idle, plus two spare poses. Four directions can be handled by separate rows if needed. Same scale and foot baseline. Transparent background, no text, no frames, no checkerboard.
```

---

## 8. Menú de inicio y selección inicial

### 8.1 Flujo

```text
Title
  ├─ Nueva partida
  │    ├─ Selección de personaje
  │    ├─ Selección de arma
  │    └─ Comenzar caza
  ├─ Continuar
  ├─ Opciones
  ├─ Códex
  └─ Salir
```

### 8.2 Pantalla de título

- Key art de Haniko con el bosque pintado.
- Logo del juego en pergamino.
- Botones grandes: **Nueva partida**, **Continuar**, **Opciones**, **Códex**, **Salir**.
- Fondo con parallax lento y partículas.
- Sin texto técnico visible.

### 8.3 Selección de personaje

- Tres tarjetas: **Haniko**, **Ixchel**, **Brom**.
- Cada tarjeta muestra retrato, rol, rasgo y habilidad propia.
- Navegación con teclado y ratón.
- Al confirmar, se guarda `selected_character` en `SHState`.

### 8.4 Selección de arma

- Tres tarjetas: **Sable de Espino**, **Bastón Luciérnaga**, **Maza de Raíz**.
- Cada tarjeta muestra:
  - estilo de juego;
  - alcance;
  - velocidad;
  - habilidad especial;
  - vista previa animada.
- Solo se puede equipar **una**.
- Al confirmar, se guarda `selected_weapon` en `SHState`.
- El personaje aparece con el arma elegida; nunca con dos.

### 8.5 Regla de sesión

- El personaje se **bloquea durante la caza**; cambiar de personaje requiere volver al título.
- El arma puede cambiarse en el campamento o la fragua, nunca en pleno combate.
- El menú de inicio no pausa el combate porque está fuera de la partida.

---

## 9. Plan de implementación

### Fase 0 — Preproducción

- Aprobar este plan.
- Elegir anchor de estilo: `forest_clearing.png` para terrenos y `haniko_sabre_idle.png` para personajes.
- Definir lista final de rooms y prompts.
- Validar que el usuario generará las imágenes por separado.

### Fase 1 — Pipeline de terrenos

- Ampliar `tools/prepare_soulhunters_art.py` para procesar capas:
  - `terrain/<zone>_back.png`
  - `terrain/<zone>_mid.png`
  - `terrain/<zone>_ground.png`
  - `terrain/<zone>_front.png`
  - `terrain/<zone>_mask.png`
- Añadir validación de tamaños y transparencia.
- Regenerar `index.json`.

### Fase 2 — Navegación por rooms

- Crear `scripts/soulhunters/room.gd`.
- Crear `WalkableArea` con `Polygon2D` o `BitMap`.
- Migrar `game.gd` a rooms con `enter_room(id, spawn)`.
- Reemplazar la polilínea por máscara caminable.
- Mantener enemigos y SoulAnimals dentro de la máscara.
- Eliminar cualquier dibujo de sendero.

### Fase 3 — Sprite sheets

- Ampliar `prepare_soulhunters_art.py` para hojas 4×4 y 3×2.
- Cargar `haniko_walk_{direction}_{frame}.png`.
- Cargar hojas de ataque por arma.
- Actualizar `SHActor` para elegir dirección por vector de movimiento.
- Mantener una sola arma visible.

### Fase 4 — Menú de inicio

- Crear `scenes/soulhunters/ui/title.tscn`.
- Crear `character_select.tscn` y `weapon_select.tscn`.
- Añadir `selected_character` y `selected_weapon` a `SHState`.
- Hacer que `start_hunt()` use la selección inicial.
- Desactivar cambio de personaje durante la caza.
- Permitir cambio de arma solo fuera de combate.

### Fase 5 — Pulido visual

- Integrar capas parallax y oclusión.
- Añadir partículas por zona.
- Añadir viñeta y lavado de luz.
- Añadir cartela de región.
- Ajustar cámara fija y transiciones.

### Fase 6 — Verificación

- `--import` sin errores.
- Smoke test con:
  - selección de personaje y arma;
  - una sola arma equipada;
  - movimiento dentro de la máscara;
  - sin dibujo de sendero;
  - transiciones de room;
  - direcciones de caminata.
- Capturas por room y por arma.
- Revisión de silueta a 96 px.

---

## 10. Archivos principales a modificar

- `scripts/soulhunters/game.gd`
- `scripts/soulhunters/actor.gd`
- `scripts/soulhunters/data.gd`
- `scripts/soulhunters/state.gd`
- `scripts/soulhunters/path.gd` (sustituir por `room.gd`)
- `tools/prepare_soulhunters_art.py`
- `tools/smoke_soulhunters.gd`
- `scenes/soulhunters/main.tscn`
- `docs/ART_BIBLE.md`
- `README_SoulAnimal.md`

---

## 11. Criterios de aceptación

1. No aparece ninguna línea de sendero en el mapa.
2. El personaje camina dentro del terreno pintado y no atraviesa rocas ni troncos.
3. Cada room tiene fondo propio y carta de región.
4. La cámara no muestra zonas vacías ni corta el suelo.
5. El personaje muestra una sola arma en todo momento.
6. La animación de caminata cambia correctamente entre cuatro direcciones.
7. El menú de inicio permite elegir personaje y arma antes de jugar.
8. El combate sigue sin pausas.
9. El smoke test pasa sin errores de resources.
10. Las capturas finales son coherentes con la biblia visual.

---

## 12. Riesgos y mitigaciones

| Riesgo | Mitigación |
| --- | --- |
| La máscara caminable no coincide con el arte | Generar `mask` y `ground` juntos; validar con capturas |
| Las hojas 4×4 salen con direcciones mezcladas | Generar piloto y corregir fila por fila |
| El personaje parece flotar | Ajustar línea de pies y escala en el pipeline |
| El fondo se repite de forma visible | Usar rooms únicos, no tiling continuo |
| El menú rompe el guardado | Añadir migración de `SHState` y valores por defecto |
| Demasiados assets | Fases y cadena de respaldo; el juego debe funcionar con placeholders |

---

## 13. Próximo paso inmediato

1. Aprobar la migración a rooms con máscara caminable.
2. Generar por separado los terrenos de las cuatro zonas.
3. Generar por separado las hojas de Haniko, Ixchel y Brom.
4. Integrar primero un room piloto: **Claro de Zafiro**.
5. Verificar el room piloto antes de producir el resto.
