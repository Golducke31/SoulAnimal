# SoulAnimal: Hunters — Web Wrapper for AI Studio

Esta carpeta (`ai-studio-web/`) contiene una app web React + Vite lista para importar en **Google AI Studio** (`aistudio.google.com/apps`) desde GitHub.

La app NO reescribe el juego: simplemente carga el build de Godot Web exportado a `dist/` dentro de un componente moderno con menú, landing y HUD minimalistas. Así podés usar AI Studio para iterar la capa web (tienda, login, leaderboard, landing) mientras seguís editando el juego en Godot localmente.

## Estructura

- `index.html` — punto de entrada Vite.
- `src/main.jsx` — mount de React.
- `src/App.jsx` — layout principal: landing + juego embebido.
- `src/GameLoader.jsx` — carga `dist/index.html` en un iframe y sincroniza altura/fullscreen.
- `src/index.css` — estilos base (paleta SoulAnimals).
- `vite.config.js` — copia automáticamente `dist/` a `public/game` durante el build.
- `package.json` — React 18 + Vite 5.

## Cómo desarrollar localmente

```bash
cd ai-studio-web
npm install
npm run copy-game   # copia ../dist/* a public/game/
npm run dev
```

Abre http://localhost:5173.

## Cómo actualizar el juego

Cada vez que modifiques Godot y quieras reflejar los cambios web:

```bash
# en la raíz del proyecto Godot
python tools/export_web.py
cd ai-studio-web
npm run copy-game
npm run build
```

## Cómo importar en Google AI Studio

1. Subí el repo a GitHub (`Golducke31/SoulAnimal`).
2. En AI Studio, `+ → Import from GitHub`.
3. Seleccioná `SoulAnimal-Hunters/ai-studio-web` como root directory (o importá todo y configurá AI Studio para que el root sea `ai-studio-web`).
4. AI Studio detectará `package.json` + Vite. Previsualizará la landing y el iframe del juego.

## Notas de despliegue

- Cloud Run (deploy por AI Studio) servirá `npm run build`.
- El juego embebido pesa ~86 MB en total (pck 52 MB, wasm 32 MB), acotado gracias a que `art-source/` y `tools/shots/` quedan fuera del export.
- Para compartir por URL de prueba sin deploy, podés servir `ai-studio-web/dist/` estático.
