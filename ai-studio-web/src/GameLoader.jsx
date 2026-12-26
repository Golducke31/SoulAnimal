import { useEffect, useRef, useState } from 'react'

/**
 * GameLoader embebe el build de Godot Web (public/game/index.html) en un iframe
 * y sincroniza fullscreen / foco con el documento padre.
 */
export default function GameLoader({ onLoadingChange }) {
  const iframeRef = useRef(null)
  const [status, setStatus] = useState('Cargando motor…')
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    const iframe = iframeRef.current
    if (!iframe) return

    const onMessage = (event) => {
      // El loading shell del juego podría postear progreso en el futuro.
      if (event.source !== iframe.contentWindow) return
      if (event.data?.type === 'soulhunters:loading') {
        setStatus(event.data.text || 'Cargando…')
      }
      if (event.data?.type === 'soulhunters:ready') {
        setLoading(false)
        setStatus('Listo')
      }
    }
    window.addEventListener('message', onMessage)

    const onLoad = () => {
      setStatus('Iniciando…')
      setTimeout(() => {
        setLoading(false)
        setStatus('Listo')
      }, 4000)
    }
    iframe.addEventListener('load', onLoad)

    // Enfocar automáticamente el iframe para capturar input de teclado.
    const focus = () => iframe.contentWindow?.focus?.()
    iframe.addEventListener('mouseenter', focus)
    iframe.addEventListener('click', focus)
    setTimeout(focus, 800)

    return () => {
      window.removeEventListener('message', onMessage)
      iframe.removeEventListener('load', onLoad)
      iframe.removeEventListener('mouseenter', focus)
      iframe.removeEventListener('click', focus)
    }
  }, [])

  useEffect(() => {
    onLoadingChange?.(loading)
  }, [loading, onLoadingChange])

  return (
    <div className="game-loader">
      {loading && (
        <div className="game-loader-overlay" aria-live="polite">
          <div className="sigil" aria-hidden="true">✦</div>
          <p className="game-loader-status">{status}</p>
          <p className="game-loader-hint">Hacé clic dentro del juego para capturar el teclado.</p>
        </div>
      )}
      <iframe
        ref={iframeRef}
        src="./game/index.html"
        title="SoulAnimals: Hunters"
        allow="autoplay; fullscreen; gamepad"
        allowFullScreen
      />
    </div>
  )
}
