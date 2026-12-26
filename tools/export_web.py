#!/usr/bin/env python
"""Export web build of SoulAnimal: Hunters to dist/ (Godot --export-release).

Usa el preset dedicado "Web (AI Studio)" de export_presets.cfg, cuyo exclude_filter deja
afuera art-source/* (209 MB de fuentes de arte), tools/* (82 MB de capturas) y docs, que
el juego NO usa en runtime. Con el preset viejo "Web" el .pck pesaba ~262 MB; con este
queda en lo que realmente carga el juego (~55-70 MB).

Uso:
  python tools/export_web.py            # exporta a dist/
  python tools/export_web.py --check    # solo informa el tamaño de dist/
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", r"C:/Users/emanu/Desktop/Godot_v4.8-stable_win64_console.exe")
DIST = ROOT / "dist"
PRESET = "Web (AI Studio)"
WEB_TEMPLATE_NAMES = (
    "web_dlink_nothreads_debug.zip",
    "web_dlink_nothreads_release.zip",
    "web_dlink_debug.zip",
    "web_dlink_release.zip",
    "web_nothreads_debug.zip",
    "web_nothreads_release.zip",
    "web_debug.zip",
    "web_release.zip",
)
TPZ_URL = (
    "https://github.com/godotengine/godot-builds/releases/download/"
    "4.8-stable/Godot_v4.8-stable_export_templates.tpz"
)


def templates_dir() -> Path:
    home = Path(os.environ.get("APPDATA", Path.home())) / "Godot" / "export_templates"
    return home / "4.8.stable"


def ensure_templates() -> bool:
    """Asegura los templates Web. Si faltan y existe el .tpz local, extrae los web_*."""
    td = templates_dir()
    if all((td / n).exists() for n in WEB_TEMPLATE_NAMES):
        return True
    tpz = None
    for cand in (
        Path(os.environ.get("GODOT_TPZ", "")) if os.environ.get("GODOT_TPZ") else None,
        Path.home() / "Downloads" / "Godot_v4.8-stable_export_templates.tpz",
        Path.home() / "Godot_v4.8-stable_export_templates.tpz",
    ):
        if cand and cand.exists():
            tpz = cand
            break
    if tpz is None:
        print(f"[export_web] Faltan templates en {td} y no hay .tpz local.")
        print(f"  Descargalo de: {TPZ_URL}")
        print("  o instala desde el editor: Editor > Manage Export Templates > Install.")
        return False
    print(f"[export_web] Extrayendo templates web de {tpz} -> {td}")
    td.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(tpz) as z:
        for n in z.namelist():
            if n.endswith("/"):
                continue
            rel = n[len("templates/"):] if n.startswith("templates/") else n
            if rel == "version.txt" or rel.startswith("web_"):
                out = td / rel
                out.parent.mkdir(parents=True, exist_ok=True)
                with z.open(n) as f, open(out, "wb") as o:
                    shutil.copyfileobj(f, o)
    return all((td / n).exists() for n in WEB_TEMPLATE_NAMES)


def run_export() -> int:
    if not shutil.which(GODOT) and not Path(GODOT).exists():
        print(f"[export_web] No encuentro Godot en '{GODOT}'. Setea GODOT=<ruta al .exe>")
        return 2
    if DIST.exists():
        shutil.rmtree(DIST)
    DIST.mkdir(parents=True, exist_ok=True)
    cmd = [GODOT, "--headless", "--path", str(ROOT), "--export-release", PRESET, str(DIST / "index.html")]
    print("[export_web] " + " ".join(cmd))
    return subprocess.run(cmd, cwd=str(ROOT)).returncode


def report() -> None:
    if not DIST.exists() or not any(DIST.iterdir()):
        print("[export_web] dist/ está vacío o no existe.")
        return
    total = 0
    for f in sorted(DIST.iterdir()):
        if f.is_file():
            sz = f.stat().st_size
            total += sz
            print(f"{sz/1e6:10.2f} MB  {f.name}")
    print(f"{total/1e6:10.2f} MB  TOTAL")


def main() -> int:
    if "--check" in sys.argv:
        report()
        return 0
    if not ensure_templates():
        return 1
    code = run_export()
    if code != 0:
        print(f"[export_web] Export falló con código {code}")
        return code
    report()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
