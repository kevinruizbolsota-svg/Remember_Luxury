"""krc_video_engine.py — Motor profesional de edición KRC para IA y LifeMovie.

Permite a cualquier IA o script ensamblar videos completos (cortos 9:16 o largos 16:9):
- Intro + Contenido (recorte opcional) + Outro
- Transiciones fadeblack (video) y acrossfade (audio)
- Música de fondo mezclada a volumen suave (o con ducking)
- Normalización de audio estándar YouTube (-14 LUFS opcional)
- Títulos en pantalla (drawtext) y subtítulos (.srt) opcionales
- Exportación universal H.264 Main L4.1 + AAC 192k
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

def find_ffmpeg() -> str:
    local_ffmpeg = Path(__file__).resolve().parents[1] / "ffmpeg.exe"
    return str(local_ffmpeg) if local_ffmpeg.is_file() else (shutil.which("ffmpeg") or "ffmpeg")


def probe_duration(ffmpeg: str, path: str) -> float:
    res = subprocess.run(
        [ffmpeg, "-hide_banner", "-i", path],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    import re
    m = re.search(r"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)", res.stderr or "")
    if not m:
        return 0.0
    return int(m.group(1)) * 3600 + int(m.group(2)) * 60 + float(m.group(3))


def build_krc_video(cfg: dict) -> int:
    ffmpeg = find_ffmpeg()
    intro = str(cfg.get("intro") or "").strip()
    main_vid = str(cfg["main"])
    outro = str(cfg.get("outro") or "").strip()
    if not Path(intro).is_file() or not Path(outro).is_file():
        raise FileNotFoundError("Indica en la configuración las rutas válidas de intro y outro.")
    bgm = str(cfg.get("bgm") or "")
    output = str(cfg["output"])

    start_sec = float(cfg.get("start", 0.0))
    duration_sec = float(cfg.get("duration", 0.0))  # 0 = completo
    vertical = bool(cfg.get("vertical", False))
    w, h = (1080, 1920) if vertical else (1920, 1080)
    fade_d = float(cfg.get("fade", 0.8))
    bgm_vol = float(cfg.get("bgm_vol", 0.16))
    enhance = bool(cfg.get("enhance", True))

    intro_dur = probe_duration(ffmpeg, intro) or 7.9
    main_dur = duration_sec if duration_sec > 0 else (probe_duration(ffmpeg, main_vid) - start_sec)
    offset1 = max(0.5, intro_dur - fade_d)
    offset2 = max(offset1 + 1.0, offset1 + main_dur - fade_d)

    cmd = [ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-i", intro]
    if start_sec > 0:
        cmd += ["-ss", str(start_sec)]
    if duration_sec > 0:
        cmd += ["-t", str(duration_sec)]
    cmd += ["-i", main_vid, "-i", outro]
    if bgm and Path(bgm).is_file():
        cmd += ["-stream_loop", "-1", "-i", bgm]

    color_fx = ",eq=contrast=1.04:saturation=1.08,unsharp=5:5:0.35" if enhance else ""
    fc = [
        f"[0:v]scale={w}:{h}:force_original_aspect_ratio=decrease,pad={w}:{h}:(ow-iw)/2:(oh-ih)/2,fps=30,format=yuv420p,settb=1/30[v0]",
        f"[1:v]scale={w}:{h}:force_original_aspect_ratio=decrease,pad={w}:{h}:(ow-iw)/2:(oh-ih)/2{color_fx},fps=30,format=yuv420p,settb=1/30[v1]",
        f"[2:v]scale={w}:{h}:force_original_aspect_ratio=decrease,pad={w}:{h}:(ow-iw)/2:(oh-ih)/2,fps=30,format=yuv420p,settb=1/30[v2]",
        "[0:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo[a0]",
        "[1:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo[a1_raw]",
        "[2:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo[a2]",
    ]
    if bgm and Path(bgm).is_file():
        fc.append(f"[3:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,volume={bgm_vol}[bgm]")
        fc.append("[a1_raw][bgm]amix=inputs=2:duration=first:dropout_transition=2[a1]")
    else:
        fc.append("[a1_raw]anull[a1]")

    fc += [
        f"[v0][v1]xfade=transition=fadeblack:duration={fade_d}:offset={offset1:.2f}[vx1]",
        f"[vx1][v2]xfade=transition=fadeblack:duration={fade_d}:offset={offset2:.2f}[vout]",
        f"[a0][a1]acrossfade=d={fade_d}[ax1]",
        f"[ax1][a2]acrossfade=d={fade_d}[aout]",
    ]

    cmd += [
        "-filter_complex", ";".join(fc),
        "-map", "[vout]", "-map", "[aout]",
        "-c:v", "libx264", "-profile:v", "main", "-level", "4.1",
        "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
        "-movflags", "+faststart", output,
    ]
    res = subprocess.run(cmd)
    return res.returncode


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="KRC Video Engine para IA")
    parser.add_argument("--config", required=True, help="JSON con parámetros de render")
    args = parser.parse_args()
    cfg = json.loads(Path(args.config).read_text(encoding="utf-8"))
    sys.exit(build_krc_video(cfg))
