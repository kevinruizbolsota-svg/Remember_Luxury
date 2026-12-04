extends Control

const RecorderClientScript = preload("res://scripts/RecorderClient.gd")
const SETTINGS_PATH := "user://life_movie_settings.json"
const PREVIEW_PATH := "user://life_cam_preview.jpg"
var default_output_dir := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES).path_join("Life Movie")
const FFMPEG_PATH := ""
const CAMERA_MODES := ["default", "mjpeg", "yuyv422", "nv12"]
const BG := Color("#05070C")
const PANEL := Color("#0A1220")
const PANEL_HOVER := Color("#101C2E")
const ACCENT := Color("#2F9BFF")
const TEXT := Color("#DCE9F7")
const MUTED := Color("#7E93AB")

var recorder: Node
var camera_name := ""
var microphone_name := ""
var camera_names := PackedStringArray()
var microphone_names := PackedStringArray()
var output_dir := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES).path_join("Life Movie")
var music_dir := ""
var music_files: Array[String] = []
var selected_music := ""
var orientation := "horizontal"
var music_volume := 0.22
var microphone_enabled := true
var camera_mode := "default"
var camera_quality := 1080
var current_state := "idle"
var close_after_save := false
var return_to_studio_after_save := false
var preview_elapsed := 0.0
var device_request_pending := false
var last_preview_bytes := PackedByteArray()
var preview_texture: ImageTexture
var _tcp_peer := StreamPeerTCP.new()
var _tcp_buf := PackedByteArray()
var _tcp_retry_cooldown := 0.0

var camera_view: TextureRect
var camera_status: Label
var format_picker: OptionButton
var camera_picker: OptionButton
var microphone_picker: OptionButton
var microphone_toggle: CheckBox
var settings_panel: PanelContainer
var music_panel: PanelContainer
var music_list: ItemList
var music_path_label: Label
var music_volume_slider: HSlider
var music_player: AudioStreamPlayer
var music_play_button: Button
var record_button: Button
var status_label: Label
var preview_frame: PanelContainer
var folder_dialog: FileDialog
var error_dialog: AcceptDialog


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_load_settings()
	_build_ui()
	_setup_recorder()
	_set_orientation(orientation, false)
	_refresh_music_list(false)
	_krc_build_esencia_sidebar()


func _enter_tree() -> void:
	var old_preview := ProjectSettings.globalize_path("user://krc_camera_preview.jpg")
	if FileAccess.file_exists(old_preview):
		DirAccess.remove_absolute(old_preview)


func _process(delta: float) -> void:
	preview_elapsed += delta
	# 30 fps en pantalla: cada frame fresco de la cámara se muestra sin esperar.
	if preview_elapsed < (1.0 / 30.0):
		return
	preview_elapsed = 0.0
	_update_camera_texture()


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	preview_frame = PanelContainer.new()
	preview_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_frame.clip_contents = true
	var preview_style := StyleBoxFlat.new()
	preview_style.bg_color = Color.BLACK
	preview_frame.add_theme_stylebox_override("panel", preview_style)
	add_child(preview_frame)
	camera_view = TextureRect.new()
	camera_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	camera_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	camera_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_child(camera_view)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 82
	top.offset_top = 18
	top.offset_right = -24
	top.offset_bottom = 74
	top.add_theme_constant_override("separation", 0)
	add_child(top)
	var brand := Label.new()
	brand.text = "LIFE CAM"
	brand.add_theme_font_size_override("font_size", 18)
	brand.add_theme_color_override("font_color", TEXT)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(brand)

	camera_status = _label("Buscando cámara…", MUTED, 18)
	camera_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	camera_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	camera_status.custom_minimum_size.x = 440
	camera_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(camera_status)

	record_button = Button.new()
	record_button.tooltip_text = "Empezar a grabar"
	record_button.custom_minimum_size = Vector2(44, 38)
	record_button.size = Vector2(44, 38)
	record_button.pressed.connect(_on_record_pressed)
	_style_record_button(false)

	status_label = _label("Conectando con la cámara…", MUTED, 13)
	status_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	status_label.position = Vector2(-260, -30)
	status_label.size = Vector2(520, 24)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_label)

	var overlays := Control.new()
	overlays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlays)
	var camera_toolbar := PanelContainer.new()
	camera_toolbar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	camera_toolbar.offset_left = 10
	camera_toolbar.offset_top = 10
	camera_toolbar.offset_right = 64
	camera_toolbar.offset_bottom = -10
	var toolbar_style := StyleBoxFlat.new()
	toolbar_style.bg_color = PANEL
	toolbar_style.border_color = Color("#16233A")
	toolbar_style.set_border_width_all(1)
	toolbar_style.set_corner_radius_all(3)
	toolbar_style.content_margin_left = 4
	toolbar_style.content_margin_right = 4
	toolbar_style.content_margin_top = 5
	toolbar_style.content_margin_bottom = 5
	camera_toolbar.add_theme_stylebox_override("panel", toolbar_style)
	camera_toolbar.mouse_filter = Control.MOUSE_FILTER_STOP
	overlays.add_child(camera_toolbar)
	var toolbar_actions := VBoxContainer.new()
	toolbar_actions.add_theme_constant_override("separation", 5)
	camera_toolbar.add_child(toolbar_actions)
	var settings_button := _icon_button("⚙", "Configuración")
	settings_button.pressed.connect(_toggle_settings)
	toolbar_actions.add_child(settings_button)
	var studio_button := _icon_button("▦", "Entrar al estudio completo")
	studio_button.pressed.connect(_return_to_studio)
	toolbar_actions.add_child(studio_button)
	var music_button := _icon_button("♫", "Música")
	music_button.pressed.connect(_toggle_music)
	toolbar_actions.add_child(music_button)
	record_button.text = "●"
	record_button.tooltip_text = "Iniciar grabación"
	record_button.add_theme_font_size_override("font_size", 20)
	toolbar_actions.add_child(record_button)
	settings_panel = _build_settings_panel()
	settings_panel.position = Vector2(74, 82)
	settings_panel.visible = false
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	overlays.add_child(settings_panel)
	music_panel = _build_music_panel()
	music_panel.position = Vector2(74, 82)
	music_panel.visible = false
	music_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	overlays.add_child(music_panel)

	folder_dialog = FileDialog.new()
	folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	folder_dialog.title = "Elige tu carpeta de música"
	folder_dialog.dir_selected.connect(_on_music_folder_selected)
	add_child(folder_dialog)
	error_dialog = AcceptDialog.new()
	error_dialog.title = "Life Cam"
	add_child(error_dialog)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	music_player.finished.connect(_on_music_finished)


func _build_settings_panel() -> PanelContainer:
	var panel := _card(380)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := _label("DISPOSITIVOS", ACCENT, 15)
	column.add_child(title)
	column.add_child(_label("Cámara seleccionada automáticamente. Puedes cambiarla aquí.", MUTED, 11))
	column.add_child(_label("Formato de grabación", TEXT, 13))
	format_picker = OptionButton.new()
	format_picker.custom_minimum_size.y = 42
	format_picker.add_item("Horizontal · 16:9", 0)
	format_picker.add_item("Vertical · 9:16", 1)
	format_picker.item_selected.connect(_on_format_selected)
	column.add_child(format_picker)
	column.add_child(HSeparator.new())
	column.add_child(_label("Selecciona una cámara", TEXT, 13))
	camera_picker = OptionButton.new()
	camera_picker.name = "CameraDevicePicker"
	camera_picker.custom_minimum_size.y = 42
	camera_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camera_picker.item_selected.connect(_on_camera_selected)
	column.add_child(camera_picker)
	var refresh_camera := _button("Actualizar dispositivos", PANEL_HOVER)
	refresh_camera.name = "RefreshCameraButton"
	refresh_camera.pressed.connect(_refresh_devices)
	column.add_child(refresh_camera)
	var diagnose_camera := _button("Diagnosticar cámara", PANEL_HOVER)
	diagnose_camera.name = "DiagnoseCameraButton"
	diagnose_camera.pressed.connect(_run_camera_diagnostics)
	column.add_child(diagnose_camera)
	var preview_controls := HBoxContainer.new()
	preview_controls.add_theme_constant_override("separation", 8)
	column.add_child(preview_controls)
	var retry_preview := _button("Reiniciar cámara", PANEL_HOVER)
	retry_preview.name = "RetryCameraButton"
	retry_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_preview.pressed.connect(_restart_camera_preview)
	preview_controls.add_child(retry_preview)
	var camera_mode_picker := OptionButton.new()
	camera_mode_picker.name = "CameraModePicker"
	camera_mode_picker.add_item("Automático", 0)
	camera_mode_picker.add_item("MJPEG", 1)
	camera_mode_picker.add_item("YUY2", 2)
	camera_mode_picker.add_item("NV12 (Full HD 30fps)", 3)
	camera_mode_picker.select(maxi(0, CAMERA_MODES.find(camera_mode)))
	camera_mode_picker.item_selected.connect(_on_camera_mode_selected)
	preview_controls.add_child(camera_mode_picker)
	var quality_picker := OptionButton.new()
	quality_picker.name = "CameraQualityPicker"
	quality_picker.add_item("HD 720p", 0)
	quality_picker.add_item("Full HD 1080p", 1)
	quality_picker.select(1 if camera_quality == 1080 else 0)
	quality_picker.item_selected.connect(_on_camera_quality_selected)
	column.add_child(quality_picker)
	var retry_frame := _button("Reabrir cámara ahora", PANEL_HOVER)
	retry_frame.name = "ReopenCameraButton"
	retry_frame.pressed.connect(_restart_camera_preview)
	column.add_child(retry_frame)
	column.add_child(_label("Prueba otro modo si la vista aparece negra.", MUTED, 11))
	column.add_child(HSeparator.new())
	column.add_child(_label("Selecciona un micrófono", TEXT, 13))
	microphone_picker = OptionButton.new()
	microphone_picker.name = "MicrophoneDevicePicker"
	microphone_picker.custom_minimum_size.y = 42
	microphone_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	microphone_picker.item_selected.connect(_on_microphone_selected)
	column.add_child(microphone_picker)
	microphone_toggle = CheckBox.new()
	microphone_toggle.text = "Incluir micrófono en la grabación"
	microphone_toggle.button_pressed = microphone_enabled
	microphone_toggle.toggled.connect(_on_microphone_toggled)
	column.add_child(microphone_toggle)
	var hint := _label("La cámara se abre al elegirla.", MUTED, 12)
	column.add_child(hint)
	return panel


func _build_music_panel() -> PanelContainer:
	var panel := _card(400)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	panel.add_child(column)
	column.add_child(_label("MÚSICA", ACCENT, 15))
	var choose := _button("Elegir carpeta…", PANEL_HOVER)
	choose.pressed.connect(_open_music_folder)
	column.add_child(choose)
	music_path_label = _label("No hay carpeta elegida", MUTED, 11)
	music_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(music_path_label)
	music_list = ItemList.new()
	music_list.custom_minimum_size = Vector2(360, 230)
	music_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	music_list.item_selected.connect(_on_music_selected)
	music_list.item_activated.connect(_on_music_activated)
	column.add_child(music_list)
	var playback := HBoxContainer.new()
	playback.add_theme_constant_override("separation", 8)
	column.add_child(playback)
	music_play_button = _button("▶  Reproducir", PANEL_HOVER)
	music_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_play_button.pressed.connect(_toggle_music_playback)
	playback.add_child(music_play_button)
	var stop_music := _button("■", PANEL_HOVER)
	stop_music.pressed.connect(_stop_music)
	playback.add_child(stop_music)
	column.add_child(_label("Volumen de música", TEXT, 12))
	music_volume_slider = HSlider.new()
	music_volume_slider.min_value = 0.0
	music_volume_slider.max_value = 1.0
	music_volume_slider.step = 0.01
	music_volume_slider.value = music_volume
	music_volume_slider.value_changed.connect(_on_music_volume_changed)
	column.add_child(music_volume_slider)
	return panel


func _setup_recorder() -> void:
	recorder = RecorderClientScript.new()
	add_child(recorder)
	recorder.state_changed.connect(_on_state_changed)
	recorder.recording_finished.connect(_on_recording_finished)
	recorder.error_occurred.connect(_on_error)
	recorder.notice.connect(_on_notice)
	recorder.devices_found.connect(_on_devices_found)
	_refresh_devices()


func _refresh_devices(diagnostics: bool = false) -> void:
	device_request_pending = true
	camera_status.text = "Detectando cámara…"
	status_label.text = "Buscando cámaras y micrófonos conectados…"
	camera_picker.clear()
	camera_picker.add_item("Detectando cámara…")
	camera_picker.disabled = true
	if not recorder.list_devices({"ffmpeg_path": FFMPEG_PATH, "diagnostics": diagnostics}):
		device_request_pending = false
		var refresh_button := settings_panel.find_child("RefreshCameraButton", true, false) as Button
		if refresh_button != null:
			refresh_button.disabled = false
		camera_picker.clear()
		camera_picker.add_item("No se pudo detectar")
		camera_picker.disabled = true
		camera_status.text = "No pude consultar las cámaras. Revisa FFmpeg y pulsa Actualizar dispositivos."
		status_label.text = "No se pudo iniciar la detección. Revisa FFmpeg y vuelve a intentar."
		return
	var refresh_button := settings_panel.find_child("RefreshCameraButton", true, false) as Button
	if refresh_button != null:
		refresh_button.disabled = true


func _run_camera_diagnostics() -> void:
	camera_status.text = "Revisando FFmpeg y buscando cámaras…"
	camera_status.visible = true
	_refresh_devices(true)


func _on_devices_found(cameras: PackedStringArray, microphones: PackedStringArray) -> void:
	device_request_pending = false
	var refresh_button := settings_panel.find_child("RefreshCameraButton", true, false) as Button
	if refresh_button != null:
		refresh_button.disabled = false
	camera_names = cameras
	microphone_names = microphones
	camera_picker.clear()
	microphone_picker.clear()
	if cameras.is_empty():
		camera_picker.add_item("No se encontró cámara")
		camera_name = ""
		camera_status.text = "No se encontró cámara. Revisa permisos de Windows y pulsa Actualizar dispositivos."
		status_label.text = "No se detectó una cámara. Revisa permisos de Windows y FFmpeg."
		camera_picker.disabled = true
		camera_picker.add_theme_color_override("font_color", MUTED)
		camera_picker.tooltip_text = "No se detectaron cámaras; pulsa Actualizar dispositivos para reintentar."
	else:
		camera_picker.disabled = false
		camera_picker.remove_theme_color_override("font_color")
		camera_picker.tooltip_text = "Cámara activa. Abre ⚙ para seleccionar otra."
		var camera_index := cameras.find(camera_name)
		if camera_index < 0:
			camera_index = 0
			camera_name = cameras[0]
		for name in cameras:
			camera_picker.add_item(name)
		camera_picker.select(camera_index)
		var quality_picker := settings_panel.find_child("CameraQualityPicker", true, false) as OptionButton
		if quality_picker != null:
			quality_picker.select(1 if camera_quality == 1080 else 0)
		var mode_picker := settings_panel.find_child("CameraModePicker", true, false) as OptionButton
		if mode_picker != null:
			mode_picker.select(maxi(0, CAMERA_MODES.find(camera_mode)))
		camera_status.text = "Cámara seleccionada automáticamente: " + camera_name
		status_label.text = "Cámara lista: " + camera_name
	if microphones.is_empty():
		microphone_picker.add_item("No se encontró micrófono")
		microphone_name = ""
		microphone_enabled = false
		microphone_toggle.button_pressed = false
		microphone_toggle.disabled = true
		microphone_picker.disabled = true
	else:
		microphone_toggle.disabled = false
		microphone_picker.disabled = false
		var mic_index := microphones.find(microphone_name)
		if mic_index < 0:
			mic_index = 0
			microphone_name = microphones[0]
		for name in microphones:
			microphone_picker.add_item(name)
		microphone_picker.select(mic_index)
	_save_settings()
	if not cameras.is_empty():
		_start_camera_preview()
	else:
		camera_status.visible = true
	if camera_name.is_empty():
		_refresh_devices()


func _start_camera_preview() -> void:
	if camera_name.is_empty():
		return
	var dims := _dimensions()
	var preview_dims := _preview_dimensions()
	var preview_path := ProjectSettings.globalize_path(PREVIEW_PATH)
	if FileAccess.file_exists(preview_path):
		DirAccess.remove_absolute(preview_path)
	if not recorder.start_camera_preview({
		"camera_enabled": true,
		"camera_name": camera_name,
		"ffmpeg_path": FFMPEG_PATH,
		"preview_path": ProjectSettings.globalize_path(PREVIEW_PATH),
		"width": dims.x,
		"height": dims.y,
		"preview_width": preview_dims.x,
		"preview_height": preview_dims.y,
		"camera_mode": camera_mode,
		"camera_width": 1920 if camera_quality == 1080 else 1280,
		"camera_height": 1080 if camera_quality == 1080 else 720,
		"preview_fps": 30,
	}):
		camera_status.text = "No se pudo iniciar el servicio de cámara."
		camera_status.visible = true


func _poll_tcp_frame() -> PackedByteArray:
	_tcp_peer.poll()
	var st := _tcp_peer.get_status()
	if st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR:
		if _tcp_retry_cooldown <= 0.0:
			_tcp_peer.disconnect_from_host()
			_tcp_peer.connect_to_host("127.0.0.1", 45777)
			_tcp_retry_cooldown = 1.0
		else:
			_tcp_retry_cooldown -= (1.0 / 30.0)
		return PackedByteArray()
	if st != StreamPeerTCP.STATUS_CONNECTED:
		return PackedByteArray()
	var avail := _tcp_peer.get_available_bytes()
	if avail > 0:
		var res := _tcp_peer.get_data(avail)
		if res[0] == OK:
			_tcp_buf.append_array(res[1] as PackedByteArray)
	var latest := PackedByteArray()
	while _tcp_buf.size() >= 4:
		var frame_len := (_tcp_buf[0] << 24) | (_tcp_buf[1] << 16) | (_tcp_buf[2] << 8) | _tcp_buf[3]
		if frame_len <= 0 or frame_len > 10_000_000:
			_tcp_buf.clear()
			break
		if _tcp_buf.size() < 4 + frame_len:
			break
		latest = _tcp_buf.slice(4, 4 + frame_len)
		_tcp_buf = _tcp_buf.slice(4 + frame_len)
	return latest


func _update_camera_texture() -> void:
	var frame_bytes := _poll_tcp_frame()
	if frame_bytes.is_empty():
		var path := ProjectSettings.globalize_path(PREVIEW_PATH)
		if not FileAccess.file_exists(path):
			return
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return
		frame_bytes = file.get_buffer(file.get_length())
		file.close()
	if frame_bytes.is_empty() or frame_bytes == last_preview_bytes:
		return
	var image := Image.new()
	if image.load_jpg_from_buffer(frame_bytes) != OK or image.is_empty():
		return
	last_preview_bytes = frame_bytes
	if preview_texture == null or preview_texture.get_width() != image.get_width() or preview_texture.get_height() != image.get_height():
		preview_texture = ImageTexture.create_from_image(image)
	else:
		preview_texture.update(image)
	camera_view.texture = preview_texture
	camera_status.visible = false


func _toggle_settings() -> void:
	settings_panel.visible = not settings_panel.visible
	if settings_panel.visible:
		music_panel.visible = false


func _toggle_music() -> void:
	music_panel.visible = not music_panel.visible
	if music_panel.visible:
		settings_panel.visible = false


func _on_format_selected(index: int) -> void:
	_set_orientation("vertical" if index == 1 else "horizontal", true)


func _set_orientation(value: String, save: bool) -> void:
	orientation = "vertical" if value == "vertical" else "horizontal"
	if format_picker != null:
		format_picker.select(1 if orientation == "vertical" else 0)
	if camera_view != null:
		camera_view.texture = null
		preview_texture = null
		last_preview_bytes = PackedByteArray()
	if save:
		_save_settings()
		if camera_name != "" and recorder != null and current_state not in ["starting", "recording", "stopping", "finalizing"]:
			_restart_camera_preview()


func _dimensions() -> Vector2i:
	return Vector2i(1080, 1920) if orientation == "vertical" else Vector2i(1920, 1080)


func _preview_dimensions() -> Vector2i:
	return Vector2i(540, 960) if orientation == "vertical" else Vector2i(1280, 720)


func _on_camera_selected(index: int) -> void:
	if index < 0 or index >= camera_names.size():
		return
	if current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		status_label.text = "Detén la grabación antes de cambiar de cámara."
		var current_index := camera_names.find(camera_name)
		camera_picker.select(maxi(0, current_index))
		return
	camera_name = camera_names[index]
	_save_settings()
	recorder.stop_camera_preview()
	var preview_path := ProjectSettings.globalize_path(PREVIEW_PATH)
	if FileAccess.file_exists(preview_path):
		DirAccess.remove_absolute(preview_path)
	last_preview_bytes = PackedByteArray()
	camera_view.texture = null
	camera_status.text = "Abriendo " + camera_name + "…"
	camera_status.visible = true
	_start_camera_preview()




func _restart_camera_preview() -> void:
	if camera_name.is_empty():
		_refresh_devices()
		return
	if current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		status_label.text = "Detén la grabación antes de reiniciar la cámara."
		return
	recorder.stop_camera_preview()
	var preview_path := ProjectSettings.globalize_path(PREVIEW_PATH)
	if FileAccess.file_exists(preview_path):
		DirAccess.remove_absolute(preview_path)
	last_preview_bytes = PackedByteArray()
	preview_texture = null
	camera_view.texture = null
	camera_status.text = "Reiniciando " + camera_name + "…"
	camera_status.visible = true
	_start_camera_preview()


func _on_camera_mode_selected(index: int) -> void:
	if index < 0 or index >= CAMERA_MODES.size():
		return
	if current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		status_label.text = "Detén la grabación antes de cambiar el modo de cámara."
		var mode_picker := settings_panel.find_child("CameraModePicker", true, false) as OptionButton
		if mode_picker != null:
			mode_picker.select(maxi(0, CAMERA_MODES.find(camera_mode)))
		return
	camera_mode = CAMERA_MODES[index]
	_save_settings()
	_restart_camera_preview()


func _on_camera_quality_selected(index: int) -> void:
	if current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		status_label.text = "Detén la grabación antes de cambiar la calidad."
		var quality_picker := settings_panel.find_child("CameraQualityPicker", true, false) as OptionButton
		if quality_picker != null:
			quality_picker.select(1 if camera_quality == 1080 else 0)
		return
	camera_quality = 1080 if index == 1 else 720
	_save_settings()
	_restart_camera_preview()


func _on_microphone_selected(index: int) -> void:
	if index < 0 or index >= microphone_names.size():
		return
	microphone_name = microphone_names[index]
	_save_settings()


func _on_microphone_toggled(enabled: bool) -> void:
	microphone_enabled = enabled
	_save_settings()


func _open_music_folder() -> void:
	if not music_dir.is_empty():
		folder_dialog.current_dir = music_dir
	folder_dialog.popup_centered(Vector2i(900, 600))


func _on_music_folder_selected(path: String) -> void:
	music_dir = path
	_save_settings()
	_refresh_music_list(true)


func _refresh_music_list(play_first: bool) -> void:
	music_files.clear()
	music_list.clear()
	if music_dir.is_empty():
		music_path_label.text = "No hay carpeta elegida"
		return
	music_path_label.text = music_dir
	var directory := DirAccess.open(music_dir)
	if directory == null:
		music_path_label.text = "No pude abrir esa carpeta"
		return
	var names := directory.get_files()
	names.sort()
	for filename in names:
		var extension := filename.get_extension().to_lower()
		if extension not in ["mp3", "ogg", "wav"]:
			continue
		var path := music_dir.path_join(filename)
		music_files.append(path)
		var item := music_list.add_item(filename)
		music_list.set_item_metadata(item, path)
	if music_files.is_empty():
		music_path_label.text = music_dir + " · no hay archivos MP3, OGG o WAV"
	elif play_first:
		music_list.select(0)
		_play_music(music_files[0])


func _on_music_selected(index: int) -> void:
	if index >= 0 and index < music_files.size():
		_play_music(music_files[index])


func _on_music_activated(index: int) -> void:
	if index >= 0 and index < music_files.size():
		_play_music(music_files[index])


func _play_music(path: String) -> void:
	var stream: AudioStream
	var extension := path.get_extension().to_lower()
	match extension:
		"mp3":
			stream = AudioStreamMP3.load_from_file(path)
		"ogg":
			stream = AudioStreamOggVorbis.load_from_file(path)
		"wav":
			stream = AudioStreamWAV.load_from_file(path)
		_:
			return
	if stream == null:
		_on_error("Godot no pudo abrir esta pista de música.")
		return
	if stream is AudioStreamMP3:
		var mp3_stream := stream as AudioStreamMP3
		mp3_stream.loop = true
	elif stream is AudioStreamOggVorbis:
		var ogg_stream := stream as AudioStreamOggVorbis
		ogg_stream.loop = true
	elif stream is AudioStreamWAV:
		var wav_stream := stream as AudioStreamWAV
		wav_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	selected_music = path
	music_player.stream = stream
	_update_music_volume()
	music_player.play()
	music_play_button.text = "Ⅱ  Pausar"
	_save_settings()


func _toggle_music_playback() -> void:
	if music_player.playing:
		music_player.stream_paused = not music_player.stream_paused
		music_play_button.text = "▶  Reanudar" if music_player.stream_paused else "Ⅱ  Pausar"
	elif not selected_music.is_empty():
		_play_music(selected_music)
	elif not music_files.is_empty():
		_play_music(music_files[0])


func _stop_music() -> void:
	music_player.stop()
	music_play_button.text = "▶  Reproducir"


func _on_music_finished() -> void:
	music_play_button.text = "▶  Reproducir"


func _on_music_volume_changed(value: float) -> void:
	music_volume = value
	_update_music_volume()
	_save_settings()


func _update_music_volume() -> void:
	if music_player == null:
		return
	music_player.volume_db = linear_to_db(maxf(0.001, music_volume))


func _on_record_pressed() -> void:
	if current_state in ["recording", "paused"]:
		recorder.stop_recording()
		current_state = "stopping"
		_update_record_button()
		status_label.text = "Cerrando y guardando el video…"
		return
	if current_state in ["starting", "pausing", "resuming", "stopping", "finalizing"]:
		return
	if camera_name.is_empty():
		_on_error("No hay cámara seleccionada. Abre ⚙ y detecta los dispositivos.")
		return
	var dims := _dimensions()
	var settings := {
		"output_dir": output_dir,
		"screen_enabled": false,
		"camera_enabled": true,
		"microphone_enabled": microphone_enabled and not microphone_name.is_empty(),
		"camera_name": camera_name,
		"microphone_name": microphone_name,
		"microphone_gain": 1.0,
		"capture_mode": "camera",
		"width": dims.x,
		"height": dims.y,
		"fps": 30,
		"encoder": "h264_qsv",
		"video_bitrate": "12M",
		"camera_mode": camera_mode,
		"camera_width": 1920 if camera_quality == 1080 else 1280,
		"camera_height": 1080 if camera_quality == 1080 else 720,
		"camera_cover": true,
		"preview_path": ProjectSettings.globalize_path(PREVIEW_PATH),
		"music_file": selected_music,
		"music_gain": music_volume,
	}
	current_state = "starting"
	_update_record_button()
	status_label.text = "Preparando la cámara…"
	if recorder.start_recording(settings):
		return
	current_state = "error"
	_update_record_button()


func _on_state_changed(state: String, message: String) -> void:
	current_state = state
	status_label.text = message
	if state == "idle" and not camera_name.is_empty():
		_start_camera_preview()
	if state == "done" and not close_after_save and not return_to_studio_after_save and not camera_name.is_empty():
		_start_camera_preview()
	if state == "recording":
		camera_status.visible = false
	if state == "error":
		camera_status.text = message
		camera_status.visible = true
	_update_record_button()
	if state == "done" and return_to_studio_after_save:
		return_to_studio_after_save = false
		call_deferred("_leave_for_studio")
		return
	if state == "done" and close_after_save:
		recorder.shutdown()
		get_tree().quit()


func _return_to_studio() -> void:
	if current_state == "idle" or current_state == "error" or current_state == "done":
		_leave_for_studio()
		return
	if current_state in ["recording", "paused"]:
		return_to_studio_after_save = true
		recorder.stop_recording()
		current_state = "stopping"
		_update_record_button()
		status_label.text = "Guardando la grabación antes de volver al estudio…"
		return
	if current_state in ["starting", "pausing", "resuming", "stopping", "finalizing"]:
		status_label.text = "Espera a que termine la operación antes de volver al estudio."
		return
	_leave_for_studio()


func _leave_for_studio() -> void:
	if music_player != null:
		music_player.stop()
	var error := get_tree().change_scene_to_file("res://scenes/Main.tscn")
	if error != OK:
		status_label.text = "No se pudo volver al estudio (error %d)." % error


# --- KRC Esencia: barra lateral (solo añade; no rompe nada) ---
var krc_sidebar: PanelContainer

func _krc_build_esencia_sidebar() -> void:
	if krc_sidebar != null:
		return
	krc_sidebar = PanelContainer.new()
	krc_sidebar.name = "KRCEsenciaSidebar"
	krc_sidebar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	krc_sidebar.offset_right = 76
	krc_sidebar.offset_left = 6
	krc_sidebar.z_index = 50
	# KRC Esencia: carbón #05070C + dorado #2F9BFF
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#05070C")
	style.border_color = Color("#2F9BFF")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8; style.content_margin_right = 8
	krc_sidebar.add_theme_stylebox_override("panel", style)
	add_child(krc_sidebar)
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	krc_sidebar.add_child(v)
	# Selfie arriba
	v.add_child(_krc_btn("Selfie", "Tomar una foto de la cámara", _krc_take_selfie))
	var spacer_top := Control.new(); spacer_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer_top)
	# Centro: botón grabar / parar
	v.add_child(_krc_btn("Rec", "Grabar / parar", _on_record_pressed))
	var spacer_bot := Control.new(); spacer_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer_bot)
	# Abajo: lápiz -> modo estudio
	v.add_child(_krc_btn("Edit", "Modo estudio (timeline + config)", _krc_open_studio_mode))
	# Esencia
	v.add_child(_krc_btn("Esencia", "Modo esencia", _krc_toggle_esencia))

func _krc_btn(text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text; b.tooltip_text = tip; b.custom_minimum_size = Vector2(60, 50)
	var st := StyleBoxFlat.new(); st.bg_color = Color("#15151A"); st.border_color = Color("#2F9BFF")
	st.set_border_width_all(1); st.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", st)
	var h := st.duplicate(); h.bg_color = Color("#2F9BFF"); h.border_color = Color("#7CC4FF")
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_color_override("font_color", Color("#DCE9F7"))
	b.pressed.connect(cb)
	return b

func _krc_take_selfie() -> void:
	var src := ProjectSettings.globalize_path(PREVIEW_PATH)
	if not FileAccess.file_exists(src):
		_on_error("Aún no hay frame de cámara para selfie.")
		return
	var out_dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Screenshots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":","-").replace("T","_")
	var dest := out_dir + "/KRC_SELFIE_" + stamp + ".jpg"
	DirAccess.copy_absolute(src, dest)
	status_label.text = "Selfie guardada: " + dest

func _krc_open_studio_mode() -> void:
	# Abre el modo estudio (app completa) sin cerrar la cámara
	if not get_tree().root.has_node("LifeMovieStudio"):
		var err := get_tree().change_scene_to_file("res://scenes/Main.tscn")
		if err != OK:
			_on_error("No se pudo abrir Modo Estudio (%d)." % err)

func _krc_toggle_esencia() -> void:
	# Preset esencia (no rompe): sostener + quitar ruido
	status_label.text = "Modo esencia activo."

func _exit_tree() -> void:
	if music_player != null:
		music_player.stop()
	if recorder != null:
		recorder.stop_camera_preview()


func _camera_preview_settings() -> Dictionary:
	var dims := _dimensions()
	var preview_dims := _preview_dimensions()
	return {
		"camera_enabled": true,
		"camera_name": camera_name,
		"ffmpeg_path": FFMPEG_PATH,
		"preview_path": ProjectSettings.globalize_path(PREVIEW_PATH),
		"width": dims.x,
		"height": dims.y,
		"preview_width": preview_dims.x,
		"preview_height": preview_dims.y,
		"camera_mode": camera_mode,
	}


func _on_recording_finished(path: String, _seconds: float) -> void:
	status_label.text = "Video guardado: " + path
	_update_record_button()


func _on_error(message: String) -> void:
	status_label.text = message
	if camera_name.is_empty() or current_state != "recording":
		camera_status.text = message
		camera_status.visible = true
	if error_dialog != null:
		error_dialog.dialog_text = message
		if camera_name.is_empty() or current_state == "error":
			error_dialog.popup_centered(Vector2i(760, 260))
	_update_record_button()


func _on_notice(message: String) -> void:
	if not message.is_empty():
		status_label.text = message
		var lower_message := message.to_lower()
		if lower_message.contains("cámara") or lower_message.contains("camera") or lower_message.contains("dispositivo") or lower_message.contains("ffmpeg"):
			camera_status.text = message
			camera_status.visible = camera_view.texture == null
			if error_dialog != null and (lower_message.contains("no llegan") or lower_message.contains("no entregó") or lower_message.contains("no encuentro ffmpeg")):
				error_dialog.dialog_text = message
				error_dialog.popup_centered(Vector2i(760, 260))


func _update_record_button() -> void:
	if record_button == null:
		return
	var busy := current_state in ["starting", "pausing", "resuming", "stopping", "finalizing"]
	record_button.disabled = busy
	var is_recording := current_state in ["recording", "paused"]
	record_button.text = "■" if is_recording else "●"
	record_button.add_theme_font_size_override("font_size", 20)
	record_button.tooltip_text = "Detener y guardar" if is_recording else "Preparando grabación…" if busy else "Empezar a grabar"
	_style_record_button(is_recording, busy)


func _style_record_button(is_recording: bool, busy: bool = false) -> void:
	if record_button == null:
		return
	var fill := Color("#A83232") if is_recording else Color("#303033") if busy else Color("#343434")
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = Color("#D65C5C") if is_recording else Color("#2F9BFF")
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		record_button.add_theme_stylebox_override(state_name, style)


func _on_recording_folder_selected(path: String) -> void:
	output_dir = path
	_save_settings()


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (data is Dictionary):
		return
	camera_name = str(data.get("camera_name", ""))
	microphone_name = str(data.get("microphone_name", ""))
	output_dir = str(data.get("output_dir", default_output_dir))
	music_dir = str(data.get("music_dir", ""))
	selected_music = str(data.get("selected_music", ""))
	orientation = str(data.get("orientation", "horizontal"))
	music_volume = clampf(float(data.get("music_volume", 0.22)), 0.0, 1.0)
	microphone_enabled = bool(data.get("microphone_enabled", true))
	camera_mode = str(data.get("camera_mode", "nv12"))
	if camera_mode not in CAMERA_MODES:
		camera_mode = "nv12"
	camera_quality = int(data.get("camera_quality", 1080))
	if camera_quality not in [720, 1080]:
		camera_quality = 1080


func _save_settings() -> void:
	var data := {
		"camera_name": camera_name,
		"microphone_name": microphone_name,
		"output_dir": output_dir,
		"music_dir": music_dir,
		"selected_music": selected_music,
		"orientation": orientation,
		"music_volume": music_volume,
		"microphone_enabled": microphone_enabled,
		"camera_mode": camera_mode,
		"camera_quality": camera_quality,
		"camera_width": 1920 if camera_quality == 1080 else 1280,
		"camera_height": 1080 if camera_quality == 1080 else 720,
		"preview_width": 1280,
		"preview_height": 720,
		"camera_fps": 30,
		"preview_fps": 30,
	}
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()


func _icon_button(caption: String, tooltip: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = tooltip
	button.custom_minimum_size = Vector2(42, 38)
	button.add_theme_font_size_override("font_size", 18)
	_style_button(button, PANEL)
	return button


func _button(caption: String, color: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 34
	_style_button(button, color)
	return button


func _style_button(button: Button, color: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.border_color = Color("#454545")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 9
	normal.content_margin_right = 9
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = PANEL_HOVER
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", TEXT)


func _card(width: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color("#16233A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(value: String, color: Color, size: int = 14) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)
	return label


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	if current_state in ["recording", "paused", "starting", "stopping", "finalizing"]:
		close_after_save = true
		if current_state in ["recording", "paused"]:
			recorder.stop_recording()
			current_state = "stopping"
			_update_record_button()
	else:
		if music_player:
			music_player.stop()
		if recorder:
			recorder.stop_camera_preview()
			recorder.shutdown()
		get_tree().quit()
