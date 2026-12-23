# Legend of Mana — análisis de referencia para SoulAnimals: Hunters

Este documento sintetiza la investigación usada para elevar la dirección visual y el combate del prototipo. La referencia se estudia como **sistema**, no se copia.

## 1. Composición de escena

Legend of Mana presenta una perspectiva cenital inclinada. Los personajes son sprites 2D recortados y los escenarios son pinturas a mano con profundidad fingida: varias capas de fondo, cambios de luz y partículas. El resultado se lee como una **ilustración de libro animada**, no como un tileset.

Observaciones accionables:

- Cada zona tiene una identidad cromática fuerte y un nombre que aparece como **cartela de región** al entrar.
- El fondo no es una textura plana: hay un plano lejano desaturado, un plano medio con el terreno jugable y un plano cercano de hojas/sombras.
- La luz es direccional y cálida; las sombras son coloreadas, nunca negras.
- Las partículas (polvo, chispas, hojas) viven en el mismo espacio que los actores.

Implementado en SoulAnimals:

- `CanvasLayer -10` fondo pintado por zona.
- `CanvasLayer -9` copia desaturada del fondo con deriva lenta (`midground`) y lavado radial ámbar.
- Cartela de región al cruzar de camino: parchment con borde jade, fade de 2.4 s.
- Capas de FX y proyectiles sobre los actores, con arcos/ondas/chispas dibujadas.

## 2. Estructura de mapas

El sistema **Land Make** organiza el mundo como parcelas modificables por artefactos. Cada land es una escena autocontenida con su propia tarea, NPCs, enemigos y música. Las zonas no se conectan como un continuo físico: se accede desde un mapa de parcelas; la posición y los espíritus vecinos cambian el nivel elemental del lugar.

Lo importante para SoulAnimals no es copiar la cuadrícula, sino conservar el principio: **cada zona debe sentirse como una escena propia con reglas visuales y de encounters particulares**, no como un rectángulo reciclado.

Implementado:

- Tres tramos conectados (`SHPath`) con nombre, fondo, tinta y tabla de enemigos propios.
- Transición entre tramos sin recargar escena, manteniendo el combate continuo.
- Cada tramo altera el `backdrop`, el tinte global y los enemigos que aparecen.
- La restricción a caminos conserva la composición pintada: los actores nunca cruzan zonas no diseñadas.

## 3. Combate y armas

En Legend of Mana el combate ocurre en el campo, sin pantalla de batalla. Cada arma define:

- patrón de ataque normal y alcance;
- una familia de **Special Techs** que se aprenden y se asignan a botones;
- un medidor que se llena al golpear;
- una animación de invulnerabilidad breve durante algunas técnicas.

Los compañeros (support, mascotas, golems) pelean con IA, y los pets son criaturas recolectables. Los enemigos muestran patrones de ataque; en el original las hitboxes son irregulares, pero la lección útil es que **el jugador debe poder anticipar el golpe**.

Implementado en SoulAnimals:

- Ataque básico con dos tiempos: **windup** (anticipación) e **impact** (golpe), sin pausa.
- Cada arma tiene sprite set propio: sable (arco cortante), bastón (proyectil ámbar), maza (onda telúrica).
- Cambiar de arma cambia **base texture + seis poses + VFX + cooldowns**, no solo el daño.
- Enemigos muestran un anillo coral de telegraph antes de golpear.
- El golpe recibido aplica pose de daño, flash, cámara temblorosa y desaceleración sobre el camino.
- Las técnicas siguen siendo continuas: Tab/I no pausan la batalla.

## 4. Decisiones de diseño derivadas

| Hallazgo LoM | Decisión SoulAnimals |
| --- | --- |
| Fondo pintado por capas | Backdrop + midground deriva + lavado de luz |
| Cartela de región | Panel parchment/jade al entrar a cada tramo |
| Arma = identidad de movimiento | Un sprite set por arma, nunca dos armas a la vez |
| Special Techs por arma | Habilidad L con VFX/cooldown propios por arma |
| Enemigos con aviso | Anillo coral de telegraph de 0.38 s |
| Mascotas como ayuda real | SoulAnimals con rol, skill y Enlace |
| Cada land tiene identidad | Tinte, fondo y encounters por tramo |

## Fuentes

- Mana Fandom — *Legend of Mana* (gameplay, Land Make, Special Techs, sidekicks).
- Wikipedia / HandWiki — *Legend of Mana* (perspectiva cenital, combate en campo, armas y técnicas).
- Chromagi — *Seiken Densetsu: Legend of Mana* (dirección de arte acuarela, narrativa modular).
- GameRant — *The Best Art Direction In JRPGs* (fondos pintados, luces y partículas, cartelas de región).
- GCGame — introducción a Legend of Mana (mundo construido por artefactos, variedad visual).
