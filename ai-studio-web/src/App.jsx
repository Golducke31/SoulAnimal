import { useState } from 'react'
import GameLoader from './GameLoader.jsx'

function App() {
  const [started, setStarted] = useState(false)
  const [gameLoading, setGameLoading] = useState(true)

  return (
    <div className="app">
      <header className="top-bar">
        <div className="logo">
          <span className="sigil-mini" aria-hidden="true">✦</span>
          <span>SoulAnimals: Hunters</span>
        </div>
        <nav className="nav">
          <a href="#juego">Juego</a>
          <a href="#controles">Controles</a>
          <a href="#roadmap">Roadmap</a>
        </nav>
      </header>

      <main>
        {!started ? (
          <section className="landing">
            <div className="hero-card">
              <p className="chapter">CRÓNICA DE HANIKO · CAPÍTULO I</p>
              <h1>SoulAnimals: Hunters</h1>
              <p>
                La Campana de Savia se quebró y sus voces se volvieron espinas. Haniko caza sola
                para devolver la voz al bosque: tres cuchillos, una cadena de tres golpes y un
                camino entre raíces.
              </p>
              <div className="actions">
                <button className="primary" onClick={() => setStarted(true)}>
                  Comenzar la cacería
                </button>
                <button className="secondary" onClick={() => document.getElementById('controles')?.scrollIntoView()}>
                  Ver controles
                </button>
              </div>
            </div>
          </section>
        ) : (
          <section id="juego" className="game-stage">
            <GameLoader onLoadingChange={setGameLoading} />
            {!gameLoading && (
              <div className="game-hint">
                <span>✦</span> Clic en el juego para capturar el teclado. ESC para liberar foco.
              </div>
            )}
          </section>
        )}

        <section id="controles" className="panel">
          <h2>Controles</h2>
          <div className="grid">
            <div className="key"><kbd>WASD</kbd> Caminar</div>
            <div className="key"><kbd>Shift</kbd> Correr</div>
            <div className="key"><kbd>Ctrl</kbd> Esquivar</div>
            <div className="key"><kbd>Espacio</kbd> Saltar</div>
            <div className="key"><kbd>J</kbd> Atacar</div>
            <div className="key"><kbd>H+J</kbd> Golpe fuerte</div>
            <div className="key"><kbd>K</kbd> Habilidad A</div>
            <div className="key"><kbd>L</kbd> Cuchillo / habilidad B</div>
            <div className="key"><kbd>U</kbd> Especial: Lluvia de Brasas</div>
            <div className="key"><kbd>F</kbd> Guardia de Raíz</div>
            <div className="key"><kbd>S</kbd> Agacharse / salto alto</div>
            <div className="key"><kbd>I</kbd> Equipo</div>
            <div className="key"><kbd>Tab / C</kbd> Stats</div>
          </div>
        </section>

        <section id="roadmap" className="panel muted">
          <h2>Roadmap</h2>
          <ul>
            <li>✅ Fase 1–6: movimiento, combate, abilities, ST, cofre y oleadas.</li>
            <li>🔄 Próximo: más armas, más jefes y modo exploración.</li>
          </ul>
        </section>
      </main>

      <footer className="footer">
        <p>SoulAnimal: Hunters — Prototipo Godot 4.8 · wrapper React para Google AI Studio.</p>
      </footer>
    </div>
  )
}

export default App
