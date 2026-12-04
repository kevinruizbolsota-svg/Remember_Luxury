extends Node
class_name RecorderClient

signal service_ready
signal state_changed(state: String, message: String)
signal progress_changed(seconds: float)
signal recording_finished(path: String, seconds: float)
signal error_occurred(message: String)
signal notice(message: String)
signal devices_found(cameras: PackedStringArray, microphones: PackedStringArray)
signal edit_finished(path: String)
signal social_copy_finished(success: bool, message: String)
signal timeline_preview_ready(request_id: int, path: String, success: bool, message: String)
signal timeline_proxy_ready(request_id: int, clip_id: int, source: String, path: String, source_time: float, duration: float, success: bool, message: String)
signal timeline_media_info(clip_id: int, path: String, duration: float)
signal late_progress(pct: float, eta: String, message: String, done: bool)
signal timeline_render_progress(fraction: float, message: String)
signal timeline_render_finished(success: bool, message: String, output: String)
signal publish_progress(fraction: float, phase: String, message: String, bytes_done: int, bytes_total: int)
signal publish_finished(success: bool, message: String, video_id: String, url: String)

const SERVICE := "res://helpers/recorder_service.py"

var _stdio: FileAccess
var _stderr: FileAccess
var _pid := -1
var _read_buffer := ""
var current_state := "offline"

func _process(_delta: float) -> void:
	if _stdio == null:
		return
	_read_pipe(_stdio, false)
	if _stderr != null:
		_read_pipe(_stderr, true)
	if _pid > 0 and not OS.is_process_running(_pid) and current_state != "done":
		_pid = -1
		_stdio = null
		_stderr = null
		current_state = "offline"
		error_occurred.emit("El servicio de grabación se cerró inesperadamente.")

func start_recording(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "start", "settings": settings})

func start_camera_preview(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "preview_start", "settings": settings})

func stop_camera_preview() -> void:
	if _stdio != null:
		_send({"command": "preview_stop"})

func list_devices(settings: Dictionary = {}) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "list_devices", "settings": settings})

func stop_recording() -> void:
	_send({"command": "stop"})

func pause_recording() -> void:
	if current_state == "paused":
		_send({"command": "resume"})
	else:
		_send({"command": "pause"})

func open_recording() -> void:
	_send({"command": "open"})

func delete_recording() -> void:
	_send({"command": "delete"})

func edit_video(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "edit_video", "settings": settings})

func generate_social_copies(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "generate_social_copies", "settings": settings})


func publish_facebook(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "publish_facebook", "settings": settings})


func render_timeline(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "render_timeline", "settings": settings})

func request_timeline_preview(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "timeline_preview", "settings": settings})

func request_timeline_proxy(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "timeline_proxy", "settings": settings})

func request_timeline_media_info(settings: Dictionary) -> bool:
	if not _ensure_service():
		return false
	return _send({"command": "timeline_media_info", "settings": settings})

func shutdown() -> void:
	if _stdio != null:
		_send({"command": "shutdown"})

func _ensure_service() -> bool:
	if _pid > 0 and OS.is_process_running(_pid):
		return true
	var app_dir := OS.get_executable_path().get_base_dir()
	var bundled_service := app_dir.path_join("recorder_service.exe")
	var result: Dictionary
	if FileAccess.file_exists(bundled_service):
		result = OS.execute_with_pipe(bundled_service, PackedStringArray(), false)
	else:
		var service_path := ProjectSettings.globalize_path(SERVICE)
		if not FileAccess.file_exists(service_path):
			error_occurred.emit("Falta el servicio de captura: " + SERVICE)
			return false
		var python_candidates := PackedStringArray([
			app_dir.path_join("runtime/python/python.exe"),
			OS.get_environment("PYTHON"),
			"python",
			"py",
		])
		for python in python_candidates:
			if python.is_empty():
				continue
			if python != "python" and python != "py" and not FileAccess.file_exists(python):
				continue
			var arguments := PackedStringArray(["-u", service_path])
			if python == "py":
				arguments = PackedStringArray(["-3", "-u", service_path])
			result = OS.execute_with_pipe(python, arguments, false)
			if not result.is_empty():
				break
	if result.is_empty():
		error_occurred.emit("No se pudo iniciar el servicio. Instala Python 3.12 o usa el paquete portable de Life Movie.")
		return false
	_stdio = result.get("stdio") as FileAccess
	_stderr = result.get("stderr") as FileAccess
	_pid = int(result.get("pid", -1))
	return _pid > 0 and _stdio != null

func _send(payload: Dictionary) -> bool:
	if _stdio == null:
		error_occurred.emit("El servicio de grabación no está iniciado.")
		return false
	_stdio.store_line(JSON.stringify(payload))
	_stdio.flush()
	return true

func _read_pipe(pipe: FileAccess, is_error_pipe: bool) -> void:
	var bytes := pipe.get_buffer(32768)
	if bytes.is_empty():
		return
	var text := bytes.get_string_from_utf8()
	if is_error_pipe:
		notice.emit(text.strip_edges())
		return
	_read_buffer += text
	while true:
		var end := _read_buffer.find("\n")
		if end < 0:
			break
		var line := _read_buffer.substr(0, end).strip_edges()
		_read_buffer = _read_buffer.substr(end + 1)
		if line.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(line)
		if parsed is Dictionary:
			_handle_message(parsed)

func _handle_message(message: Dictionary) -> void:
	match str(message.get("event", "")):
		"ready":
			service_ready.emit()
		"state":
			current_state = str(message.get("state", "unknown"))
			state_changed.emit(current_state, str(message.get("message", "")))
		"progress":
			progress_changed.emit(float(message.get("seconds", 0.0)))
		"late_progress":
			late_progress.emit(
				float(message.get("pct", 0.0)),
				str(message.get("eta", "")),
				str(message.get("message", "")),
				bool(message.get("done", false))
			)
		"recording_finished":
			current_state = "done"
			recording_finished.emit(str(message.get("path", "")), float(message.get("seconds", 0.0)))
		"error":
			error_occurred.emit(str(message.get("message", "Error de grabación.")))
		"notice":
			notice.emit(str(message.get("message", "")))
		"devices":
			var cameras := PackedStringArray()
			var microphones := PackedStringArray()
			for name in message.get("cameras", []):
				cameras.append(str(name))
			for name in message.get("microphones", []):
				microphones.append(str(name))
			devices_found.emit(cameras, microphones)
		"edit_finished":
			edit_finished.emit(str(message.get("path", "")))
		"social_copy_finished":
			social_copy_finished.emit(bool(message.get("success", false)), str(message.get("message", "")))
		"timeline_preview_ready":
			timeline_preview_ready.emit(int(message.get("request_id", -1)), str(message.get("path", "")), bool(message.get("success", false)), str(message.get("message", "")))
		"timeline_proxy_ready":
			timeline_proxy_ready.emit(int(message.get("request_id", -1)), int(message.get("clip_id", -1)), str(message.get("source", "")), str(message.get("path", "")), float(message.get("source_time", 0.0)), float(message.get("duration", 0.0)), bool(message.get("success", false)), str(message.get("message", "")))
		"timeline_media_info":
			timeline_media_info.emit(int(message.get("clip_id", -1)), str(message.get("path", "")), float(message.get("duration", 0.0)))
		"timeline_render_progress":
			timeline_render_progress.emit(float(message.get("fraction", 0.0)), str(message.get("message", "")))
		"timeline_render_finished":
			timeline_render_finished.emit(bool(message.get("success", false)), str(message.get("message", "")), str(message.get("output", "")))
		"publish_progress":
			publish_progress.emit(float(message.get("fraction", 0.0)), str(message.get("phase", "")), str(message.get("message", "")), int(message.get("bytes_done", 0)), int(message.get("bytes_total", 0)))
		"publish_finished":
			publish_finished.emit(bool(message.get("success", false)), str(message.get("message", "")), str(message.get("video_id", "")), str(message.get("url", "")))
