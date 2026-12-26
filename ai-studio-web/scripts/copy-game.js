import { copyFileSync, existsSync, mkdirSync, readdirSync, statSync } from 'node:fs'
import { join, resolve } from 'node:path'

const root = resolve(import.meta.dirname, '..')
const src = resolve(root, '..', 'dist')
const dst = resolve(root, 'public', 'game')

if (!existsSync(src)) {
  console.error('[copy-game] ../dist/ no existe. Corré primero: python tools/export_web.py')
  process.exit(1)
}

function copyDir(from, to) {
  mkdirSync(to, { recursive: true })
  for (const name of readdirSync(from)) {
    const f = join(from, name)
    const t = join(to, name)
    const s = statSync(f)
    if (s.isDirectory()) copyDir(f, t)
    else copyFileSync(f, t)
  }
}

copyDir(src, dst)
const count = readdirSync(dst).length
console.log(`[copy-game] Copiados ${count} archivos de ${src} -> ${dst}`)
