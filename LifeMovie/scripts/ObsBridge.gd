extends Node
## Puente con OBS Studio usando el protocolo obs-websocket v5.
## Permite cargar un video como fuente multimedia y arrancar/parar la transmisión
## directamente desde LifeMovie, sin salir de la aplicación.

signal bridge_connected(version: String)
signal bridge_disconnected()
signal bridge_error(message: String)
signal bridge_notice(message: String)
signal scenes_updated(scenes: Array)
signal stream_state_changed(active: bool)
signal record_state_changed(active: bool)
signal request_finished(request_type: String, data: Dictionary)

const OP_HELLO := 0
const OP_IDENTIFY := 1
const OP_IDENTIFIED := 2
const OP_EVENT := 5
const OP_REQUEST := 6
const OP_RESPONSE := 7

var socket := WebSocketPeer.new()
var status := "offline"
var host := "127.0.0.1"
var port := 4455
var password := ""
var obs_version := ""
var scenes: Array[String] = []
var current_scene := ""
var streaming := false
var recording := false
var _request_serial := 0
var _pending: Dictionary = {}
var _reconnect_attempts := 0
var _reconnect_timer := 0.0


func _ready() -> void:
	set_process(false)


func is_connected_to_obs() -> bool:
	return status == "connected" and socket.get_ready_state() == WebSocketPeer.STATE_OPEN


func connect_to_obs(target_host: String, target_port: int, target_password: String) -> void:
	disconnect_from_obs()
	host = target_host.strip_edges() if not target_host.strip_edges().is_empty() else "127.0.0.1"
	port = clampi(target_port, 1, 65535)
	password = target_password
	status = "connecting"
	_reconnect_attempts = 0
	var error := socket.connect_to_url("ws://%s:%d" % [host, port])
	if error != OK:
		status = "offline"
		bridge_error.emit("No pude abrir la conexión con OBS (%s). Código %d." % [host, error])
		return
	set_process(true)
	bridge_notice.emit("Conectando con OBS en %s:%d…" % [host, port])


func disconnect_from_obs() -> void:
	if socket.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		socket.close()
	status = "offline"
	streaming = false
	recording = false
	set_process(false)
	bridge_disconnected.emit()


func _process(delta: float) -> void:
	if status == "reconnecting":
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_reconnect_attempts += 1
			if _reconnect_attempts > 4:
				status = "offline"
				set_process(false)
				bridge_error.emit("OBS no respondió. Revisa que esté abierto y que el servidor WebSocket esté activo en Herramientas → WebSocket.")
				return
			_reconnect_timer = 1.5
			var retry := socket.connect_to_url("ws://%s:%d" % [host, port])
			if retry == OK:
				status = "connecting"
		return
	socket.poll()
	var state := socket.get_ready_state()
	match state:
		WebSocketPeer.STATE_OPEN:
			while socket.get_available_packet_count() > 0:
				_handle_packet(socket.get_packet())
		WebSocketPeer.STATE_CLOSED:
			if status != "offline":
				status = "reconnecting"
				_reconnect_timer = 1.2
				bridge_error.emit("Se perdió la conexión con OBS. Reintentando…")


func _handle_packet(packet: PackedByteArray) -> void:
	var parsed: Variant = JSON.parse_string(packet.get_string_from_utf8())
	if not (parsed is Dictionary):
		return
	var message: Dictionary = parsed
	var op := int(message.get("op", -1))
	match op:
		OP_HELLO:
			_handle_hello(message.get("d", {}))
		OP_IDENTIFIED:
			status = "connected"
			bridge_connected.emit(obs_version)
			request("GetVersion")
			request("GetSceneList")
			request("GetStreamStatus")
			request("GetRecordStatus")
		OP_EVENT:
			_handle_event(str(message.get("d", {}).get("eventType", "")), message.get("d", {}).get("eventData", {}))
		OP_RESPONSE:
			_handle_response(message.get("d", {}))


func _handle_hello(data: Variant) -> void:
	var hello: Dictionary = data if data is Dictionary else {}
	var identify := {
		"op": OP_IDENTIFY,
		"d": {"rpcVersion": 1, "eventSubscriptions": 33},
	}
	var auth_info: Variant = hello.get("authentication", {})
	if auth_info is Dictionary and not (auth_info as Dictionary).is_empty():
		if password.is_empty():
			bridge_error.emit("OBS pide contraseña. Escríbela en el campo de contraseña.")
			disconnect_from_obs()
			return
		var salt := str((auth_info as Dictionary).get("salt", ""))
		var challenge := str((auth_info as Dictionary).get("challenge", ""))
		var secret := _base64_sha256(password + salt)
		identify["d"]["authentication"] = _base64_sha256(secret + challenge)
	_send(identify)


func _handle_response(data: Variant) -> void:
	if not (data is Dictionary):
		return
	var response: Dictionary = data
	var request_id := str(response.get("requestId", ""))
	var request_type := str(_pending.get(request_id, ""))
	_pending.erase(request_id)
	var request_status: Dictionary = response.get("requestStatus", {})
	var success := bool(request_status.get("result", false))
	var response_data: Dictionary = response.get("responseData", {}) if response.get("responseData") is Dictionary else {}
	if not success:
		var comment := str(request_status.get("comment", ""))
		if request_type != "GetVersion":
			bridge_error.emit("OBS rechazó %s: %s" % [request_type, comment])
		request_finished.emit(request_type, {})
		return
	match request_type:
		"GetVersion":
			obs_version = str(response_data.get("obsVersion", ""))
			bridge_connected.emit(obs_version)
		"GetSceneList":
			scenes.clear()
			var raw_scenes: Variant = response_data.get("scenes", [])
			if raw_scenes is Array:
				for scene in raw_scenes:
					if scene is Dictionary:
						scenes.append(str((scene as Dictionary).get("sceneName", "")))
			scenes.reverse()
			current_scene = str(response_data.get("currentProgramSceneName", ""))
			scenes_updated.emit(scenes)
		"GetStreamStatus":
			streaming = bool(response_data.get("outputActive", false))
			stream_state_changed.emit(streaming)
		"GetRecordStatus":
			recording = bool(response_data.get("outputActive", false))
			record_state_changed.emit(recording)
		"StartStream":
			streaming = true
			stream_state_changed.emit(true)
			bridge_notice.emit("Transmisión iniciada en OBS.")
		"StopStream":
			streaming = false
			stream_state_changed.emit(false)
			bridge_notice.emit("Transmisión detenida.")
		"StartRecord":
			recording = true
			record_state_changed.emit(true)
			bridge_notice.emit("Grabación de OBS iniciada.")
		"StopRecord":
			recording = false
			record_state_changed.emit(false)
			bridge_notice.emit("Grabación de OBS detenida.")
		"CreateInput", "SetInputSettings":
			bridge_notice.emit("Video cargado en OBS como fuente multimedia.")
	request_finished.emit(request_type, response_data)


func _handle_event(event_type: String, event_data: Variant) -> void:
	var data: Dictionary = event_data if event_data is Dictionary else {}
	match event_type:
		"StreamStateChanged":
			streaming = bool(data.get("outputActive", false))
			stream_state_changed.emit(streaming)
		"RecordStateChanged":
			recording = bool(data.get("outputActive", false))
			record_state_changed.emit(recording)
		"CurrentProgramSceneChanged":
			current_scene = str(data.get("sceneName", current_scene))


func _send(message: Dictionary) -> void:
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	socket.send_text(JSON.stringify(message))


func request(request_type: String, request_data: Dictionary = {}) -> String:
	_request_serial += 1
	var request_id := "krc_%d" % _request_serial
	_pending[request_id] = request_type
	var payload := {
		"op": OP_REQUEST,
		"d": {
			"requestType": request_type,
			"requestId": request_id,
			"requestData": request_data,
		},
	}
	_send(payload)
	return request_id


func load_video_source(video_path: String, scene_name: String = "", input_name: String = "LifeMovie") -> void:
	if not is_connected_to_obs():
		bridge_error.emit("Conecta primero con OBS.")
		return
	if video_path.is_empty() or not FileAccess.file_exists(video_path):
		bridge_error.emit("El video no existe o no está listo: %s" % video_path)
		return
	var target_scene := scene_name if not scene_name.is_empty() else current_scene
	if target_scene.is_empty() and not scenes.is_empty():
		target_scene = scenes[0]
	var settings := {
		"local_file": video_path.replace("\\", "/"),
		"looping": false,
		"restart_on_activate": true,
		"clear_on_media_end": false,
		"close_when_inactive": false,
	}
	request("CreateInput", {
		"sceneName": target_scene,
		"inputName": input_name,
		"inputKind": "ffmpeg_source",
		"inputSettings": settings,
		"sceneItemEnabled": true,
	})
	# Si ya existía, CreateInput falla y este ajuste lo actualiza igualmente.
	request("SetInputSettings", {
		"inputName": input_name,
		"inputSettings": settings,
		"overlay": true,
	})


func start_stream() -> void:
	request("StartStream")


func stop_stream() -> void:
	request("StopStream")


func start_record() -> void:
	request("StartRecord")


func stop_record() -> void:
	request("StopRecord")


func refresh_scenes() -> void:
	request("GetSceneList")


func _base64_sha256(text: String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(text.to_utf8_buffer())
	return Marshalls.raw_to_base64(context.finish())
