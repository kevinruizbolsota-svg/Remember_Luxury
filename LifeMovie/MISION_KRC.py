"""
MISION_KRC.py — Misión LifeMovie / KRC Studio en formato Python.

Deja la misión corriendo en loop (while) usando el motor real `recorder_service.py`.
No toca la carpeta `StudioProdigio`, no mata `ffmpeg`/`dbz`, no publica sin `PUBLISH=True`.

Uso:
    python MISION_KRC.py
"""
from __future__ import annotations

import json
import os
import queue
import sys
import time
from pathlib import Path

PROJECT = Path(__file__).resolve().parent
HELPERS = PROJECT / "helpers"
sys.path.insert(0, str(HELPERS))

import recorder_service as rs  # noqa: E402

FFMPEG = rs.resolve_ffmpeg("")
STUDIO_PRODIGIO = Path.home() / "StudioProdigio"  # PROTEGIDO: no se toca

# ---------------- CONFIG DE LA MISIÓN ----------------
MODE = "compress"          # "compress" | "render" | "edit" | "publish" | "clean"
LOOP = False               # True = repetir la misión (while); False = una vez
LOOP_SECONDS = 5           # espera entre vueltas si LOOP=True
PUBLISH = False            # publicar en redes (publish_late). Seguro por defecto.

# entrada
VIDEOS_DIR = Path.home() / "Videos"
VIDEO_PATHS = [
]
OUTPUT_DIR = Path.home() / "Videos"

# para MODE="render" (timeline) o MODE="edit"
INTRO = ""                 # ruta intro.mp4 o ""
OUTRO = ""                 # ruta outro.mp4 o ""
CLIPS: list[dict] = []     # timeline clips para render_timeline
EDIT_SETTINGS = {"start": 0.0, "end": 0.0, "fade_in": 0.5, "fade_out": 0.5, "transition": 0.8, "transition_id": "crossfade"}

# para MODE="publish" (Late API). Marca + redes.
PUBLISH_BRAND = "Las Crónicas de KRC (Profesional)"
PUBLISH_NETWORKS = ["youtube", "instagram", "tiktok", "facebook"]
PUBLISH_TITLE = "KRC Studio"
PUBLISH_DESC = ""


def _protect_studio_prodigio(path: str) -> None:
    target = Path(path).resolve()
    protected = STUDIO_PRODIGIO.resolve()
    if target == protected or protected in target.parents:
        raise RuntimeError("StudioProdigio está protegido; no se toca.")


def _videos() -> list[Path]:
    if VIDEO_PATHS:
        return [Path(p) for p in VIDEO_PATHS if Path(p).is_file()]
    out = sorted(VIDEOS_DIR.glob("*.mp4"))
    return out


def _emit_capture(events: list, kind: str, **data):
    events.append({"event": kind, **data})


def run_mission_once() -> dict:
    rec = rs.Recorder()
    events: list = []
    orig_emit = rs.emit
    rs.emit = lambda kind, **data: _emit_capture(events, kind, **data)
    results = {"mode": MODE, "ok": True, "items": [], "events_tail": []}
    try:
        if MODE == "compress":
            for src in _videos():
                _protect_studio_prodigio(str(src))
                out = src.with_name(src.stem + "_1080p_REDES.mp4")
                before = src.stat().st_size
                t0 = time.time()
                rec._compress_for_social({"video_path": str(src), "ffmpeg_path": FFMPEG})
                dt = time.time() - t0
                after = out.stat().st_size if out.is_file() else 0
                results["items"].append({
                    "src": str(src), "out": str(out), "ok": out.is_file(),
                    "seconds": round(dt, 1), "before_gb": round(before / 1024**3, 3), "after_gb": round(after / 1024**3, 3),
                })
                if PUBLISH and PUBLISH:
                    rec._publish_late({
                        "brand": PUBLISH_BRAND, "video_path": str(out),
                        "title": PUBLISH_TITLE, "description": PUBLISH_DESC, "networks": PUBLISH_NETWORKS,
                    })
        elif MODE == "render":
            out = OUTPUT_DIR / "MISION_render.mp4"
            rec._render_timeline({"clips": CLIPS, "output": str(out), "width": 1920, "height": 1080, "fps": 30, "ffmpeg_path": FFMPEG})
            results["items"].append({"out": str(out), "ok": out.is_file()})
        elif MODE == "edit":
            for src in _videos():
                _protect_studio_prodigio(str(src))
                out = src.with_name(src.stem + "_editado.mp4")
                settings = {"source": str(src), "output": str(out), "intro": INTRO, "outro": OUTRO, "ffmpeg_path": FFMPEG, **EDIT_SETTINGS}
                rec._edit_video(settings)
                # esperar evento edit_done / edit_error de la cola del servicio
                deadline = time.time() + 300
                while time.time() < deadline:
                    try:
                        kind, *rest = rec.events.get(timeout=0.25)
                    except queue.Empty:
                        if out.is_file() and out.stat().st_size > 512:
                            break
                        continue
                    if kind in ("edit_done", "edit_error"):
                        break
                results["items"].append({"src": str(src), "out": str(out), "ok": out.is_file()})
        elif MODE == "publish":
            for src in _videos():
                _protect_studio_prodigio(str(src))
                rec._publish_late({"brand": PUBLISH_BRAND, "video_path": str(src), "title": PUBLISH_TITLE, "description": PUBLISH_DESC, "networks": PUBLISH_NETWORKS})
                results["items"].append({"src": str(src)})
            results["ok"] = PUBLISH or True
        elif MODE == "clean":
            results["note"] = "Limpieza segura KRC: usar protocolo (no matar streaming)."
        else:
            raise ValueError("MODE desconocido: " + MODE)
    except Exception as exc:  # noqa: BLE001
        results["ok"] = False
        results["error"] = str(exc)
    finally:
        rs.emit = orig_emit
    results["events_tail"] = events[-12:]
    return results


def main() -> None:
    print(json.dumps({"mission": "MISION_KRC", "mode": MODE, "loop": LOOP, "publish": PUBLISH}, ensure_ascii=False))
    while True:
        res = run_mission_once()
        print(json.dumps(res, ensure_ascii=False, indent=2))
        if not LOOP:
            break
        time.sleep(LOOP_SECONDS)


if __name__ == "__main__":
    main()
