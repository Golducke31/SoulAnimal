# SoulAnimals: Hunters — Biblia visual

## Linaje estilístico

Inspiración: la acuarela cálida y las proporciones folk de *Legend of Mana*, combinadas con masas de follaje pintadas a gouache de las referencias proporcionadas. El resultado es **ilustración de libro de cuentos jugable**, no fotorrealismo y no neon-ciencia-ficción.

Reglas heredadas de las referencias:
- Contorno de tinta marrón oscuro, grosor medio, ligeramente irregular.
- Relleno de acuarela/gouache con textura de papel y cambios de tono visibles.
- Proporciones naïve: cabezas grandes, manos y botas expresivas, capas y telas amplias.
- Luces suaves, sin bloom agresivo; sombras coloreadas, nunca negras puras.
- Suelos y rocas con musgo; hojas en manchas, no en hojas individuales hiperrealistas.

## Paleta

| Uso | Color | Hex |
| --- | --- | --- |
| Pergamino base | crema cálido | `#efe2c4` |
| Tinta principal | marrón oscuro | `#4b382d` |
| Hierba / dosel | verde salvia | `#8fae77` |
| Musgo profundo | verde musgo | `#6f8f5f` |
| Acento de viento | jade | `#7fbf9a` |
| Acento emocional | coral | `#d46a5a` |
| Luz / fuego | ámbar | `#e0a24a` |
| Magia / ruinas | violeta | `#7a5a9e` |
| Agua / marea | teal | `#4f9aa8` |
| Corteza / piedra | gris marrón | `#6b6558` |
| Cielo lejano | celadón | `#bcd3d0` |
| Crema de pelaje | crema | `#e8d9b0` |

La UI usa pergamino con borde de tinta y sellos de cera en coral/jade/ámbar. Evitar paneles negros brillantes o tipografía futurista.

## Assets runtime

Todos los archivos están en `assets/soulhunters/` y se listan en `index.json`:

- `characters/haniko_sabre_idle.png`, `haniko_staff_idle.png`, `haniko_maul_idle.png`
- `characters/haniko_{sabre,staff,maul}_{walk_a,walk_b,windup,impact,hurt}.png` — seis poses por arma, una sola arma visible en cada set
- `characters/haniko_walk_{down,left,right,up}_{0..3}.png` — hoja de 16 fotogramas, cuatro direcciones × cuatro pasos, para el sable
- `soulanimals/mossi.png`, `brasa.png`, `nilo.png`
- `enemies/bramble_wolf.png`
- `environment/forest_clearing.png`, `ruins_gate.png`
- `icons/weapon_sabre.png`, `weapon_staff.png`, `weapon_maul.png`, `equipment_amulet.png`

Las fuentes generadas sin procesar viven en `art-source/raw/`; el pipeline `tools/prepare_soulhunters_art.py` recorta, elimina el fondo, normaliza tamaños y regenera el manifiesto. Las hojas de revisión están en `tools/shots/` y no se distribuyen como assets.

## Estructura de escenas y capas

```
Title (arte clave + lore breve)
  └── Hunt (una escena de combate reconfigurable por zona)
        ├── Backdrop (CanvasLayer -10, textura por zona)
        ├── World (Node2D, coordenadas 0..4200 x 0..720)
        │     ├── Paths (tres polilíneas invisibles; actores anclados a distancia)
        │     ├── Actors (cazador, SoulAnimal, enemigos)
        │     ├── Projectiles
        │     └── Fx (arcos, ondas, destellos dibujados)
        └── HUD (CanvasLayer 10, never pauses gameplay)
              ├── Barras de vida / Enlace / cooldowns
              ├── Codex (Tab) — no detiene el combate
              └── Equipo (I) — no detiene el combate
```

### Zonas dentro de `Hunt`

| id | nombre | fondo | enemies | color dominante |
| --- | --- | --- | --- | --- |
| 0 | Sendero de Musgo | `forest_clearing.png` | Lobo de Espina | salvia / ámbar |
| 1 | Puerta de Raíces | `ruins_gate.png` | Lobo + Guardián de Raíz | ámbar / violeta |
| 2 | Corazón del Roble | `ruins_gate.png` teñido violeta | Rey Hueco + escolta | violeta / jade |

El cambio de zona es una transición de color + fondo + tabla de enemigos, sin recargar la escena. Así se mantiene el combate continuo, requisito central del diseño.

La composición toma de Legend of Mana la idea de **escena pintada por capas**: `backdrop` (pintura principal), `midground` (copia desaturada que se desplaza al 3.5% de la cámara) y un lavado radial cálido. Al entrar a una zona se muestra una cartela de región sobre pergamino con borde jade. Los ataques usan dos tiempos (`windup` e `impact`) y los enemigos avisan con un anillo coral antes de golpear; ver `docs/LEGEND_OF_MANA_REFERENCE.md`.

### Caminos predefinidos

Los actores no se mueven en 2D libre: guardan una **distancia sobre el camino** y el motor los vuelve a muestrear en cada frame. Los tres tramos conectados **no se dibujan**: serpentean por los claros del fondo pintado, que se reparte en mosaico por todo el mundo y se desplaza con la cámara:

1. `moss_trail` — Sendero de Musgo, desde el claro hasta la primera compuerta.
2. `root_gate` — Puerta de Raíces, con curvas suaves entre arcos.
3. `heart_oak` — Corazón del Roble, tramo final hacia el Rey Hueco.

El input perpendicular al trazado solo reduce la velocidad; el cruce entre tramos ocurre de forma automática al llegar al extremo. Cazador, SoulAnimal y enemigos comparten el mismo sistema, por lo que nadie puede salirse del recorrido.

## Siluetas

A 96 px deben seguir siendo legibles:
- Haniko: capucha teal, trenza corta, brújula de latón y poncho índigo.
- Ixchel: capucha violeta y farol ámbar.
- Brom: escudo redondo y hombros cuadrados.
- Mossi: cola de hojas y orejas puntudas.
- Brasa: astas de abanico y alas plegadas.
- Nilo: bigotes y concha en el hombro.
- Lobo de Espina: ramas erizadas y ojos teal.
