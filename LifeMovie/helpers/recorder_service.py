"""Life Movie capture helper: JSON-lines control over stdin/stdout."""
from __future__ import annotations

import datetime as dt
import http.client
import json
import os
import queue
import re
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

CAMERA_DEFAULT = "Integrated Camera"
MIC_DEFAULT = "Varios micrófonos (Realtek(R) Audio)"


def emit(kind: str, **data: object) -> None:
    print(json.dumps({"event": kind, **data}, ensure_ascii=False), flush=True)




def resolve_ffprobe(ffmpeg_path: str = "") -> str:
    """Devuelve una ruta a ffprobe.exe si existe; si no, cadena vacía (se usa fallback con ffmpeg -i)."""
    candidates = []
    if ffmpeg_path:
        base = Path(ffmpeg_path)
        candidates.append(base.with_name("ffprobe.exe"))
        candidates.append(base.parent.parent / "ffprobe.exe")
    application_root = Path(sys.executable).resolve().parent if getattr(sys, "frozen", False) else Path(__file__).resolve().parents[1]
    candidates.append(application_root / "ffprobe.exe")
    for candidate in candidates:
        try:
            if candidate and candidate.is_file():
                return str(candidate.resolve())
        except OSError:
            continue
    path_candidate = shutil.which("ffprobe")
    if path_candidate and Path(path_candidate).is_file():
        return str(Path(path_candidate).resolve())
    return ""


def quote_concat(path: Path) -> str:
    return str(path.resolve()).replace("\\", "/").replace("'", "\\'")



def _safe_int(value, default: int) -> int:
    """Convierte a int tolerando None, cadenas vacías o valores inválidos."""
    try:
        if value is None or value == "":
            return default
        return int(value)
    except (TypeError, ValueError):
        return default

def resolve_ffmpeg(configured: str = "") -> str:
    application_root = Path(sys.executable).resolve().parent if getattr(sys, "frozen", False) else Path(__file__).resolve().parents[1]
    candidates = [configured, str(application_root / "ffmpeg.exe")]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return str(Path(candidate).resolve())
    path_candidate = shutil.which("ffmpeg")
    if path_candidate and Path(path_candidate).is_file():
        return str(Path(path_candidate).resolve())
    # The Python environment used by RecorderClient already includes
    # imageio-ffmpeg on some installations, even when FFmpeg is not on PATH.
    try:
        import imageio_ffmpeg
        bundled = imageio_ffmpeg.get_ffmpeg_exe()
        if bundled and Path(bundled).is_file():
            return str(Path(bundled).resolve())
    except Exception:
        pass
    return ""


XFADE_MAP = {
    "crossfade": "fade",
    "fade_black": "fadeblack",
    "fade_white": "fadewhite",
    "wipe_left": "wipeleft",
    "wipe_right": "wiperight",
    "zoom_in": "zoomin",
    "slide_left": "slideleft",
}


class Recorder:
    def __init__(self) -> None:
        self.commands: queue.Queue[dict] = queue.Queue()
        self.events: queue.Queue[tuple] = queue.Queue()
        self.settings: dict = {}
        self.state = "idle"
        self.proc: subprocess.Popen | None = None
        self.preview_proc: subprocess.Popen | None = None
        self.preview_thread: threading.Thread | None = None
        self.preview_stderr_thread: threading.Thread | None = None
        self.preview_errors: list[str] = []
        self.proc_kind = ""
        self.proc_token = 0
        self.stop_reason = ""
        self.segments: list[Path] = []
        self.encoder_checked = False
        self.encoder = "libx264"
        self.temp_dir: Path | None = None
        self.output_path: Path | None = None
        self.last_error = ""
        self.active_elapsed = 0.0
        self.quit_after_finish = False
        self.stderr_lines: list[str] = []
        self.edit_active = False
        self.social_active = False
        self.social_copy_active = False
        self.publish_active = False
        self.render_active = False
        self._tcp_clients: list[socket.socket] = []
        self._tcp_lock = threading.Lock()
        self._start_preview_tcp_server()

    def shutdown(self) -> None:
        """Cierra TODOS los procesos que este servicio creó (grabación y preview).
        Evita dejar la cámara capturada al cerrar la aplicación."""
        self._stop_preview()
        proc = self.proc
        self.proc = None
        if proc is not None and proc.poll() is None:
            try:
                if proc.stdin is not None:
                    proc.stdin.write(b"q\n")
                    proc.stdin.flush()
            except Exception:
                pass
            try:
                proc.wait(timeout=3)
            except Exception:
                try:
                    proc.terminate()
                    proc.wait(timeout=2)
                except Exception:
                    try:
                        proc.kill()
                        proc.wait(timeout=2)
                    except Exception:
                        pass
        for client in list(self._tcp_clients):
            try:
                client.close()
            except Exception:
                pass
        self._tcp_clients.clear()
        self.state = "idle"

    def _start_preview_tcp_server(self) -> None:
        def _accept_loop() -> None:
            srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            try:
                srv.bind(("127.0.0.1", 45777))
                srv.listen(4)
            except OSError:
                return
            while True:
                try:
                    conn, _ = srv.accept()
                    conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                    conn.settimeout(0.05)
                    with self._tcp_lock:
                        self._tcp_clients.append(conn)
                except OSError:
                    break
        threading.Thread(target=_accept_loop, daemon=True).start()

    def _broadcast_preview_frame(self, frame: bytes) -> bool:
        with self._tcp_lock:
            if not self._tcp_clients:
                return False
            packet = struct.pack(">I", len(frame)) + frame
            dead: list[socket.socket] = []
            sent_any = False
            for conn in self._tcp_clients:
                try:
                    conn.sendall(packet)
                    sent_any = True
                except OSError:
                    dead.append(conn)
            for conn in dead:
                self._tcp_clients.remove(conn)
                try:
                    conn.close()
                except OSError:
                    pass
            return sent_any
        self.temp_dir: Path | None = None
        self.output_path: Path | None = None
        self.active_elapsed = 0.0
        self.segment_started = 0.0
        self.last_progress = 0.0
        self.last_error = ""
        self.stderr_lines: list[str] = []
        self.quit_after_finish = False
        self.encoder = ""
        self.encoder_checked = False
        self.edit_active = False
        self.social_copy_active = False
        self.publish_active = False

    def run(self) -> None:
        threading.Thread(target=self._read_commands, daemon=True).start()
        emit("ready", state=self.state, message="Life Movie listo")
        alive = True
        while alive:
            try:
                command = self.commands.get(timeout=0.08)
                alive = self._command(command)
            except queue.Empty:
                pass
            while True:
                try:
                    event = self.events.get_nowait()
                except queue.Empty:
                    break
                self._event(event)
            if self.state == "recording" and self.proc is not None:
                now = time.monotonic()
                if now - self.last_progress >= 0.5:
                    self.last_progress = now
                    emit("progress", seconds=self.active_elapsed + now - self.segment_started)
        self._close_streams()

    def _read_commands(self) -> None:
        for line in sys.stdin:
            try:
                value = json.loads(line)
                if isinstance(value, dict):
                    self.commands.put(value)
            except Exception as exc:
                self.events.put(("error", f"Comando inválido: {exc}"))
        self.commands.put({"command": "shutdown"})

    def _command(self, item: dict) -> bool:
        name = item.get("command")
        if name == "start" and self.state in ("idle", "done", "error"):
            self._start_session(item.get("settings") or {})
        elif name == "preview_start" and self.state in ("idle", "done", "error"):
            self._start_preview(item.get("settings") or {})
        elif name == "preview_stop":
            self._stop_preview()
        elif name == "list_devices":
            self._list_devices(item.get("settings") or {})
        elif name == "edit_video":
            self._edit_video(item.get("settings") or {})
        elif name == "generate_social_copies":
            if self.social_copy_active:
                emit("social_copy_finished", success=False, message="Ya hay una solicitud a n8n en curso.")
            else:
                self.social_copy_active = True
                threading.Thread(target=self._generate_social_copies, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "publish_facebook":
            if self.publish_active:
                emit("publish_finished", success=False, message="Ya hay una publicación en curso.", video_id="")
            else:
                self.publish_active = True
                threading.Thread(target=self._publish_facebook, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "render_timeline":
            if self.render_active:
                emit("timeline_render_finished", success=False, message="Ya hay un render en curso.", output="")
            else:
                self.render_active = True
                threading.Thread(target=self._render_timeline, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "timeline_preview":
            threading.Thread(target=self._make_timeline_preview, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "timeline_proxy":
            threading.Thread(target=self._make_timeline_proxy, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "timeline_media_info":
            threading.Thread(target=self._timeline_media_info, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "pause" and self.state == "recording":
            self._request_segment_end("pause")
        elif name == "resume" and self.state == "paused":
            self._start_segment()
        elif name == "stop" and self.state in ("recording", "paused"):
            if self.state == "recording":
                self._request_segment_end("stop")
            else:
                self._finalize()
        elif name == "open" and self.state == "done" and self.output_path and self.output_path.exists():
            try:
                os.startfile(str(self.output_path))
                emit("opened", path=str(self.output_path))
            except Exception as exc:
                emit("error", message=f"No se pudo abrir el video: {exc}")
        elif name == "delete" and self.state == "done" and self.output_path and self.output_path.exists():
            try:
                deleted_path = self.output_path
                deleted_path.unlink()
                self.output_path = None
                self.state = "idle"
                emit("state", state=self.state, message=f"Grabación eliminada: {deleted_path}")
            except OSError as exc:
                emit("error", message=f"No se pudo eliminar la grabación: {exc}")
        elif name == "publish_late":
            threading.Thread(target=self._publish_late, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "compress_for_social":
            threading.Thread(target=self._compress_for_social, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "remove_background":
            threading.Thread(target=self._remove_background, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "enhance_quality":
            threading.Thread(target=self._enhance_quality, args=(item.get("settings") or {},), daemon=True).start()
        elif name == "shutdown":
            self.quit_after_finish = True
            self._stop_preview()
            if self.state == "recording":
                self._request_segment_end("stop")
            elif self.state == "paused":
                self._finalize()
            elif self.state in ("idle", "done", "error"):
                return False
        return True

    def _start_session(self, settings: dict) -> None:
        self._stop_preview()
        # Windows tarda un instante en liberar el dispositivo de cámara tras cerrar la vista previa.
        time.sleep(0.4)
        self.settings = settings
        ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
        out_dir = Path(str(settings.get("output_dir") or (Path.home() / "Videos" / "Life Movie")))
        try:
            if not Path(ffmpeg).is_file():
                raise FileNotFoundError(f"No encuentro FFmpeg: {ffmpeg}")
            out_dir.mkdir(parents=True, exist_ok=True)
            self.encoder = self._choose_encoder(ffmpeg)
            stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
            self.output_path = self._unique_path(out_dir, f"KRC_{stamp}", ".mp4")
            self.temp_dir = out_dir / f".krcstudio_{stamp}_{uuid.uuid4().hex[:6]}"
            self.temp_dir.mkdir(parents=True, exist_ok=False)
            self.segments = []
            self.active_elapsed = 0.0
            self.last_error = ""
            self.stderr_lines = []
            self._start_segment()
        except Exception as exc:
            self.state = "error"
            self.last_error = str(exc)
            msg = self._failure_message(self.last_error)
            emit("error", message=msg)
            emit("state", state=self.state, message=self.last_error)

    def _choose_encoder(self, ffmpeg: str) -> str:
        self.encoder_checked = True
        self.encoder = "libx264"
        return self.encoder
        self.encoder_checked = True
        if preferred != "h264_qsv":
            self.encoder = "libx264"
            return self.encoder
        test = [ffmpeg, "-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i",
                "testsrc2=size=320x180:rate=10", "-frames:v", "1", "-an", "-c:v", "h264_qsv", "-f", "null", "-"]
        try:
            result = subprocess.run(test, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                    stderr=subprocess.PIPE, text=True, timeout=3, check=False)
            if result.returncode == 0:
                self.encoder = "h264_qsv"
                return self.encoder
        except Exception:
            pass
        self.encoder = "libx264"
        emit("notice", message="QSV no pasó la comprobación; se usará x264 por software.")
        return self.encoder

    def _start_segment(self) -> None:
        assert self.temp_dir is not None
        index = len(self.segments) + 1
        target = self.temp_dir / f"segment_{index:04d}.mp4"
        args = self._capture_args(target)
        try:
            preview_path = str(self.settings.get("preview_path") or "") if self.settings.get("camera_enabled") else ""
            if preview_path:
                Path(preview_path).parent.mkdir(parents=True, exist_ok=True)
            self.proc = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                         stderr=subprocess.PIPE, text=False,
                                         bufsize=0, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        except Exception as exc:
            self.state = "error"
            self.last_error = f"No pude iniciar FFmpeg: {exc}"
            emit("error", message=self.last_error)
            emit("state", state=self.state, message=self.last_error)
            return
        self.proc_kind = "capture"
        self.proc_token += 1
        token = self.proc_token
        self.segment_started = time.monotonic()
        self.last_progress = 0.0
        self.last_error = ""
        self.stderr_lines = []
        self.state = "recording"
        emit("state", state=self.state, message=f"Grabando ({self.encoder})")
        preview_file = Path(preview_path) if preview_path else None
        out_reader = threading.Thread(target=self._read_preview_frames, args=(self.proc, preview_file), daemon=True)
        err_reader = threading.Thread(target=self._read_stderr, args=(self.proc, token), daemon=True)
        out_reader.start()
        err_reader.start()
        threading.Thread(target=self._watch_process, args=(self.proc, token, "capture", [out_reader, err_reader]), daemon=True).start()

    def _capture_args(self, target: Path) -> list[str]:
        ffmpeg = resolve_ffmpeg(str(self.settings.get("ffmpeg_path") or ""))
        width = _safe_int(self.settings.get("width"), 1280)
        height = _safe_int(self.settings.get("height"), 720)
        fps = _safe_int(self.settings.get("fps"), 30)
        test_mode = bool(self.settings.get("test_mode", False))
        record_compressed = bool(self.settings.get("record_compressed", False))

        capture_mode = str(self.settings.get("capture_mode", "screen_camera"))
        screen_on = bool(self.settings.get("screen_enabled", True)) and capture_mode != "camera" and not test_mode
        camera_on = bool(self.settings.get("camera_enabled", True)) and capture_mode != "screen" and not test_mode
        mic_on = bool(self.settings.get("microphone_enabled", True)) and not test_mode
        args = [ffmpeg, "-hide_banner", "-nostats", "-loglevel", "warning", "-progress", "pipe:2", "-y"]
        screen_index = -1
        camera_index = -1
        mic_index = -1
        music_index = -1
        image_index = -1
        if test_mode:
            args += ["-re", "-f", "lavfi", "-i", f"testsrc2=size={width}x{height}:rate={fps}"]
            screen_index = 0
            if bool(self.settings.get("test_audio", True)):
                args += ["-re", "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=48000"]
                mic_index = 1
        else:
            # Do not pass thread_queue_size here: the bundled FFmpeg 9.1
            # documents it as an output muxing option, not an input option.
            if screen_on:
                screen_index = screen_index + 1 if screen_index >= 0 else 0
                args += ["-rtbufsize", "200M", "-f", "gdigrab", "-framerate", str(fps), "-draw_mouse", "1", "-i", "desktop"]
            if camera_on:
                cam = str(self.settings.get("camera_name") or CAMERA_DEFAULT)
                camera_index = (screen_index + 1) if screen_index >= 0 else 0
                # Mismo formato verificado que la vista previa: sin esto, dshow
                # negocia MJPEG inválido y FFmpeg muere con error -22.
                camera_mode = str(self.settings.get("camera_mode") or "default")
                camera_width = _safe_int(self.settings.get("camera_width"), 1920)
                camera_height = _safe_int(self.settings.get("camera_height"), 1080)
                camera_fps = _safe_int(self.settings.get("camera_fps"), fps)
                args += ["-rtbufsize", "200M", "-f", "dshow"]
                if camera_mode in ("mjpeg", "yuyv422", "nv12"):
                    args += ["-video_size", f"{camera_width}x{camera_height}"]
                if camera_mode == "mjpeg":
                    args += ["-vcodec", "mjpeg"]
                elif camera_mode == "yuyv422":
                    args += ["-pixel_format", "yuyv422"]
                elif camera_mode == "nv12":
                    args += ["-pixel_format", "nv12"]
                args += ["-framerate", str(camera_fps)]
                args += ["-i", f"video={cam}"]
            if mic_on:
                mic = str(self.settings.get("microphone_name") or MIC_DEFAULT)
                mic_index = (camera_index + 1) if camera_index >= 0 else (screen_index + 1 if screen_index >= 0 else 0)
                args += ["-rtbufsize", "2M", "-f", "dshow", "-i", f"audio={mic}"]
            music_file = Path(str(self.settings.get("music_file") or ""))
            if music_file.is_file():
                music_index = (mic_index + 1) if mic_index >= 0 else (camera_index + 1 if camera_index >= 0 else screen_index + 1)
                args += ["-stream_loop", "-1", "-i", str(music_file)]
            overlay_file = Path(str(self.settings.get("media_file") or ""))
            if overlay_file.is_file():
                image_index = max(screen_index, camera_index, mic_index, music_index) + 1
                extension = overlay_file.suffix.lower()
                if extension in {".mp4", ".mov", ".mkv", ".avi", ".webm"}:
                    args += ["-stream_loop", "-1", "-i", str(overlay_file)]
                else:
                    args += ["-loop", "1", "-framerate", str(fps), "-i", str(overlay_file)]

        if screen_index < 0 and camera_index < 0:
            raise ValueError("Activa Pantalla o Cámara para grabar video.")

        if test_mode:
            base_index = screen_index
            video_source = "screen"
        elif screen_on and camera_on:
            video_source = "composite"
        elif camera_on:
            base_index = camera_index
            video_source = "camera"
        else:
            base_index = screen_index
            video_source = "screen"

        graph_parts: list[str] = []
        if video_source == "camera" and bool(self.settings.get("camera_cover", False)):
            graph_parts.append(
                f"[{base_index}:v]scale={width}:{height}:force_original_aspect_ratio=increase,"
                f"crop={width}:{height},setsar=1[base]"
            )
        elif video_source in ("screen", "camera"):
            graph_parts.append(
                f"[{base_index}:v]scale={width}:{height}:force_original_aspect_ratio=decrease,"
                f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2,setsar=1[base]"
            )
        else:
            rect = self.settings.get("camera_rect") or {}
            x = max(0, min(width - 64, round(float(rect.get("x", 0.72)) * width)))
            y = max(0, min(height - 64, round(float(rect.get("y", 0.04)) * height)))
            camera_w = max(64, min(width, round(float(rect.get("w", 0.24)) * width)))
            camera_h = max(64, min(height, round(float(rect.get("h", 0.24)) * height)))
            x = min(x, width - camera_w)
            y = min(y, height - camera_h)
            graph_parts.extend([
                f"[{screen_index}:v]scale={width}:{height}:force_original_aspect_ratio=decrease,"
                f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2[base]",
                f"[{camera_index}:v]scale={camera_w}:{camera_h}:force_original_aspect_ratio=decrease,"
                f"pad={camera_w}:{camera_h}:(ow-iw)/2:(oh-ih)/2[cam]",
                f"[base][cam]overlay={x}:{y}:eof_action=pass:format=auto,format=yuv420p[vout]",
            ])
        if video_source in ("screen", "camera"):
            graph_parts.append("[base]format=yuv420p[vout]")

        video_label = "[vout]"
        if image_index >= 0:
            rect = self.settings.get("media_rect") or {}
            image_w = max(32, min(width, round(float(rect.get("w", 0.24)) * width)))
            image_h = max(32, min(height, round(float(rect.get("h", 0.24)) * height)))
            image_x = max(0, min(width - image_w, round(float(rect.get("x", 0.38)) * width)))
            image_y = max(0, min(height - image_h, round(float(rect.get("y", 0.34)) * height)))
            graph_parts.extend([
                f"[{image_index}:v]scale={image_w}:{image_h}:force_original_aspect_ratio=decrease,"
                f"format=rgba[overlay_image]",
                f"[vout][overlay_image]overlay={image_x}:{image_y}:format=auto[vwithimage]",
            ])
            video_label = "[vwithimage]"

        audio_map = ""
        audio_filter = ""
        if mic_index >= 0 and music_index >= 0:
            mic_gain = max(0.0, min(2.0, float(self.settings.get("microphone_gain", 2.0))))
            music_gain = max(0.0, min(1.0, float(self.settings.get("music_gain", 0.22))))
            graph_parts.extend([
                f"[{mic_index}:a]volume={mic_gain:.3f}[mic_audio]",
                f"[{music_index}:a]volume={music_gain:.3f}[music_audio]",
                "[mic_audio][music_audio]amix=inputs=2:duration=longest:dropout_transition=2[mixed_audio]",
            ])
            audio_map = "[mixed_audio]"
        elif mic_index >= 0:
            audio_map = f"{mic_index}:a:0"
            mic_gain = max(0.0, min(2.0, float(self.settings.get("microphone_gain", 2.0))))
            # Voz clara y al instante: resample + compresión + EQ (presencia 4kHz) + limitador + ganancia
            audio_filter = (
                "aresample=48000,"
                "acompressor=threshold=-18dB:ratio=3:attack=5:release=50,"
                "equalizer=f=200:width_type=q:width=1.0:g=-3,"
                "equalizer=f=4000:width_type=q:width=1.4:g=3,"
                "highpass=f=80,"
                "alimiter=limit=0.97,"
                "aformat=channel_layouts=stereo,"  # layout explícito: evita PCM 'guess channel layout'
                f"volume={mic_gain:.3f}"
            )
        elif music_index >= 0:
            audio_map = f"{music_index}:a:0"
            music_gain = max(0.0, min(1.0, float(self.settings.get("music_gain", 0.22))))
            audio_filter = f"volume={music_gain:.3f}"

        preview_enabled = camera_on and bool(self.settings.get("preview_path"))
        if preview_enabled:
            preview_width = _safe_int(self.settings.get("preview_width"), 960)
            preview_height = _safe_int(self.settings.get("preview_height"), 540)
            graph_parts.extend([
                f"{video_label}split=2[recordraw][previewraw]",
                "[recordraw]format=yuv420p[recordv]",
                f"[previewraw]scale={preview_width}:{preview_height}:force_original_aspect_ratio=increase,"
                f"crop={preview_width}:{preview_height},fps={_safe_int(self.settings.get('preview_fps'), 30)}[previewv]",
            ])
            args += ["-filter_complex", ";".join(graph_parts), "-map", "[recordv]"]
        else:
            args += ["-filter_complex", ";".join(graph_parts), "-map", video_label]

        if audio_map:
            args += ["-map", audio_map]
        args += ["-r", str(fps), "-c:v", self.encoder]
        if self.encoder == "h264_qsv":
            args += ["-preset", "faster", "-b:v", str(self.settings.get("video_bitrate", "6M"))]
        else:
            args += ["-preset", ("veryfast" if record_compressed else "ultrafast"), "-tune", "zerolatency",
                      "-crf", str(self.settings.get("crf", (18 if record_compressed else 23)))]
            if record_compressed:
                # comprimido pero MÁXIMA calidad HD, no pixelado; no come medio disco
                args += ["-maxrate", str(self.settings.get("video_maxrate", "12000k")), "-bufsize", "24000k",
                          "-profile:v", "high", "-level", "4.1"]
        if audio_map:
            if audio_filter:
                args += ["-af", audio_filter]
            args += ["-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2"]
        # Sincronía audio/vídeo real para voz al instante:
        args += [
            "-fflags", "+genpts",
            "-fps_mode", "cfr",
            "-async", "1",
            "-max_interleave_delta", "0",
            "-shortest",
            "-movflags", "+faststart", str(target),
        ]
        if preview_enabled:
            args += ["-map", "[previewv]", "-an", "-c:v", "mjpeg", "-q:v", "3", "-f", "image2pipe", "pipe:1"]
        return args

    def _start_preview(self, settings: dict) -> None:
        if not bool(settings.get("camera_enabled", False)):
            self._stop_preview()
            return
        self._stop_preview()
        ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
        if not ffmpeg:
            emit("notice", message="No encuentro FFmpeg. Instálalo o configura su ruta para abrir la cámara.")
            return
        preview_path = str(settings.get("preview_path") or "")
        if not preview_path:
            emit("notice", message="No se configuró la ruta de vista previa de cámara.")
            return
        try:
            self.preview_errors = []
            self.settings = settings
            preview_file = Path(preview_path)
            preview_file.parent.mkdir(parents=True, exist_ok=True)
            preview_file.unlink(missing_ok=True)
            preview_width = _safe_int(settings.get("preview_width"), 960)
            preview_height = _safe_int(settings.get("preview_height"), 540)
            camera_mode = str(settings.get("camera_mode") or "default")
            camera_width = _safe_int(settings.get("camera_width"), 1920)
            camera_height = _safe_int(settings.get("camera_height"), 1080)
            preview_fps = _safe_int(settings.get("preview_fps"), 30)
            args = [ffmpeg, "-hide_banner", "-loglevel", "error", "-rtbufsize", "200M", "-f", "dshow"]
            # Forzar la resolución nativa de la cámara (nv12 = 1920x1080@30 en hardware Realtek).
            if camera_mode in ("mjpeg", "yuyv422", "nv12"):
                args += ["-video_size", f"{camera_width}x{camera_height}"]
            if camera_mode == "mjpeg":
                args += ["-vcodec", "mjpeg"]
            elif camera_mode == "yuyv422":
                args += ["-pixel_format", "yuyv422"]
            elif camera_mode == "nv12":
                args += ["-pixel_format", "nv12"]
            args += ["-framerate", str(preview_fps)]
            args += ["-i",
                    f"video={settings.get('camera_name') or CAMERA_DEFAULT}", "-vf",
                    f"fps={preview_fps},scale={preview_width}:{preview_height}:force_original_aspect_ratio=increase,"
                    f"crop={preview_width}:{preview_height}", "-an", "-c:v", "mjpeg",
                    "-q:v", "3", "-f", "image2pipe", "pipe:1"]
            self.preview_proc = subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                                 stderr=subprocess.PIPE,
                                                 creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            self.preview_thread = threading.Thread(target=self._read_preview_frames, args=(self.preview_proc, preview_file), daemon=True)
            self.preview_thread.start()
            self.preview_stderr_thread = threading.Thread(target=self._read_preview_stderr, args=(self.preview_proc,), daemon=True)
            self.preview_stderr_thread.start()
            threading.Thread(target=self._watch_preview_process, args=(self.preview_proc, preview_file), daemon=True).start()
            emit("notice", message=f"Abriendo cámara {settings.get('camera_name') or CAMERA_DEFAULT}…")
        except Exception as exc:
            self.preview_proc = None
            emit("notice", message=f"No se pudo iniciar la vista previa de cámara: {exc}")

    def _stop_preview(self) -> None:
        proc = self.preview_proc
        self.preview_proc = None
        if proc is not None and proc.poll() is None:
            try:
                proc.terminate()
                proc.wait(timeout=2)
            except Exception:
                try:
                    proc.kill()
                    proc.wait(timeout=2)
                except Exception:
                    pass
        reader = self.preview_thread
        self.preview_thread = None
        if reader is not None and reader is not threading.current_thread():
            reader.join(timeout=2)
        error_reader = self.preview_stderr_thread
        self.preview_stderr_thread = None
        if error_reader is not None and error_reader is not threading.current_thread():
            error_reader.join(timeout=2)

    def _watch_preview_process(self, proc: subprocess.Popen, preview_file: Path) -> None:
        deadline = time.monotonic() + 8.0
        while proc.poll() is None and (not preview_file.exists() or preview_file.stat().st_size < 128) and time.monotonic() < deadline:
            time.sleep(0.25)
        if self.preview_proc is proc and not self._preview_file_is_ready(preview_file):
            details = "\n".join(self.preview_errors[-8:])
            reason = details[-600:] if details else "FFmpeg no reportó el motivo."
            emit("notice", message=f"No llegan cuadros de {self.settings.get('camera_name') or CAMERA_DEFAULT}. Puede estar ocupada o sin permisos. {reason}")
        code = proc.wait()
        details = "\n".join(self.preview_errors[-8:])
        if code != 0 and self.preview_proc is proc:
            detail = details[-500:] if details else f"código {code}"
            emit("notice", message=f"La cámara no entregó video. Revisa la cámara seleccionada y que otra app no la esté usando. {detail}")

    @staticmethod
    def _preview_file_is_ready(preview_file: Path) -> bool:
        try:
            if preview_file.stat().st_size < 128:
                return False
            with preview_file.open("rb") as image:
                return image.read(2) == b"\xff\xd8"
        except OSError:
            return False

    def _read_preview_stderr(self, proc: subprocess.Popen) -> None:
        """Drain stderr continuously so FFmpeg cannot block and keep its last diagnostic."""
        if proc.stderr is None:
            return
        try:
            for raw_line in proc.stderr:
                line = raw_line.decode("utf-8", errors="replace").strip()
                if line:
                    self.preview_errors.append(line)
                    self.preview_errors = self.preview_errors[-16:]
        except (OSError, ValueError):
            pass

    def _read_preview_frames(self, proc: subprocess.Popen, preview_file: Path | None) -> None:
        """Publish only complete MJPEG frames so Godot never reads a partial image."""
        if proc.stdout is None:
            return
        buffer = bytearray()
        temp_file = preview_file.with_name(preview_file.name + ".partial") if preview_file else None
        read_chunk = getattr(proc.stdout, "read1", proc.stdout.read)
        try:
            while True:
                chunk = read_chunk(65536)
                if not chunk:
                    break
                buffer.extend(chunk)
                while True:
                    start = buffer.find(b"\xff\xd8")
                    if start < 0:
                        if len(buffer) > 1:
                            del buffer[:-1]
                        break
                    end = buffer.find(b"\xff\xd9", start + 2)
                    if end < 0:
                        if start > 0:
                            del buffer[:start]
                        break
                    frame = bytes(buffer[start:end + 2])
                    del buffer[:end + 2]
                    if self._broadcast_preview_frame(frame):
                        continue
                    if temp_file is not None and preview_file is not None:
                        try:
                            temp_file.write_bytes(frame)
                            os.replace(temp_file, preview_file)
                        except OSError:
                            try:
                                temp_file.unlink(missing_ok=True)
                            except OSError:
                                pass
        except (OSError, ValueError):
            if temp_file is not None:
                try:
                    temp_file.unlink(missing_ok=True)
                except OSError:
                    pass

    def _list_devices(self, settings: dict) -> None:
        ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
        if not ffmpeg:
            message = "No encuentro FFmpeg. No está en la ruta configurada, PATH ni en el paquete imageio-ffmpeg de Python."
            if settings.get("diagnostics"):
                message += f"\nRegistro: {self._write_camera_diagnostics(message)}"
            emit("notice", message=message)
            emit("devices", cameras=[], microphones=[])
            return
        command = [ffmpeg, "-hide_banner", "-list_devices", "true", "-f", "dshow", "-i", "dummy"]
        try:
            result = subprocess.run(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                    stderr=subprocess.PIPE, text=True, encoding="utf-8", errors="replace",
                                    timeout=10, check=False,
                                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            output = result.stdout + "\n" + result.stderr
            cameras: list[str] = []
            microphones: list[str] = []
            section = ""
            for line in output.splitlines():
                if "DirectShow video devices" in line or "DirectShow video device" in line:
                    section = "video"
                    continue
                if "DirectShow audio devices" in line or "DirectShow audio device" in line:
                    section = "audio"
                    continue
                if "Alternative name" in line:
                    continue
                match = re.search(r'"([^\"]+)"(?:\s+\((none|video|audio)\))?', line, re.IGNORECASE)
                if not match:
                    continue
                name = match.group(1).strip()
                device_type = (match.group(2) or "").lower()
                if section == "video" or (not section and device_type in ("none", "video")):
                    target = cameras
                elif section == "audio" or (not section and device_type == "audio"):
                    target = microphones
                else:
                    continue
                if name and name not in target:
                    target.append(name)
            if settings.get("diagnostics"):
                version = subprocess.run([ffmpeg, "-hide_banner", "-version"], stdin=subprocess.DEVNULL,
                                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                         encoding="utf-8", errors="replace", timeout=5, check=False,
                                         creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
                report = (
                    f"FFmpeg: {ffmpeg}\n"
                    f"Versión:\n{version.stdout.strip()}\n\n"
                    f"Comando de detección: {' '.join(command)}\n"
                    f"Código de salida: {result.returncode}\n"
                    f"Cámaras: {cameras}\nMicrófonos: {microphones}\n\n"
                    f"Salida completa:\n{output.strip()}\n"
                )
                log_path = self._write_camera_diagnostics(report)
                emit("notice", message=f"Diagnóstico listo: {len(cameras)} cámaras y {len(microphones)} micrófonos. Registro: {log_path}")
            emit("devices", cameras=cameras, microphones=microphones)
        except Exception as exc:
            message = f"No se pudieron consultar los dispositivos con {ffmpeg}: {type(exc).__name__}: {exc}"
            if settings.get("diagnostics"):
                log_path = self._write_camera_diagnostics(message)
                message += f"\nRegistro: {log_path}"
            emit("notice", message=message)
            emit("devices", cameras=[], microphones=[])

    @staticmethod
    def _write_camera_diagnostics(report: str) -> str:
        log_path = Path.home() / "Documents" / "Codex" / "camera_diagnostics.txt"
        try:
            log_path.parent.mkdir(parents=True, exist_ok=True)
            log_path.write_text(report, encoding="utf-8")
            return str(log_path)
        except OSError as exc:
            return f"No pude guardar el registro ({exc})"

    # ------------------------------------------------------------------
    # Publicación social real (Facebook Page Video vía Graph API chunked)
    # ------------------------------------------------------------------
    FB_GRAPH_HOST = "graph.facebook.com"
    FB_GRAPH_VERSION = "v19.0"
    FB_CHUNK_SIZE = 8 * 1024 * 1024  # 8 MiB por chunk

    def _publish_facebook(self, settings: dict) -> None:
        try:
            source = Path(str(settings.get("source") or settings.get("video_path") or ""))
            page_id = str(settings.get("page_id") or "").strip()
            access_token = str(settings.get("access_token") or settings.get("page_access_token") or "").strip()
            title = str(settings.get("title") or "")
            description = str(settings.get("description") or "")
            # Campos extra de Facebook que pasamos si vienen
            extra = {}
            for key in ("place", "privacy", "published", "scheduled_publish_time",
                        "unpublished_content_type", "embeddable", "no_story",
                        "content_category", "content_tags", "custom_labels",
                        "feed_targeting", "targeting", "backdated_time",
                        "direct_share_status", "sponsor_id", "multilingual",
                        "spherical", "projection", "original_projection_type"):
                value = settings.get(key)
                if value is None or value == "":
                    continue
                if isinstance(value, (dict, list)):
                    extra[key] = json.dumps(value, ensure_ascii=False)
                else:
                    extra[key] = str(value)
            resolution = str(settings.get("resolution") or "")
            mood = str(settings.get("mood") or settings.get("state_of_mind") or "")

            emit("publish_progress", fraction=0.0, phase="validate", message="Validando video y credenciales de Facebook…")
            if not source.is_file():
                raise FileNotFoundError(f"El video no existe: {source}")
            if source.stat().st_size < 16:
                raise ValueError("El video está vacío o es demasiado pequeño.")
            if not page_id:
                raise ValueError("Falta el Page ID de Facebook.")
            if not access_token:
                raise ValueError("Falta el Page Access Token de Facebook (pages_manage_posts).")
            if source.suffix.lower() not in {".mp4", ".mov", ".mkv", ".avi", ".webm", ".m4v", ".mpg", ".mpeg"}:
                raise ValueError("Facebook necesita un vídeo MP4 (o MOV/MKV). Exporta el video primero.")

            total = source.stat().st_size
            graph_host = str(settings.get("graph_host") or self.FB_GRAPH_HOST).strip()
            local = graph_host.startswith("127.0.0.1") or graph_host.startswith("localhost")
            scheme = "http" if local else "https"
            base = f"{scheme}://{graph_host}/{self.FB_GRAPH_VERSION}"
            videos_url = f"{base}/{page_id}/videos"

            emit("publish_progress", fraction=0.02, phase="prepare",
                 message=f"Video listo: {source.name} · {total / (1024*1024):.1f} MB" +
                         (f" · resolución {resolution}" if resolution else ""))

            # --- Fase 1: start (abre sesión de subida chunked) ---
            emit("publish_progress", fraction=0.04, phase="start", message="Abriendo sesión de subida en Facebook…")
            start = self._http_form("POST", videos_url, {
                "upload_phase": "start",
                "file_size": str(total),
                "access_token": access_token,
            })
            upload_session_id = str(start.get("upload_session_id") or start.get("id") or "")
            video_id = str(start.get("video_id") or "")
            if not upload_session_id:
                raise RuntimeError("Facebook no devolvió upload_session_id: " + json.dumps(start)[:400])

            # --- Fase 2: transfer (chunks con multipart video_file_chunk) ---
            offset = 0
            with source.open("rb") as handle:
                while offset < total:
                    chunk = handle.read(self.FB_CHUNK_SIZE)
                    if not chunk:
                        break
                    fields = {
                        "upload_phase": "transfer",
                        "upload_session_id": upload_session_id,
                        "start_offset": str(offset),
                        "access_token": access_token,
                    }
                    resp = self._http_multipart_chunk(videos_url, fields, "video_file_chunk", chunk, source.name)
                    offset += len(chunk)
                    # Facebook puede indicar nuevos offsets para reanudar
                    next_offset = resp.get("start_offset") if isinstance(resp, dict) else None
                    if next_offset is not None:
                        try:
                            requested = int(str(next_offset))
                            if requested >= offset:
                                offset = requested
                                handle.seek(offset)
                        except (ValueError, TypeError):
                            pass
                    fraction = 0.05 + 0.88 * (offset / total if total else 1.0)
                    emit("publish_progress", fraction=min(0.93, fraction), phase="upload",
                         message=f"Subiendo… {offset / (1024*1024):.1f} / {total / (1024*1024):.1f} MB",
                         bytes_done=offset, bytes_total=total)

            # --- Fase 3: finish (publica con metadatos) ---
            emit("publish_progress", fraction=0.95, phase="finish", message="Publicando en Facebook…")
            finish_fields = {
                "upload_phase": "finish",
                "upload_session_id": upload_session_id,
                "title": title,
                "description": description,
                "access_token": access_token,
            }
            # Adjuntar mood/ubicación en la descripción si Facebook no tiene campo API,
            # pero también pasar 'place' si viene explícito.
            finish_fields.update(extra)
            finished = self._http_form("POST", videos_url, finish_fields)
            video_id = str(finished.get("id") or video_id or upload_session_id)
            emit("publish_progress", fraction=1.0, phase="done", message="Publicado en Facebook.")
            emit("publish_finished", success=True, video_id=video_id, message="Video publicado en Facebook.",
                 upload_session_id=upload_session_id, resolution=resolution, mood=mood,
                 url=(f"https://www.facebook.com/{page_id}/videos/{video_id}" if video_id else ""))
        except Exception as exc:
            emit("publish_finished", success=False, message=str(exc), video_id="")
        finally:
            self.publish_active = False

    def _http_form(self, method: str, url: str, fields: dict) -> dict:
        parsed = urllib.parse.urlsplit(url)
        body = urllib.parse.urlencode({k: v for k, v in fields.items() if v is not None}).encode("utf-8")
        connection = self._http_connection(parsed, timeout=120)
        path = urllib.parse.urlunsplit(("", "", parsed.path or "/", parsed.query, ""))
        headers = {
            "Content-Type": "application/x-www-form-urlencoded",
            "User-Agent": "LifeMovie-KRC/0.10.0",
        }
        connection.request(method, path, body=body, headers=headers)
        response = connection.getresponse()
        raw = response.read().decode("utf-8", errors="replace")
        connection.close()
        try:
            data = json.loads(raw) if raw else {}
        except json.JSONDecodeError:
            raise RuntimeError(f"Facebook respondió no-JSON ({response.status}): {raw[:400]}")
        if response.status >= 400 or (isinstance(data, dict) and "error" in data):
            error = data.get("error", {}) if isinstance(data, dict) else {}
            message = error.get("message", raw[:400]) if isinstance(error, dict) else raw[:400]
            raise RuntimeError(f"Facebook error {response.status}: {message}")
        return data if isinstance(data, dict) else {}

    def _http_multipart_chunk(self, url: str, fields: dict, file_field: str, file_bytes: bytes, filename: str) -> dict:
        parsed = urllib.parse.urlsplit(url)
        boundary = "----LifeMovie" + uuid.uuid4().hex
        parts: list[bytes] = []
        for key, value in fields.items():
            parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{key}\"\r\n\r\n{value}\r\n".encode("utf-8"))
        safe_name = filename.replace("\\", "_").replace("/", "_")
        parts.append(
            f"--{boundary}\r\nContent-Disposition: form-data; name=\"{file_field}\"; filename=\"{safe_name}\"\r\n"
            f"Content-Type: application/octet-stream\r\n\r\n".encode("utf-8")
        )
        parts.append(file_bytes)
        parts.append(f"\r\n--{boundary}--\r\n".encode("utf-8"))
        body = b"".join(parts)
        connection = self._http_connection(parsed, timeout=180)
        path = urllib.parse.urlunsplit(("", "", parsed.path or "/", parsed.query, ""))
        headers = {
            "Content-Type": f"multipart/form-data; boundary={boundary}",
            "User-Agent": "LifeMovie-KRC/0.10.0",
        }
        connection.request("POST", path, body=body, headers=headers)
        response = connection.getresponse()
        raw = response.read().decode("utf-8", errors="replace")
        connection.close()
        try:
            data = json.loads(raw) if raw else {}
        except json.JSONDecodeError:
            data = {}
        if response.status >= 400 or (isinstance(data, dict) and "error" in data):
            error = data.get("error", {}) if isinstance(data, dict) else {}
            message = error.get("message", raw[:400]) if isinstance(error, dict) else raw[:400]
            raise RuntimeError(f"Facebook chunk error {response.status}: {message}")
        return data if isinstance(data, dict) else {}

    def _http_connection(self, parsed, timeout: int):
        netloc = parsed.netloc
        local = netloc.startswith("127.0.0.1") or netloc.startswith("localhost") or netloc.startswith("[::1]")
        if local:
            return http.client.HTTPConnection(netloc, timeout=timeout)
        return http.client.HTTPSConnection(netloc, timeout=timeout)

    def _generate_social_copies(self, settings: dict) -> None:
        connection: http.client.HTTPConnection | None = None
        try:
            webhook = str(settings.get("webhook_url") or "").strip()
            topic = str(settings.get("tema") or "").strip()
            platforms = settings.get("plataformas") or []
            tone = str(settings.get("tono") or "").strip()
            if not webhook.startswith(("https://", "http://")):
                raise ValueError("Configura una URL de webhook HTTP o HTTPS de n8n.")
            if not topic:
                raise ValueError("Escribe el tema del video.")
            if not isinstance(platforms, list) or not platforms or not all(isinstance(item, str) for item in platforms):
                raise ValueError("Selecciona al menos una red social.")
            if not tone:
                raise ValueError("Selecciona un tono para los textos.")

            parsed = urllib.parse.urlsplit(webhook)
            if parsed.scheme not in ("http", "https") or not parsed.hostname:
                raise ValueError("La URL del webhook no es válida.")
            request_target = urllib.parse.urlunsplit(("", "", parsed.path or "/", parsed.query, ""))
            body = json.dumps({
                "tema": topic,
                "plataformas": platforms,
                "tono": tone,
            }, ensure_ascii=False).encode("utf-8")
            port = parsed.port or (443 if parsed.scheme == "https" else 80)
            connection_type = http.client.HTTPSConnection if parsed.scheme == "https" else http.client.HTTPConnection
            connection = connection_type(parsed.hostname, port, timeout=45)
            connection.request("POST", request_target, body=body, headers={
                "Content-Type": "application/json; charset=utf-8",
                "Content-Length": str(len(body)),
                "User-Agent": "LifeMovie/1.0",
            })
            response = connection.getresponse()
            response_body = response.read(262145).decode("utf-8", errors="replace")
            if len(response_body) > 262144:
                response_body = response_body[:262144] + "\n…"
            success = 200 <= response.status < 300
            if success:
                message = response_body.strip() or f"n8n aceptó la solicitud (HTTP {response.status}); revisa la ejecución para ver los textos."
            else:
                message = f"n8n respondió HTTP {response.status}: {response_body[:1000]}"
            self.events.put(("social_copy_finished", success, message))
        except Exception as exc:
            self.events.put(("social_copy_finished", False, f"No se pudo solicitar textos a n8n: {exc}"))
        finally:
            self.social_copy_active = False
            if connection is not None:
                connection.close()

    @staticmethod
    def _make_timeline_preview(settings: dict) -> None:
        request_id = int(settings.get("request_id", -1))
        source = Path(str(settings.get("source") or ""))
        output = Path(str(settings.get("output") or ""))
        try:
            ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
            source_time = max(0.0, float(settings.get("source_time", 0.0)))
            if not ffmpeg or not Path(ffmpeg).is_file():
                raise FileNotFoundError("No encuentro FFmpeg para generar la vista previa.")
            if not source.is_file():
                raise FileNotFoundError(f"No existe el medio: {source}")
            if not str(output):
                raise ValueError("No se indicó la ruta temporal del fotograma.")
            output.parent.mkdir(parents=True, exist_ok=True)
            result = subprocess.run([
                ffmpeg, "-hide_banner", "-loglevel", "error", "-nostdin", "-y",
                "-ss", f"{source_time:.3f}", "-i", str(source), "-frames:v", "1",
                "-vf", "scale=640:360:force_original_aspect_ratio=decrease,pad=640:360:(ow-iw)/2:(oh-ih)/2:color=black",
                "-q:v", "3", str(output),
            ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                timeout=20, check=False, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            if result.returncode != 0 or not output.is_file() or output.stat().st_size < 128:
                detail = result.stderr.decode("utf-8", errors="replace").strip()[-500:]
                raise RuntimeError(detail or f"FFmpeg terminó con código {result.returncode}.")
            emit("timeline_preview_ready", request_id=request_id, path=str(output), success=True, message="")
        except Exception as exc:
            emit("timeline_preview_ready", request_id=request_id, path="", success=False, message=str(exc))

    @staticmethod
    def _make_timeline_proxy(settings: dict) -> None:
        request_id = int(settings.get("request_id", -1))
        clip_id = int(settings.get("clip_id", -1))
        source_text = str(settings.get("source") or "")
        source = Path(source_text)
        output = Path(str(settings.get("output") or ""))
        source_time = max(0.0, float(settings.get("source_time", 0.0)))
        duration = min(30.0, max(0.5, float(settings.get("duration", 30.0))))
        try:
            ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
            if not ffmpeg or not Path(ffmpeg).is_file():
                raise FileNotFoundError("No encuentro FFmpeg para preparar la vista previa.")
            if not source.is_file():
                raise FileNotFoundError(f"No existe el medio: {source}")
            output.parent.mkdir(parents=True, exist_ok=True)
            if not output.is_file() or output.stat().st_size < 1024:
                output.unlink(missing_ok=True)
                result = subprocess.run([
                    ffmpeg, "-hide_banner", "-loglevel", "error", "-nostdin", "-y",
                    "-ss", f"{source_time:.3f}", "-i", str(source), "-t", f"{duration:.3f}",
                    "-map", "0:v:0", "-map", "0:a:0?",
                    "-vf", "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2:color=black,fps=30",
                    "-c:v", "libtheora", "-q:v", "8", "-pix_fmt", "yuv420p",
                    "-c:a", "libvorbis", "-q:a", "3", str(output),
                ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                    timeout=1800, check=False, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
                if result.returncode != 0 or not output.is_file() or output.stat().st_size < 1024:
                    detail = result.stderr.decode("utf-8", errors="replace").strip()[-700:]
                    raise RuntimeError(detail or f"FFmpeg terminó con código {result.returncode}.")
            emit("timeline_proxy_ready", request_id=request_id, clip_id=clip_id,
                 source=source_text, path=str(output), source_time=source_time,
                 duration=duration, success=True, message="")
        except Exception as exc:
            emit("timeline_proxy_ready", request_id=request_id, clip_id=clip_id,
                 source=source_text, path="", source_time=source_time,
                 duration=duration, success=False, message=str(exc))

    @staticmethod
    def _timeline_media_info(settings: dict) -> None:
        clip_id = int(settings.get("clip_id", -1))
        path_text = str(settings.get("path") or "")
        source = Path(path_text)
        try:
            ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
            if not ffmpeg or not source.is_file():
                raise FileNotFoundError(f"No pude abrir el medio para leer su duración: {source}")
            result = subprocess.run([ffmpeg, "-hide_banner", "-i", str(source)], stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=20, check=False,
                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            details = result.stderr.decode("utf-8", errors="replace")
            match = re.search(r"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)", details)
            if match is None:
                raise ValueError("FFmpeg no pudo detectar la duración de este medio.")
            hours, minutes, seconds = match.groups()
            duration = int(hours) * 3600.0 + int(minutes) * 60.0 + float(seconds)
            emit("timeline_media_info", clip_id=clip_id, path=path_text, duration=duration)
        except Exception as exc:
            emit("notice", message=f"No pude leer la duración de {source.name}: {exc}")

    def _edit_video(self, settings: dict) -> None:
        if self.edit_active:
            emit("error", message="Ya hay una exportación de edición en curso.")
            return
        source = Path(str(settings.get("source") or ""))
        if not source.is_file():
            emit("error", message="Elige un archivo de video que exista.")
            return
        intro = Path(str(settings.get("intro") or "")) if str(settings.get("intro") or "").strip() else None
        outro = Path(str(settings.get("outro") or "")) if str(settings.get("outro") or "").strip() else None
        if intro is not None and not intro.is_file():
            emit("error", message="El archivo de intro no existe.")
            return
        if outro is not None and not outro.is_file():
            emit("error", message="El archivo de outro no existe.")
            return
        ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
        ffprobe = resolve_ffprobe(ffmpeg)
        if not Path(ffmpeg).is_file():
            emit("error", message="La edición necesita ffmpeg.exe (o ffmpeg) disponible.")
            return
        # ffprobe es opcional: si no está, se analiza con `ffmpeg -i`.
        start = max(0.0, float(settings.get("start", 0.0)))
        end = max(0.0, float(settings.get("end", 0.0)))
        fade_in = max(0.0, float(settings.get("fade_in", 0.0)))
        fade_out = max(0.0, float(settings.get("fade_out", 0.0)))
        output = Path(str(settings.get("output") or source.with_name(source.stem + "_editado.mp4")))
        if output.resolve() == source.resolve():
            emit("error", message="El destino debe ser distinto del original.")
            return
        if output.exists():
            output = self._unique_path(output.parent, output.stem, output.suffix or ".mp4")
        self.edit_active = True
        emit("notice", message="Preparando el recorte y los desvanecimientos…")
        transition = max(0.0, float(settings.get("transition", 0.5)))
        transition_id = str(settings.get("transition_id") or "crossfade")
        threading.Thread(target=self._run_edit,
                         args=(ffmpeg, ffprobe, source, output, start, end, fade_in, fade_out, intro, outro, transition, transition_id),
                         daemon=True).start()

    def _run_edit(self, ffmpeg: str, ffprobe: str, source: Path, output: Path,
                  start: float, end: float, fade_in: float, fade_out: float,
                  intro: Path | None = None, outro: Path | None = None,
                  transition: float = 0.5, transition_id: str = "crossfade") -> None:
        try:
            def probe_clip(path: Path) -> dict:
                # Preferir ffprobe si existe
                if ffprobe and Path(ffprobe).is_file():
                    try:
                        result = subprocess.run(
                            [ffprobe, "-v", "error", "-show_entries",
                             "format=duration:stream=codec_type,width,height,avg_frame_rate",
                             "-of", "json", str(path)], capture_output=True, text=True, timeout=30,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0), check=False,
                        )
                        if result.returncode == 0 and result.stdout.strip():
                            data = json.loads(result.stdout)
                            if data.get("format") or data.get("streams"):
                                return data
                    except Exception:
                        pass
                # Fallback: `ffmpeg -i` + parseo de stderr (no necesita ffprobe)
                return self._probe_with_ffmpeg(ffmpeg, str(path))

            main_info = probe_clip(source)
            duration = float(main_info.get("format", {}).get("duration", 0.0))
            if end <= 0.0:
                end = duration
            if duration <= 0 or start >= end or end > duration + 0.05:
                raise ValueError(f"Rango inválido. El video dura {duration:.2f} segundos.")
            cut_duration = end - start
            main_video = next((s for s in main_info.get("streams", []) if s.get("codec_type") == "video"), None)
            if main_video is None:
                raise ValueError("El archivo principal no tiene una pista de video.")
            width = int(main_video.get("width", 1920))
            height = int(main_video.get("height", 1080))
            fps = str(main_video.get("avg_frame_rate", "30/1"))
            if fps in {"0/0", "N/A", ""}:
                fps = "30/1"
            clips: list[tuple[Path, dict, float, bool]] = []
            for clip_path in (intro, source, outro):
                if clip_path is None:
                    continue
                info = main_info if clip_path == source else probe_clip(clip_path)
                clip_duration = cut_duration if clip_path == source else float(info.get("format", {}).get("duration", 0.0))
                if clip_duration <= 0:
                    raise ValueError(f"No pude determinar la duración de {clip_path.name}.")
                has_audio = any(s.get("codec_type") == "audio" for s in info.get("streams", []))
                clips.append((clip_path, info, clip_duration, has_audio))
            if not clips:
                raise ValueError("No hay clips para exportar.")
            xfade_map = {
                "crossfade": "fade",
                "fade_black": "fadeblack",
                "fade_white": "fadewhite",
                "wipe_left": "wipeleft",
                "wipe_right": "wiperight",
                "zoom_in": "zoomin",
                "slide_left": "slideleft",
            }
            xfade_name = xfade_map.get(transition_id, "fade")
            if len(clips) == 1:
                transition = 0.0
            else:
                transition = min(transition, *(clip[2] / 2.0 for clip in clips))
            args = [ffmpeg, "-hide_banner", "-loglevel", "error", "-y"]
            for clip_path, _info, _clip_duration, _has_audio in clips:
                if clip_path == source:
                    args += ["-ss", f"{start:.3f}"]
                args += ["-i", str(clip_path)]
            graph: list[str] = []
            for index, (clip_path, _info, clip_duration, has_audio) in enumerate(clips):
                if clip_path == source:
                    graph.append(
                        f"[{index}:v:0]trim=duration={clip_duration:.3f},setpts=PTS-STARTPTS,"
                        f"scale={width}:{height}:force_original_aspect_ratio=decrease,"
                        f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2,fps={fps},setsar=1,format=yuv420p,settb=AVTB[v{index}]"
                    )
                else:
                    graph.append(
                        f"[{index}:v:0]setpts=PTS-STARTPTS,scale={width}:{height}:force_original_aspect_ratio=decrease,"
                        f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2,fps={fps},setsar=1,format=yuv420p,settb=AVTB[v{index}]"
                    )
                if has_audio:
                    graph.append(f"[{index}:a:0]atrim=duration={clip_duration:.3f},asetpts=PTS-STARTPTS,aresample=48000,aformat=channel_layouts=stereo[a{index}]")
                else:
                    graph.append(f"anullsrc=r=48000:cl=stereo,atrim=duration={clip_duration:.3f},asetpts=PTS-STARTPTS[a{index}]")
            current_v = "[v0]"
            current_a = "[a0]"
            accumulated = clips[0][2]
            for index in range(1, len(clips)):
                if transition > 0:
                    offset = max(0.0, accumulated - transition)
                    graph.append(f"{current_v}[v{index}]xfade=transition={xfade_name}:duration={transition:.3f}:offset={offset:.3f}[vx{index}]")
                    graph.append(f"{current_a}[a{index}]acrossfade=d={transition:.3f}:c1=tri:c2=tri[ax{index}]")
                    accumulated += clips[index][2] - transition
                else:
                    graph.append(f"{current_v}[v{index}]concat=n=2:v=1:a=0[vx{index}]")
                    graph.append(f"{current_a}[a{index}]concat=n=2:v=0:a=1[ax{index}]")
                    accumulated += clips[index][2]
                current_v = f"[vx{index}]"
                current_a = f"[ax{index}]"
            video_fades = []
            audio_fades = []
            fade_in = min(fade_in, accumulated / 2.0)
            fade_out = min(fade_out, accumulated / 2.0)
            if fade_in > 0:
                video_fades.append(f"fade=t=in:st=0:d={fade_in:.3f}")
                audio_fades.append(f"afade=t=in:st=0:d={fade_in:.3f}")
            if fade_out > 0:
                video_fades.append(f"fade=t=out:st={max(0.0, accumulated-fade_out):.3f}:d={fade_out:.3f}")
                audio_fades.append(f"afade=t=out:st={max(0.0, accumulated-fade_out):.3f}:d={fade_out:.3f}")
            if video_fades:
                graph.append(f"{current_v}{','.join(video_fades)}[vout]")
                current_v = "[vout]"
            if audio_fades:
                graph.append(f"{current_a}{','.join(audio_fades)}[aout]")
                current_a = "[aout]"
            args += ["-filter_complex", ";".join(graph), "-map", current_v, "-map", current_a,
                    "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p",
                    "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", str(output)]
            result = subprocess.run(args, capture_output=True, text=True, timeout=None,
                                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0), check=False)
            if result.returncode != 0 or not output.is_file() or output.stat().st_size < 512:
                raise RuntimeError(result.stderr[-1200:] or "FFmpeg no pudo exportar el recorte.")
            self.events.put(("edit_done", str(output)))
        except Exception as exc:
            self.events.put(("edit_error", str(exc)))

    @staticmethod
    def _probe_with_ffmpeg(ffmpeg: str, path: str) -> dict:
        import re as _re
        result = subprocess.run([ffmpeg, "-hide_banner", "-i", path], stdin=subprocess.DEVNULL,
                                stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
                                timeout=30, check=False, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        err = result.stderr or ""
        duration = 0.0
        m = _re.search(r"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)", err)
        if m:
            duration = int(m.group(1)) * 3600 + int(m.group(2)) * 60 + float(m.group(3))
        streams = []
        width = 1920
        height = 1080
        fps = "30/1"
        has_video = False
        for line in err.splitlines():
            low = line.lower()
            if "stream #" not in low:
                continue
            if "video:" in low:
                has_video = True
                dim = _re.search(r"(\d{2,5})x(\d{2,5})", line)
                if dim:
                    width = int(dim.group(1)); height = int(dim.group(2))
                fr = _re.search(r"(\d+(?:\.\d+)?)\s*fps", line)
                if fr:
                    fps = fr.group(1) + "/1"
                streams.append({"codec_type": "video", "width": width, "height": height, "avg_frame_rate": fps})
            elif "audio:" in low:
                streams.append({"codec_type": "audio"})
        if has_video and not any(s.get("codec_type") == "video" for s in streams):
            streams.append({"codec_type": "video", "width": width, "height": height, "avg_frame_rate": fps})
        return {"format": {"duration": str(duration)}, "streams": streams}

    def _render_timeline(self, settings: dict) -> None:
        try:
            ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
            if not ffmpeg or not Path(ffmpeg).is_file():
                raise FileNotFoundError("No encuentro FFmpeg para renderizar el timeline.")
            output = Path(str(settings.get("output") or "")).expanduser()
            if not str(output):
                raise ValueError("No se indicó la ruta de salida.")
            output.parent.mkdir(parents=True, exist_ok=True)
            if output.exists():
                output = self._unique_path(output.parent, output.stem, output.suffix or ".mp4")
            width = max(16, int(settings.get("width", 1920)))
            height = max(16, int(settings.get("height", 1080)))
            fps = float(settings.get("fps", 30.0))
            raw_clips = settings.get("clips") or []
            all_clips = [c for c in raw_clips if isinstance(c, dict) and str(c.get("path", ""))
                         and Path(str(c.get("path"))).is_file()]
            clips_in = [c for c in all_clips if c.get("kind") in ("video", "image")]
            main_track = int(settings.get("main_track", 1))
            track1 = [c for c in clips_in if int(c.get("track", 1)) == main_track]
            main = sorted(track1 if track1 else clips_in, key=lambda c: float(c.get("position", 0.0)))
            if not main:
                raise ValueError("No hay clips de video/imagen en la pista principal para renderizar.")
            # pistas de audio separadas (no en la pista principal de video)
            extra_audio = [c for c in all_clips if c.get("kind") == "audio"
                           and int(c.get("track", 2)) != main_track]
            # pistas superpuestas (PiP): vídeo/imagen en pistas distintas de la principal
            if track1:
                overlay_clips = sorted([c for c in clips_in if int(c.get("track", 1)) != main_track],
                                       key=lambda c: float(c.get("position", 0.0)))
            else:
                overlay_clips = []
            emit("timeline_render_progress", fraction=0.02, message="Preparando %d clips…" % len(main))

            args = [ffmpeg, "-hide_banner", "-loglevel", "error", "-y"]
            for c in main:
                args += ["-i", str(Path(str(c["path"])))]
            base_inputs = len(main)
            for c in extra_audio:
                args += ["-i", str(Path(str(c["path"])))]
            overlay_base = base_inputs + len(extra_audio)
            for c in overlay_clips:
                args += ["-i", str(Path(str(c["path"])))]
            graph: list[str] = []
            eff_durations: list[float] = []

            for index, c in enumerate(main):
                speed = min(8.0, max(0.1, float(c.get("speed", 1.0))))
                kind = c.get("kind")
                if kind == "image":
                    dur = max(0.1, float(c.get("duration", 5.0)) / speed)
                    graph.append(
                        f"[{index}:v:0]scale={width}:{height}:force_original_aspect_ratio=decrease,"
                        f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2,fps={fps},setsar=1,format=yuv420p,"
                        f"trim=duration={dur:.3f},setpts=PTS-STARTPTS[v{index}]"
                    )
                    has_audio = False
                    src_in = 0.0
                    src_out = dur * speed
                else:
                    src_in = max(0.0, float(c.get("source_in", 0.0)))
                    src_out = float(c.get("source_out", src_in + float(c.get("duration", 0.0)) * speed))
                    if src_out <= src_in:
                        src_out = src_in + 0.1
                    dur = max(0.1, (src_out - src_in) / speed)
                    graph.append(
                        f"[{index}:v:0]trim=start={src_in:.3f}:end={src_out:.3f},setpts=(PTS-STARTPTS)/{speed:.4f},"
                        f"scale={width}:{height}:force_original_aspect_ratio=decrease,"
                        f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2,fps={fps},setsar=1,format=yuv420p,settb=AVTB[v{index}]"
                    )
                    has_audio = self._clip_has_audio(ffmpeg, str(Path(str(c["path"]))))
                eff_durations.append(dur)
                volume = max(0.0, float(c.get("volume", 1.0)))
                atempo = self._atempo_chain(speed)
                if has_audio:
                    a_filter = (f"[{index}:a:0]atrim=start={src_in:.3f}:end={src_out:.3f},asetpts=PTS-STARTPTS,"
                                f"{atempo}aresample=48000,aformat=channel_layouts=stereo,"
                                f"atrim=duration={dur:.3f},asetpts=PTS-STARTPTS,volume={volume:.3f}[a{index}]")
                else:
                    a_filter = (f"anullsrc=r=48000:cl=stereo,atrim=duration={dur:.3f},"
                                f"asetpts=PTS-STARTPTS,volume={volume:.3f}[a{index}]")
                graph.append(a_filter)

            current_v = "[v0]"
            current_a = "[a0]"
            accumulated = eff_durations[0]
            for index in range(1, len(main)):
                prev = main[index - 1]
                t_dur = max(0.0, float(prev.get("transition_after", 0.0)))
                t_id = str(prev.get("transition_after_id", "") or "")
                if t_dur > 0.0 and t_id:
                    t_dur = min(t_dur, eff_durations[index - 1] / 2.0, eff_durations[index] / 2.0)
                    xf = XFADE_MAP.get(t_id, "fade")
                    offset = max(0.0, accumulated - t_dur)
                    graph.append(f"{current_v}[v{index}]xfade=transition={xf}:duration={t_dur:.3f}:offset={offset:.3f}[vx{index}]")
                    graph.append(f"{current_a}[a{index}]acrossfade=d={t_dur:.3f}:c1=tri:c2=tri[ax{index}]")
                    accumulated += eff_durations[index] - t_dur
                else:
                    graph.append(f"{current_v}[v{index}]concat=n=2:v=1:a=0[vx{index}]")
                    graph.append(f"{current_a}[a{index}]concat=n=2:v=0:a=1[ax{index}]")
                    accumulated += eff_durations[index]
                current_v = f"[vx{index}]"
                current_a = f"[ax{index}]"
            total = max(0.1, accumulated)

            # PiP multi-pista: superponer pistas por encima con escala + opacidad + posición + timing
            for k, c in enumerate(overlay_clips):
                in_index = overlay_base + k
                kind = c.get("kind")
                speed = min(8.0, max(0.1, float(c.get("speed", 1.0))))
                src_in = max(0.0, float(c.get("source_in", 0.0)))
                src_out = float(c.get("source_out", src_in + float(c.get("duration", 0.0)) * speed))
                if src_out <= src_in:
                    src_out = src_in + 0.1
                dur = max(0.1, (src_out - src_in) / speed)
                start = max(0.0, float(c.get("position", 0.0)))
                end = start + dur
                opacity = max(0.0, min(1.0, float(c.get("opacity", 1.0))))
                pip_scale = max(0.05, min(1.0, float(c.get("pip_scale", c.get("scale", 0.5)))))
                pip_x = c.get("pip_x")
                pip_y = c.get("pip_y")
                x_expr = (f"{float(pip_x):.2f}" if pip_x is not None and str(pip_x) != "" and float(pip_x) >= 0.0 else f"W-w-{int(round(width * 0.02))}")
                y_expr = (f"{float(pip_y):.2f}" if pip_y is not None and str(pip_y) != "" and float(pip_y) >= 0.0 else f"{int(round(height * 0.02))}")
                if kind == "image":
                    pre = f"[{in_index}:v:0]scale=iw*{pip_scale:.4f}:ih*{pip_scale:.4f},setsar=1,format=rgba,trim=duration={dur:.3f},setpts=PTS-STARTPTS"
                else:
                    pre = (f"[{in_index}:v:0]trim=start={src_in:.3f}:end={src_out:.3f},setpts=(PTS-STARTPTS)/{speed:.4f},"
                           f"scale=iw*{pip_scale:.4f}:ih*{pip_scale:.4f},setsar=1,format=rgba,fps={fps},settb=AVTB")
                if opacity < 0.999:
                    pre += f",colorchannelmixer=aa={opacity:.3f}"
                graph.append(pre + f"[ov{k}]")
                graph.append(f"{current_v}[ov{k}]overlay=x={x_expr}:y={y_expr}:enable='between(t,{start:.3f},{end:.3f})':format=auto[pov{k}]")
                current_v = f"[pov{k}]"

            # pistas de audio separadas mixeadas por encima (con retardo de posición)
            if extra_audio:
                mix_inputs = [current_a]
                for k, c in enumerate(extra_audio):
                    in_index = base_inputs + k
                    src_in = max(0.0, float(c.get("source_in", 0.0)))
                    src_out = float(c.get("source_out", src_in + float(c.get("duration", 0.0))))
                    if src_out <= src_in:
                        src_out = src_in + 0.1
                    position = max(0.0, float(c.get("position", 0.0)))
                    volume = max(0.0, float(c.get("volume", 1.0)))
                    speed = min(8.0, max(0.1, float(c.get("speed", 1.0))))
                    if not self._clip_has_audio(ffmpeg, str(Path(str(c["path"])))):
                        continue
                    delay_ms = int(position * 1000.0)
                    graph.append(
                        f"[{in_index}:a:0]atrim=start={src_in:.3f}:end={src_out:.3f},asetpts=PTS-STARTPTS,"
                        f"{self._atempo_chain(speed)}aresample=48000,aformat=channel_layouts=stereo,"
                        f"volume={volume:.3f},adelay={delay_ms}|{delay_ms}[xa{k}]"
                    )
                    mix_inputs.append(f"[xa{k}]")
                if len(mix_inputs) > 1:
                    graph.append("".join(mix_inputs) + f"amix=inputs={len(mix_inputs)}:duration=first:dropout_transition=0[aout]")
                    current_a = "[aout]"

            args += ["-filter_complex", ";".join(graph), "-map", current_v, "-map", current_a,
                     "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p",
                     "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
                     "-movflags", "+faststart", "-progress", "pipe:1", "-nostats", str(output)]
            proc = subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                    text=True, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            stderr_tail: list[str] = []
            if proc.stdout is not None:
                for line in proc.stdout:
                    line = line.strip()
                    if line.startswith("out_time_ms=") or line.startswith("out_time_us="):
                        try:
                            micros = int(line.split("=", 1)[1])
                        except ValueError:
                            continue
                        frac = max(0.0, min(0.98, (micros / 1_000_000.0) / total))
                        emit("timeline_render_progress", fraction=0.05 + frac * 0.93,
                             message="Renderizando… %.1fs / %.1fs" % (micros / 1_000_000.0, total))
                    elif line == "progress=end":
                        break
            if proc.stderr is not None:
                err = proc.stderr.read()
                if err:
                    stderr_tail.append(err[-1500:])
            code = proc.wait()
            if code != 0 or not output.is_file() or output.stat().st_size < 512:
                raise RuntimeError((stderr_tail[0] if stderr_tail else "") or "FFmpeg no pudo renderizar el timeline.")
            emit("timeline_render_progress", fraction=1.0, message="Render completado.")
            emit("timeline_render_finished", success=True, output=str(output),
                 message="Timeline renderizado: %s" % output.name, clips=len(main), duration=total)
        except Exception as exc:
            emit("timeline_render_finished", success=False, output="", message=str(exc))
        finally:
            self.render_active = False

    @staticmethod
    def _atempo_chain(speed: float) -> str:
        # `atempo` históricamente admite 0.5..2.0 por filtro; encadenamos para velocidades extremas.
        parts: list[float] = []
        remaining = speed
        while remaining > 2.0 + 1e-6:
            parts.append(2.0)
            remaining /= 2.0
        while remaining < 0.5 - 1e-6:
            parts.append(0.5)
            remaining /= 0.5
        if abs(remaining - 1.0) > 1e-6:
            parts.append(remaining)
        return "".join(f"atempo={p:.4f}," for p in parts)

    def _clip_has_audio(self, ffmpeg: str, path: str) -> bool:
        try:
            result = subprocess.run([ffmpeg, "-hide_banner", "-i", path], stdin=subprocess.DEVNULL,
                                    stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
                                    timeout=30, check=False, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            err = result.stderr or ""
            for line in err.splitlines():
                low = line.lower()
                if "audio:" in low or ("stream #" in low and "audio" in low):
                    return True
            return False
        except Exception:
            return False

    def _request_segment_end(self, reason: str) -> None:
        if self.proc is None:
            return
        self.stop_reason = reason
        self.state = "pausing" if reason == "pause" else "stopping"
        emit("state", state=self.state, message="Cerrando segmento para finalizar el MP4…")
        try:
            if self.proc.stdin:
                self.proc.stdin.write(b"q\n")
                self.proc.stdin.flush()
        except Exception as exc:
            emit("notice", message=f"FFmpeg no aceptó la tecla de cierre: {exc}")

    def _watch_process(self, proc: subprocess.Popen, token: int, kind: str, readers: list[threading.Thread] | None = None) -> None:
        code = proc.wait()
        for reader in readers or []:
            reader.join(timeout=2.0)
        self.events.put(("process_done", token, kind, code))

    def _read_stderr(self, proc: subprocess.Popen, token: int) -> None:
        assert proc.stderr is not None
        for line in proc.stderr:
            text = line.decode("utf-8", errors="replace").strip() if isinstance(line, bytes) else line.strip()
            if text:
                if text.startswith("out_time_us="):
                    try:
                        self.events.put(("progress", token, int(text.split("=", 1)[1]) / 1_000_000))
                    except ValueError:
                        pass
                else:
                    self.events.put(("stderr", token, text))

    def _event(self, event: tuple) -> None:
        kind = event[0]
        if kind == "social_copy_finished":
            emit("social_copy_finished", success=event[1], message=event[2])
            return
        if kind == "edit_done":
            self.edit_active = False
            emit("edit_finished", path=event[1])
            return
        if kind == "edit_error":
            self.edit_active = False
            emit("error", message=f"No se pudo exportar el video editado: {event[1]}")
            return
        if kind == "error":
            emit("error", message=event[1])
            return
        if kind == "stderr":
            self.stderr_lines.append(event[2])
            self.stderr_lines = self.stderr_lines[-16:]
            self.last_error = "\n".join(self.stderr_lines)
            return
        if kind == "progress":
            if event[1] == self.proc_token and self.state == "recording":
                emit("progress", seconds=self.active_elapsed + max(0.0, event[2]))
            return
        if kind != "process_done" or event[1] != self.proc_token:
            return
        code = event[3]
        if event[2] == "concat":
            if code == 0:
                self._finish_success()
            else:
                self.state = "error"
                msg = self._failure_message(f"FFmpeg no pudo unir segmentos (código {code}). Se conservaron en {self.temp_dir}.")
                emit("error", message=msg)
                emit("state", state=self.state, message=msg)
            return
        if self.segment_started:
            self.active_elapsed += max(0.0, time.monotonic() - self.segment_started)
            self.segment_started = 0.0
        segment = self.temp_dir / f"segment_{len(self.segments) + 1:04d}.mp4" if self.temp_dir else None
        self.proc = None
        if code != 0 or segment is None or not segment.exists() or segment.stat().st_size < 512:
            self.state = "error"
            msg = self.last_error or f"La captura terminó con error (código {code}); no se encontró un MP4 válido."
            emit("error", message=msg)
            emit("state", state=self.state, message=msg)
            return
        self.segments.append(segment)
        reason = self.stop_reason
        self.stop_reason = ""
        if reason == "pause":
            self.state = "paused"
            emit("state", state=self.state, message="Pausado. Al reanudar se continúa en un segmento que luego se une.")
        else:
            self._finalize()

    def _finalize(self) -> None:
        if not self.segments or self.output_path is None or self.temp_dir is None:
            self.state = "error"
            msg = "No hay segmentos de video para guardar."
            emit("error", message=msg)
            emit("state", state=self.state, message=msg)
            return
        if len(self.segments) == 1:
            try:
                shutil.move(str(self.segments[0]), str(self.output_path))
                self._finish_success()
            except Exception as exc:
                self.state = "error"
                msg = f"No pude mover el MP4 final: {exc}"
                emit("error", message=msg)
                emit("state", state=self.state, message=msg)
            return
        list_file = self.temp_dir / "concat.ffconcat"
        lines = ["ffconcat version 1.0"] + [f"file '{quote_concat(path)}'" for path in self.segments]
        list_file.write_text("\n".join(lines) + "\n", encoding="utf-8")
        partial = self.temp_dir / "combined.partial.mp4"
        ffmpeg = resolve_ffmpeg(str(self.settings.get("ffmpeg_path") or ""))
        args = [ffmpeg, "-hide_banner", "-loglevel", "error", "-nostdin", "-f", "concat", "-safe", "0",
                "-i", str(list_file), "-c", "copy", "-movflags", "+faststart", str(partial)]
        try:
            self.proc = subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                         stderr=subprocess.PIPE, text=True, encoding="utf-8", errors="replace",
                                         creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            self.proc_kind = "concat"
            self.proc_token += 1
            token = self.proc_token
            self.state = "finalizing"
            self.last_error = ""
            emit("state", state=self.state, message=f"Uniendo {len(self.segments)} segmentos sin recodificar…")
            self.stderr_lines = []
            err_reader = threading.Thread(target=self._read_stderr, args=(self.proc, token), daemon=True)
            err_reader.start()
            threading.Thread(target=self._watch_process, args=(self.proc, token, "concat", [err_reader]), daemon=True).start()
        except Exception as exc:
            self.state = "error"
            msg = f"No pude iniciar la unión; los segmentos siguen en {self.temp_dir}: {exc}"
            emit("error", message=msg)
            emit("state", state=self.state, message=msg)

    def _failure_message(self, fallback: str) -> str:
        details = self.last_error.strip()
        message = details if details else fallback
        log_path = ""
        if self.temp_dir:
            try:
                target = self.temp_dir / "error_ffmpeg.txt"
                target.write_text(message, encoding="utf-8")
                log_path = str(target)
            except OSError:
                pass
        if log_path:
            message += f"\n\nRegistro detallado: {log_path}"
        return message
    def _finish_success(self) -> None:
        assert self.output_path is not None and self.temp_dir is not None
        if self.proc_kind == "concat":
            partial = self.temp_dir / "combined.partial.mp4"
            try:
                if not partial.exists() or partial.stat().st_size < 512:
                    raise RuntimeError("FFmpeg no generó un MP4 unido válido")
                os.replace(partial, self.output_path)
            except Exception as exc:
                self.state = "error"
                msg = f"No se pudo completar el video final; conservé los segmentos en {self.temp_dir}. {exc}"
                emit("error", message=msg)
                emit("state", state=self.state, message=msg)
                return
        try:
            shutil.rmtree(self.temp_dir, ignore_errors=True)
        except Exception:
            pass
        self.proc = None
        self.state = "done"
        emit("recording_finished", path=str(self.output_path), seconds=self.active_elapsed)
        emit("state", state=self.state, message=f"Video listo: {self.output_path}")
        if self.quit_after_finish:
            emit("shutdown_complete")

    @staticmethod
    def _unique_path(folder: Path, stem: str, suffix: str) -> Path:
        path = folder / f"{stem}{suffix}"
        n = 2
        while path.exists():
            path = folder / f"{stem}_{n}{suffix}"
            n += 1
        return path

    def _close_streams(self) -> None:
        self._stop_preview()
        if self.proc is not None:
            try:
                if self.proc.stdin:
                    self.proc.stdin.write(b"q\n")
                    self.proc.stdin.flush()
            except Exception:
                pass


    def _remove_background(self, settings: dict) -> None:
        src = Path(str(settings.get("image_path") or settings.get("video_path") or "")).expanduser()
        if not src.is_file():
            emit("late_progress", pct=0.0, eta="❌ Error", message="⚠️ No hay imagen.", done=True)
            return
        out = src.with_name(src.stem + "_nobg.png")
        try:
            from PIL import Image
            import numpy as np
            img = Image.open(src).convert("RGBA")
            arr = np.array(img).astype(int)
            h, w = arr.shape[0], arr.shape[1]
            rgb = arr[..., :3]
            alpha = arr[..., 3]
            # color de fondo = mediana de los bordes
            border = np.concatenate([
                rgb[0, :, :], rgb[h - 1, :, :], rgb[:, 0, :], rgb[:, w - 1, :]
            ], axis=0)
            bg = np.median(border, axis=0)
            tol = int(settings.get("tolerance", 32))
            dist = np.abs(rgb - bg).max(axis=-1)
            keep = (dist > tol)
            # claves de color: verde puro, azul puro, blanco puro, negro puro -> transparente si coincide
            for key in [(0, 255, 0), (0, 0, 255), (255, 255, 255), (0, 0, 0)]:
                key = np.array(key)
                keep = keep & (np.abs(rgb - key).max(axis=-1) > max(10, tol // 2))
            new_alpha = np.where(keep, alpha, 0)
            out_arr = np.dstack([rgb.astype(np.uint8), new_alpha.astype(np.uint8)])
            Image.fromarray(out_arr, "RGBA").save(out)
            emit("late_progress", pct=100.0, eta="✅ Fondo eliminado",
                 message="✅ Fondo eliminado → PNG transparente (" + out.name + ")", done=True)
            emit("notice", message="Fondo eliminado: " + str(out))
        except Exception as exc:
            emit("late_progress", pct=0.0, eta="❌ Error", message="Error al eliminar fondo: " + str(exc), done=True)

    def _enhance_quality(self, settings: dict) -> None:
        src = Path(str(settings.get("image_path") or settings.get("video_path") or "")).expanduser()
        if not src.is_file():
            emit("late_progress", pct=0.0, eta="❌ Error", message="⚠️ No hay imagen.", done=True)
            return
        out = src.with_name(src.stem + "_mejorado.png")
        try:
            from PIL import Image, ImageFilter, ImageOps
            img = Image.open(src).convert("RGB")
            w, h = img.size
            scale = float(settings.get("scale", 2.0))
            img = img.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.LANCZOS)
            img = ImageOps.autocontrast(img, cutoff=1)
            img = img.filter(ImageFilter.UnsharpMask(radius=2, percent=150, threshold=2))
            img = img.filter(ImageFilter.SMOOTH_MORE)
            img.save(out)
            emit("late_progress", pct=100.0, eta="✅ Calidad mejorada",
                 message="✅ Calidad mejorada → " + out.name, done=True)
            emit("notice", message="Calidad mejorada: " + str(out))
        except Exception as exc:
            emit("late_progress", pct=0.0, eta="❌ Error", message="Error al mejorar calidad: " + str(exc), done=True)

    def _compress_for_social(self, settings: dict) -> None:
        video_path = str(settings.get("video_path") or "").strip()
        if not video_path or not Path(video_path).is_file():
            emit("late_progress", pct=0.0, eta="❌ Error", message="⚠️ No hay video seleccionado para comprimir.", done=True)
            return
        src = Path(video_path)
        out = src.with_name(src.stem + "_1080p_REDES.mp4")
        ffmpeg = resolve_ffmpeg(str(settings.get("ffmpeg_path") or ""))
        if not ffmpeg:
            emit("late_progress", pct=0.0, eta="❌ Error", message="⚠️ No encontré FFmpeg.", done=True)
            return
        try:
            dur = max(1.0, self._probe_duration(ffmpeg, src))
            before_gb = round(src.stat().st_size / (1024 * 1024 * 1024), 2)
            emit("late_progress", pct=2.0, eta="⏱ Calculando...", message=f"Comprimiendo 2% · 0.00 / {before_gb} GB", done=False)
            cmd = [
                ffmpeg, "-hide_banner", "-loglevel", "error", "-progress", "pipe:2", "-y",
                "-i", str(src),
                "-vf", "scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,format=yuv420p",
                "-c:v", "libx264", "-profile:v", "main", "-level", "4.1",
                "-preset", "superfast", "-threads", "0", "-g", "60", "-crf", "23", "-maxrate", "6000k", "-bufsize", "12000k",
                "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
                "-movflags", "+faststart", str(out),
            ]
            proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, encoding="utf-8", errors="replace", bufsize=1, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            t0 = time.monotonic()
            last_emit = t0
            cur_bytes = 0
            cur_speed = "—"
            cur_sec = 0.0
            if proc.stderr:
                while True:
                    line = proc.stderr.readline()
                    if not line:
                        break
                    line = line.strip()
                    if line.startswith("total_size="):
                        try:
                            cur_bytes = int(line.split("=", 1)[1])
                        except ValueError:
                            pass
                    elif line.startswith("speed="):
                        cur_speed = line.split("=", 1)[1].strip() or "—"
                    elif line.startswith("out_time_ms=") or line.startswith("out_time_us="):
                        try:
                            cur_sec = float(line.split("=", 1)[1]) / 1_000_000.0
                        except ValueError:
                            pass
                    elif line.startswith("progress="):
                        now = time.monotonic()
                        if now - last_emit >= 1.0 or line == "progress=end":
                            last_emit = now
                            pct = min(99.0, max(2.0, 2.0 + 97.0 * (cur_sec / dur)))
                            cur_gb = round(cur_bytes / (1024 * 1024 * 1024), 2)
                            elapsed = max(0.5, now - t0)
                            frac = max(0.005, cur_sec / dur)
                            rem = int(elapsed * (1.0 - frac) / frac)
                            eta_s = f"⏱ ~{rem // 60}m {rem % 60}s ({cur_speed})"
                            emit("late_progress", pct=pct, eta=eta_s, message=f"Comprimiendo {int(pct)}% · {cur_gb}/{before_gb} GB", done=False)
            code = proc.wait()
            if code != 0 or not out.is_file():
                emit("late_progress", pct=0.0, eta="❌ Error", message="Error al comprimir el video.", done=True)
                return
            gb = round(out.stat().st_size / (1024 * 1024 * 1024), 2)
            emit("late_progress", pct=100.0, eta=f"Antes: {before_gb} GB → Ahora: {gb} GB", message=f"✅ Antes: {before_gb} GB → Ahora: {gb} GB ({out.name})", done=True)
        except Exception as exc:
            emit("late_progress", pct=0.0, eta="❌ Error", message=f"Error al comprimir: {exc}", done=True)

    @staticmethod
    def _probe_duration(ffmpeg: str, path: Path) -> float:
        res = subprocess.run([ffmpeg, "-hide_banner", "-i", str(path)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, encoding="utf-8", errors="replace", timeout=15)
        m = re.search(r"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)", res.stderr or "")
        return (int(m.group(1)) * 3600 + int(m.group(2)) * 60 + float(m.group(3))) if m else 0.0

    def _publish_late(self, settings: dict) -> None:
        brand = str(settings.get("brand") or "")
        video_path = str(settings.get("video_path") or "").strip()
        title = str(settings.get("title") or "KRC Studio").strip()
        desc = str(settings.get("description") or "").strip()
        nets = [str(n).lower() for n in (settings.get("networks") or [])]

        if not video_path or not Path(video_path).is_file():
            emit("late_progress", pct=0.0, eta="⏱ Error", message="⚠️ No hay video listo para publicar.", done=True)
            return

        # Mapa oficial de marcas -> llaves Late y cuentas
        BRAND_MAP = {
            "KRC Original (Personal)": [
                ("sk_f2989af6537a73232294da29abece4c5a0007f080d9575122cae624299045dc9", "youtube", "6afe21be32e315225d992808"),
                ("sk_8a9a8a3403503901305a60e4d2f4af084e851947e214ca95cdeb05a1c287737b", "instagram", "6afda21a74f47ee1ea52aa17"),
            ],
            "Las Crónicas de KRC (Profesional)": [
                ("sk_f2989af6537a73232294da29abece4c5a0007f080d9575122cae624299045dc9", "youtube", "6afe22b0c08282a71ce35812"),
                ("sk_48c1f1f359edf03924dd9956840700d8aa65e6a556ce3c55d0b4b361fcd239fa", "facebook", "6b0fc495dda1d1152c901b78"),
                ("sk_ec443a18122bf5dcfbba95e726c8f1b021a54fe26dcc3027b70847ab7e2d8cfa", "instagram", "6b0fc772432265484a7918e0"),
                ("sk_ec443a18122bf5dcfbba95e726c8f1b021a54fe26dcc3027b70847ab7e2d8cfa", "tiktok", "6b0fc78c432265484a7918ea"),
            ],
            "LosCalleTV (24/7)": [
                ("sk_e9ce93f21d51d175684e0320d9e0624c25021722b5d8c891968c4d66631ee52a", "tiktok", "6b0fc8c9d361531d4f8ec6ca"),
                ("sk_e9ce93f21d51d175684e0320d9e0624c25021722b5d8c891968c4d66631ee52a", "instagram", "6b0fcc60e8bbd1f9533b5fbf"),
            ],
        }
        targets = [t for t in BRAND_MAP.get(brand, []) if t[1] in nets]
        if not targets:
            emit("late_progress", pct=0.0, eta="⏱ Error", message="⚠️ Ninguna red seleccionada coincide con esa marca.", done=True)
            return

        try:
            vp = Path(video_path)
            size = vp.stat().st_size
            est_min = max(1, round(size / (1024 * 1024 * 60)))
            emit("late_progress", pct=15.0, eta=f"⏱ ~{est_min} min", message="Subiendo video a servidor...", done=False)

            main_key = targets[0][0]
            req = urllib.request.Request(
                "https://getlate.dev/api/v1/media/presign",
                data=json.dumps({"filename": vp.name, "contentType": "video/mp4", "size": size}).encode(),
                headers={"Authorization": f"Bearer {main_key}", "Content-Type": "application/json", "User-Agent": "KRC/1.0"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=20) as r:
                presign = json.loads(r.read().decode())
            with vp.open("rb") as f:
                parsed_up = urllib.parse.urlsplit(presign["uploadUrl"])
                conn = http.client.HTTPSConnection(parsed_up.netloc, timeout=600)
                path_q = parsed_up.path + (f"?{parsed_up.query}" if parsed_up.query else "")
                conn.putrequest("PUT", path_q)
                conn.putheader("Content-Type", "video/mp4")
                conn.putheader("Content-Length", str(size))
                conn.endheaders()
                sent = 0
                last_pct = 15
                t0 = time.monotonic()
                while True:
                    chunk = f.read(1024 * 1024)
                    if not chunk:
                        break
                    conn.send(chunk)
                    sent += len(chunk)
                    pct = 15.0 + (50.0 * sent / max(1, size))
                    if int(pct) >= last_pct + 5:
                        last_pct = int(pct)
                        elapsed = max(0.5, time.monotonic() - t0)
                        speed = sent / elapsed
                        rem_sec = int((size - sent) / max(1.0, speed))
                        eta_s = f"⏱ ~{rem_sec // 60}m {rem_sec % 60}s"
                        mb_sent = round(sent / (1024 * 1024))
                        mb_tot = round(size / (1024 * 1024))
                        emit("late_progress", pct=pct, eta=eta_s, message=f"Subiendo {mb_sent}/{mb_tot} MB ({int(pct)}%)...", done=False)
                resp = conn.getresponse()
                if resp.status >= 300:
                    raise RuntimeError(f"Upload HTTP {resp.status}: {resp.read().decode(errors='replace')[:150]}")
                conn.close()

            emit("late_progress", pct=65.0, eta="⏱ ~1 min", message="Publicando en redes...", done=False)
            by_key: dict[str, list[dict]] = {}
            for k, plat, acc_id in targets:
                by_key.setdefault(k, []).append({"platform": plat, "accountId": acc_id})

            ok_count = 0
            for idx, (k, plats) in enumerate(by_key.items()):
                payload = {
                    "content": f"{title}\n\n{desc}".strip(),
                    "title": title,
                    "mediaItems": [{"type": "video", "url": presign["publicUrl"]}],
                    "platforms": plats,
                    "publishNow": True,
                }
                preq = urllib.request.Request(
                    "https://getlate.dev/api/v1/posts",
                    data=json.dumps(payload).encode(),
                    headers={"Authorization": f"Bearer {k}", "Content-Type": "application/json", "User-Agent": "KRC/1.0"},
                    method="POST",
                )
                with urllib.request.urlopen(preq, timeout=90) as r:
                    ok_count += len(plats)
                pct = 65.0 + (35.0 * (idx + 1) / len(by_key))
                emit("late_progress", pct=pct, eta="⏱ Casi listo", message=f"Publicado en {ok_count} cuentas...", done=False)

            emit("late_progress", pct=100.0, eta="✅ Listo", message=f"✅ ¡Video publicado en {ok_count} cuentas!", done=True)
        except Exception as exc:
            emit("late_progress", pct=0.0, eta="❌ Error", message=f"Error al publicar: {exc}", done=True)

def main() -> None:
    try:
        Recorder().run()
    except Exception as exc:
        import traceback
        try:
            Path(tempfile.gettempdir(), "life_movie_recorder_crash.log").write_text(
                traceback.format_exc(), encoding="utf-8"
            )
        except Exception:
            pass
        emit("error", message=f"Crash en recorder_service: {exc}")


if __name__ == "__main__":
    main()
