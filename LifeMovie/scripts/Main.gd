extends Control

const RecorderClientScript = preload("res://scripts/RecorderClient.gd")
const TimelineMediaTileScript = preload("res://scripts/TimelineMediaTile.gd")
const TimelineFolderTileScript = preload("res://scripts/TimelineFolderTile.gd")
const TimelineTransitionTileScript = preload("res://scripts/TimelineTransitionTile.gd")
const TimelineDropTargetScript = preload("res://scripts/TimelineDropTarget.gd")
const ObsBridgeScript = preload("res://scripts/ObsBridge.gd")
const ImageStudioScript = preload("res://scripts/ImageStudio.gd")
const PinselArtLauncher = preload("res://scripts/PinselArt.gd")
const BG := Color("#121318")
const PANEL := Color("#1A1C23")
const PANEL_2 := Color("#22252F")
const ACCENT := Color("#00D4FF")
const TEXT := Color("#F1F5F9")
const MUTED := Color("#94A3B8")
var default_output_dir := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
const SETTINGS_PATH := "user://studio_settings.json"
const CAMERA_PREVIEW_PATH := "user://krc_camera_preview.jpg"
const FFMPEG_PATH := ""
const CAMERA_NAME := "Integrated Camera"
const MIC_NAME := "Varios micrófonos (Realtek(R) Audio)"
const MUSIC_EXTENSIONS := ["mp3", "ogg", "wav"]
const VIDEO_EXTENSIONS := ["mp4", "mov", "mkv", "avi", "webm"]
const TIMELINE_BASE_PX_PER_SECOND := 24.0
const TIMELINE_TRACK_HEIGHT := 72.0
const TIMELINE_MIN_DURATION := 0.5
const TIMELINE_INITIAL_WIDTH := 2400.0
const TIMELINE_SNAP_THRESHOLD_PX := 10.0
const TIMELINE_MIN_ZOOM := 0.35
const TIMELINE_MAX_ZOOM := 8.0

var timeline_px_per_second := TIMELINE_BASE_PX_PER_SECOND
var timeline_zoom := 1.0
var timeline_snap_enabled := true
var timeline_zoom_label: Label
var timeline_zoom_slider: HSlider
var render_progress: ProgressBar
var render_status_label: Label
var render_button: Button
var timeline_library_columns := 2
var library_width := 390.0
var library_resizing := false
var timeline_drag_pending := false
var timeline_drag_press_pos := Vector2.ZERO
var timeline_preview_timer: Timer
var krc_theme: Theme
var image_studio: Control
var obs_bridge: Node
var obs_host_edit: LineEdit
var obs_port_spin: SpinBox
var obs_password_edit: LineEdit
var obs_status_label: Label
var obs_scene_picker: OptionButton
var obs_stream_button: Button
var obs_record_button: Button
var obs_connect_button: Button
var obs_video_button: Button
var obs_host := "127.0.0.1"
var obs_port := 4455
var obs_password := ""
var obs_publish_pending := false

var recorder: Node
var current_state := "idle"
var active_seconds := 0.0
var current_output := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
var camera_name := CAMERA_NAME
var microphone_name := MIC_NAME
var camera_device_names := PackedStringArray([CAMERA_NAME])
var microphone_device_names := PackedStringArray([MIC_NAME])
var output_edit: LineEdit
var scene_list: ItemList
var scene_management_buttons: Array[Button] = []
var screen_source: CheckBox
var camera_source: CheckBox
var mic_source: CheckBox
var profile_picker: OptionButton
var profile_name_edit: LineEdit
var save_profile_button: Button
var camera_picker: OptionButton
var mic_picker: OptionButton
var refresh_devices_button: Button
var mic_gain_slider: HSlider
var mic_gain_label: Label
var camera_scale_slider: HSlider
var camera_scale_label: Label
var preview_canvas: Control
var screen_texture: TextureRect
var screen_image_texture: ImageTexture
var camera_frame: PanelContainer
var camera_texture: TextureRect
var camera_image_texture: ImageTexture
var camera_placeholder: Label
var camera_drag_help: Label
var preview_message: Label
var status_label: Label
var timer_label: Label
var start_button: Button
var stop_button: Button
var pause_button: Button
var save_button: Button
var delete_button: Button
var edit_button: Button
var settings_panel: PanelContainer
var timeline_panel: PanelContainer
var timeline_toggle_button: Button
var timeline_share_button: Button
var complete_video_button: Button
var share_dialog: AcceptDialog
var share_webhook_edit: LineEdit
var share_title_edit: LineEdit
var share_description_edit: TextEdit
var share_tone_picker: OptionButton
var share_status_label: Label
var share_result_text: TextEdit
var share_publish_button: Button
var share_video_publish_button: Button
var share_network_checks: Dictionary = {}
var share_webhook_url := ""
var completed_video_path := ""
var completed_video_ready := false
var timeline_main_label: Label
var timeline_intro_label: Label
var timeline_outro_label: Label
var timeline_scrub_slider: HSlider
var timeline_scrub_label: Label
var timeline_image_label: Label
var timeline_audio_label: Label
var timeline_image_path := ""
var timeline_audio_path := ""
var timeline_image_dialog: FileDialog
var timeline_audio_dialog: FileDialog
var timeline_fade_toggle: CheckButton
var timeline_transition_buttons: Array[Button] = []
var timeline_canvas: Control
var timeline_ruler: Control
var timeline_tracks_area: Control
var timeline_preview_panel: PanelContainer
var timeline_preview_texture: TextureRect
var timeline_video_player: VideoStreamPlayer
var timeline_overlay_texture: TextureRect
var timeline_preview_placeholder: Label
var timeline_preview_time_label: Label
var timeline_preview_audio_label: Label
var timeline_play_button: Button
var timeline_stop_button: Button
var timeline_export_button: Button
var timeline_audio_player: AudioStreamPlayer
var timeline_playhead_line: ColorRect
var timeline_playhead_time := 0.0
var timeline_preview_request_id := 0
var timeline_preview_pending_entry: Dictionary = {}
var timeline_preview_pending_offset := 0.0
var timeline_media_bin: HBoxContainer
var timeline_media_bin_scroll: ScrollContainer
var timeline_transition_bin: HBoxContainer
var timeline_transition_bin_scroll: ScrollContainer
var sources_bin: VBoxContainer
var sources_bin_scroll: ScrollContainer
var timeline_library_mode := "media"
var timeline_media_library: Array[Dictionary] = []
var timeline_media_tiles: Array[Control] = []
var filesystem_path := ""
var filesystem_browser_panel: PanelContainer
var filesystem_browser_scroll: ScrollContainer
var filesystem_path_label: Label
var filesystem_folders: GridContainer
var filesystem_media_grid: GridContainer
var filesystem_status_label: Label
var filesystem_search: LineEdit
var timeline_proxy_request_id := 0
var timeline_active_video_id := -1
var timeline_active_audio_id := -1
var timeline_is_playing := false
var timeline_proxy_paths: Dictionary = {}
var timeline_proxy_source_start := 0.0
var timeline_proxy_source_end := 0.0
var timeline_proxy_pending_key := ""
var timeline_image_textures: Dictionary = {}
var timeline_video_entry_cache: Dictionary = {}
var timeline_scroll: ScrollContainer
var timeline_import_dialog: FileDialog
var krc_export_picker: FileDialog
var krc_export_picker_mode := "compress"
var timeline_delete_button: Button
var timeline_split_button: Button
var timeline_track_labels: VBoxContainer
var timeline_add_buttons: Dictionary = {}
var timeline_lane_backgrounds: Array[ColorRect] = []
var timeline_transition_nodes: Array[Control] = []
var timeline_clip_data: Array[Dictionary] = []
var timeline_clip_serial := 0
var timeline_selected_clip_id := -1
var timeline_clip_menu: PopupMenu
var timeline_clip_menu_transitions: PopupMenu
var timeline_clip_menu_speed: PopupMenu
var timeline_clip_menu_clip_id := -1
var timeline_clip_clipboard: Dictionary = {}
var timeline_transition_id := "crossfade"
var timeline_transition_duration := 0.5
var timeline_active_track := 1
var timeline_import_track := -1
var timeline_drag_clip_id := -1
var timeline_drag_mode := ""
var timeline_drag_mouse_origin := Vector2.ZERO
var timeline_drag_position_origin := 0.0
var timeline_drag_source_in_origin := 0.0
var timeline_drag_source_out_origin := 0.0
var timeline_drag_track_origin := 1
var timeline_drag_scroll_origin := 0.0
var timeline_main_path := ""
var timeline_main_duration := 0.0
var timeline_import_target := ""
var timeline_fade_enabled := true
var update_manager: UpdateManager
var folder_dialog: FileDialog
var media_dialog: FileDialog
var close_dialog: ConfirmationDialog
var delete_dialog: ConfirmationDialog
var error_dialog: AcceptDialog
var media_list: ItemList
var media_files: Array[String] = []
var media_source: TextureRect
var media_placeholder: Label
var selected_media_path := ""
var media_rect := {"x": 0.38, "y": 0.34, "w": 0.24, "h": 0.24}
var dragging_media := false
var resizing_media := false
var media_image_texture: ImageTexture
var music_files: Array[String] = []
var music_folder := ""
var selected_music := ""
var music_gain := 0.22
var music_list: ItemList
var music_folder_label: Label
var music_volume_slider: HSlider
var music_player: AudioStreamPlayer
var music_preview_button: Button
var music_folder_dialog: FileDialog
var edit_dialog: AcceptDialog
var edit_source_dialog: FileDialog
var edit_intro_dialog: FileDialog
var edit_outro_dialog: FileDialog
var edit_source_edit: LineEdit
var edit_intro_edit: LineEdit
var edit_outro_edit: LineEdit
var edit_start_spin: SpinBox
var edit_end_spin: SpinBox
var edit_fade_in_spin: SpinBox
var edit_fade_out_spin: SpinBox
var edit_transition_spin: SpinBox
var last_recording_path := ""
var scenes: Array[Dictionary] = []
var profiles: Array[Dictionary] = []
var active_profile_name := "1080p · 30 FPS"
var active_scene_index := 0
var scene_guard := false
var camera_rect := {"x": 0.72, "y": 0.04, "w": 0.26, "h": 0.14625}
var dragging_camera := false
var resizing_camera := false
var screen_elapsed := 0.0
var camera_elapsed := 0.0
var last_camera_frame := PackedByteArray()
var last_canvas_size := Vector2.ZERO
var close_after_save := false
var _closing := false
var krc_update_confirm: ConfirmationDialog
var _compressed_mode := false
var video_width := 1920
var video_height := 1080
var video_fps := 30
var microphone_gain := 1.0
var camera_mode := "default"
var device_refresh_button: Button


func _ready() -> void:
	get_tree().auto_accept_quit = false
	# Permitir que la app aparezca en pantallazos y capturas de pantalla.
	# (Antes estaba en true: por eso tu app no se veía en capturas.)
	get_window().set("exclude_from_capture", false)
	_load_settings()
	_build_theme()
	theme = krc_theme
	_build_ui()
	_connect_recorder()
	_refresh_devices()
	_populate_scenes()
	_apply_active_scene()
	_update_controls()
	call_deferred("_start_camera_preview_after_ready")


func _start_camera_preview_after_ready() -> void:
	if camera_source != null and camera_source.button_pressed and current_state == "idle":
		_sync_camera_preview(true)


func _process(delta: float) -> void:
	if preview_canvas == null:
		return
	if timeline_is_playing and timeline_panel != null and timeline_panel.visible:
		_advance_timeline_playback(delta)
	if preview_canvas.size != last_canvas_size:
		last_canvas_size = preview_canvas.size
		_layout_camera_frame()
	if (dragging_camera or resizing_camera) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dragging_camera = false
		resizing_camera = false
		_store_camera_rect()
	screen_elapsed += delta
	camera_elapsed += delta
	# Preview a 30 fps: pantalla y cámara se refrescan cada frame disponible.
	if screen_elapsed >= (1.0 / 30.0):
		screen_elapsed = 0.0
		_update_screen_preview()
	if camera_elapsed >= (1.0 / 30.0):
		camera_elapsed = 0.0
		_update_camera_preview()
	if media_source != null and media_source.visible:
		_layout_media_source()
	if timeline_drag_clip_id >= 0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		# Red de seguridad: si el soltar del mouse se pierde (fuera de la ventana,
		# sobre un popup o al cambiar de foco), el clip no se queda pegado al cursor.
		if not timeline_drag_pending:
			_update_timeline_drag(get_global_mouse_position())
		timeline_drag_clip_id = -1
		timeline_drag_mode = ""
		timeline_drag_pending = false
		_refresh_timeline_transitions()
	if (dragging_camera or resizing_camera or dragging_media or resizing_media) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dragging_camera = false
		resizing_camera = false
		dragging_media = false
		resizing_media = false
		_save_settings()


func _input(event: InputEvent) -> void:
	if timeline_panel != null and timeline_panel.visible:
		var key_event := event as InputEventKey
		if key_event != null and key_event.pressed and not key_event.echo and (key_event.keycode == KEY_DELETE or key_event.keycode == KEY_BACKSPACE):
			_delete_selected_timeline_clip()
			get_viewport().set_input_as_handled()
			return
	if library_resizing:
		if event is InputEventMouseMotion:
			var motion := event as InputEventMouseMotion
			library_width = clampf(library_width + motion.relative.x, 260.0, 760.0)
			if filesystem_browser_panel != null:
				filesystem_browser_panel.custom_minimum_size.x = library_width
			get_viewport().set_input_as_handled()
			return
		var resize_release := event as InputEventMouseButton
		if resize_release != null and resize_release.button_index == MOUSE_BUTTON_LEFT and not resize_release.pressed:
			library_resizing = false
			_save_settings()
			return
	if timeline_drag_clip_id < 0 or timeline_tracks_area == null:
		return
	if event is InputEventMouseMotion:
		if timeline_drag_pending:
			if event.global_position.distance_to(timeline_drag_press_pos) < 5.0:
				return
			timeline_drag_pending = false
		_update_timeline_drag(get_global_mouse_position())
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event != null and mouse_event.button_index == MOUSE_BUTTON_LEFT and not mouse_event.pressed:
			if not timeline_drag_pending:
				_update_timeline_drag(get_global_mouse_position())
			timeline_drag_clip_id = -1
			timeline_drag_mode = ""
			timeline_drag_pending = false
			_refresh_timeline_transitions()
			get_viewport().set_input_as_handled()


func _krc_os_file_list(data: Variant) -> Array:
	var items: Array = []
	if data is PackedStringArray:
		items = Array(data)
	elif data is Array:
		items = data
	var result: Array = []
	for item in items:
		var path := str(item).trim_prefix("file://").uri_decode()
		if path.is_empty():
			continue
		if path.length() > 1 and path.begins_with("/"):
			path = path.trim_prefix("/")
		if _is_image_path(path) or _is_video_path(path) or path.get_extension().to_lower() in MUSIC_EXTENSIONS:
			result.append(path)
	return result


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if timeline_panel == null or not timeline_panel.visible:
		return false
	if data is Dictionary:
		var payload: Dictionary = data
		return str(payload.get("type", "")) == "life_movie_media"
	var files := _krc_os_file_list(data)
	for candidate in files:
		if FileAccess.file_exists(candidate):
			return true
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if data is Dictionary:
		var payload: Dictionary = data
		var path := str(payload.get("path", ""))
		if path.is_empty():
			return
		_krc_drop_clip(path, str(payload.get("kind", "video")))
		return
	for candidate in _krc_os_file_list(data):
		if not FileAccess.file_exists(candidate):
			continue
		var kind := "image" if _is_image_path(candidate) else "audio" if candidate.get_extension().to_lower() in MUSIC_EXTENSIONS else "video"
		_krc_drop_clip(candidate, kind)


func _krc_drop_clip(path: String, kind: String) -> void:
	var track := 0 if kind == "image" else 2 if kind == "audio" else 1
	var drop_time := timeline_playhead_time
	if timeline_tracks_area != null:
		var local := timeline_tracks_area.get_local_mouse_position()
		if local.x >= 0.0 and local.y >= 0.0 and local.x <= timeline_tracks_area.size.x and local.y <= timeline_tracks_area.size.y:
			drop_time = maxf(0.0, local.x / timeline_px_per_second)
			track = clampi(int(floor(local.y / TIMELINE_TRACK_HEIGHT)), 0, 2)
	_insert_timeline_media(kind, path, track, drop_time)
	if status_label != null:
		status_label.text = "%s añadido a la pista %d." % [path.get_file(), track + 1]
	_show_notice("Clip añadido: " + path.get_file())


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 0
	page.offset_top = 0
	page.offset_right = 0
	page.offset_bottom = 0
	page.add_theme_constant_override("separation", 0)
	add_child(page)

	_krc_build_production_bar(self)

	var preview_host := VBoxContainer.new()
	preview_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(preview_host)
	_build_preview_panel(preview_host)
	_build_settings_drawer()

	folder_dialog = FileDialog.new()
	folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	folder_dialog.use_native_dialog = true
	folder_dialog.title = "Elige la carpeta para tus videos"
	folder_dialog.dir_selected.connect(_on_folder_selected)
	add_child(folder_dialog)
	close_dialog = ConfirmationDialog.new()
	close_dialog.title = "Finalizar grabación"
	close_dialog.dialog_text = "Hay una grabación activa. ¿La detenemos y guardamos antes de salir?"
	close_dialog.confirmed.connect(_on_confirm_close)
	add_child(close_dialog)
	error_dialog = AcceptDialog.new()
	error_dialog.title = "Error de Life Movie"
	add_child(error_dialog)
	media_dialog = FileDialog.new()
	media_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	media_dialog.access = FileDialog.ACCESS_FILESYSTEM
	media_dialog.use_native_dialog = true
	media_dialog.title = "Añadir imágenes o videos a la biblioteca"
	media_dialog.add_filter("*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Imágenes")
	media_dialog.add_filter("*.mp4, *.mov, *.mkv, *.avi, *.webm ; Videos")
	media_dialog.files_selected.connect(_on_media_files_selected)
	add_child(media_dialog)
	delete_dialog = ConfirmationDialog.new()
	delete_dialog.title = "Eliminar grabación"
	delete_dialog.dialog_text = "¿Eliminar permanentemente el último video grabado?"
	delete_dialog.confirmed.connect(_on_confirm_delete)
	add_child(delete_dialog)
	music_folder_dialog = FileDialog.new()
	music_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	music_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	music_folder_dialog.use_native_dialog = true
	music_folder_dialog.title = "Elige tu biblioteca de música"
	music_folder_dialog.dir_selected.connect(_on_music_folder_selected)
	add_child(music_folder_dialog)
	music_player = AudioStreamPlayer.new()
	music_player.finished.connect(_on_music_preview_finished)
	add_child(music_player)
	_refresh_music_list()
	_build_edit_dialog()
	_build_import_dialog()
	_build_timeline_drawer()
	_build_timeline_clip_menu()
	_build_share_dialog()
	_update_controls()


func _build_settings_drawer() -> void:
	settings_panel = _panel()
	settings_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	settings_panel.offset_left = 0
	settings_panel.offset_top = 0
	settings_panel.offset_right = 520
	settings_panel.offset_bottom = 0
	settings_panel.visible = false
	settings_panel.z_index = 5
	add_child(settings_panel)
	var drawer := VBoxContainer.new()
	drawer.add_theme_constant_override("separation", 10)
	settings_panel.add_child(drawer)
	var title_row := HBoxContainer.new()
	drawer.add_child(title_row)
	var title := _section_title("CONFIGURACIÓN DEL ESTUDIO")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := _button("×", PANEL_2)
	close_button.custom_minimum_size = Vector2(44, 40)
	close_button.pressed.connect(_toggle_settings)
	title_row.add_child(close_button)
	# --- KRC Esencia: cámara + selfie (solo añade) ---
	var esencia_btn := _button("Esencia Cam", PANEL_2)
	esencia_btn.tooltip_text = "Cámara esencia (Life Cam)"
	esencia_btn.pressed.connect(_krc_open_esencia_cam)
	var selfie_main_btn := _button("Selfie", PANEL_2)
	selfie_main_btn.pressed.connect(_krc_main_selfie)
	title_row.add_child(esencia_btn)
	title_row.add_child(selfie_main_btn)

# --- KRC Studio: sistema de actualizaciones no intrusivo ---
	var check_updates_btn := _button("🔄 Buscar nuevas actualizaciones", PANEL_2)
	check_updates_btn.tooltip_text = "Revisa si hay actualizaciones KRC pendientes (no interrumpe la grabación)."
	check_updates_btn.pressed.connect(_on_check_updates_pressed)
	var apply_updates_btn := _button("⬇ Actualizar", PANEL_2)
	apply_updates_btn.tooltip_text = "Aplica todo con respaldo automático y recarga sin cerrar la app."
	apply_updates_btn.pressed.connect(_on_apply_updates_pressed)
	title_row.add_child(check_updates_btn)
	title_row.add_child(apply_updates_btn)
	apply_updates_btn.add_theme_color_override("font_color", Color("#4A7BA6"))
	if update_manager == null:
		update_manager = UpdateManager.new()
		add_child(update_manager)
		update_manager.update_available.connect(_on_update_available)
		update_manager.update_applied.connect(_on_update_applied)
		update_manager.update_error.connect(_on_update_error)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	var output_row := HBoxContainer.new()
	content.add_child(output_row)
	output_edit = LineEdit.new()
	output_edit.text = current_output
	output_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	output_edit.placeholder_text = "Carpeta de grabaciones"
	output_row.add_child(output_edit)
	var browse := _button("Carpeta…", PANEL_2)
	browse.pressed.connect(_open_folder_picker)
	output_row.add_child(browse)
	var profile_row := HBoxContainer.new()
	content.add_child(profile_row)
	profile_picker = OptionButton.new()
	profile_picker.custom_minimum_size.x = 160
	profile_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_picker.item_selected.connect(_on_profile_selected)
	profile_row.add_child(profile_picker)
	_refresh_profile_picker()
	profile_name_edit = LineEdit.new()
	profile_name_edit.placeholder_text = "Nuevo perfil"
	profile_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_row.add_child(profile_name_edit)
	save_profile_button = _button("Guardar perfil", PANEL_2)
	save_profile_button.pressed.connect(_save_named_profile)
	profile_row.add_child(save_profile_button)
	_build_scene_source_panel(content)
	_build_properties_panel(content)
	_build_media_panel(content)
	_build_footer(content, false, false)


func is_recording() -> bool:
	return recorder != null and recorder.current_state in ["recording","paused"]

func _toggle_settings() -> void:
	if settings_panel != null:
		settings_panel.visible = not settings_panel.visible
		if settings_panel.visible and timeline_panel != null:
			timeline_panel.visible = false
			_pause_timeline_playback()


# --- KRC Studio: actualizaciones no intrusivas (no interrumpen la grabación) ---
func _on_check_updates_pressed() -> void:
	if update_manager != null:
		var n := update_manager.check_for_updates().size()
		if n == 0:
			_show_notice("No hay nuevas actualizaciones. ✅")


func _krc_request_update() -> void:
	if krc_update_confirm == null:
		krc_update_confirm = ConfirmationDialog.new()
		krc_update_confirm.title = "Actualizar"
		krc_update_confirm.dialog_text = "¿Quieres actualizar a la última versión?"
		krc_update_confirm.ok_button_text = "Sí, actualizar"
		krc_update_confirm.cancel_button_text = "No"
		krc_update_confirm.confirmed.connect(_on_apply_updates_pressed)
		add_child(krc_update_confirm)
	krc_update_confirm.popup_centered(Vector2i(420, 160))


func _on_apply_updates_pressed() -> void:
	if update_manager != null:
		update_manager.apply_updates()


func _on_update_available(count: int, _list: Array) -> void:
	_show_notice("%d actualización(es) disponible(s). Pulsa 'Actualizar'." % count if count > 0 else "Sin novedades.")


func _on_update_applied(version: String, applied_count: int) -> void:
	_show_notice("Actualizado a %s — %d cambios aplicados. Sin cerrar la app." % [version, applied_count])


func _on_update_error(message: String) -> void:
	_krc_log("ACTUALIZACION", message, Color("#E06C75"))
	if error_dialog != null:
		error_dialog.dialog_text = message
		error_dialog.popup_centered(Vector2i(560, 160))
	else:
		_show_notice(message)


func _show_notice(text: String) -> void:
	# Aviso informativo: NO abre el diálogo de error. Solo registra + línea de estado.
	_krc_log("KRC", text, Color("#5C8FC2"))
	if status_label != null:
		status_label.text = text


# --- KRC Consola de errores (copiar/pegar) ---
var krc_console: RichTextLabel
var krc_console_log: Array[String] = []

func _krc_build_console() -> void:
	if krc_console != null:
		return
	var panel := PanelContainer.new()
	panel.name = "KRCConsole"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -100
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_bottom = 0
	panel.z_index = 100
	panel.custom_minimum_size.y = 100
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color("#05070C")
	pstyle.border_color = Color("#4A7BA6")
	pstyle.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", pstyle)
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(vbox)
	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "TERMINAL KRC — copia el error y mándamelo"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var copy_btn := Button.new(); copy_btn.text = "Copiar TODO"; copy_btn.pressed.connect(_krc_console_copy)
	header.add_child(copy_btn)
	var clear_btn := Button.new(); clear_btn.text = "Limpiar"; clear_btn.pressed.connect(_krc_console_clear)
	header.add_child(clear_btn)
	var toggle_btn := Button.new(); toggle_btn.text = "Ocultar"; toggle_btn.pressed.connect(_krc_console_toggle.bind(panel))
	header.add_child(toggle_btn)
	krc_console = RichTextLabel.new()
	krc_console.bbcode_enabled = true
	krc_console.selection_enabled = true
	krc_console.size_flags_vertical = Control.SIZE_EXPAND_FILL
	krc_console.scroll_following = true
	krc_console.custom_minimum_size.y = 70
	vbox.add_child(krc_console)

func _krc_log(tag: String, message: String, color: Color) -> void:
	if message.is_empty():
		return
	var stamp := Time.get_time_string_from_system(false)
	var line := "[%s] %s: %s" % [stamp, tag, message]
	krc_console_log.append(line)
	if krc_console != null:
		krc_console.append_text("[%s][color=%s]%s[/color]\n" % [stamp, color.to_html(), line.get_slice("] ", 1)])
		# recortar a 200 lineas
		if krc_console_log.size() > 200:
			krc_console_log = krc_console_log.slice(-200)

func _krc_console_copy() -> void:
	var text := "\n".join(krc_console_log)
	DisplayServer.clipboard_set(text)
	DisplayServer.clipboard_set_primary(text)

func _krc_console_clear() -> void:
	krc_console_log.clear()
	if krc_console != null:
		krc_console.text = ""

func _krc_console_toggle(panel: Control) -> void:
	var btn = panel.find_child("Ocultar", true, false)
	panel.offset_top = -100 if panel.offset_top == -24 else -24
	if btn != null:
		btn.text = "Mostrar" if panel.offset_top == -24 else "Ocultar"

# --- KRC Esencia en app principal (solo añade) ---
func _krc_open_esencia_cam() -> void:
	recorder.stop_camera_preview()
	var err := get_tree().change_scene_to_file("res://scenes/LifeCam.tscn")
	if err != OK and has_method("_krc_log"):
		_krc_log("ERROR", "No se pudo abrir Life Cam esencia", Color("#E06C75"))

func _krc_main_selfie() -> void:
	var src := ProjectSettings.globalize_path(CAMERA_PREVIEW_PATH)
	if not FileAccess.file_exists(src):
		if has_method("_krc_log"): _krc_log("NOTA", "No hay frame de cámara aún.", Color("#7CC4FF"))
		return
	var out_dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Screenshots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":","-").replace("T","_")
	var dest := out_dir + "/KRC_SELFIE_" + stamp + ".jpg"
	DirAccess.copy_absolute(src, dest)
	if has_method("_krc_log"): _krc_log("KRC", "Selfie: " + dest, Color("#5C8FC2"))

# --- KRC Cámara limpia: 3 botones laterales + estudio aparte ---
const KRC_BASE := Color("#05070C")
const KRC_ACCENT := Color("#4A7BA6")
const KRC_ACCENT_SOFT := Color("#7CC4FF")
const KRC_WHITE := Color("#E6F1FF")
var krc_control_rail: PanelContainer
var krc_essence_on := false
var krc_bar: PanelContainer
var krc_rec_button: Button
var krc_selfie_button: Button
var krc_pencil_button: Button


func _krc_build_camera_sidebar(parent: Control) -> void:
	if parent == null or krc_bar != null:
		return
	krc_bar = PanelContainer.new()
	krc_bar.name = "KRCCameraBar"
	krc_bar.z_index = 80
	krc_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.043, 0.043, 0.055, 0.62)
	bar_style.border_color = Color(1, 1, 1, 0.22)
	bar_style.set_border_width_all(1)
	bar_style.set_corner_radius_all(42)
	bar_style.content_margin_left = 6
	bar_style.content_margin_right = 6
	bar_style.content_margin_top = 6
	bar_style.content_margin_bottom = 6
	bar_style.shadow_color = Color(0, 0, 0, 0.5)
	bar_style.shadow_size = 12
	krc_bar.add_theme_stylebox_override("panel", bar_style)
	parent.add_child(krc_bar)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	krc_bar.add_child(box)

	krc_selfie_button = _krc_circle_button("◎", "Tomar foto de la cámara", _krc_camera_selfie)
	box.add_child(krc_selfie_button)
	box.add_child(_krc_bar_divider())
	krc_rec_button = _krc_circle_button("●", "Grabar / detener la grabación", _on_start)
	box.add_child(krc_rec_button)
	box.add_child(_krc_bar_divider())
	krc_pencil_button = _krc_circle_button("✎", "Abrir el estudio de edición", _krc_open_studio_mode)
	box.add_child(krc_pencil_button)

	krc_bar.reset_size()
	_krc_position_camera_bar()
	if not parent.resized.is_connected(_krc_position_camera_bar):
		parent.resized.connect(_krc_position_camera_bar)


func _krc_bar_divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.18)
	line.custom_minimum_size = Vector2(22, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _krc_circle_button(icon: String, tip: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = icon
	btn.tooltip_text = tip
	btn.custom_minimum_size = Vector2(56, 56)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 23)
	btn.add_theme_color_override("font_color", Color("#05070C"))
	btn.add_theme_color_override("font_hover_color", Color("#05070C"))
	btn.add_theme_color_override("font_pressed_color", Color("#05070C"))
	btn.add_theme_color_override("font_disabled_color", Color(0.043, 0.043, 0.055, 0.5))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(28)
		style.set_border_width_all(1)
		style.border_color = KRC_WHITE
		style.bg_color = KRC_WHITE
		if state == "hover":
			style.bg_color = Color("#FFFFFF")
			style.border_color = Color("#FFFFFF")
		elif state == "pressed":
			style.bg_color = Color("#C9DCF0")
			style.border_color = Color("#C9DCF0")
		elif state == "disabled":
			style.bg_color = Color(1, 1, 1, 0.35)
			style.border_color = Color(1, 1, 1, 0.2)
		btn.add_theme_stylebox_override(state, style)
	btn.pressed.connect(action)
	return btn


func _krc_position_camera_bar() -> void:
	if krc_bar == null:
		return
	var parent := krc_bar.get_parent() as Control
	if parent == null:
		return
	var wanted := krc_bar.get_combined_minimum_size()
	krc_bar.size = wanted
	krc_bar.position = Vector2(24, max(12.0, (parent.size.y - wanted.y) * 0.5))

func _krc_camera_selfie() -> void:
	_krc_main_selfie()
	if status_label != null:
		status_label.text = "Foto guardada en Pictures\\Screenshots."


func _krc_sync_studio_visibility() -> void:
	var studio_open := timeline_panel != null and timeline_panel.visible
	if krc_control_rail != null:
		krc_control_rail.visible = studio_open
	if krc_bar != null:
		krc_bar.visible = not studio_open


func _krc_open_studio_mode() -> void:
	if timeline_panel != null and not timeline_panel.visible:
		_toggle_timeline()
	elif timeline_panel != null:
		_refresh_timeline()
	_krc_sync_studio_visibility()


func _krc_close_studio_mode() -> void:
	if timeline_panel != null and timeline_panel.visible:
		_toggle_timeline()
	if settings_panel != null:
		settings_panel.visible = false
	_krc_sync_studio_visibility()
	_show_notice("Cámara limpia: solo foto, grabar y estudio.")


func _krc_toggle_esencia_mode() -> void:
	krc_essence_on = not krc_essence_on
	if camera_frame != null:
		var frame_style := camera_frame.get_theme_stylebox("panel")
		var flat := frame_style as StyleBoxFlat
		if flat != null:
			flat.border_color = KRC_ACCENT_SOFT if krc_essence_on else Color(1, 1, 1, 0.16)
			flat.set_border_width_all(3 if krc_essence_on else 1)
			flat.shadow_color = Color(0.831, 0.686, 0.216, 0.35) if krc_essence_on else Color(0, 0, 0, 0)
			flat.shadow_size = 10 if krc_essence_on else 0
	_show_notice("Modo esencia activo: tu marco dorado personal." if krc_essence_on else "Modo esencia desactivado.")


# --- Importar / configurar proyecto (interfaz estilo OBS) ---
var krc_import_dialog: AcceptDialog
var krc_import_title: LineEdit
var krc_import_folder: LineEdit
var krc_import_resolution: OptionButton
var krc_import_format: OptionButton
var krc_import_audio: OptionButton
var krc_import_publish: CheckBox
var krc_import_network: OptionButton
var krc_import_summary: Label
var krc_import_folder_dialog: FileDialog
var krc_project_title := ""
var krc_save_format := "mp4"
var krc_audio_quality := "48"
var krc_publish_after := false
var krc_publish_target := "Todas"


func _krc_build_production_bar(parent: Control) -> void:
	# --- Barra de producción superior (estilo OBS) ---
	krc_control_rail = PanelContainer.new()
	krc_control_rail.name = "KRCProductionBar"
	krc_control_rail.custom_minimum_size.y = 64
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color("#060A12")
	bar_style.border_color = Color("#1E4E79")
	bar_style.border_width_bottom = 2
	bar_style.content_margin_left = 12
	bar_style.content_margin_right = 12
	bar_style.content_margin_top = 10
	bar_style.content_margin_bottom = 10
	bar_style.shadow_color = Color(0.18, 0.61, 1.0, 0.20)
	bar_style.shadow_size = 12
	krc_control_rail.add_theme_stylebox_override("panel", bar_style)
	krc_control_rail.visible = false
	krc_control_rail.set_anchors_preset(Control.PRESET_TOP_WIDE)
	krc_control_rail.offset_left = 0
	krc_control_rail.offset_top = 0
	krc_control_rail.offset_right = 0
	krc_control_rail.offset_bottom = 64
	krc_control_rail.z_index = 100
	krc_control_rail.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(krc_control_rail)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 7)
	krc_control_rail.add_child(top_row)

	# Marca
	var brand_box := VBoxContainer.new()
	brand_box.add_theme_constant_override("separation", 0)
	brand_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var brand := Label.new()
	brand.text = "LIFE MOVIE"
	brand.add_theme_font_size_override("font_size", 13)
	brand.add_theme_color_override("font_color", KRC_ACCENT)
	brand.tooltip_text = "LifeMovie · estudio de edición"
	brand_box.add_child(brand)
	var brand_sub := Label.new()
	brand_sub.text = "estudio"
	brand_sub.add_theme_font_size_override("font_size", 9)
	brand_sub.add_theme_color_override("font_color", Color("#4A5A72"))
	brand_box.add_child(brand_sub)
	top_row.add_child(brand_box)
	# ACTUALIZAR arriba de todo, nunca automático, pide confirmación
	var update_top := _krc_obs_button("ACTUALIZAR", _krc_request_update, "primary")
	update_top.tooltip_text = "Actualizar a la última versión (nunca automático; pide confirmación)"
	top_row.add_child(update_top)
	# Modo COMPRIMIDO al grabar: ya sale comprimido en alta calidad HD, sin segundo paso
	var compressed_toggle := _krc_obs_button("COMPRIMIDO", _toggle_compressed_mode)
	compressed_toggle.tooltip_text = "Grabar ya comprimido en alta calidad HD (no pixelado, no comerme disco)"
	top_row.add_child(compressed_toggle)
	top_row.add_child(_krc_bar_sep())

	# Grupo 1 · proyecto y medios
	top_row.add_child(_krc_obs_button("Importar", _krc_open_import_dialog, "primary"))
	top_row.add_child(_krc_obs_button("Plantillas", _krc_open_templates))
	top_row.add_child(_krc_obs_button("Biblioteca", _set_timeline_library_mode.bind("media")))
	top_row.add_child(_krc_obs_button("ESCENAS", _set_timeline_library_mode.bind("sources")))
	top_row.add_child(_krc_bar_sep())

	# Botones Grabar, Pausar, Parar y Exportar removidos de la barra superior a petición del usuario
	start_button = null
	pause_button = null
	stop_button = null
	top_row.add_child(_krc_obs_button("Compartir", _open_share_dialog))

	# Empuje a la derecha
	var bar_push := Control.new()
	bar_push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(bar_push)

	# Grupo 5 · sistema
	top_row.add_child(_krc_obs_button("Perfil", _toggle_settings))
	top_row.add_child(_krc_obs_button("Cerrar estudio", _krc_close_studio_mode))

	# Referencias retiradas de la barra (ya no se muestran)
	save_button = null
	delete_button = null
	edit_button = null
	timeline_toggle_button = null
	timeline_share_button = null
	timeline_export_button = null
	complete_video_button = null
	timeline_split_button = null
	timeline_delete_button = null


func _build_import_dialog() -> void:
	krc_import_dialog = AcceptDialog.new()
	krc_import_dialog.title = "Importar y configurar proyecto"
	krc_import_dialog.ok_button_text = "Importar archivos"
	krc_import_dialog.add_cancel_button("Cancelar")
	krc_import_dialog.confirmed.connect(_krc_import_confirm)
	add_child(krc_import_dialog)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(700, 0)
	column.add_theme_constant_override("separation", 10)
	krc_import_dialog.add_child(column)

	column.add_child(_section_title("CONFIGURA TU PROYECTO"))
	column.add_child(_label("Estos datos definen cómo se guarda y se publica tu video.", MUTED))

	# --- Proyecto ---
	var project_box := _panel()
	column.add_child(project_box)
	var project_col := VBoxContainer.new()
	project_col.add_theme_constant_override("separation", 8)
	project_box.add_child(project_col)
	project_col.add_child(_label("Título del video", TEXT))
	krc_import_title = LineEdit.new()
	krc_import_title.placeholder_text = "Ej: Mi historia de hoy"
	project_col.add_child(krc_import_title)
	project_col.add_child(_label("Carpeta de destino", TEXT))
	var folder_row := HBoxContainer.new()
	folder_row.add_theme_constant_override("separation", 8)
	project_col.add_child(folder_row)
	krc_import_folder = LineEdit.new()
	krc_import_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	krc_import_folder.placeholder_text = default_output_dir
	folder_row.add_child(krc_import_folder)
	var folder_btn := _button("Elegir…", PANEL_2)
	folder_btn.pressed.connect(_krc_import_pick_folder)
	folder_row.add_child(folder_btn)

	# --- Video ---
	var video_box := _panel()
	column.add_child(video_box)
	var video_col := VBoxContainer.new()
	video_col.add_theme_constant_override("separation", 8)
	video_box.add_child(video_col)
	video_col.add_child(_section_title("VIDEO"))
	video_col.add_child(_label("Resolución", TEXT))
	krc_import_resolution = OptionButton.new()
	krc_import_resolution.add_item("1080p · 1920×1080 · 16:9", 0)
	krc_import_resolution.set_item_metadata(0, [1920, 1080])
	krc_import_resolution.add_item("720p · 1280×720 · 16:9", 1)
	krc_import_resolution.set_item_metadata(1, [1280, 720])
	krc_import_resolution.add_item("Vertical 1080p · 1080×1920 · 9:16", 2)
	krc_import_resolution.set_item_metadata(2, [1080, 1920])
	krc_import_resolution.add_item("Vertical 720p · 720×1280 · 9:16", 3)
	krc_import_resolution.set_item_metadata(3, [720, 1280])
	krc_import_resolution.add_item("4K · 3840×2160 · 16:9", 4)
	krc_import_resolution.set_item_metadata(4, [3840, 2160])
	krc_import_resolution.item_selected.connect(func(_i: int) -> void: _krc_import_refresh())
	video_col.add_child(krc_import_resolution)
	video_col.add_child(_label("Formato de guardado", TEXT))
	krc_import_format = OptionButton.new()
	krc_import_format.add_item("MP4 · video + audio", 0)
	krc_import_format.add_item("WAV · solo audio (sin video)", 1)
	krc_import_format.item_selected.connect(func(_i: int) -> void: _krc_import_refresh())
	video_col.add_child(krc_import_format)

	# --- Audio ---
	var audio_box := _panel()
	column.add_child(audio_box)
	var audio_col := VBoxContainer.new()
	audio_col.add_theme_constant_override("separation", 8)
	audio_box.add_child(audio_col)
	audio_col.add_child(_section_title("AUDIO"))
	audio_col.add_child(_label("Calidad de audio", TEXT))
	krc_import_audio = OptionButton.new()
	krc_import_audio.add_item("48 kHz · estéreo · 192 kbps (recomendado)", 0)
	krc_import_audio.set_item_metadata(0, "48")
	krc_import_audio.add_item("44.1 kHz · estéreo · 128 kbps", 1)
	krc_import_audio.set_item_metadata(1, "44")
	krc_import_audio.add_item("16 kHz · mono · 64 kbps (solo voz)", 2)
	krc_import_audio.set_item_metadata(2, "16")
	krc_import_audio.item_selected.connect(func(_i: int) -> void: _krc_import_refresh())
	audio_col.add_child(krc_import_audio)

	# --- Publicación ---
	var publish_box := _panel()
	column.add_child(publish_box)
	var publish_col := VBoxContainer.new()
	publish_col.add_theme_constant_override("separation", 8)
	publish_box.add_child(publish_col)
	publish_col.add_child(_section_title("PUBLICACIÓN"))
	krc_import_publish = CheckBox.new()
	krc_import_publish.text = "Publicar en redes sociales al terminar"
	krc_import_publish.toggled.connect(func(_on: bool) -> void: _krc_import_refresh())
	publish_col.add_child(krc_import_publish)
	krc_import_network = OptionButton.new()
	krc_import_network.add_item("Todas las redes", 0)
	krc_import_network.add_item("TikTok", 1)
	krc_import_network.add_item("Reels (Instagram)", 2)
	krc_import_network.add_item("Shorts (YouTube)", 3)
	krc_import_network.item_selected.connect(func(_i: int) -> void: _krc_import_refresh())
	publish_col.add_child(krc_import_network)

	# --- Resumen ---
	var summary_box := _panel()
	column.add_child(summary_box)
	krc_import_summary = _label("", ACCENT)
	krc_import_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_box.add_child(krc_import_summary)

	krc_import_folder_dialog = FileDialog.new()
	krc_import_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	krc_import_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	krc_import_folder_dialog.use_native_dialog = true
	krc_import_folder_dialog.title = "Elige la carpeta de destino"
	krc_import_folder_dialog.dir_selected.connect(_krc_import_folder_chosen)
	add_child(krc_import_folder_dialog)


func _krc_import_pick_folder() -> void:
	krc_import_folder_dialog.popup_centered(Vector2i(900, 620))


func _krc_import_folder_chosen(path: String) -> void:
	krc_import_folder.text = path
	_krc_import_refresh()


func _krc_open_import_dialog() -> void:
	if krc_import_dialog == null:
		return
	if krc_import_title.text.strip_edges().is_empty():
		var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace("T", " ")
		krc_import_title.text = "Video KRC · " + stamp
	krc_import_folder.text = current_output if not current_output.is_empty() else default_output_dir
	krc_import_format.select(0 if krc_save_format == "mp4" else 1)
	var res_index := 0
	for i in range(krc_import_resolution.item_count):
		var meta = krc_import_resolution.get_item_metadata(i)
		if meta is Array and int(meta[0]) == video_width and int(meta[1]) == video_height:
			res_index = i
			break
	krc_import_resolution.select(res_index)
	krc_import_publish.set_pressed_no_signal(krc_publish_after)
	_krc_import_refresh()
	krc_import_dialog.popup_centered(Vector2i(780, 760))


func _krc_import_refresh() -> void:
	if krc_import_summary == null or krc_import_resolution == null:
		return
	var audio_only := krc_import_format.selected == 1
	krc_import_resolution.disabled = audio_only
	krc_import_network.disabled = not krc_import_publish.button_pressed
	var meta = krc_import_resolution.get_item_metadata(krc_import_resolution.selected)
	var w := video_width
	var h := video_height
	if meta is Array:
		w = int(meta[0])
		h = int(meta[1])
	var format_text := "WAV (solo audio)" if audio_only else "MP4 (H.264 + AAC)"
	var audio_text := str(krc_import_audio.get_item_metadata(krc_import_audio.selected))
	var publish_text := "No"
	if krc_import_publish.button_pressed:
		publish_text = str(krc_import_network.get_item_text(krc_import_network.selected))
	var title := krc_import_title.text.strip_edges()
	if title.is_empty():
		title = "(sin título)"
	var res_text := "solo audio" if audio_only else "%d×%d · 30 fps" % [w, h]
	krc_import_summary.text = "RESUMEN  ·  %s\n%s  ·  %s  ·  Audio %s kHz  ·  Publicar: %s" % [
		title, res_text, format_text, audio_text, publish_text
	]


func _krc_import_confirm() -> void:
	var title := krc_import_title.text.strip_edges()
	if title.is_empty():
		_show_notice("Escribe un título para el video.")
		return
	var folder := krc_import_folder.text.strip_edges()
	if folder.is_empty():
		folder = default_output_dir
	DirAccess.make_dir_recursive_absolute(folder)
	krc_project_title = title
	krc_save_format = "wav" if krc_import_format.selected == 1 else "mp4"
	krc_audio_quality = str(krc_import_audio.get_item_metadata(krc_import_audio.selected))
	krc_publish_after = krc_import_publish.button_pressed
	krc_publish_target = str(krc_import_network.get_item_text(krc_import_network.selected))
	var meta = krc_import_resolution.get_item_metadata(krc_import_resolution.selected)
	if meta is Array and krc_save_format == "mp4":
		video_width = int(meta[0])
		video_height = int(meta[1])
	current_output = folder
	if output_edit != null:
		output_edit.text = folder
	_save_settings()
	status_label.text = "Proyecto: %s · %d×%d · %s · audio %s kHz" % [title, video_width, video_height, krc_save_format.to_upper(), krc_audio_quality]
	_open_global_timeline_import()


func _krc_toggle_fullscreen() -> void:
	var win := get_window()
	if win == null:
		return
	win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func _build_timeline_drawer() -> void:
	timeline_panel = _panel()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#080E1A")
	panel_style.border_color = Color("#16233A")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	panel_style.shadow_size = 8
	panel_style.content_margin_left = 9
	panel_style.content_margin_right = 9
	panel_style.content_margin_top = 8
	panel_style.content_margin_bottom = 8
	timeline_panel.add_theme_stylebox_override("panel", panel_style)
	timeline_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timeline_panel.offset_left = 0
	timeline_panel.offset_top = 64
	timeline_panel.offset_right = 0
	timeline_panel.offset_bottom = 0
	timeline_panel.visible = false
	timeline_panel.z_index = 4
	add_child(timeline_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	timeline_panel.add_child(column)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 6)
	toolbar.custom_minimum_size.y = 38
	var toolbar_title := _label("LÍNEA DE TIEMPO", ACCENT)
	toolbar_title.add_theme_font_size_override("font_size", 12)
	toolbar.add_child(toolbar_title)
	toolbar.add_child(_krc_bar_sep())
	# ---- ZOOM claro y profesional (estilo CapCut) ----
	var zoom_box := PanelContainer.new()
	zoom_box.add_theme_constant_override("separation", 0)
	var zoom_style := StyleBoxFlat.new()
	zoom_style.bg_color = Color("#0B1726")
	zoom_style.border_color = Color("#1E4E79")
	zoom_style.set_border_width_all(1)
	zoom_style.set_corner_radius_all(4)
	zoom_style.content_margin_left = 6
	zoom_style.content_margin_right = 6
	zoom_style.content_margin_top = 4
	zoom_style.content_margin_bottom = 4
	zoom_box.add_theme_stylebox_override("panel", zoom_style)
	var zoom_row := HBoxContainer.new()
	zoom_row.add_theme_constant_override("separation", 5)
	zoom_box.add_child(zoom_row)
	var zoom_caption := _label("ZOOM", Color("#5C8FC2"))
	zoom_caption.add_theme_font_size_override("font_size", 10)
	zoom_caption.custom_minimum_size.x = 34
	zoom_row.add_child(zoom_caption)
	var zoom_out := _timeline_button("−", Color("#0E2138"), ACCENT)
	zoom_out.tooltip_text = "Alejar la línea de tiempo (Ctrl + rueda ↓)"
	zoom_out.custom_minimum_size = Vector2(34, 28)
	zoom_out.pressed.connect(_timeline_zoom_out)
	zoom_row.add_child(zoom_out)
	timeline_zoom_slider = HSlider.new()
	timeline_zoom_slider.min_value = TIMELINE_MIN_ZOOM
	timeline_zoom_slider.max_value = TIMELINE_MAX_ZOOM
	timeline_zoom_slider.value = timeline_zoom
	timeline_zoom_slider.step = 0.01
	timeline_zoom_slider.custom_minimum_size = Vector2(150, 28)
	timeline_zoom_slider.tooltip_text = "Desliza para hacer zoom en la línea de tiempo"
	timeline_zoom_slider.value_changed.connect(_on_timeline_zoom_slider)
	zoom_row.add_child(timeline_zoom_slider)
	var zoom_in := _timeline_button("+", Color("#0E2138"), ACCENT)
	zoom_in.tooltip_text = "Acercar la línea de tiempo (Ctrl + rueda ↑)"
	zoom_in.custom_minimum_size = Vector2(34, 28)
	zoom_in.pressed.connect(_timeline_zoom_in)
	zoom_row.add_child(zoom_in)
	timeline_zoom_label = _label("100%", Color("#DCE9F7"))
	timeline_zoom_label.custom_minimum_size.x = 54
	timeline_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timeline_zoom_label.add_theme_font_size_override("font_size", 12)
	zoom_row.add_child(timeline_zoom_label)
	var zoom_fit := _timeline_button("Ajustar", Color("#0E2138"), ACCENT)
	zoom_fit.tooltip_text = "Ajustar todo el proyecto a la pantalla"
	zoom_fit.custom_minimum_size = Vector2(78, 28)
	zoom_fit.pressed.connect(_timeline_zoom_fit)
	zoom_row.add_child(zoom_fit)
	toolbar.add_child(zoom_box)
	var toolbar_spacer := Control.new()
	toolbar_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(toolbar_spacer)
	var workspace := HBoxContainer.new()
	workspace.custom_minimum_size.y = 380
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.add_theme_constant_override("separation", 10)
	column.add_child(workspace)
	var media_bin_panel := PanelContainer.new()
	filesystem_browser_panel = media_bin_panel
	media_bin_panel.custom_minimum_size = Vector2(390, 380)
	media_bin_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var media_bin_style := StyleBoxFlat.new()
	media_bin_style.bg_color = Color("#0A1424")
	media_bin_style.border_color = Color("#16233A")
	media_bin_style.set_border_width_all(1)
	media_bin_style.set_corner_radius_all(3)
	media_bin_style.content_margin_left = 7
	media_bin_style.content_margin_right = 7
	media_bin_style.content_margin_top = 5
	media_bin_style.content_margin_bottom = 5
	media_bin_panel.add_theme_stylebox_override("panel", media_bin_style)
	var media_bin_column := VBoxContainer.new()
	media_bin_column.add_theme_constant_override("separation", 3)
	media_bin_panel.add_child(media_bin_column)
	var media_bin_header := HBoxContainer.new()
	media_bin_header.add_theme_constant_override("separation", 4)
	media_bin_column.add_child(media_bin_header)
	var media_bin_title := _label("BIBLIOTECA", Color("#7CC4FF"))
	media_bin_title.add_theme_font_size_override("font_size", 13)
	media_bin_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	media_bin_header.add_child(media_bin_title)
	var tab_files_btn := _timeline_button("Archivos", Color("#12406B"), Color("#62C9FF"))
	tab_files_btn.custom_minimum_size = Vector2(64, 24)
	tab_files_btn.pressed.connect(func(): _set_timeline_library_mode("media"))
	media_bin_header.add_child(tab_files_btn)
	var tab_obs_btn := _timeline_button("Escenas", Color("#102A45"), ACCENT)
	tab_obs_btn.custom_minimum_size = Vector2(64, 24)
	tab_obs_btn.pressed.connect(func(): _set_timeline_library_mode("sources"))
	media_bin_header.add_child(tab_obs_btn)
	var back_button := _timeline_button("←", Color("#0F2036"), Color("#5C8FC2"))
	back_button.tooltip_text = "Volver a la carpeta anterior"
	back_button.custom_minimum_size = Vector2(32, 26)
	back_button.pressed.connect(_filesystem_go_up)
	media_bin_header.add_child(back_button)
	var refresh_button := _timeline_button("↻", Color("#0F2036"), Color("#5C8FC2"))
	refresh_button.tooltip_text = "Actualizar esta carpeta"
	refresh_button.custom_minimum_size = Vector2(32, 26)
	refresh_button.pressed.connect(_refresh_filesystem_browser)
	media_bin_header.add_child(refresh_button)
	filesystem_path_label = _label("Este equipo", Color("#8FAFC8"))
	filesystem_path_label.add_theme_font_size_override("font_size", 10)
	filesystem_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	media_bin_column.add_child(filesystem_path_label)
	filesystem_search = LineEdit.new()
	filesystem_search.placeholder_text = "Buscar en esta carpeta…"
	filesystem_search.clear_button_enabled = true
	filesystem_search.custom_minimum_size.y = 30
	filesystem_search.text_changed.connect(_refresh_filesystem_browser)
	media_bin_column.add_child(filesystem_search)
	filesystem_browser_scroll = ScrollContainer.new()
	filesystem_browser_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filesystem_browser_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filesystem_browser_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	media_bin_column.add_child(filesystem_browser_scroll)
	var browser_content := VBoxContainer.new()
	browser_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser_content.add_theme_constant_override("separation", 8)
	filesystem_browser_scroll.add_child(browser_content)
	filesystem_status_label = _label("Carpetas y archivos del equipo", Color("#6E88A8"))
	filesystem_status_label.add_theme_font_size_override("font_size", 10)
	browser_content.add_child(filesystem_status_label)
	filesystem_folders = GridContainer.new()
	filesystem_folders.columns = 3
	filesystem_folders.add_theme_constant_override("h_separation", 8)
	filesystem_folders.add_theme_constant_override("v_separation", 8)
	browser_content.add_child(filesystem_folders)
	filesystem_media_grid = GridContainer.new()
	filesystem_media_grid.columns = 2
	filesystem_media_grid.add_theme_constant_override("h_separation", 8)
	filesystem_media_grid.add_theme_constant_override("v_separation", 8)
	browser_content.add_child(filesystem_media_grid)
	timeline_media_bin_scroll = ScrollContainer.new()
	timeline_media_bin_scroll.custom_minimum_size.y = 280
	timeline_media_bin_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline_media_bin_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	timeline_media_bin_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	media_bin_column.add_child(timeline_media_bin_scroll)
	timeline_media_bin = HBoxContainer.new()
	timeline_media_bin.add_theme_constant_override("separation", 8)
	timeline_media_bin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline_media_bin_scroll.add_child(timeline_media_bin)
	timeline_transition_bin_scroll = ScrollContainer.new()
	timeline_transition_bin_scroll.custom_minimum_size.y = 280
	timeline_transition_bin_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	timeline_transition_bin_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline_transition_bin_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	timeline_transition_bin_scroll.visible = false
	media_bin_column.add_child(timeline_transition_bin_scroll)
	timeline_transition_bin = HBoxContainer.new()
	timeline_transition_bin.add_theme_constant_override("separation", 10)
	timeline_transition_bin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline_transition_bin_scroll.add_child(timeline_transition_bin)
	_refresh_timeline_transition_bin()
	_refresh_timeline_media_bin()
	_refresh_filesystem_browser()
	_set_timeline_library_mode("media")
	sources_bin_scroll = ScrollContainer.new()
	sources_bin_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sources_bin_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sources_bin_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sources_bin_scroll.visible = false
	media_bin_column.add_child(sources_bin_scroll)
	sources_bin = VBoxContainer.new()
	sources_bin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sources_bin.add_theme_constant_override("separation", 6)
	sources_bin_scroll.add_child(sources_bin)
	media_bin_panel.custom_minimum_size.x = clampf(library_width, 260.0, 760.0)
	filesystem_browser_scroll.resized.connect(_on_library_view_resized)
	workspace.add_child(media_bin_panel)
	var library_grip := ColorRect.new()
	library_grip.name = "LibraryResizeGrip"
	library_grip.color = Color("#16233A")
	library_grip.custom_minimum_size = Vector2(6, 0)
	library_grip.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	library_grip.tooltip_text = "Arrastra para agrandar o reducir la biblioteca"
	library_grip.gui_input.connect(_on_library_grip_input)
	workspace.add_child(library_grip)
	var preview_center := CenterContainer.new()
	preview_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.add_child(preview_center)
	var preview_column := VBoxContainer.new()
	preview_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_column.add_theme_constant_override("separation", 6)
	preview_center.add_child(preview_column)
	timeline_preview_panel = _panel()
	timeline_preview_panel.custom_minimum_size = Vector2(920, 470)
	timeline_preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_column.add_child(timeline_preview_panel)
	var preview_stack := Control.new()
	preview_stack.custom_minimum_size = Vector2(900, 456)
	preview_stack.clip_contents = true
	preview_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timeline_preview_panel.add_child(preview_stack)
	# --- transporte bajo el vídeo (estilo CapCut): zoom + exportar ---
	var transport := HBoxContainer.new()
	transport.add_theme_constant_override("separation", 6)
	transport.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_column.add_child(transport)
	var zoom_out_under := _timeline_button("−", Color("#0E2138"), ACCENT)
	zoom_out_under.tooltip_text = "Alejar la línea de tiempo"
	zoom_out_under.custom_minimum_size = Vector2(34, 28)
	zoom_out_under.pressed.connect(_timeline_zoom_out)
	transport.add_child(zoom_out_under)
	var zoom_in_under := _timeline_button("+", Color("#0E2138"), ACCENT)
	zoom_in_under.tooltip_text = "Acercar la línea de tiempo"
	zoom_in_under.custom_minimum_size = Vector2(34, 28)
	zoom_in_under.pressed.connect(_timeline_zoom_in)
	transport.add_child(zoom_in_under)
	var zoom_fit_under := _timeline_button("Ajustar", Color("#0E2138"), ACCENT)
	zoom_fit_under.custom_minimum_size = Vector2(78, 28)
	zoom_fit_under.pressed.connect(_timeline_zoom_fit)
	transport.add_child(zoom_fit_under)
	transport.add_child(_krc_bar_sep())
	var compress_bar_btn := _krc_obs_button("Exportar video y comprimirlo", _on_share_v2_compress, "primary")
	compress_bar_btn.tooltip_text = "Analiza y comprime el video a 1080p y lo integra al editor"
	transport.add_child(compress_bar_btn)
	var export_full_btn := _krc_obs_button("Exportar archivo", _on_export_full_file)
	export_full_btn.tooltip_text = "Exportar el archivo completo con todos sus gigas originales"
	transport.add_child(export_full_btn)
	transport.add_child(_krc_bar_sep())
	var remove_bg_btn := _krc_obs_button("ELIMINAR FONDO", _on_remove_background, "primary")
	remove_bg_btn.tooltip_text = "Eliminar el fondo de la imagen (PNG transparente)"
	transport.add_child(remove_bg_btn)
	var enhance_btn := _krc_obs_button("MEJORAR CALIDAD", _on_enhance_quality)
	enhance_btn.tooltip_text = "Mejorar calidad de la imagen (más resolución, nitidez y contraste)"
	transport.add_child(enhance_btn)
	transport.add_child(_krc_obs_button("PENCIL ART", _open_image_studio, "primary"))
	timeline_preview_texture = TextureRect.new()
	timeline_preview_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timeline_preview_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	timeline_preview_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	timeline_preview_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_stack.add_child(timeline_preview_texture)

	# ── Capas estilo OBS dentro del editor (Pantalla + Cámara movible/redimensionable) ──
	var obs_screen_layer := TextureRect.new()
	obs_screen_layer.name = "OBSScreenLayer"
	obs_screen_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	obs_screen_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	obs_screen_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	obs_screen_layer.visible = false
	obs_screen_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obs_screen_layer.z_index = 5
	preview_stack.add_child(obs_screen_layer)
	set_meta("obs_screen_layer", obs_screen_layer)

	var obs_cam_layer := TextureRect.new()
	obs_cam_layer.name = "OBSCamLayer"
	obs_cam_layer.position = Vector2(620, 260)
	obs_cam_layer.size = Vector2(256, 144)
	obs_cam_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	obs_cam_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	obs_cam_layer.visible = false
	obs_cam_layer.z_index = 10
	obs_cam_layer.mouse_default_cursor_shape = Control.CURSOR_MOVE
	obs_cam_layer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			obs_cam_layer.position += (ev as InputEventMouseMotion).relative
		elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				obs_cam_layer.size = (obs_cam_layer.size * 1.08).clamp(Vector2(120, 68), Vector2(720, 405))
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				obs_cam_layer.size = (obs_cam_layer.size * 0.92).clamp(Vector2(120, 68), Vector2(720, 405))
	)
	preview_stack.add_child(obs_cam_layer)
	set_meta("obs_cam_layer", obs_cam_layer)
	timeline_video_player = VideoStreamPlayer.new()
	timeline_video_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timeline_video_player.expand = true
	timeline_video_player.autoplay = false
	timeline_video_player.loop = false
	timeline_video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timeline_video_player.visible = false
	preview_stack.add_child(timeline_video_player)
	timeline_overlay_texture = TextureRect.new()
	timeline_overlay_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timeline_overlay_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	timeline_overlay_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	timeline_overlay_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_stack.add_child(timeline_overlay_texture)
	timeline_preview_placeholder = _label("Selecciona un clip para previsualizar", MUTED)
	timeline_preview_placeholder.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	timeline_preview_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timeline_preview_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_stack.add_child(timeline_preview_placeholder)

	# ── Barra de reproducción estilo YouTube DENTRO del video (transparente) ──
	var yt_bar := PanelContainer.new()
	yt_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	yt_bar.offset_top = -54
	yt_bar.offset_bottom = 0
	yt_bar.z_index = 20
	var yt_sb := StyleBoxFlat.new()
	yt_sb.bg_color = Color(0.0, 0.0, 0.0, 0.16)
	yt_sb.set_content_margin_all(6)
	yt_bar.add_theme_stylebox_override("panel", yt_sb)
	preview_stack.add_child(yt_bar)

	var yt_vbox := VBoxContainer.new()
	yt_vbox.add_theme_constant_override("separation", 3)
	yt_bar.add_child(yt_vbox)

	var yt_seek := HSlider.new()
	yt_seek.min_value = 0.0
	yt_seek.max_value = 100.0
	yt_seek.step = 0.1
	yt_seek.custom_minimum_size = Vector2(0, 10)
	var seek_bg := StyleBoxFlat.new()
	seek_bg.bg_color = Color(1.0, 1.0, 1.0, 0.25)
	seek_bg.set_corner_radius_all(3)
	seek_bg.content_margin_top = 2
	seek_bg.content_margin_bottom = 2
	var seek_fill := StyleBoxFlat.new()
	seek_fill.bg_color = Color(1.0, 0.0, 0.2, 0.95) # Rojo YouTube
	seek_fill.set_corner_radius_all(3)
	yt_seek.add_theme_stylebox_override("slider", seek_bg)
	yt_seek.add_theme_stylebox_override("grabber_area", seek_fill)
	yt_seek.add_theme_stylebox_override("grabber_area_highlight", seek_fill)
	yt_seek.value_changed.connect(func(val: float):
		var dur := _timeline_content_duration()
		if dur > 0.0:
			_seek_timeline_to((val / 100.0) * dur)
	)
	yt_vbox.add_child(yt_seek)

	var yt_row := HBoxContainer.new()
	yt_row.add_theme_constant_override("separation", 6)
	yt_vbox.add_child(yt_row)

	var yt_empty := StyleBoxEmpty.new()
	var yt_hover := StyleBoxFlat.new()
	yt_hover.bg_color = Color(1.0, 1.0, 1.0, 0.16)
	yt_hover.set_corner_radius_all(6)

	timeline_play_button = _krc_obs_button("▶", _toggle_timeline_playback)
	timeline_play_button.custom_minimum_size = Vector2(34, 28)
	timeline_play_button.add_theme_stylebox_override("normal", yt_empty)
	timeline_play_button.add_theme_stylebox_override("hover", yt_hover)
	yt_row.add_child(timeline_play_button)

	var mute_btn := _krc_obs_button("🔊", func(): pass)
	mute_btn.custom_minimum_size = Vector2(34, 28)
	mute_btn.add_theme_stylebox_override("normal", yt_empty)
	mute_btn.add_theme_stylebox_override("hover", yt_hover)
	mute_btn.pressed.connect(func():
		var is_muted := mute_btn.text == "🔇"
		var vol := 0.0 if is_muted else -80.0
		if timeline_video_player != null:
			timeline_video_player.volume_db = vol
		if timeline_audio_player != null:
			timeline_audio_player.volume_db = vol
		mute_btn.text = "🔊" if is_muted else "🔇"
	)
	yt_row.add_child(mute_btn)

	timeline_preview_time_label = _label("00:00.0", Color.WHITE)
	timeline_preview_time_label.add_theme_font_size_override("font_size", 12)
	yt_row.add_child(timeline_preview_time_label)

	# Tarjeta de progreso de compresión (superior derecha del editor)
	var top_comp_box := PanelContainer.new()
	top_comp_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_comp_box.offset_left = -430
	top_comp_box.offset_top = 10
	top_comp_box.offset_right = -12
	top_comp_box.offset_bottom = 68
	top_comp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_comp_box.z_index = 25
	top_comp_box.visible = false
	var tcb_sb := StyleBoxFlat.new()
	tcb_sb.bg_color = Color(0.06, 0.07, 0.11, 0.88)
	tcb_sb.border_color = Color(0.0, 0.83, 1.0, 0.65)
	tcb_sb.set_border_width_all(1)
	tcb_sb.set_corner_radius_all(8)
	tcb_sb.set_content_margin_all(8)
	top_comp_box.add_theme_stylebox_override("panel", tcb_sb)
	preview_stack.add_child(top_comp_box)

	var tcb_v := VBoxContainer.new()
	tcb_v.add_theme_constant_override("separation", 4)
	top_comp_box.add_child(tcb_v)

	var top_size_lbl := _label("", Color(0.92, 0.96, 1.0, 1.0))
	top_size_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_size_lbl.add_theme_font_size_override("font_size", 12)
	top_size_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcb_v.add_child(top_size_lbl)

	var top_comp_bar := ProgressBar.new()
	top_comp_bar.min_value = 0.0
	top_comp_bar.max_value = 100.0
	top_comp_bar.value = 0.0
	top_comp_bar.custom_minimum_size = Vector2(395, 14)
	top_comp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.15, 0.17, 0.22, 1.0)
	pb_bg.set_corner_radius_all(4)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.0, 0.83, 1.0, 1.0)
	pb_fill.set_corner_radius_all(4)
	top_comp_bar.add_theme_stylebox_override("background", pb_bg)
	top_comp_bar.add_theme_stylebox_override("fill", pb_fill)
	tcb_v.add_child(top_comp_bar)

	set_meta("compress_box", top_comp_box)
	set_meta("compress_size_lbl", top_size_lbl)
	set_meta("compress_bar", top_comp_bar)

	var yt_spacer := Control.new()
	yt_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yt_row.add_child(yt_spacer)

	# ── Overlay de subtítulos estilo YouTube (encima de yt_bar) ──
	var sub_panel := PanelContainer.new()
	sub_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub_panel.offset_top = -108
	sub_panel.offset_bottom = -66
	sub_panel.offset_left = -320
	sub_panel.offset_right = 320
	sub_panel.z_index = 19
	sub_panel.visible = false
	sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_sb := StyleBoxFlat.new()
	sub_sb.bg_color = Color(0.0, 0.0, 0.0, 0.72)
	sub_sb.set_corner_radius_all(6)
	sub_sb.content_margin_left = 14
	sub_sb.content_margin_right = 14
	sub_sb.content_margin_top = 4
	sub_sb.content_margin_bottom = 4
	sub_panel.add_theme_stylebox_override("panel", sub_sb)
	preview_stack.add_child(sub_panel)

	var sub_lbl := Label.new()
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_color_override("font_color", Color.WHITE)
	sub_lbl.add_theme_font_size_override("font_size", 16)
	sub_panel.add_child(sub_lbl)
	set_meta("sub_panel", sub_panel)
	set_meta("sub_lbl", sub_lbl)
	set_meta("sub_enabled", false)
	set_meta("sub_cues", [])

	var sub_dialog := FileDialog.new()
	sub_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	sub_dialog.access = FileDialog.ACCESS_FILESYSTEM
	sub_dialog.filters = PackedStringArray(["*.srt, *.vtt ; Subtítulos"])
	sub_dialog.file_selected.connect(func(p: String):
		var cues := _parse_srt(p)
		set_meta("sub_cues", cues)
		set_meta("sub_enabled", true)
		_refresh_subtitle_overlay(timeline_playhead_time)
	)
	add_child(sub_dialog)

	var cc_btn := MenuButton.new()
	cc_btn.text = "💬"
	cc_btn.tooltip_text = "Subtítulos (CC)"
	cc_btn.custom_minimum_size = Vector2(34, 28)
	cc_btn.add_theme_stylebox_override("normal", yt_empty)
	cc_btn.add_theme_stylebox_override("hover", yt_hover)
	var cc_pop := cc_btn.get_popup()
	cc_pop.add_item("Activar / Desactivar CC", 0)
	cc_pop.add_item("Cargar archivo .srt / .vtt", 1)
	cc_pop.id_pressed.connect(func(id: int):
		if id == 0:
			var en := not bool(get_meta("sub_enabled", false))
			set_meta("sub_enabled", en)
			cc_btn.modulate = Color(1.0, 0.25, 0.3, 1.0) if en else Color.WHITE
			_refresh_subtitle_overlay(timeline_playhead_time)
		elif id == 1:
			sub_dialog.popup_centered(Vector2i(700, 480))
	)
	yt_row.add_child(cc_btn)

	var qual_menu := MenuButton.new()
	qual_menu.text = "⚙️"
	qual_menu.tooltip_text = "Calidad de reproducción"
	qual_menu.custom_minimum_size = Vector2(34, 28)
	qual_menu.add_theme_stylebox_override("normal", yt_empty)
	qual_menu.add_theme_stylebox_override("hover", yt_hover)
	var qpop := qual_menu.get_popup()
	qpop.add_item("4K · 2160p", 0)
	qpop.add_item("1080p · Full HD", 1)
	qpop.add_item("720p · HD", 2)
	qpop.add_item("480p", 3)
	qpop.id_pressed.connect(func(id: int):
		qual_menu.tooltip_text = "Calidad: " + qpop.get_item_text(id)
	)
	yt_row.add_child(qual_menu)

	var fs_btn := _krc_obs_button("⛶", func(): pass)
	fs_btn.tooltip_text = "Expandir vista de video"
	fs_btn.custom_minimum_size = Vector2(34, 28)
	fs_btn.add_theme_stylebox_override("normal", yt_empty)
	fs_btn.add_theme_stylebox_override("hover", yt_hover)
	fs_btn.pressed.connect(func():
		var expanded := not bool(fs_btn.get_meta("expanded", false))
		fs_btn.set_meta("expanded", expanded)
		if media_bin_panel != null: media_bin_panel.visible = not expanded
		if library_grip != null: library_grip.visible = not expanded
		if timeline_tracks_area != null: timeline_tracks_area.visible = not expanded
		if transport != null: transport.visible = not expanded
		if expanded:
			var vp_sz := get_viewport_rect().size
			var target_sz := Vector2(maxf(1200.0, vp_sz.x - 90.0), maxf(680.0, vp_sz.y - 140.0))
			timeline_preview_panel.custom_minimum_size = target_sz
			preview_stack.custom_minimum_size = target_sz - Vector2(16.0, 14.0)
			fs_btn.text = "🗗"
		else:
			timeline_preview_panel.custom_minimum_size = Vector2(920, 470)
			preview_stack.custom_minimum_size = Vector2(900, 456)
			fs_btn.text = "⛶"
	)
	yt_row.add_child(fs_btn)
	timeline_audio_player = AudioStreamPlayer.new()
	add_child(timeline_audio_player)
	timeline_preview_timer = Timer.new()
	timeline_preview_timer.one_shot = true
	timeline_preview_timer.wait_time = 0.14
	timeline_preview_timer.timeout.connect(_flush_timeline_preview)
	add_child(timeline_preview_timer)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	timeline_track_labels = VBoxContainer.new()
	timeline_track_labels.custom_minimum_size.x = 80
	timeline_track_labels.add_theme_constant_override("separation", 0)
	body.add_child(timeline_track_labels)
	var track_spacer := Control.new()
	track_spacer.custom_minimum_size.y = 24
	timeline_track_labels.add_child(track_spacer)
	for track_index in range(3):
		var label_box := CenterContainer.new()
		label_box.custom_minimum_size.y = TIMELINE_TRACK_HEIGHT
		timeline_track_labels.add_child(label_box)
		var track_label := _label("PISTA %d" % (track_index + 1), Color("#8FA6C0"))
		track_label.add_theme_font_size_override("font_size", 11)
		track_label.add_theme_constant_override("outline_size", 1)
		track_label.add_theme_color_override("font_outline_color", Color("#04070D"))
		label_box.add_child(track_label)
	timeline_scroll = ScrollContainer.new()
	timeline_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	timeline_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	timeline_scroll.add_theme_constant_override("scrollbar_size", 9)
	body.add_child(timeline_scroll)
	var horizontal_scrollbar := timeline_scroll.get_h_scroll_bar()
	var scrollbar_track := StyleBoxFlat.new()
	scrollbar_track.bg_color = Color("#070B14")
	scrollbar_track.set_corner_radius_all(2)
	horizontal_scrollbar.add_theme_stylebox_override("scroll", scrollbar_track)
	var scrollbar_grabber := StyleBoxFlat.new()
	scrollbar_grabber.bg_color = Color("#2A3B55")
	scrollbar_grabber.set_corner_radius_all(2)
	horizontal_scrollbar.add_theme_stylebox_override("grabber", scrollbar_grabber)
	var scrollbar_hover := scrollbar_grabber.duplicate() as StyleBoxFlat
	scrollbar_hover.bg_color = Color("#4A7BA6")
	horizontal_scrollbar.add_theme_stylebox_override("grabber_highlight", scrollbar_hover)
	timeline_canvas = Control.new()
	timeline_canvas.custom_minimum_size = Vector2(TIMELINE_INITIAL_WIDTH, 24.0 + TIMELINE_TRACK_HEIGHT * 3.0)
	timeline_scroll.add_child(timeline_canvas)
	timeline_ruler = Control.new()
	timeline_ruler.position = Vector2.ZERO
	timeline_ruler.size = Vector2(TIMELINE_INITIAL_WIDTH, 24)
	timeline_canvas.add_child(timeline_ruler)
	timeline_tracks_area = Control.new()
	timeline_tracks_area.set_script(TimelineDropTargetScript)
	timeline_tracks_area.position = Vector2(0, 24)
	timeline_tracks_area.size = Vector2(TIMELINE_INITIAL_WIDTH, TIMELINE_TRACK_HEIGHT * 3.0)
	timeline_canvas.add_child(timeline_tracks_area)
	timeline_tracks_area.gui_input.connect(_on_timeline_surface_input.bind(false))
	timeline_tracks_area.connect("media_dropped", _on_timeline_media_dropped)
	timeline_tracks_area.connect("transition_dropped", _on_timeline_transition_dropped)
	timeline_ruler.gui_input.connect(_on_timeline_surface_input.bind(true))
	for track_index in range(3):
		var lane := ColorRect.new()
		lane.position = Vector2(0, track_index * TIMELINE_TRACK_HEIGHT)
		lane.size = Vector2(TIMELINE_INITIAL_WIDTH, TIMELINE_TRACK_HEIGHT - 2)
		lane.color = [Color("#0C1526"), Color("#0A1220"), Color("#0C1526")][track_index]
		lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		timeline_tracks_area.add_child(lane)
		timeline_lane_backgrounds.append(lane)
	timeline_playhead_line = ColorRect.new()
	timeline_playhead_line.color = Color("#9FD4FF")
	timeline_playhead_line.custom_minimum_size.x = 2
	timeline_playhead_line.size = Vector2(2, TIMELINE_TRACK_HEIGHT * 3.0)
	timeline_playhead_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timeline_playhead_line.z_index = 20
	timeline_tracks_area.add_child(timeline_playhead_line)
	_layout_timeline_canvas(TIMELINE_INITIAL_WIDTH)
	timeline_import_dialog = FileDialog.new()
	timeline_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	timeline_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	timeline_import_dialog.use_native_dialog = true
	timeline_import_dialog.title = "Importar videos, imágenes o audio"
	timeline_import_dialog.add_filter("*.mp4, *.mov, *.mkv, *.avi, *.webm ; Videos")
	timeline_import_dialog.add_filter("*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Imágenes")
	timeline_import_dialog.add_filter("*.mp3, *.wav, *.ogg ; Audio")
	timeline_import_dialog.files_selected.connect(_on_timeline_import_files)
	add_child(timeline_import_dialog)
	# Barra de línea de tiempo (zoom/imán/...) al PIE, donde estaba la barra del editor.
	column.add_child(toolbar)
	_update_timeline_playhead_visual()


func _layout_timeline_canvas(width: float) -> void:
	if timeline_canvas == null or timeline_tracks_area == null:
		return
	timeline_canvas.custom_minimum_size = Vector2(width, 24.0 + TIMELINE_TRACK_HEIGHT * 3.0)
	timeline_canvas.size = timeline_canvas.custom_minimum_size
	timeline_ruler.size = Vector2(width, 24.0)
	timeline_tracks_area.size = Vector2(width, TIMELINE_TRACK_HEIGHT * 3.0)
	for lane in timeline_lane_backgrounds:
		lane.size.x = width
	_rebuild_timeline_grid(width)
	_rebuild_timeline_ruler()
	_layout_timeline_add_buttons()


func _timeline_zoom_in() -> void:
	_apply_timeline_zoom(timeline_zoom * 1.25)


func _timeline_zoom_out() -> void:
	_apply_timeline_zoom(timeline_zoom / 1.25)


func _timeline_zoom_fit() -> void:
	var content_end := 0.0
	for entry in timeline_clip_data:
		content_end = maxf(content_end, float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0)))
	content_end = maxf(content_end, 10.0)
	var view_width := maxf(320.0, timeline_scroll.size.x - 24.0) if timeline_scroll != null else 900.0
	_apply_timeline_zoom((view_width / content_end) / TIMELINE_BASE_PX_PER_SECOND, 0.0)
	if timeline_scroll != null:
		timeline_scroll.scroll_horizontal = 0
	status_label.text = "Línea de tiempo ajustada a la pantalla (%d%%)." % int(round(timeline_zoom * 100.0))


func _apply_timeline_zoom(new_zoom: float, anchor_time: float = -1.0) -> void:
	if timeline_scroll == null:
		return
	var anchor := anchor_time if anchor_time >= 0.0 else timeline_playhead_time
	var scroll_before := float(timeline_scroll.scroll_horizontal)
	var anchor_screen_x := anchor * timeline_px_per_second - scroll_before
	timeline_zoom = clampf(new_zoom, TIMELINE_MIN_ZOOM, TIMELINE_MAX_ZOOM)
	timeline_px_per_second = TIMELINE_BASE_PX_PER_SECOND * timeline_zoom
	_update_timeline_canvas_width()
	for entry in timeline_clip_data:
		_update_timeline_clip_view(entry)
	_layout_timeline_add_buttons()
	_refresh_timeline_transitions()
	_update_timeline_playhead_visual()
	var target_scroll := anchor * timeline_px_per_second - anchor_screen_x
	timeline_scroll.scroll_horizontal = int(round(maxf(0.0, target_scroll)))
	if timeline_zoom_label != null:
		timeline_zoom_label.text = "%d%%" % int(round(timeline_zoom * 100.0))
	if timeline_zoom_slider != null and not is_equal_approx(timeline_zoom_slider.value, timeline_zoom):
		timeline_zoom_slider.value = timeline_zoom


func _on_timeline_snap_toggled(enabled: bool) -> void:
	timeline_snap_enabled = enabled
	status_label.text = "Imán activado: los clips se pegan a los bordes." if enabled else "Imán desactivado: movimiento libre."


func _on_timeline_zoom_slider(value: float) -> void:
	if timeline_zoom_slider == null:
		return
	if is_equal_approx(timeline_zoom, value):
		return
	_apply_timeline_zoom(value)


func _timeline_button(caption: String, fill: Color, accent: Color) -> Button:
	var button := _button(caption, fill)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	normal.border_color = accent.darkened(0.12)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.08)
	hover.border_color = accent.lightened(0.12)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.42)
	hover.shadow_size = 8
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.lightened(0.22)
	pressed.border_color = accent
	button.add_theme_stylebox_override("pressed", pressed)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#0A1220")
	disabled.border_color = Color("#16233A")
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_disabled_color", Color("#55688A"))
	_attach_hover_animation(button, accent)
	return button


func _krc_bar_sep() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(9, 26)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = Color("#16233A")
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 4
	line.offset_right = -4
	line.offset_top = 5
	line.offset_bottom = -5
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(line)
	return holder


func _krc_obs_button(caption: String, action: Callable, kind: String = "normal") -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.tooltip_text = caption
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 40)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_font_size_override("font_size", 13)
	btn.resized.connect(func(): btn.pivot_offset = btn.size * 0.5)
	btn.mouse_entered.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(1.06, 1.06), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	btn.button_down.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(0.93, 0.93), 0.06)
	)
	btn.button_up.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(1.04, 1.04), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	var bg := Color("#1E212B")
	var border := Color("#2D3242")
	var fg := Color("#E2E8F0")
	var hover_bg := Color("#282C3A")
	var hover_border := Color("#00D4FF")
	var hover_fg := Color("#FFFFFF")
	if kind == "primary":
		bg = KRC_ACCENT
		border = KRC_ACCENT_SOFT
		fg = Color("#04101F")
		hover_bg = KRC_ACCENT_SOFT
		hover_border = Color("#9FD4FF")
		hover_fg = Color("#04101F")
	elif kind == "danger":
		bg = Color("#2E1C1C")
		border = Color("#5E2A2A")
		fg = Color("#EFA0A0")
		hover_bg = Color("#7A2A2A")
		hover_border = Color("#C05050")
		hover_fg = Color("#FFE4E4")
	elif kind == "record":
		bg = Color("#2E1C1C")
		border = Color("#7A2B2B")
		fg = Color("#F06A6A")
		hover_bg = Color("#8E2626")
		hover_border = Color("#E05A5A")
		hover_fg = Color("#FFFFFF")
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(3)
		style.set_border_width_all(1)
		style.bg_color = bg
		style.border_color = border
		style.content_margin_left = 11
		style.content_margin_right = 11
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		if state == "hover":
			style.bg_color = hover_bg
			style.border_color = hover_border
		elif state == "pressed":
			style.bg_color = bg.darkened(0.2)
			style.border_color = hover_border
		elif state == "disabled":
			style.bg_color = Color("#080D16")
			style.border_color = Color("#0A111C")
		btn.add_theme_stylebox_override(state, style)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", hover_fg)
	btn.add_theme_color_override("font_pressed_color", hover_fg)
	btn.add_theme_color_override("font_disabled_color", Color("#4A5A72"))
	btn.pressed.connect(action)
	return btn


func _krc_save_project() -> void:
	_save_settings()
	if status_label != null:
		status_label.text = "Proyecto guardado."


func _current_image_path() -> String:
	# cualquier foto que esté en pantalla / seleccionada
	if not selected_media_path.is_empty() and FileAccess.file_exists(selected_media_path) and _is_image_path(selected_media_path):
		return selected_media_path
	for entry in timeline_clip_data:
		var k := str(entry.get("kind", ""))
		var pth := str(entry.get("path", ""))
		if k == "image" and not pth.is_empty() and FileAccess.file_exists(pth):
			return pth
		if _is_image_path(pth) and not pth.is_empty() and FileAccess.file_exists(pth):
			return pth
	for mf in media_files:
		var ps := str(mf)
		if _is_image_path(ps) and not ps.is_empty() and FileAccess.file_exists(ps):
			return ps
	return ""


func _on_remove_background() -> void:
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	var img := _current_image_path()
	if img.is_empty():
		if c_lbl != null:
			c_lbl.text = "⚠️ Pon una foto en pantalla primero"
		return
	if recorder == null:
		return
	if c_lbl != null:
		c_lbl.text = "⏳ Eliminando fondo..."
	recorder._ensure_service()
	recorder._send({"command": "remove_background", "settings": {"image_path": img}})


func _on_enhance_quality() -> void:
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	var img := _current_image_path()
	if img.is_empty():
		if c_lbl != null:
			c_lbl.text = "⚠️ Pon una foto en pantalla primero"
		return
	if recorder == null:
		return
	if c_lbl != null:
		c_lbl.text = "⏳ Mejorando calidad..."
	recorder._ensure_service()
	recorder._send({"command": "enhance_quality", "settings": {"image_path": img}})


func _open_pinsel_art(preferred_image: String = "") -> bool:
	# PINSEL ART: abre la app completa de edición de imagen en ventana tipo aplicación
	if not PinselArtLauncher.launch(preferred_image):
		return false
	if status_label != null:
		status_label.text = "PINSEL ART abierto"
	return true


func _open_image_studio() -> void:
	# PENCIL ART: primero el estudio PINSEL ART completo (con la foto seleccionada)
	var img_path := ""
	if has_method("_current_image_path"):
		img_path = _current_image_path()
	if img_path.is_empty() and not selected_media_path.is_empty() and _is_image_path(selected_media_path) and FileAccess.file_exists(selected_media_path):
		img_path = selected_media_path
	if _open_pinsel_art(img_path):
		return
	# respaldo: editor interno de Godot
	if image_studio == null:
		image_studio = ImageStudioScript.new()
		image_studio.name = "ImageStudio"
		add_child(image_studio)
	if krc_theme != null:
		image_studio.theme = krc_theme
	if image_studio.has_method("open_image"):
		image_studio.open_image(img_path)
	else:
		image_studio.visible = true
	# subir a la capa más alta
	image_studio.move_to_front()
	image_studio.visible = true


func _krc_export() -> void:
	_render_timeline_to_mp4()


func _krc_open_templates() -> void:
	if timeline_panel == null:
		return
	if not timeline_panel.visible:
		_toggle_timeline()
	_set_timeline_library_mode("transitions")


func _rail_button(caption: String, hint: String) -> Button:
	var button := _timeline_button(caption, Color("#0C1526"), Color("#4A7BA6"))
	button.tooltip_text = hint
	button.custom_minimum_size = Vector2(46, 40)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 20)
	return button


func _attach_hover_animation(control: Control, accent: Color) -> void:
	control.pivot_offset = control.custom_minimum_size * 0.5
	control.mouse_entered.connect(func() -> void:
		if not is_instance_valid(control):
			return
		control.pivot_offset = control.size * 0.5
		control.z_index = 4
		var tween := control.create_tween()
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(control, "scale", Vector2(1.055, 1.055), 0.12)
	)
	control.mouse_exited.connect(func() -> void:
		if not is_instance_valid(control):
			return
		control.z_index = 0
		var tween := control.create_tween()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(control, "scale", Vector2.ONE, 0.13)
	)
	if control is Button:
		(control as Button).pressed.connect(func() -> void:
			if not is_instance_valid(control):
				return
			var tween := control.create_tween()
			tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(control, "scale", Vector2(0.94, 0.94), 0.055)
			tween.tween_property(control, "scale", Vector2(1.055, 1.055) if control.get_global_rect().has_point(get_global_mouse_position()) else Vector2.ONE, 0.11)
		)


func _rebuild_timeline_grid(width: float) -> void:
	var step := 5
	if timeline_px_per_second >= 90.0:
		step = 1
	elif timeline_px_per_second >= 44.0:
		step = 2
	for lane in timeline_lane_backgrounds:
		for child in lane.get_children():
			child.queue_free()
		for second in range(step, int(width / timeline_px_per_second) + 1, step):
			var grid_line := ColorRect.new()
			grid_line.position = Vector2(second * timeline_px_per_second, 0)
			grid_line.size = Vector2(1, lane.size.y)
			grid_line.color = Color(0.35, 0.62, 0.92, 0.08 if second % (step * 2) != 0 else 0.17)
			grid_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lane.add_child(grid_line)


func _toggle_timeline() -> void:
	if timeline_panel == null:
		return
	timeline_panel.visible = not timeline_panel.visible
	if timeline_panel.visible:
		if settings_panel != null:
			settings_panel.visible = false
		_refresh_timeline()
	else:
		_pause_timeline_playback()
	_krc_sync_studio_visibility()


func _refresh_timeline() -> void:
	for entry in timeline_clip_data:
		_update_timeline_clip_view(entry)
	_update_timeline_canvas_width()
	_layout_timeline_add_buttons()
	_refresh_timeline_transitions()
	_update_timeline_selection()
	_update_timeline_playhead_visual()


func _refresh_timeline_transitions() -> void:
	if timeline_tracks_area == null:
		return
	for node in timeline_transition_nodes:
		if is_instance_valid(node):
			node.queue_free()
	timeline_transition_nodes.clear()
	for track_index in range(3):
		var lane_entries: Array[Dictionary] = []
		for entry in timeline_clip_data:
			if int(entry.get("track", -1)) == track_index:
				lane_entries.append(entry)
		lane_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.get("position", 0.0)) < float(b.get("position", 0.0)))
		for index in range(lane_entries.size() - 1):
			var current: Dictionary = lane_entries[index]
			var following: Dictionary = lane_entries[index + 1]
			var join_time := float(current.get("position", 0.0)) + float(current.get("duration", 0.0))
			if absf(join_time - float(following.get("position", 0.0))) > 0.08:
				continue
			var fade_duration := float(current.get("transition_after", 0.0))
			var transition_id := str(current.get("transition_after_id", "crossfade"))
			var marker := Panel.new()
			marker.custom_minimum_size = Vector2(24, 24)
			marker.size = Vector2(24, 24)
			marker.position = Vector2(join_time * timeline_px_per_second - 12.0, track_index * TIMELINE_TRACK_HEIGHT + 32.0)
			marker.z_index = 15
			marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var marker_style := StyleBoxFlat.new()
			marker_style.bg_color = Color("#383838")
			marker_style.border_color = Color("#4A7BA6") if fade_duration > 0.0 else Color("#33465F")
			marker_style.set_border_width_all(1)
			marker_style.set_corner_radius_all(2)
			marker.add_theme_stylebox_override("panel", marker_style)
			var marker_label := _label("◌" if fade_duration > 0.0 else "·", Color("#4A7BA6") if fade_duration > 0.0 else MUTED)
			marker_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			marker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			marker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			marker_label.tooltip_text = "%s · %.2f s" % [transition_id.replace("_", " "), fade_duration] if fade_duration > 0.0 else "Arrastra una transición aquí"
			marker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			marker.add_child(marker_label)
			timeline_tracks_area.add_child(marker)
			timeline_transition_nodes.append(marker)


func _cycle_timeline_transition(clip_id: int) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	var choices := [
		{"id": "", "duration": 0.0},
		{"id": "crossfade", "duration": 0.5},
		{"id": "fade_black", "duration": 0.6},
		{"id": "fade_white", "duration": 0.6},
		{"id": "wipe_left", "duration": 0.5},
		{"id": "zoom_in", "duration": 0.7},
	]
	var current_id := str(entry.get("transition_after_id", ""))
	var current_index := 0
	for choice_index in range(choices.size()):
		if str(choices[choice_index]["id"]) == current_id:
			current_index = choice_index
			break
	var selected: Dictionary = choices[(current_index + 1) % choices.size()]
	entry["transition_after"] = float(selected["duration"])
	entry["transition_after_id"] = str(selected["id"])
	timeline_clip_data[index] = entry
	_refresh_timeline_transitions()


func _update_timeline_selection() -> void:
	if timeline_delete_button != null:
		timeline_delete_button.disabled = timeline_selected_clip_id < 0
	if timeline_split_button != null:
		timeline_split_button.disabled = timeline_selected_clip_id < 0
	for entry in timeline_clip_data:
		var clip := entry.get("node") as Control
		if clip == null:
			continue
		var face := clip.get_node_or_null("TimelineClipFace") as Panel
		if face == null:
			continue
		var style := face.get_theme_stylebox("panel") as StyleBoxFlat
		if style == null:
			continue
		var selected := int(entry.get("id", -1)) == timeline_selected_clip_id
		var kind := str(entry.get("kind", "video"))
		var accent := Color("#4A7BA6") if kind == "video" else Color("#5A9FD0") if kind == "image" else Color("#4A9AB8")
		style.border_color = ACCENT if selected else accent
		style.set_border_width_all(2 if selected else 1)
		style.shadow_color = Color(0.18, 0.61, 1.0, 0.45) if selected else Color(accent.r, accent.g, accent.b, 0.12)
		style.shadow_size = 10 if selected else 3


func _split_selected_timeline_clip() -> void:
	var index := _find_timeline_clip_index(timeline_selected_clip_id)
	if index < 0:
		status_label.text = "Selecciona primero un clip para cortarlo."
		return
	var original: Dictionary = timeline_clip_data[index]
	var clip_start := float(original.get("position", 0.0))
	var clip_end := clip_start + float(original.get("duration", 0.0))
	var cut_time := timeline_playhead_time
	if cut_time <= clip_start + TIMELINE_MIN_DURATION or cut_time >= clip_end - TIMELINE_MIN_DURATION:
		status_label.text = "Mueve el cabezal dentro del clip, dejando al menos %.1f s a cada lado." % TIMELINE_MIN_DURATION
		return
	var source_cut := float(original.get("source_in", 0.0)) + cut_time - clip_start
	var right := original.duplicate()
	timeline_clip_serial += 1
	right["id"] = timeline_clip_serial
	right["position"] = cut_time
	right["source_in"] = source_cut
	right["duration"] = clip_end - cut_time
	right["node"] = null
	right.erase("ripple_shifted_ids")
	right.erase("ripple_duration_applied")
	original["source_out"] = source_cut
	original["duration"] = cut_time - clip_start
	original["transition_after"] = 0.0
	original["transition_after_id"] = ""
	timeline_clip_data[index] = original
	timeline_clip_data.insert(index + 1, right)
	timeline_selected_clip_id = int(right["id"])
	_create_timeline_clip_view(right)
	_refresh_timeline()
	_seek_timeline_to(cut_time)
	status_label.text = "Clip dividido en %s." % _format_timeline_time(cut_time)


func _delete_selected_timeline_clip() -> void:
	if timeline_selected_clip_id < 0:
		return
	_invalidate_completed_video()
	var index := _find_timeline_clip_index(timeline_selected_clip_id)
	if index < 0:
		timeline_selected_clip_id = -1
		_update_timeline_selection()
		return
	var removed: Dictionary = timeline_clip_data[index]
	var node := removed.get("node") as Control
	if node != null:
		node.queue_free()
	timeline_clip_data.remove_at(index)
	timeline_selected_clip_id = -1
	if str(removed.get("path", "")) == timeline_main_path:
		timeline_main_path = ""
		timeline_main_duration = 0.0
		for entry in timeline_clip_data:
			if str(entry.get("kind", "")) == "video":
				timeline_main_path = str(entry.get("path", ""))
				timeline_main_duration = float(entry.get("source_duration", 0.0))
	_refresh_timeline()


func _open_timeline_import_picker(track_index: int = -1) -> void:
	timeline_import_track = track_index
	timeline_import_dialog.popup_centered(Vector2i(1000, 660))


func _on_timeline_import_files(paths: PackedStringArray) -> void:
	var added_count := 0
	var target_track := timeline_import_track
	for path in paths:
		var file_path := str(path)
		if file_path.is_empty():
			continue
		if file_path.begins_with("file://"):
			file_path = file_path.trim_prefix("file://").uri_decode()
		if not FileAccess.file_exists(file_path):
			continue
		var extension := file_path.get_extension().to_lower()
		var kind := "video"
		if _is_image_path(file_path):
			kind = "image"
		elif extension in MUSIC_EXTENSIONS:
			kind = "audio"
		var previous_count := timeline_media_library.size()
		_add_media_to_library(file_path, kind)
		if timeline_media_library.size() > previous_count:
			added_count += 1
		# Además de añadirlo a la biblioteca, colócalo al instante en la línea de tiempo.
		var track := target_track
		if track < 0:
			track = 0 if kind == "image" else 2 if kind == "audio" else 1
		_add_timeline_clip(kind, file_path, 0.0, track, -1.0)
	timeline_import_track = -1
	if added_count > 0:
		_refresh_timeline()
		if status_label != null:
			status_label.text = "%d medio(s) añadido(s) a la biblioteca y a la línea de tiempo." % added_count
	else:
		if status_label != null:
			status_label.text = "No se encontraron medios compatibles en la selección."
	_show_notice("Importación: %d medio(s)." % added_count)


func _open_global_timeline_import() -> void:
	if timeline_panel != null and not timeline_panel.visible:
		_toggle_timeline()
	_open_timeline_import_picker(-1)


func _open_global_recent_video() -> void:
	if timeline_panel != null and not timeline_panel.visible:
		_toggle_timeline()
	_add_recent_video()


func _add_recent_video() -> void:
	if last_recording_path.is_empty() or not FileAccess.file_exists(last_recording_path):
		_on_error("Todavía no hay un video reciente para añadir.")
		return
	_add_media_to_library(last_recording_path, "video")
	status_label.text = "Video reciente añadido a la biblioteca. Arrástralo a cualquiera de las pistas."


func _add_media_to_library(path: String, kind: String) -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	for item in timeline_media_library:
		if str(item.get("path", "")) == path:
			return
	timeline_media_library.append({"path": path, "kind": kind})
	_refresh_timeline_media_bin()


func _refresh_timeline_media_bin() -> void:
	if timeline_media_bin == null:
		return
	for child in timeline_media_bin.get_children():
		child.queue_free()
	timeline_media_tiles.clear()
	if timeline_media_library.is_empty():
		var empty_label := _label("La biblioteca está vacía · Añade medios y arrástralos a la línea de tiempo", Color("#6E88A8"))
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_label.custom_minimum_size = Vector2(480, 56)
		timeline_media_bin.add_child(empty_label)
		return
	for item in timeline_media_library:
		var tile := TimelineMediaTileScript.new() as Control
		tile.set("media_path", str(item.get("path", "")))
		tile.set("media_kind", str(item.get("kind", "video")))
		tile.connect("activated", _on_timeline_media_activated)
		timeline_media_bin.add_child(tile)
		timeline_media_tiles.append(tile)


func _refresh_timeline_source_bin() -> void:
	if sources_bin == null:
		return
	for child in sources_bin.get_children():
		child.queue_free()
	# FUENTES típicas (estilo OBS/CapCut). No escenas; son fuentes.
	# --- Escena estilo OBS: nombre + conjunto de fuentes, se pueden crear varias ---
	var scene_row := HBoxContainer.new(); scene_row.add_theme_constant_override("separation", 4); sources_bin.add_child(scene_row)
	var scene_title := _label("ESCENA", ACCENT); scene_title.add_theme_font_size_override("font_size", 12); scene_row.add_child(scene_title)
	var add_scene := _krc_obs_button("+", _krc_add_obs_scene); add_scene.tooltip_text = "Nueva escena estilo OBS"; scene_row.add_child(add_scene)
	var current_name := "—"
	if not scenes.is_empty():
		current_name = str(scenes[active_scene_index].get("name", "Escena"))
	var cur := _label(current_name, TEXT); cur.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cur.add_theme_font_size_override("font_size", 11); scene_row.add_child(cur)
	var fuentes_title := _label("FUENTES", ACCENT); fuentes_title.add_theme_font_size_override("font_size", 11); sources_bin.add_child(fuentes_title)

	# 1) Fuente de pantalla: ver escritorio + aplicaciones
	var screen_on := screen_source != null and screen_source.button_pressed
	var screen_btn := _krc_obs_button("FUENTE DE PANTALLA", func(): _krc_toggle_source("screen", not screen_on), "primary" if screen_on else "normal")
	screen_btn.tooltip_text = "Fuente de pantalla: ver el escritorio y las aplicaciones"
	sources_bin.add_child(screen_btn)

	# 2) Fuente de cámara: poner la cámara y moverla en la pantalla
	var camera_on := camera_source != null and camera_source.button_pressed
	var camera_btn := _krc_obs_button("FUENTE DE CÁMARA", func(): _krc_toggle_source("camera", not camera_on), "primary" if camera_on else "normal")
	camera_btn.tooltip_text = "Fuente de cámara: poner la cámara y moverla en la pantalla"
	sources_bin.add_child(camera_btn)
	var move_cam := _krc_obs_button("Mover cámara en pantalla", func(): status_label.text = "Arrastra la cámara en la vista para moverla")
	move_cam.tooltip_text = "Mover la cámara en la pantalla"
	sources_bin.add_child(move_cam)

	# 3) Fuente de sonido: sonido del computador
	var mic_on := mic_source != null and mic_source.button_pressed
	var sound_btn := _krc_obs_button("FUENTE DE SONIDO", func(): _krc_toggle_source("microphone", not mic_on), "primary" if mic_on else "normal")
	sound_btn.tooltip_text = "Fuente de sonido: sonido del computador"
	sources_bin.add_child(sound_btn)

	var note := _label("Luego se añadirán filtros (imágenes, etc.).", MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 10)
	sources_bin.add_child(note)


func _krc_add_obs_scene() -> void:
	# Escena estilo OBS: nombre + conjunto de 3 fuentes, no solo botón
	var number := scenes.size() + 1
	var candidate := "Escena KRC %d" % number
	while _scene_name_exists(candidate):
		number += 1
		candidate = "Escena KRC %d" % number
	scenes.append({
		"name": candidate,
		"screen": true,          # FUENTE DE PANTALLA
		"camera": false,         # FUENTE DE CÁMARA (activable)
		"microphone": true,      # FUENTE DE SONIDO
		"camera_rect": camera_rect.duplicate(true),
		"media_path": "",
		"media_rect": media_rect.duplicate(true),
	})
	active_scene_index = scenes.size() - 1
	_populate_scenes()
	_apply_active_scene()
	_save_settings()
	_refresh_timeline_source_bin()


func _krc_toggle_source(source_name: String, enabled: bool) -> void:
	if source_name == "screen" and screen_source != null:
		screen_source.set_pressed_no_signal(enabled)
	elif source_name == "camera" and camera_source != null:
		camera_source.set_pressed_no_signal(enabled)
	elif source_name == "microphone" and mic_source != null:
		mic_source.set_pressed_no_signal(enabled)
	_on_source_toggled(enabled, source_name)
	_refresh_timeline_source_bin()


func _set_timeline_library_mode(mode: String) -> void:
	timeline_library_mode = mode
	if filesystem_browser_scroll != null:
		filesystem_browser_scroll.visible = mode == "media"
	if filesystem_path_label != null:
		filesystem_path_label.visible = mode == "media"
	if filesystem_search != null:
		filesystem_search.visible = mode == "media"
	if filesystem_browser_panel != null:
		filesystem_browser_panel.visible = true
	if timeline_media_bin_scroll != null:
		timeline_media_bin_scroll.visible = false
	if timeline_transition_bin_scroll != null:
		timeline_transition_bin_scroll.visible = mode == "transitions"
	if sources_bin_scroll != null:
		sources_bin_scroll.visible = mode == "sources"
	if mode == "sources":
		_refresh_timeline_source_bin()
	if filesystem_status_label != null:
		filesystem_status_label.text = "Fuentes" if mode == "sources" else "Plantillas de transición" if mode == "transitions" else "Carpetas y archivos del equipo"


func _filesystem_go_up() -> void:
	if filesystem_path.is_empty():
		return
	var normalized := filesystem_path.replace("\\", "/").trim_suffix("/")
	var parent := normalized.get_base_dir()
	if parent == normalized or (normalized.length() <= 3 and normalized.ends_with(":")):
		filesystem_path = ""
	else:
		filesystem_path = parent
	_refresh_filesystem_browser()


func _filesystem_open_folder(folder_path: String) -> void:
	filesystem_path = folder_path.replace("\\", "/")
	if not (filesystem_path.length() <= 3 and filesystem_path.ends_with("/")):
		filesystem_path = filesystem_path.trim_suffix("/")
	_refresh_filesystem_browser()


func _library_columns_for_width(width: float, tile: float, gap: float = 8.0) -> int:
	var usable := maxf(120.0, width - 18.0)
	return maxi(1, int(floor((usable + gap) / (tile + gap))))


func _library_tile_size() -> float:
	# Tarjetas cuadradas de tamaño fijo: al agrandar la biblioteca caben más columnas.
	return 132.0


func _on_library_view_resized() -> void:
	if filesystem_media_grid == null or filesystem_browser_scroll == null:
		return
	var width := filesystem_browser_scroll.size.x
	if filesystem_browser_panel != null:
		width = maxf(width, filesystem_browser_panel.custom_minimum_size.x - 26.0)
	var tile_size := _library_tile_size()
	var media_columns := _library_columns_for_width(width, tile_size)
	var folder_columns := _library_columns_for_width(width, 118.0)
	if media_columns == timeline_library_columns and folder_columns == filesystem_folders.columns:
		return
	timeline_library_columns = media_columns
	_refresh_filesystem_browser()


func _on_library_grip_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT:
		library_resizing = mouse.pressed
		if mouse.pressed:
			accept_event()


func _make_folder_tile(caption: String, folder_path: String, subtitle: String = "CARPETA") -> Control:
	var tile := TimelineFolderTileScript.new() as Control
	tile.set("folder_path", folder_path)
	tile.set("folder_title", caption)
	tile.set("card_size", Vector2(118, 118))
	tile.connect("activated", _filesystem_open_folder)
	return tile


func _refresh_filesystem_browser(_query: String = "") -> void:
	if filesystem_folders == null or filesystem_media_grid == null:
		return
	for child in filesystem_folders.get_children():
		child.queue_free()
	for child in filesystem_media_grid.get_children():
		child.queue_free()
	var panel_width := (filesystem_browser_panel.custom_minimum_size.x if filesystem_browser_panel != null else 390.0) - 26.0
	var scroll_width := filesystem_browser_scroll.size.x if filesystem_browser_scroll != null else 0.0
	var available_width := maxf(scroll_width, panel_width)
	var tile_size := _library_tile_size()
	var media_columns := _library_columns_for_width(available_width, tile_size)
	timeline_library_columns = media_columns
	filesystem_folders.columns = _library_columns_for_width(available_width, 118.0)
	filesystem_media_grid.columns = media_columns
	var query := filesystem_search.text.strip_edges().to_lower() if filesystem_search != null else ""
	if filesystem_path.is_empty():
		filesystem_path_label.text = "Este equipo · Unidades"
		filesystem_status_label.text = "Elige una unidad para explorar sus carpetas"
		for drive_index in range(DirAccess.get_drive_count()):
			var drive_name := DirAccess.get_drive_name(drive_index)
			var drive_path := drive_name
			if drive_path.length() == 2 and drive_path.ends_with(":"):
				drive_path += "/"
			filesystem_folders.add_child(_make_folder_tile(drive_name, drive_path))
		if DirAccess.get_drive_count() == 0:
			filesystem_folders.add_child(_make_folder_tile("Documentos", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)))
		return
	filesystem_path_label.text = filesystem_path
	var directory := DirAccess.open(filesystem_path)
	if directory == null:
		filesystem_status_label.text = "No se pudo abrir esta carpeta · revisa sus permisos"
		return
	filesystem_status_label.text = "Carpetas"
	var directories := directory.get_directories()
	directories.sort()
	for folder_name in directories:
		if not query.is_empty() and not folder_name.to_lower().contains(query):
			continue
		filesystem_folders.add_child(_make_folder_tile(folder_name, filesystem_path.path_join(folder_name)))
	filesystem_status_label.text = "%d carpetas · medios compatibles" % directories.size()
	var files := directory.get_files()
	files.sort()
	for file_name in files:
		if not query.is_empty() and not file_name.to_lower().contains(query):
			continue
		var file_path := filesystem_path.path_join(file_name)
		var extension := file_name.get_extension().to_lower()
		var kind := ""
		if _is_image_path(file_path):
			kind = "image"
		elif extension in VIDEO_EXTENSIONS:
			kind = "video"
		elif extension in MUSIC_EXTENSIONS:
			kind = "audio"
		if kind.is_empty():
			continue
		var tile := TimelineMediaTileScript.new() as Control
		tile.set("media_path", file_path)
		tile.set("media_kind", kind)
		tile.set("card_size", Vector2(tile_size, tile_size))
		tile.connect("activated", _on_timeline_media_activated)
		filesystem_media_grid.add_child(tile)
	if filesystem_folders.get_child_count() == 0 and filesystem_media_grid.get_child_count() == 0:
		filesystem_status_label.text = "Esta carpeta no contiene medios compatibles"


func _folder_button(caption: String, folder_path: String, highlight: bool = false) -> Button:
	var button := _timeline_button(caption, Color("#0C1A2E") if highlight else Color("#0A1420"), Color("#1F5F9E"))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 31)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = folder_path
	button.pressed.connect(_filesystem_open_folder.bind(folder_path))
	return button


func _refresh_timeline_transition_bin() -> void:
	if timeline_transition_bin == null:
		return
	for child in timeline_transition_bin.get_children():
		child.queue_free()
	# Sesión de plantillas limpia: NO decoración.
	# Una sola plantilla real de transición: desvanecimiento suave con imagen que representa el fundido.
	var tile := TimelineTransitionTileScript.new() as Control
	tile.set("transition_id", "crossfade")
	tile.set("transition_title", "Desvanecimiento suave")
	tile.set("transition_duration", 0.6)
	tile.set("transition_icon", "")
	tile.set("transition_subtitle", "TRANSICIÓN")
	tile.set("transition_image", _krc_fade_preview_texture())
	tile.connect("activated", _on_timeline_transition_activated)
	timeline_transition_bin.add_child(tile)


func _krc_fade_preview_texture() -> Texture2D:
	# Imagen que representa el fundido (dissolve suave): negro -> azul claro, mezcla en el centro.
	var width := 132
	var height := 98
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var left := Color("#05070C")
	var right := Color("#4A7BA6")
	for y in range(height):
		for x in range(width):
			var t := float(x) / float(width - 1)
			# smoothstep en el centro -> efecto disolver suave
			var blend := t * t * (3.0 - 2.0 * t)
			var color := left.lerp(right, blend)
			# sutil degradado vertical para que no sea un plano plano
			var v := 0.86 + 0.14 * sin((float(y) / float(height)) * PI)
			image.set_pixel(x, y, Color(color.r * v, color.g * v, color.b * v, 1.0))
	# sutil marco inferior azul
	for x in range(width):
		image.set_pixel(x, height - 1, Color("#5C8FC2"))
	return ImageTexture.create_from_image(image)


func _on_timeline_transition_activated(transition_id: String, duration: float) -> void:
	if transition_id == "intro_content":
		var first_video_id := -1
		var first_position := INF
		for entry in timeline_clip_data:
			if str(entry.get("kind", "")) != "video":
				continue
			var position := float(entry.get("position", 0.0))
			if position < first_position:
				first_position = position
				first_video_id = int(entry.get("id", -1))
		if first_video_id < 0:
			status_label.text = "Añade primero el video de contenido a la línea de tiempo."
			return
		_apply_intro_content_template(first_video_id)
		return
	timeline_transition_id = transition_id
	timeline_transition_duration = duration
	status_label.text = "Transición «%s» seleccionada. Suéltala en el corte entre dos clips." % transition_id.replace("_", " ")


func _on_timeline_transition_dropped(transition_id: String, duration: float, local_position: Vector2) -> void:
	var drop_time := maxf(0.0, local_position.x / timeline_px_per_second)
	var target_track := clampi(int(floor(local_position.y / TIMELINE_TRACK_HEIGHT)), 0, 2)
	var best_index := -1
	var best_distance := INF
	for index in range(timeline_clip_data.size()):
		var entry: Dictionary = timeline_clip_data[index]
		if int(entry.get("track", -1)) != target_track:
			continue
		var cut_time := float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0))
		var distance := absf(cut_time - drop_time)
		if distance > 0.85 or distance >= best_distance:
			continue
		for following in timeline_clip_data:
			if int(following.get("track", -1)) != target_track:
				continue
			if absf(float(following.get("position", 0.0)) - cut_time) <= 0.08:
				best_index = index
				best_distance = distance
				break
	if best_index < 0:
		status_label.text = "Suelta la transición en la unión entre dos clips de una misma pista."
		return
	if transition_id == "intro_content":
		_apply_intro_content_template(int(timeline_clip_data[best_index].get("id", -1)))
		return
	var entry: Dictionary = timeline_clip_data[best_index]
	entry["transition_after"] = maxf(0.1, duration)
	entry["transition_after_id"] = transition_id
	timeline_clip_data[best_index] = entry
	_refresh_timeline_transitions()
	status_label.text = "Transición %s colocada en el corte (%.2f s)." % [transition_id.replace("_", " "), duration]


func _on_timeline_media_activated(path: String, kind: String) -> void:
	var target_track := timeline_active_track
	var selected_index := _find_timeline_clip_index(timeline_selected_clip_id)
	if selected_index >= 0:
		target_track = int(timeline_clip_data[selected_index].get("track", timeline_active_track))
	_insert_timeline_media(kind, path, target_track, timeline_playhead_time)


func _on_timeline_media_dropped(path: String, kind: String, local_position: Vector2) -> void:
	var track := clampi(int(floor(local_position.y / TIMELINE_TRACK_HEIGHT)), 0, 2)
	var timeline_position := maxf(0.0, local_position.x / timeline_px_per_second)
	_insert_timeline_media(kind, path, track, timeline_position)
	status_label.text = "Clip añadido a la pista. Arrástralo para ajustar el orden o la posición."


func _insert_timeline_media(kind: String, path: String, track: int, requested_position: float) -> void:
	var start := maxf(0.0, requested_position)
	var provisional_duration := 12.0 if kind == "video" else 30.0 if kind == "audio" else 5.0
	var shifted_ids: Array[int] = []
	if track >= 0:
		# If dropped on occupied content, continue at its next edit point and ripple
		# the rest of that lane so every media type can share every track.
		for entry in timeline_clip_data:
			if int(entry.get("track", -1)) != track:
				continue
			var clip_start := float(entry.get("position", 0.0))
			var clip_end := clip_start + float(entry.get("duration", 0.0))
			if start > clip_start and start < clip_end:
				start = clip_end
		for index in range(timeline_clip_data.size()):
			var entry: Dictionary = timeline_clip_data[index]
			if int(entry.get("track", -1)) != track:
				continue
			if float(entry.get("position", 0.0)) + 0.001 >= start:
				entry["position"] = float(entry.get("position", 0.0)) + provisional_duration
				timeline_clip_data[index] = entry
				shifted_ids.append(int(entry.get("id", -1)))
	var clip_id := _add_timeline_clip(kind, path, provisional_duration, track, start)
	var new_index := _find_timeline_clip_index(clip_id)
	if new_index >= 0 and not shifted_ids.is_empty():
		var inserted: Dictionary = timeline_clip_data[new_index]
		inserted["ripple_shifted_ids"] = shifted_ids
		timeline_clip_data[new_index] = inserted
		_refresh_timeline()


func _add_timeline_clip(kind: String, path: String, duration: float = 0.0, track_override: int = -1, start_override: float = -1.0) -> int:
	if path.is_empty() or not FileAccess.file_exists(path):
		return -1
	_invalidate_completed_video()
	var track := track_override
	if track < 0:
		track = 0 if kind == "image" else 2 if kind == "audio" else 1
	track = clampi(track, 0, 2)
	var source_duration := duration
	if source_duration <= 0.0:
		source_duration = 5.0 if kind == "image" else 30.0 if kind == "audio" else 12.0
	source_duration = maxf(source_duration, TIMELINE_MIN_DURATION)
	var start := start_override
	var auto_position := start < 0.0
	if start < 0.0:
		start = _timeline_track_end(track)
	timeline_clip_serial += 1
	var clip_id := timeline_clip_serial
	var entry := {
		"id": clip_id,
		"kind": kind,
		"path": path,
		"track": track,
		"position": maxf(0.0, start),
		"source_in": 0.0,
		"source_out": source_duration,
		"source_duration": source_duration,
		"duration": source_duration,
		"speed": 1.0,
		"base_duration": source_duration,
		"opacity": 1.0,
		"volume": 1.0,
		"animation": "none",
		"auto_position": auto_position,
		"node": null,
	}
	timeline_clip_data.append(entry)
	timeline_selected_clip_id = clip_id
	_create_timeline_clip_view(entry)
	if kind == "video":
		timeline_main_path = path
		if duration > 0.0:
			timeline_main_duration = duration
	if kind in ["video", "audio"] and recorder != null:
		recorder.request_timeline_media_info({
			"clip_id": clip_id,
			"path": path,
			"ffmpeg_path": FFMPEG_PATH,
		})
	_refresh_timeline()
	_scroll_timeline_to_clip(clip_id)
	_seek_timeline_to(start)
	return clip_id


func _on_timeline_surface_input(event: InputEvent, is_ruler: bool) -> void:
	var mouse := event as InputEventMouseButton
	if mouse == null:
		return
	if mouse.pressed and mouse.ctrl_pressed and (mouse.button_index == MOUSE_BUTTON_WHEEL_UP or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var zoom_source: Control = timeline_ruler if is_ruler else timeline_tracks_area
		var anchor := maxf(0.0, zoom_source.get_local_mouse_position().x / timeline_px_per_second)
		_apply_timeline_zoom(timeline_zoom * (1.15 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), anchor)
		accept_event()
		return
	if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
		return
	var source: Control = timeline_ruler if is_ruler else timeline_tracks_area
	var local := source.get_local_mouse_position()
	if not is_ruler:
		timeline_active_track = clampi(int(floor(local.y / TIMELINE_TRACK_HEIGHT)), 0, 2)
	_seek_timeline_to(maxf(0.0, local.x / timeline_px_per_second))
	timeline_selected_clip_id = _find_visual_clip_id_at(timeline_playhead_time)
	_update_timeline_selection()
	accept_event()


func _find_visual_clip_id_at(time_seconds: float) -> int:
	var chosen_id := -1
	var chosen_track := 999
	for entry in timeline_clip_data:
		var kind := str(entry.get("kind", ""))
		if kind not in ["video", "image"]:
			continue
		var start := float(entry.get("position", 0.0))
		var end := start + float(entry.get("duration", 0.0))
		var track := int(entry.get("track", 1))
		if time_seconds >= start and time_seconds < end and track < chosen_track:
			chosen_track = track
			chosen_id = int(entry.get("id", -1))
	return chosen_id


func _seek_timeline_to(time_seconds: float) -> void:
	timeline_playhead_time = maxf(0.0, time_seconds)
	timeline_preview_request_id += 1
	_update_timeline_playhead_visual()
	if timeline_preview_time_label != null:
		timeline_preview_time_label.text = _format_timeline_time(timeline_playhead_time)
	_refresh_subtitle_overlay(timeline_playhead_time)
	_present_timeline_time(true)


func _present_timeline_time(is_seek: bool) -> void:
	var video_entry: Dictionary = {}
	var image_entry: Dictionary = {}
	var audio_entry: Dictionary = {}
	for entry in timeline_clip_data:
		var start := float(entry.get("position", 0.0))
		var end := start + float(entry.get("duration", 0.0))
		if timeline_playhead_time < start or timeline_playhead_time >= end:
			continue
		match str(entry.get("kind", "")):
			"video":
				if video_entry.is_empty() or int(entry.get("track", 1)) < int(video_entry.get("track", 999)):
					video_entry = entry
			"image":
				if image_entry.is_empty() or int(entry.get("track", 0)) <= int(image_entry.get("track", 0)):
					image_entry = entry
			"audio": audio_entry = entry
	var image_path := str(image_entry.get("path", ""))
	var overlay: Texture2D
	if not image_path.is_empty():
		overlay = timeline_image_textures.get(image_path) as Texture2D
		if overlay == null:
			var image := Image.new()
			if image.load(image_path) == OK:
				overlay = ImageTexture.create_from_image(image)
				timeline_image_textures[image_path] = overlay
	if timeline_overlay_texture != null:
		timeline_overlay_texture.texture = overlay
		timeline_overlay_texture.visible = overlay != null and not video_entry.is_empty()
	if timeline_preview_audio_label != null:
		timeline_preview_audio_label.text = "♫  " + str(audio_entry.get("path", "").get_file()) if not audio_entry.is_empty() else "♫  Sin audio en este punto"
	if timeline_is_playing:
		_sync_timeline_video(video_entry, is_seek)
		_sync_timeline_audio(audio_entry, is_seek)
		if not video_entry.is_empty():
			timeline_preview_texture.visible = false
			timeline_video_player.visible = true
			timeline_preview_placeholder.visible = false
		elif overlay != null:
			timeline_video_player.stop()
			timeline_video_player.visible = false
			timeline_active_video_id = -1
			timeline_preview_texture.texture = overlay
			timeline_preview_texture.visible = true
			timeline_preview_placeholder.visible = false
		else:
			timeline_video_player.stop()
			timeline_video_player.visible = false
			timeline_active_video_id = -1
			timeline_preview_texture.visible = false
			timeline_preview_placeholder.text = "Sin imagen o video en este instante"
			timeline_preview_placeholder.visible = true
		return
	timeline_audio_player.stop()
	timeline_active_audio_id = -1
	timeline_video_player.stop()
	timeline_video_player.visible = false
	timeline_active_video_id = -1
	if not video_entry.is_empty():
		var source_offset := float(video_entry.get("source_in", 0.0)) + timeline_playhead_time - float(video_entry.get("position", 0.0))
		timeline_preview_pending_entry = video_entry
		timeline_preview_pending_offset = source_offset
		if timeline_preview_placeholder != null:
			timeline_preview_placeholder.text = "Cargando fotograma…"
			timeline_preview_placeholder.visible = true
		if timeline_preview_texture != null:
			timeline_preview_texture.texture = null
		if timeline_preview_timer != null:
			# Espera a que el usuario deje de moverse antes de gastar un FFmpeg.
			timeline_preview_timer.start()
		else:
			_flush_timeline_preview()
	elif not image_path.is_empty() and overlay != null:
		if timeline_preview_texture != null:
			timeline_preview_texture.texture = overlay
		if timeline_overlay_texture != null:
			timeline_overlay_texture.texture = null
			timeline_overlay_texture.visible = false
		if timeline_preview_placeholder != null:
			timeline_preview_placeholder.visible = false
		if timeline_preview_texture != null:
			timeline_preview_texture.visible = true
	else:
		if timeline_preview_texture != null:
			timeline_preview_texture.texture = null
			timeline_preview_texture.visible = false
		if timeline_overlay_texture != null:
			timeline_overlay_texture.texture = null
			timeline_overlay_texture.visible = false
		if timeline_preview_placeholder != null:
			timeline_preview_placeholder.text = "Sin imagen o video en este instante"
			timeline_preview_placeholder.visible = true


func _flush_timeline_preview() -> void:
	if timeline_preview_pending_entry.is_empty() or recorder == null:
		return
	var destination := ProjectSettings.globalize_path("user://timeline_preview_%d.jpg" % timeline_preview_request_id)
	recorder.request_timeline_preview({
		"request_id": timeline_preview_request_id,
		"source": str(timeline_preview_pending_entry.get("path", "")),
		"source_time": timeline_preview_pending_offset,
		"output": destination,
		"ffmpeg_path": FFMPEG_PATH,
	})


func _update_timeline_playhead_visual() -> void:
	if timeline_playhead_line != null:
		timeline_playhead_line.position.x = timeline_playhead_time * timeline_px_per_second


func _format_timeline_time(seconds: float) -> String:
	var whole := int(floor(seconds))
	return "%02d:%02d.%d" % [int(whole / 60), whole % 60, int((seconds - whole) * 10.0)]


func _on_timeline_preview_ready(request_id: int, path: String, success: bool, message: String) -> void:
	if request_id != timeline_preview_request_id:
		return
	if not success:
		timeline_preview_placeholder.text = message if not message.is_empty() else "No se pudo generar la vista previa"
		timeline_preview_placeholder.visible = true
		return
	var image := Image.new()
	if image.load(path) != OK:
		timeline_preview_placeholder.text = "No se pudo cargar el fotograma de vista previa"
		timeline_preview_placeholder.visible = true
		return
	if timeline_preview_texture != null:
		timeline_preview_texture.texture = ImageTexture.create_from_image(image)
	if timeline_preview_placeholder != null:
		timeline_preview_placeholder.visible = false
	if timeline_preview_texture != null:
		timeline_preview_texture.visible = true


func _on_timeline_media_info(clip_id: int, path: String, duration: float) -> void:
	if duration <= 0.0:
		return
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	if str(entry.get("path", "")) != path:
		return
	var old_source_duration := float(entry.get("source_duration", duration))
	var source_in := float(entry.get("source_in", 0.0))
	var source_out := float(entry.get("source_out", old_source_duration))
	var was_untrimmed := is_zero_approx(source_in) and is_equal_approx(source_out, old_source_duration)
	entry["source_duration"] = duration
	if was_untrimmed:
		entry["source_out"] = duration
		entry["duration"] = duration
	else:
		entry["source_out"] = minf(source_out, duration)
		entry["duration"] = maxf(TIMELINE_MIN_DURATION, float(entry["source_out"]) - source_in)
	if was_untrimmed and not bool(entry.get("ripple_duration_applied", false)):
		var ripple_delta := duration - old_source_duration
		for shifted_id in entry.get("ripple_shifted_ids", []):
			var shifted_index := _find_timeline_clip_index(int(shifted_id))
			if shifted_index < 0:
				continue
			var shifted: Dictionary = timeline_clip_data[shifted_index]
			shifted["position"] = maxf(0.0, float(shifted.get("position", 0.0)) + ripple_delta)
			timeline_clip_data[shifted_index] = shifted
		entry["ripple_duration_applied"] = true
	timeline_clip_data[index] = entry
	if str(entry.get("kind", "")) == "video" and path == timeline_main_path:
		timeline_main_duration = duration
	_reflow_auto_timeline_track(int(entry.get("track", 1)))
	_refresh_timeline()


func _reflow_auto_timeline_track(track: int) -> void:
	var track_end := 0.0
	for index in range(timeline_clip_data.size()):
		var entry: Dictionary = timeline_clip_data[index]
		if int(entry.get("track", -1)) != track:
			continue
		if bool(entry.get("auto_position", false)):
			entry["position"] = track_end
			timeline_clip_data[index] = entry
		track_end = maxf(track_end, float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0)))


func _toggle_timeline_playback() -> void:
	if timeline_clip_data.is_empty():
		if timeline_preview_placeholder != null:
			timeline_preview_placeholder.visible = true
			timeline_preview_placeholder.text = "Arrastra o importa un video al timeline para reproducir."
		return
	if timeline_is_playing:
		timeline_is_playing = false
		timeline_video_player.paused = true
		timeline_audio_player.stream_paused = true
		timeline_play_button.text = "▶"
	else:
		if timeline_playhead_time >= _timeline_content_duration():
			timeline_playhead_time = 0.0
		timeline_is_playing = true
		timeline_play_button.text = "⏸"
		_seek_timeline_to(timeline_playhead_time)


func _stop_timeline_playback() -> void:
	timeline_is_playing = false
	if timeline_video_player != null:
		timeline_video_player.stop()
		timeline_video_player.visible = false
	if timeline_audio_player != null:
		timeline_audio_player.stop()
	timeline_active_video_id = -1
	timeline_active_audio_id = -1
	if timeline_play_button != null:
		timeline_play_button.text = "▶"
	_seek_timeline_to(0.0)


func _advance_timeline_playback(delta: float) -> void:
	timeline_playhead_time += delta
	if timeline_playhead_time >= _timeline_content_duration():
		_stop_timeline_playback()
		return
	_update_timeline_playhead_visual()
	if timeline_scroll != null:
		var playhead_x := timeline_playhead_time * timeline_px_per_second
		if playhead_x > timeline_scroll.scroll_horizontal + timeline_scroll.size.x - 80.0:
			timeline_scroll.scroll_horizontal = int(playhead_x - timeline_scroll.size.x * 0.7)
	if timeline_preview_time_label != null:
		timeline_preview_time_label.text = _format_timeline_time(timeline_playhead_time)
	_refresh_subtitle_overlay(timeline_playhead_time)
	_present_timeline_time(false)


func _timeline_content_duration() -> float:
	var duration := 0.0
	for entry in timeline_clip_data:
		duration = maxf(duration, float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0)))
	return duration


func _pause_timeline_playback() -> void:
	if not timeline_is_playing:
		return
	timeline_is_playing = false
	if timeline_video_player != null:
		timeline_video_player.paused = true
	if timeline_audio_player != null:
		timeline_audio_player.stream_paused = true
	if timeline_play_button != null:
		timeline_play_button.text = "▶"


func _sync_timeline_video(entry: Dictionary, force_seek: bool) -> void:
	if entry.is_empty():
		if timeline_active_video_id >= 0:
			timeline_video_player.stop()
		timeline_active_video_id = -1
		return
	var clip_id := int(entry.get("id", -1))
	var source_offset := float(entry.get("source_in", 0.0)) + timeline_playhead_time - float(entry.get("position", 0.0))
	var clip_changed := timeline_active_video_id != clip_id
	var chunk_start := floorf(source_offset / 15.0) * 15.0
	if not clip_changed and timeline_proxy_source_end > source_offset and timeline_proxy_source_end - source_offset <= 5.0:
		chunk_start = timeline_proxy_source_end
	var chunk_duration := clampf(float(entry.get("source_out", source_offset + 15.0)) - chunk_start, 0.5, 15.0)
	var media_path := str(entry.get("path", ""))
	var chunk_key := media_path + "|" + str(FileAccess.get_modified_time(media_path)) + "|" + str(int(chunk_start)) + "|" + str(roundi(chunk_duration * 1000.0))
	var need_chunk := clip_changed or source_offset < timeline_proxy_source_start or source_offset >= timeline_proxy_source_end - 0.5
	var prefetch_next := not clip_changed and timeline_proxy_source_end > source_offset and timeline_proxy_source_end - source_offset <= 5.0
	if clip_changed:
		timeline_video_player.stop()
		timeline_active_video_id = clip_id
	if need_chunk:
		var proxy_path := str(timeline_proxy_paths.get(chunk_key, ""))
		if not proxy_path.is_empty() and FileAccess.file_exists(proxy_path):
			if source_offset >= chunk_start:
				_load_timeline_proxy(clip_id, proxy_path, source_offset, chunk_start, chunk_duration)
		elif timeline_proxy_pending_key != chunk_key:
			_request_timeline_proxy(entry, source_offset, chunk_start, chunk_key, chunk_duration)
	elif prefetch_next and str(timeline_proxy_paths.get(chunk_key, "")).is_empty() and timeline_proxy_pending_key != chunk_key:
		_request_timeline_proxy(entry, source_offset, chunk_start, chunk_key, chunk_duration)
	elif force_seek and timeline_video_player.stream != null:
		timeline_video_player.visible = true
		timeline_video_player.paused = false
		if not timeline_video_player.is_playing():
			timeline_video_player.play()
		timeline_video_player.stream_position = maxf(0.0, source_offset - timeline_proxy_source_start)
		if timeline_preview_placeholder != null:
			timeline_preview_placeholder.visible = false
		timeline_video_player.paused = false
		if not timeline_video_player.is_playing():
			timeline_video_player.play()
	if timeline_video_player.stream != null:
		timeline_video_player.visible = true


func _request_timeline_proxy(entry: Dictionary, _source_offset: float, chunk_start: float, chunk_key: String, chunk_duration: float) -> void:
	if recorder == null:
		return
	timeline_proxy_request_id += 1
	var request_id := timeline_proxy_request_id
	timeline_proxy_pending_key = chunk_key
	var output_path := ProjectSettings.globalize_path("user://timeline_proxy_cache/%d.ogv" % hash(chunk_key))
	if timeline_video_player.stream == null or not timeline_video_player.visible:
		timeline_preview_placeholder.text = "Preparando tramo de previsualización…"
		timeline_preview_placeholder.visible = true
	recorder.request_timeline_proxy({
		"request_id": request_id,
		"clip_id": int(entry.get("id", -1)),
		"source": str(entry.get("path", "")),
		"source_time": chunk_start,
		"duration": chunk_duration,
		"output": output_path,
		"ffmpeg_path": FFMPEG_PATH,
	})


func _load_timeline_proxy(clip_id: int, path: String, source_offset: float, chunk_start: float, chunk_duration: float) -> void:
	if clip_id != timeline_active_video_id or not timeline_is_playing:
		return
	var video_stream := VideoStreamTheora.new()
	video_stream.file = path
	timeline_video_player.stream = video_stream
	timeline_proxy_source_start = chunk_start
	timeline_proxy_source_end = chunk_start + chunk_duration
	timeline_video_player.visible = true
	timeline_video_player.play()
	timeline_video_player.stream_position = maxf(0.0, source_offset - chunk_start)
	timeline_video_player.paused = false
	timeline_preview_placeholder.visible = false


func _sync_timeline_audio(entry: Dictionary, force_seek: bool) -> void:
	if entry.is_empty():
		if timeline_active_audio_id >= 0:
			timeline_audio_player.stop()
		timeline_active_audio_id = -1
		return
	var clip_id := int(entry.get("id", -1))
	if clip_id == timeline_active_audio_id and not force_seek:
		return
	timeline_audio_player.stop()
	var path := str(entry.get("path", ""))
	var stream: AudioStream
	match path.get_extension().to_lower():
		"mp3": stream = AudioStreamMP3.load_from_file(path)
		"ogg": stream = AudioStreamOggVorbis.load_from_file(path)
		"wav": stream = AudioStreamWAV.load_from_file(path)
	if stream == null:
		timeline_active_audio_id = -1
		return
	timeline_audio_player.stream = stream
	timeline_audio_player.play(float(entry.get("source_in", 0.0)) + timeline_playhead_time - float(entry.get("position", 0.0)))
	timeline_active_audio_id = clip_id


func _on_timeline_proxy_ready(request_id: int, clip_id: int, source: String, path: String, source_time: float, duration: float, success: bool, message: String) -> void:
	if request_id != timeline_proxy_request_id or clip_id != timeline_active_video_id:
		return
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		timeline_proxy_pending_key = ""
		return
	var entry: Dictionary = timeline_clip_data[index]
	var source_offset := float(entry.get("source_in", 0.0)) + timeline_playhead_time - float(entry.get("position", 0.0))
	var chunk_key := source + "|" + str(FileAccess.get_modified_time(source)) + "|" + str(int(source_time)) + "|" + str(roundi(duration * 1000.0))
	if chunk_key == timeline_proxy_pending_key:
		timeline_proxy_pending_key = ""
	if not success:
		timeline_proxy_pending_key = chunk_key
		timeline_preview_placeholder.text = message if not message.is_empty() else "No se pudo preparar el video para reproducir"
		timeline_preview_placeholder.visible = true
		return
	timeline_proxy_paths[chunk_key] = path
	if source_offset >= source_time and source_offset < source_time + duration:
		_load_timeline_proxy(clip_id, path, source_offset, source_time, duration)


func _scroll_timeline_to_clip(clip_id: int) -> void:
	if timeline_scroll == null:
		return
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var clip_start := float(timeline_clip_data[index].get("position", 0.0)) * timeline_px_per_second
	timeline_scroll.scroll_horizontal = maxi(0, int(clip_start - timeline_scroll.size.x * 0.35))


func _timeline_track_end(track: int) -> float:
	var result := 0.0
	for entry in timeline_clip_data:
		if int(entry.get("track", -1)) == track:
			result = maxf(result, float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0)))
	return result


func _create_timeline_clip_view(entry: Dictionary) -> void:
	var clip := Control.new()
	clip.name = "TimelineClip_%d" % int(entry.get("id", 0))
	clip.mouse_filter = Control.MOUSE_FILTER_STOP
	clip.mouse_default_cursor_shape = Control.CURSOR_MOVE
	clip.gui_input.connect(_on_timeline_clip_gui_input.bind(int(entry.get("id", 0))))
	clip.mouse_entered.connect(_on_timeline_clip_hover.bind(int(entry.get("id", 0)), true))
	clip.mouse_exited.connect(_on_timeline_clip_hover.bind(int(entry.get("id", 0)), false))
	timeline_tracks_area.add_child(clip)
	var face := Panel.new()
	face.name = "TimelineClipFace"
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	match str(entry.get("kind", "video")):
		"image":
			style.bg_color = Color("#0C1526")
			style.border_color = Color("#3A7FB0")
		"audio":
			style.bg_color = Color("#16283A")
			style.border_color = Color("#3A7FA0")
		_:
			style.bg_color = Color("#16283A")
			style.border_color = Color("#3A7FB0")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 3
	face.add_theme_stylebox_override("panel", style)
	clip.add_child(face)
	var title_label := Label.new()
	title_label.name = "TimelineClipTitle"
	title_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_label.offset_left = 12
	title_label.offset_right = -12
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.add_theme_color_override("font_color", TEXT)
	title_label.add_theme_font_size_override("font_size", 12)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(title_label)
	for is_left in [true, false]:
		var handle := ColorRect.new()
		handle.color = Color("#4A7BA6")
		handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		handle.anchor_top = 0.0
		handle.anchor_bottom = 1.0
		handle.offset_top = 6
		handle.offset_bottom = -6
		if is_left:
			handle.anchor_left = 0.0
			handle.anchor_right = 0.0
			handle.offset_left = 0
			handle.offset_right = 7
		else:
			handle.anchor_left = 1.0
			handle.anchor_right = 1.0
			handle.offset_left = -7
			handle.offset_right = 0
		clip.add_child(handle)
	var clip_id := int(entry.get("id", 0))
	var index := _find_timeline_clip_index(clip_id)
	if index >= 0:
		var saved_entry: Dictionary = timeline_clip_data[index]
		saved_entry["node"] = clip
		timeline_clip_data[index] = saved_entry
	_update_timeline_clip_view(timeline_clip_data[index])
	# Entrada elegante: el clip aparece con un destello azul y se asienta.
	clip.modulate = Color(0.75, 0.9, 1.0, 0.0)
	var entry_tween := clip.create_tween()
	entry_tween.set_parallel(true)
	entry_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	entry_tween.tween_property(clip, "modulate", Color(1, 1, 1, 1), 0.22)
	clip.scale = Vector2(1.0, 0.82)
	entry_tween.tween_property(clip, "scale", Vector2.ONE, 0.20)


func _update_timeline_clip_view(entry: Dictionary) -> void:
	var node := entry.get("node") as Control
	if node == null:
		return
	var duration := maxf(TIMELINE_MIN_DURATION, float(entry.get("duration", TIMELINE_MIN_DURATION)))
	node.position = Vector2(float(entry.get("position", 0.0)) * timeline_px_per_second, int(entry.get("track", 1)) * TIMELINE_TRACK_HEIGHT + 8)
	node.size = Vector2(maxf(18.0, duration * timeline_px_per_second), TIMELINE_TRACK_HEIGHT - 16)
	var label := node.find_child("TimelineClipTitle", true, false) as Label
	if label != null:
		label.text = "%s  ·  %.1f s" % [str(entry.get("path", "")).get_file(), duration]


func _layout_timeline_add_buttons() -> void:
	if timeline_tracks_area == null:
		return
	for track_index in range(3):
		var button := timeline_add_buttons.get(track_index) as Button
		if button == null:
			continue
		var track_end := 0.0
		for entry in timeline_clip_data:
			if int(entry.get("track", -1)) == track_index:
				track_end = maxf(track_end, float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0)))
		button.position = Vector2(track_end * timeline_px_per_second + 12.0, track_index * TIMELINE_TRACK_HEIGHT + 18.0)
		button.move_to_front()


func _update_timeline_canvas_width() -> void:
	if timeline_canvas == null or timeline_tracks_area == null:
		return
	var view_width := maxf(320.0, timeline_scroll.size.x) if timeline_scroll != null else TIMELINE_INITIAL_WIDTH
	var required_width := maxf(view_width, 420.0)
	for entry in timeline_clip_data:
		required_width = maxf(required_width, (float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0)) + 6.0) * timeline_px_per_second)
	var changed := absf(timeline_canvas.size.x - required_width) > 0.5
	if changed:
		timeline_canvas.custom_minimum_size.x = required_width
		timeline_canvas.size.x = required_width
		timeline_ruler.size.x = required_width
		timeline_tracks_area.size.x = required_width
		for lane in timeline_lane_backgrounds:
			lane.size.x = required_width
		_rebuild_timeline_grid(required_width)
		_rebuild_timeline_ruler()
	_layout_timeline_add_buttons()


func _rebuild_timeline_ruler() -> void:
	if timeline_ruler == null:
		return
	for child in timeline_ruler.get_children():
		child.queue_free()
	var max_seconds := int(timeline_ruler.size.x / timeline_px_per_second)
	var step := 5
	if timeline_px_per_second >= 90.0:
		step = 1
	elif timeline_px_per_second >= 44.0:
		step = 2
	for second in range(0, max_seconds + 1, step):
		var tick := ColorRect.new()
		var major_tick := second % (step * 2) == 0
		tick.color = Color("#4A8FD6") if major_tick else Color("#1E3550")
		tick.position = Vector2(second * timeline_px_per_second, 17 if major_tick else 19)
		tick.size = Vector2(1, 7 if major_tick else 5)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		timeline_ruler.add_child(tick)
		if major_tick:
			var label := _label("%02d:%02d" % [int(second / 60.0), second % 60], Color("#B9D6F2"))
			label.position = Vector2(second * timeline_px_per_second + 4, 0)
			label.size = Vector2(56, 18)
			label.add_theme_font_size_override("font_size", 10)
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			timeline_ruler.add_child(label)


const KRC_CLIP_SPEEDS := [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 4.0, 8.0]
const KRC_CLIP_TRANSITIONS := [
	{"id": "crossfade", "title": "Disolver (crossfade)", "duration": 0.6},
	{"id": "fade_black", "title": "Fundido a negro", "duration": 0.6},
	{"id": "fade_white", "title": "Fundido a blanco", "duration": 0.6},
	{"id": "wipe_left", "title": "Barrido a la izquierda", "duration": 0.5},
	{"id": "wipe_right", "title": "Barrido a la derecha", "duration": 0.5},
	{"id": "zoom_in", "title": "Zoom de entrada", "duration": 0.7},
	{"id": "slide_left", "title": "Deslizar", "duration": 0.5},
]


func _build_timeline_clip_menu() -> void:
	timeline_clip_menu = PopupMenu.new()
	timeline_clip_menu.name = "KRCClipMenu"
	timeline_clip_menu.add_item("Copiar video", 1)
	timeline_clip_menu.add_item("Cortar video", 2)
	timeline_clip_menu.add_item("Pegar video", 3)
	timeline_clip_menu.add_item("Duplicar video", 4)
	timeline_clip_menu.add_separator()
	timeline_clip_menu.add_item("Recortar al cabezal", 6)
	timeline_clip_menu.add_item("Eliminar video", 5)
	timeline_clip_menu.add_separator()
	timeline_clip_menu.add_item("Compartir video", 7)
	timeline_clip_menu.add_item("Propiedades", 8)
	timeline_clip_menu.add_separator()

	timeline_clip_menu_transitions = PopupMenu.new()
	for i in range(KRC_CLIP_TRANSITIONS.size()):
		timeline_clip_menu_transitions.add_item(str(KRC_CLIP_TRANSITIONS[i]["title"]), 100 + i)
	timeline_clip_menu_transitions.add_separator()
	timeline_clip_menu_transitions.add_item("Quitar transición", 199)
	timeline_clip_menu.add_child(timeline_clip_menu_transitions)
	timeline_clip_menu.add_submenu_node_item("Aplicar transición", timeline_clip_menu_transitions, 9)
	timeline_clip_menu.add_item("Plantilla intro → contenido", 20)
	timeline_clip_menu.add_separator()
	timeline_clip_menu_speed = PopupMenu.new()
	for speed_index in range(KRC_CLIP_SPEEDS.size()):
		timeline_clip_menu_speed.add_item(str(KRC_CLIP_SPEEDS[speed_index]) + "x", 30 + speed_index)
	timeline_clip_menu.add_child(timeline_clip_menu_speed)
	timeline_clip_menu.add_submenu_node_item("Velocidad", timeline_clip_menu_speed, 29)
	timeline_clip_menu_speed.id_pressed.connect(_on_timeline_clip_menu_id)

	timeline_clip_menu.id_pressed.connect(_on_timeline_clip_menu_id)
	timeline_clip_menu_transitions.id_pressed.connect(_on_timeline_clip_menu_id)
	add_child(timeline_clip_menu)


func _open_timeline_clip_menu(clip_id: int, screen_position: Vector2) -> void:
	if timeline_clip_menu == null:
		return
	timeline_clip_menu_clip_id = clip_id
	var has_clipboard := not timeline_clip_clipboard.is_empty()
	timeline_clip_menu.set_item_disabled(timeline_clip_menu.get_item_index(3), not has_clipboard)
	timeline_clip_menu.reset_size()
	timeline_clip_menu.position = Vector2i(screen_position)
	timeline_clip_menu.popup()


func _on_timeline_clip_menu_id(id: int) -> void:
	var clip_id := timeline_clip_menu_clip_id
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	match id:
		1:
			_copy_timeline_clip(entry)
		5:
			_delete_timeline_clip_by_id(clip_id)
		2:
			_copy_timeline_clip(entry)
			_delete_timeline_clip_by_id(clip_id)
		3:
			_paste_timeline_clip()
		4:
			_duplicate_timeline_clip(entry)
		6:
			_trim_timeline_clip_to_playhead(clip_id)
		7:
			_open_share_dialog()
		8:
			_show_timeline_clip_properties(entry)
		9:
			pass
		20:
			_apply_intro_content_template(clip_id)
		199:
			_set_timeline_clip_transition(clip_id, "", 0.0)
		_:
			if id >= 100 and id < 100 + KRC_CLIP_TRANSITIONS.size():
				var template: Dictionary = KRC_CLIP_TRANSITIONS[id - 100]
				_set_timeline_clip_transition(clip_id, str(template["id"]), float(template["duration"]))
			elif id >= 30 and id < 30 + KRC_CLIP_SPEEDS.size():
				_set_clip_speed(clip_id, float(KRC_CLIP_SPEEDS[id - 30]))


func _copy_timeline_clip(entry: Dictionary) -> void:
	timeline_clip_clipboard = {
		"kind": str(entry.get("kind", "video")),
		"path": str(entry.get("path", "")),
		"track": int(entry.get("track", 1)),
		"source_in": float(entry.get("source_in", 0.0)),
		"source_out": float(entry.get("source_out", 0.0)),
		"source_duration": float(entry.get("source_duration", 0.0)),
		"duration": float(entry.get("duration", 0.0)),
		"transition_after": float(entry.get("transition_after", 0.0)),
		"transition_after_id": str(entry.get("transition_after_id", "")),
	}
	status_label.text = "Video copiado. Clic derecho → Pegar video para colocarlo."


func _paste_timeline_clip() -> void:
	if timeline_clip_clipboard.is_empty():
		status_label.text = "No hay ningún video copiado todavía."
		return
	var data: Dictionary = timeline_clip_clipboard
	var new_id := _add_timeline_clip(str(data["kind"]), str(data["path"]), float(data["duration"]), int(data["track"]), timeline_playhead_time)
	if new_id < 0:
		status_label.text = "No se pudo pegar: el archivo ya no existe."
		return
	var index := _find_timeline_clip_index(new_id)
	if index >= 0:
		var entry: Dictionary = timeline_clip_data[index]
		entry["source_in"] = float(data["source_in"])
		entry["source_out"] = float(data["source_out"])
		entry["source_duration"] = float(data["source_duration"])
		entry["duration"] = float(data["duration"])
		entry["transition_after"] = float(data["transition_after"])
		entry["transition_after_id"] = str(data["transition_after_id"])
		timeline_clip_data[index] = entry
		_refresh_timeline()
	status_label.text = "Video pegado en %s." % _format_timeline_time(timeline_playhead_time)


func _duplicate_timeline_clip(entry: Dictionary) -> void:
	var track := int(entry.get("track", 1))
	var start := float(entry.get("position", 0.0)) + float(entry.get("duration", 0.0))
	var new_id := _add_timeline_clip(str(entry.get("kind", "video")), str(entry.get("path", "")), float(entry.get("duration", 0.0)), track, start)
	if new_id < 0:
		return
	var index := _find_timeline_clip_index(new_id)
	if index >= 0:
		var copy: Dictionary = timeline_clip_data[index]
		copy["source_in"] = float(entry.get("source_in", 0.0))
		copy["source_out"] = float(entry.get("source_out", 0.0))
		copy["source_duration"] = float(entry.get("source_duration", 0.0))
		timeline_clip_data[index] = copy
		_refresh_timeline()
	status_label.text = "Video duplicado al final de la pista."


func _delete_timeline_clip_by_id(clip_id: int) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	_invalidate_completed_video()
	var removed: Dictionary = timeline_clip_data[index]
	var node := removed.get("node") as Control
	if node != null:
		node.queue_free()
	timeline_clip_data.remove_at(index)
	if timeline_selected_clip_id == clip_id:
		timeline_selected_clip_id = -1
	if str(removed.get("path", "")) == timeline_main_path:
		timeline_main_path = ""
		timeline_main_duration = 0.0
		for entry in timeline_clip_data:
			if str(entry.get("kind", "")) == "video":
				timeline_main_path = str(entry.get("path", ""))
				timeline_main_duration = float(entry.get("source_duration", 0.0))
	_refresh_timeline()
	status_label.text = "Video eliminado de la barra del editor."


func _trim_timeline_clip_to_playhead(clip_id: int) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	var start := float(entry.get("position", 0.0))
	var end := start + float(entry.get("duration", 0.0))
	var cut := timeline_playhead_time
	if cut <= start + TIMELINE_MIN_DURATION:
		status_label.text = "Mueve el cabezal después del inicio del clip para recortarlo."
		return
	if cut >= end - TIMELINE_MIN_DURATION:
		status_label.text = "Mueve el cabezal antes del final del clip para recortarlo."
		return
	_invalidate_completed_video()
	entry["source_out"] = float(entry.get("source_in", 0.0)) + (cut - start)
	entry["duration"] = cut - start
	timeline_clip_data[index] = entry
	_refresh_timeline()
	status_label.text = "Video recortado hasta %s." % _format_timeline_time(cut)


func _set_timeline_clip_transition(clip_id: int, transition_id: String, duration: float) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	entry["transition_after_id"] = transition_id
	entry["transition_after"] = maxf(0.0, duration)
	timeline_clip_data[index] = entry
	_refresh_timeline_transitions()
	if transition_id.is_empty():
		status_label.text = "Transición quitada del corte."
	else:
		status_label.text = "Transición «%s» aplicada (%.2f s)." % [transition_id.replace("_", " "), duration]


func _set_clip_speed(clip_id: int, speed: float) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	speed = clampf(speed, 0.1, 8.0)
	var entry: Dictionary = timeline_clip_data[index]
	var src_in := float(entry.get("source_in", 0.0))
	var src_out := float(entry.get("source_out", src_in + float(entry.get("duration", 0.0))))
	var base := maxf(TIMELINE_MIN_DURATION, src_out - src_in)
	entry["speed"] = speed
	entry["base_duration"] = base
	entry["duration"] = maxf(TIMELINE_MIN_DURATION, base / speed)
	timeline_clip_data[index] = entry
	_invalidate_completed_video()
	_refresh_timeline()
	if status_label != null:
		status_label.text = "Velocidad %.2gx en %s · duración %.2f s." % [speed, str(entry.get("path", "")).get_file(), float(entry["duration"])]


func _set_clip_opacity(clip_id: int, opacity: float) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	entry["opacity"] = clampf(opacity, 0.0, 1.0)
	timeline_clip_data[index] = entry
	_invalidate_completed_video()


func _set_clip_pip(clip_id: int, scale: float = 0.5, x: float = -1.0, y: float = -1.0) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	entry["pip_scale"] = clampf(scale, 0.05, 1.0)
	entry["pip_x"] = x
	entry["pip_y"] = y
	timeline_clip_data[index] = entry
	_invalidate_completed_video()


func _set_clip_volume(clip_id: int, volume: float) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	entry["volume"] = clampf(volume, 0.0, 2.0)
	timeline_clip_data[index] = entry
	_invalidate_completed_video()


func _apply_intro_content_template(clip_id: int) -> void:
	# Transición entre la introducción y el inicio del contenido.
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index]
	entry["transition_after_id"] = "crossfade"
	entry["transition_after"] = 1.0
	timeline_clip_data[index] = entry
	timeline_transition_id = "crossfade"
	timeline_transition_duration = 1.0
	if edit_transition_spin != null:
		edit_transition_spin.value = 1.0
	if edit_intro_edit != null and edit_intro_edit.text.strip_edges().is_empty():
		_open_intro_picker()
		status_label.text = "Elige el video de introducción: la transición se aplicará entre la intro y el contenido."
		return
	_refresh_timeline_transitions()
	status_label.text = "Plantilla intro → contenido lista: disolver de 1.0 s entre la intro y el inicio del contenido."


func _show_timeline_clip_properties(entry: Dictionary) -> void:
	var lines := [
		"Archivo: " + str(entry.get("path", "")).get_file(),
		"Tipo: " + str(entry.get("kind", "video")),
		"Pista: %d" % (int(entry.get("track", 0)) + 1),
		"Inicio: %s" % _format_timeline_time(float(entry.get("position", 0.0))),
		"Duración: %.2f s" % float(entry.get("duration", 0.0)),
		"Recorte: %.2f s → %.2f s" % [float(entry.get("source_in", 0.0)), float(entry.get("source_out", 0.0))],
		"Transición al corte: " + (str(entry.get("transition_after_id", "ninguna")) if float(entry.get("transition_after", 0.0)) > 0.0 else "ninguna"),
	]
	if edit_source_edit != null and edit_dialog != null:
		edit_source_edit.text = str(entry.get("path", ""))
		status_label.text = " · ".join(lines)


func _on_timeline_clip_hover(clip_id: int, hovering: bool) -> void:
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	var node := timeline_clip_data[index].get("node") as Control
	if node == null:
		return
	var face := node.get_node_or_null("TimelineClipFace") as Panel
	if face == null:
		return
	var style := face.get_theme_stylebox("panel") as StyleBoxFlat
	if style == null:
		return
	if clip_id == timeline_selected_clip_id:
		return
	if hovering:
		style.border_color = Color("#7CC4FF")
		style.set_border_width_all(2)
		style.shadow_color = Color(0.24, 0.72, 1.0, 0.42)
		style.shadow_size = 9
	else:
		style.border_color = Color("#3A7FB0")
		style.set_border_width_all(1)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
		style.shadow_size = 3


func _on_timeline_clip_gui_input(event: InputEvent, clip_id: int) -> void:
	if event is InputEventMouseButton:
		var right_click := event as InputEventMouseButton
		if right_click.button_index == MOUSE_BUTTON_RIGHT and right_click.pressed:
			if _find_timeline_clip_index(clip_id) >= 0:
				timeline_selected_clip_id = clip_id
				_update_timeline_selection()
				_open_timeline_clip_menu(clip_id, right_click.global_position)
				accept_event()
			return
	if event is InputEventMouseMotion:
		var hovered_index := _find_timeline_clip_index(clip_id)
		if hovered_index >= 0:
			var hovered_node := timeline_clip_data[hovered_index].get("node") as Control
			if hovered_node != null:
				var edge_zone := minf(8.0, hovered_node.size.x * 0.25)
				hovered_node.mouse_default_cursor_shape = Control.CURSOR_HSIZE if event.position.x <= edge_zone or event.position.x >= hovered_node.size.x - edge_zone else Control.CURSOR_MOVE
		return
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var index := _find_timeline_clip_index(clip_id)
	if index < 0:
		return
	timeline_selected_clip_id = clip_id
	_update_timeline_selection()
	var entry: Dictionary = timeline_clip_data[index]
	var node := entry.get("node") as Control
	if node == null:
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button == null:
		return
	var local_x: float = mouse_button.position.x
	var clip_width := maxf(1.0, node.size.x)
	var clip_offset := clampf(local_x / clip_width, 0.0, 1.0) * float(entry.get("duration", 0.0))
	_seek_timeline_to(float(entry.get("position", 0.0)) + clip_offset)
	var edge_zone := minf(8.0, node.size.x * 0.25)
	timeline_drag_mode = "trim_left" if local_x <= edge_zone else "trim_right" if local_x >= node.size.x - edge_zone else "move"
	timeline_drag_clip_id = clip_id
	timeline_drag_pending = true
	timeline_drag_press_pos = mouse_button.global_position
	timeline_drag_mouse_origin = get_global_mouse_position()
	timeline_drag_position_origin = float(entry.get("position", 0.0))
	timeline_drag_source_in_origin = float(entry.get("source_in", 0.0))
	timeline_drag_source_out_origin = float(entry.get("source_out", 0.0))
	timeline_drag_track_origin = int(entry.get("track", 1))
	timeline_drag_scroll_origin = float(timeline_scroll.scroll_horizontal)
	accept_event()


func _update_timeline_drag(mouse_global: Vector2) -> void:
	var index := _find_timeline_clip_index(timeline_drag_clip_id)
	if index < 0:
		return
	var entry: Dictionary = timeline_clip_data[index].duplicate()
	_invalidate_completed_video()
	var scroll_delta := float(timeline_scroll.scroll_horizontal) - timeline_drag_scroll_origin
	var delta_seconds := ((mouse_global.x - timeline_drag_mouse_origin.x) + scroll_delta) / timeline_px_per_second
	var viewport_mouse_x: float = mouse_global.x - timeline_scroll.global_position.x
	if viewport_mouse_x >= timeline_scroll.size.x - 28.0:
		timeline_scroll.scroll_horizontal += 12
	elif viewport_mouse_x <= 28.0 and timeline_scroll.scroll_horizontal > 0:
		timeline_scroll.scroll_horizontal = maxi(0, timeline_scroll.scroll_horizontal - 12)
	var duration := timeline_drag_source_out_origin - timeline_drag_source_in_origin
	if timeline_drag_mode == "move":
		var raw_position := maxf(0.0, timeline_drag_position_origin + delta_seconds)
		entry["position"] = _snap_timeline_position(timeline_drag_clip_id, raw_position, float(entry.get("duration", duration)))
		var local_y := timeline_tracks_area.get_local_mouse_position().y
		entry["track"] = clampi(int(floor(local_y / TIMELINE_TRACK_HEIGHT)), 0, 2)
		entry["auto_position"] = false
	elif timeline_drag_mode == "trim_left":
		var new_source_in := clampf(timeline_drag_source_in_origin + delta_seconds, 0.0, timeline_drag_source_out_origin - TIMELINE_MIN_DURATION)
		entry["source_in"] = new_source_in
		entry["position"] = maxf(0.0, timeline_drag_position_origin + new_source_in - timeline_drag_source_in_origin)
		duration = timeline_drag_source_out_origin - new_source_in
	else:
		var new_source_out := clampf(timeline_drag_source_out_origin + delta_seconds, timeline_drag_source_in_origin + TIMELINE_MIN_DURATION, float(entry.get("source_duration", timeline_drag_source_out_origin)))
		entry["source_out"] = new_source_out
		duration = new_source_out - timeline_drag_source_in_origin
	entry["duration"] = maxf(TIMELINE_MIN_DURATION, duration)
	timeline_clip_data[index] = entry
	_update_timeline_clip_view(entry)
	_update_timeline_canvas_width()


func _find_timeline_clip_index(clip_id: int) -> int:
	for index in range(timeline_clip_data.size()):
		if int(timeline_clip_data[index].get("id", -1)) == clip_id:
			return index
	return -1


func _snap_timeline_position(clip_id: int, raw_position: float, duration: float) -> float:
	if not timeline_snap_enabled:
		return maxf(0.0, raw_position)
	var best_position := raw_position
	var best_distance := TIMELINE_SNAP_THRESHOLD_PX + 1.0
	var candidate_edges: Array[float] = [0.0]
	for other in timeline_clip_data:
		if int(other.get("id", -1)) == clip_id:
			continue
		var other_start := float(other.get("position", 0.0))
		var other_end := other_start + float(other.get("duration", 0.0))
		candidate_edges.append(other_start)
		candidate_edges.append(other_end)
	for edge in candidate_edges:
		for candidate in [edge, edge - duration]:
			var distance_px := absf(candidate - raw_position) * timeline_px_per_second
			if distance_px < best_distance:
				best_distance = distance_px
				best_position = candidate
	return maxf(0.0, best_position) if best_distance <= TIMELINE_SNAP_THRESHOLD_PX else maxf(0.0, raw_position)


func _open_timeline_edit_dialog() -> void:
	if timeline_main_path.is_empty() or not FileAccess.file_exists(timeline_main_path):
		_on_error("Graba o importa un video para editarlo.")
		return
	edit_source_edit.text = timeline_main_path
	edit_start_spin.value = 0.0
	edit_end_spin.value = 0.0
	edit_fade_in_spin.value = 0.5 if timeline_fade_enabled else 0.0
	edit_fade_out_spin.value = 0.5 if timeline_fade_enabled else 0.0
	edit_transition_spin.value = 0.5 if timeline_fade_enabled else 0.0
	edit_dialog.popup_centered(Vector2i(760, 760))


func _build_share_dialog() -> void:
	share_dialog = AcceptDialog.new()
	share_dialog.title = "Compartir · Publicar en redes"
	share_dialog.ok_button_text = "Guardar conexión"
	share_dialog.confirmed.connect(_save_publish_settings)
	add_child(share_dialog)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 540)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	share_dialog.add_child(scroll)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 680
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	var intro := _label("El workflow KABALION genera textos y captions para las redes elegidas; usa las credenciales guardadas en n8n.", MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(intro)
	content.add_child(_label("DESTINOS", ACCENT))
	var network_grid := GridContainer.new()
	network_grid.columns = 3
	network_grid.add_theme_constant_override("h_separation", 8)
	network_grid.add_theme_constant_override("v_separation", 8)
	content.add_child(network_grid)
	var network_specs := [
		{"id": "youtube", "name": "YouTube · requiere nodo", "color": Color("#101B2C"), "checked": false, "disabled": true},
		{"id": "instagram", "name": "Instagram", "color": Color("#55304F"), "checked": true},
		{"id": "tiktok", "name": "TikTok", "color": Color("#12283A"), "checked": true},
		{"id": "facebook", "name": "Facebook", "color": Color("#1B3050"), "checked": false},
		{"id": "twitter", "name": "X / Twitter", "color": Color("#0C1526"), "checked": true},
		{"id": "pinterest", "name": "Pinterest", "color": Color("#5A2630"), "checked": false},
	]
	for spec in network_specs:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(205, 54)
		var card_style := StyleBoxFlat.new()
		var network_color: Color = spec["color"]
		card_style.bg_color = network_color
		card_style.border_color = Color(network_color.r, network_color.g, network_color.b, 0.9)
		card_style.set_border_width_all(1)
		card_style.set_corner_radius_all(8)
		card_style.content_margin_left = 8
		card_style.content_margin_right = 8
		card.add_theme_stylebox_override("panel", card_style)
		network_grid.add_child(card)
		var check := CheckBox.new()
		check.text = str(spec["name"])
		check.button_pressed = bool(spec["checked"])
		check.disabled = bool(spec.get("disabled", false))
		check.add_theme_color_override("font_color", TEXT)
		card.add_child(check)
		share_network_checks[str(spec["id"])] = check
	content.add_child(_label("WEBHOOK DE PUBLICACIÓN N8N", ACCENT))
	share_webhook_edit = LineEdit.new()
	share_webhook_edit.placeholder_text = "https://tu-n8n/webhook/publicar-video"
	share_webhook_edit.text = share_webhook_url
	share_webhook_edit.secret = false
	content.add_child(share_webhook_edit)
	var endpoint_note := _label("Contrato: JSON con tema, plataformas y tono. Este workflow genera captions, no recibe ni publica el MP4. Para videos reales la guía pide añadir nodos de publicación (por ejemplo TikTok API o Buffer/Hootsuite); YouTube tampoco aparece configurado aquí.", MUTED)
	endpoint_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(endpoint_note)
	content.add_child(_label("TEMA / TÍTULO DEL VIDEO", ACCENT))
	share_title_edit = LineEdit.new()
	share_title_edit.placeholder_text = "Título de la publicación"
	content.add_child(share_title_edit)
	content.add_child(_label("DESCRIPCIÓN", ACCENT))
	share_description_edit = TextEdit.new()
	share_description_edit.custom_minimum_size.y = 92
	share_description_edit.placeholder_text = "Descripción, etiquetas y texto para la publicación"
	content.add_child(share_description_edit)
	content.add_child(_label("TONO", ACCENT))
	share_tone_picker = OptionButton.new()
	var tones := ["espiritual", "inspirador", "educativo", "profesional", "cercano"]
	for tone_index in range(tones.size()):
		share_tone_picker.add_item(str(tones[tone_index]).capitalize())
		share_tone_picker.set_item_metadata(tone_index, tones[tone_index])
	share_tone_picker.select(0)
	content.add_child(share_tone_picker)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	content.add_child(action_row)
	share_publish_button = _timeline_button("Generar textos con n8n", Color("#173328"), Color("#75C89C"))
	share_publish_button.pressed.connect(_generate_social_copies)
	action_row.add_child(share_publish_button)
	share_status_label = _label("Este workflow genera textos; no envía ni publica el MP4.", MUTED)
	share_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_row.add_child(share_status_label)
	share_video_publish_button = _timeline_button("Publicar en vivo con OBS", Color("#3A1220"), Color("#E05A5A"))
	share_video_publish_button.tooltip_text = "Carga el video final en OBS y arranca la transmisión a tus redes"
	share_video_publish_button.pressed.connect(_on_publish_live_with_obs)
	content.add_child(share_video_publish_button)
	share_result_text = TextEdit.new()
	share_result_text.custom_minimum_size.y = 126
	share_result_text.editable = false
	share_result_text.placeholder_text = "La respuesta de n8n aparecerá aquí."
	content.add_child(share_result_text)

	# --- Publicar en redes (formulario completo + progreso real) ---
	content.add_child(_label("PUBLICAR EN REDES", ACCENT))
	var net_analysis := _label(
		"Redes: Facebook (Page Video · Graph API chunked) ✓ cableada · necesita token · Instagram (IG Business) · TikTok (Content Posting API) · YouTube (Data API resumable) · X · Pinterest · LinkedIn · Kick/Twitch (LIVE RTMP, no VOD) · n8n webhook · OBS (en vivo).\n" +
		"Activas aquí: OBS instalado · webhook n8n configurado · (StudioProdigio tiene Twitch/Kick/FB-Live 24/7 aparte, no se toca). Para Facebook necesitas Page ID + Page Access Token con pages_manage_posts. Nada se publica sin conexión real.",
		MUTED)
	net_analysis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(net_analysis)
	var pub_network_row := HBoxContainer.new()
	pub_network_row.add_theme_constant_override("separation", 6)
	content.add_child(pub_network_row)
	publish_network_picker = OptionButton.new()
	publish_network_picker.custom_minimum_size.x = 200
	for net_name in ["Facebook", "Instagram", "TikTok", "YouTube", "X / Twitter", "Pinterest", "LinkedIn", "n8n webhook", "OBS en vivo"]:
		publish_network_picker.add_item(net_name)
	publish_network_picker.select(0)
	pub_network_row.add_child(publish_network_picker)
	publish_network_picker.item_selected.connect(_on_publish_network_selected)
	var pub_video_label := _label("Video: " + (_obs_video_target().get_file() if not _obs_video_target().is_empty() else "ninguno en el editor"), MUTED)
	pub_video_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pub_network_row.add_child(pub_video_label)

	content.add_child(_label("TÍTULO", ACCENT))
	publish_title_edit = LineEdit.new()
	publish_title_edit.placeholder_text = "Título de la publicación"
	content.add_child(publish_title_edit)
	content.add_child(_label("RESOLUCIÓN DEL VIDEO", ACCENT))
	publish_resolution_picker = OptionButton.new()
	for res_name in ["Original", "4K · 2160p", "1080p · 1920x1080", "720p · 1280x720", "480p · 854x480", "Vertical 9:16 · 1080x1920", "Cuadrado 1:1 · 1080x1080"]:
		publish_resolution_picker.add_item(res_name)
	publish_resolution_picker.select(2)
	content.add_child(publish_resolution_picker)
	content.add_child(_label("RED SOCIAL", ACCENT))
	var pub_note := _label("Facebook es la red cableada para publicar vídeo aquí; requiere Page ID + token.", MUTED)
	pub_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(pub_note)
	content.add_child(_label("DESCRIPCIÓN", ACCENT))
	publish_description_edit = TextEdit.new()
	publish_description_edit.custom_minimum_size.y = 80
	publish_description_edit.placeholder_text = "Descripción, etiquetas, hashtags…"
	content.add_child(publish_description_edit)
	var pub_meta_row := HBoxContainer.new()
	pub_meta_row.add_theme_constant_override("separation", 8)
	content.add_child(pub_meta_row)
	var pub_left := VBoxContainer.new()
	pub_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pub_left.add_theme_constant_override("separation", 4)
	pub_meta_row.add_child(pub_left)
	pub_left.add_child(_label("UBICACIÓN", ACCENT))
	publish_location_edit = LineEdit.new()
	publish_location_edit.placeholder_text = "Lugar / ubicación (opcional)"
	pub_left.add_child(publish_location_edit)
	var pub_right := VBoxContainer.new()
	pub_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pub_right.add_theme_constant_override("separation", 4)
	pub_meta_row.add_child(pub_right)
	pub_right.add_child(_label("ESTADO DE ÁNIMO", ACCENT))
	publish_mood_edit = LineEdit.new()
	publish_mood_edit.placeholder_text = "ej. inspirado, emocionado, reflexivo…"
	pub_right.add_child(publish_mood_edit)
	content.add_child(_label("AUDIENCIA / PRIVACIDAD", ACCENT))
	publish_privacy_picker = OptionButton.new()
	for priv in ["Público", "Amigos", "Amigos de amigos", "Solo yo"]:
		publish_privacy_picker.add_item(priv)
	publish_privacy_picker.select(0)
	content.add_child(publish_privacy_picker)
	var pub_sched_row := HBoxContainer.new()
	pub_sched_row.add_theme_constant_override("separation", 8)
	content.add_child(pub_sched_row)
	publish_scheduled_check = CheckBox.new()
	publish_scheduled_check.text = "Programar publicación (horas)"
	pub_sched_row.add_child(publish_scheduled_check)
	publish_scheduled_hours = SpinBox.new()
	publish_scheduled_hours.min_value = 1
	publish_scheduled_hours.max_value = 720
	publish_scheduled_hours.value = 24
	publish_scheduled_hours.custom_minimum_size.x = 90
	pub_sched_row.add_child(publish_scheduled_hours)

	content.add_child(_label("FACEBOOK · PAGE ID", ACCENT))
	publish_fb_page_edit = LineEdit.new()
	publish_fb_page_edit.text = facebook_page_id
	publish_fb_page_edit.placeholder_text = "ID de tu Página de Facebook"
	publish_fb_page_edit.text_changed.connect(func(text: String) -> void:
		facebook_page_id = text.strip_edges()
		_save_settings()
	)
	content.add_child(publish_fb_page_edit)
	content.add_child(_label("FACEBOOK · PAGE ACCESS TOKEN", ACCENT))
	publish_fb_token_edit = LineEdit.new()
	publish_fb_token_edit.secret = true
	publish_fb_token_edit.placeholder_text = "Token con pages_manage_posts · no se guarda en disco"
	content.add_child(publish_fb_token_edit)
	var pub_note2 := _label("Necesitas una app Meta + token de Página con permiso pages_manage_posts (y pages_show_list, pages_read_engagement). El token NO se guarda en disco. Sin conexión real no se publica; verás el error exacto.", MUTED)
	pub_note2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(pub_note2)

	publish_publish_button = _timeline_button("Publicar en Facebook", Color("#12406B"), Color("#62C9FF"))
	publish_publish_button.pressed.connect(_on_publish_facebook_pressed)
	content.add_child(publish_publish_button)
	publish_progress = ProgressBar.new()
	publish_progress.min_value = 0.0
	publish_progress.max_value = 1.0
	publish_progress.value = 0.0
	publish_progress.show_percentage = true
	publish_progress.custom_minimum_size.y = 26
	content.add_child(publish_progress)
	publish_progress_label = _label("Sin publicar todavía.", MUTED)
	publish_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(publish_progress_label)

	# --- OBS Studio: cargar el video y transmitir sin salir de LifeMovie ---
	content.add_child(_label("OBS STUDIO · TRANSMITIR DESDE LIFEMOVIE", ACCENT))
	var obs_note := _label("Activa el servidor WebSocket en OBS (Herramientas → WebSocket) y conecta aquí. LifeMovie carga el video final como fuente multimedia y puede iniciar la transmisión.", MUTED)
	obs_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(obs_note)
	var obs_row := HBoxContainer.new()
	obs_row.add_theme_constant_override("separation", 6)
	content.add_child(obs_row)
	obs_host_edit = LineEdit.new()
	obs_host_edit.text = obs_host
	obs_host_edit.placeholder_text = "127.0.0.1"
	obs_host_edit.custom_minimum_size.x = 140
	obs_host_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obs_row.add_child(obs_host_edit)
	obs_port_spin = SpinBox.new()
	obs_port_spin.min_value = 1
	obs_port_spin.max_value = 65535
	obs_port_spin.value = obs_port
	obs_port_spin.custom_minimum_size.x = 96
	obs_row.add_child(obs_port_spin)
	obs_password_edit = LineEdit.new()
	obs_password_edit.secret = true
	obs_password_edit.text = obs_password
	obs_password_edit.placeholder_text = "Contraseña de OBS (si usas)"
	obs_password_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obs_row.add_child(obs_password_edit)
	obs_connect_button = _timeline_button("Conectar", Color("#12406B"), Color("#62C9FF"))
	obs_connect_button.custom_minimum_size = Vector2(96, 28)
	obs_connect_button.pressed.connect(_on_obs_connect_pressed)
	obs_row.add_child(obs_connect_button)
	var obs_row_two := HBoxContainer.new()
	obs_row_two.add_theme_constant_override("separation", 6)
	content.add_child(obs_row_two)
	obs_scene_picker = OptionButton.new()
	obs_scene_picker.custom_minimum_size.x = 180
	obs_scene_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obs_scene_picker.tooltip_text = "Escena de OBS donde se cargará el video"
	obs_row_two.add_child(obs_scene_picker)
	obs_video_button = _timeline_button("Cargar video en OBS", Color("#12406B"), Color("#62C9FF"))
	obs_video_button.disabled = true
	obs_video_button.pressed.connect(_on_obs_load_video)
	obs_row_two.add_child(obs_video_button)
	obs_stream_button = _timeline_button("Iniciar transmisión", Color("#3A1220"), Color("#E05A5A"))
	obs_stream_button.disabled = true
	obs_stream_button.pressed.connect(_on_obs_toggle_stream)
	obs_row_two.add_child(obs_stream_button)
	obs_record_button = _timeline_button("Grabar en OBS", Color("#102A45"), ACCENT)
	obs_record_button.disabled = true
	obs_record_button.pressed.connect(_on_obs_toggle_record)
	obs_row_two.add_child(obs_record_button)
	obs_status_label = _label("OBS desconectado.", MUTED)
	obs_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(obs_status_label)


const OBSSceneDockScript := preload("res://scripts/OBSSceneDock.gd")
var share_modal_v2: ShareModal
var obs_scene_dock: Window

func _open_obs_scenes_dock() -> void:
	if obs_scene_dock == null:
		obs_scene_dock = OBSSceneDockScript.new() as Window
		add_child(obs_scene_dock)
		obs_scene_dock.scene_switched.connect(func(sname: String, _tr: String, _dur: int):
			var has_screen := sname.contains("Juego") or sname.contains("Escena")
			var has_cam := sname.contains("Cámara") or sname.contains("Cam") or sname.contains("Escena")
			_on_source_toggled(has_screen, "screen")
			_on_source_toggled(has_cam, "camera")
			_on_source_toggled(true, "mic")
		)
	obs_scene_dock.popup_centered(Vector2i(760, 440))

func _open_share_dialog() -> void:
	if share_modal_v2 == null:
		share_modal_v2 = ShareModal.new()
		add_child(share_modal_v2)
		share_modal_v2.publish_requested.connect(_on_share_v2_publish)
		share_modal_v2.compress_requested.connect(_on_share_v2_compress)
		if recorder != null and not recorder.late_progress.is_connected(_on_late_progress):
			recorder.late_progress.connect(_on_late_progress)
	if completed_video_ready and share_modal_v2.title_edit.text.is_empty():
		share_modal_v2.title_edit.text = completed_video_path.get_basename().get_file().replace("_", " ")
	share_modal_v2.popup_centered(Vector2i(980, 620))


func _on_share_v2_publish(payload: Dictionary) -> void:
	if recorder == null:
		return
	var vpath := ""
	if completed_video_ready and not completed_video_path.is_empty() and FileAccess.file_exists(completed_video_path):
		vpath = completed_video_path
	elif not timeline_clip_data.is_empty():
		vpath = str(timeline_clip_data[0].get("path", ""))
	if not vpath.is_empty():
		var compressed := vpath.get_base_dir().path_join(vpath.get_file().get_basename() + "_1080p_REDES.mp4")
		if FileAccess.file_exists(compressed):
			vpath = compressed
	payload["video_path"] = vpath
	recorder._ensure_service()
	recorder._send({"command": "publish_late", "settings": payload})


func _on_share_v2_compress() -> void:
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	var vpath := ""
	if completed_video_ready and not completed_video_path.is_empty() and FileAccess.file_exists(completed_video_path):
		vpath = completed_video_path
	elif not timeline_clip_data.is_empty():
		vpath = str(timeline_clip_data[0].get("path", ""))
	if not vpath.is_empty() and FileAccess.file_exists(vpath):
		_krc_start_compress(vpath)
		return
	# Nada cargado: elegir cualquier video del computador
	if c_lbl != null:
		c_lbl.text = "⏳ Elige un video..."
	_open_krc_export_picker("compress")


func _krc_start_compress(vpath: String) -> void:
	if recorder == null:
		return
	if vpath.is_empty() or not FileAccess.file_exists(vpath):
		var c_lbl := get_meta("compress_size_lbl", null) as Label
		if c_lbl != null:
			c_lbl.text = "⚠️ No hay video"
		return
	var c_box := get_meta("compress_box", null) as Control
	var c_bar := get_meta("compress_bar", null) as ProgressBar
	if c_box != null: c_box.visible = true
	if c_bar != null: c_bar.value = 3.0
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	if c_lbl != null:
		c_lbl.text = "⏳ Analizando y comprimiendo..."
	recorder._ensure_service()
	recorder._send({"command": "compress_for_social", "settings": {"video_path": vpath, "ffmpeg_path": FFMPEG_PATH}})


func _open_krc_export_picker(mode: String) -> void:
	krc_export_picker_mode = mode
	if krc_export_picker == null:
		krc_export_picker = FileDialog.new()
		krc_export_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		krc_export_picker.access = FileDialog.ACCESS_FILESYSTEM
		krc_export_picker.use_native_dialog = true
		krc_export_picker.title = "Elegir cualquier video del computador"
		krc_export_picker.add_filter("*.mp4, *.mov, *.mkv, *.avi, *.webm ; Videos")
		krc_export_picker.file_selected.connect(_on_krc_export_picked)
		add_child(krc_export_picker)
	krc_export_picker.current_dir = current_output if not current_output.is_empty() and DirAccess.dir_exists_absolute(current_output) else OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
	krc_export_picker.popup_centered(Vector2i(980, 640))


func _on_krc_export_picked(path: String) -> void:
	var p := str(path)
	if p.begins_with("file://"):
		p = p.trim_prefix("file://").uri_decode()
	if p.is_empty() or not FileAccess.file_exists(p):
		return
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	if krc_export_picker_mode == "compress":
		_krc_start_compress(p)
		return
	# full original
	if c_lbl != null:
		c_lbl.text = "⏳ Exportando archivo completo..."
	_krc_export_full_copy(p)


func _krc_export_full_copy(src: String) -> void:
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	var out_dir := current_output if not current_output.is_empty() and DirAccess.dir_exists_absolute(current_output) else OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	var name := src.get_file()
	var out := out_dir.path_join(name)
	# no sobrescribir; no recomprimir
	var i := 1
	while FileAccess.file_exists(out):
		out = out_dir.path_join(src.get_file().get_basename() + "_" + str(i) + src.get_extension())
		i += 1
	var err := DirAccess.copy_absolute(src, out)
	var size_mb := (FileAccess.get_file_as_bytes(src).size() / 1048576.0) if FileAccess.file_exists(src) else 0.0
	if err == OK and FileAccess.file_exists(out):
		if c_lbl != null:
			c_lbl.text = "✅ Exportado completo sin comprimir: %s (%.1f MB)" % [out.get_file(), size_mb]
		if status_label != null:
			status_label.text = "Archivo exportado completo (peso original): " + out
	else:
		if c_lbl != null:
			c_lbl.text = "⚠️ No se pudo exportar"


func _on_export_full_file() -> void:
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	if not timeline_clip_data.is_empty():
		if c_lbl != null:
			c_lbl.text = "⏳ Exportando archivo completo..."
		_render_timeline_to_mp4()
		return
	# No hay timeline: elegir cualquier video del computador
	if c_lbl != null:
		c_lbl.text = "⏳ Elige un video..."
	_open_krc_export_picker("full")


func _on_late_progress(pct: float, eta: String, message: String, done: bool) -> void:
	if share_modal_v2 != null:
		share_modal_v2.set_progress(pct, eta, message)
	var c_box := get_meta("compress_box", null) as Control
	var c_bar := get_meta("compress_bar", null) as ProgressBar
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	if c_box != null and (message.contains("Comprimiendo") or message.contains("Antes:") or message.contains("Error") or message.contains("Fondo eliminado") or message.contains("Calidad mejorada") or message.contains("⏳")):
		c_box.visible = true
	if c_bar != null:
		c_bar.value = clampf(pct, 0.0, 100.0)
	if c_lbl != null and (message.contains("Comprimiendo") or message.contains("Antes:") or message.contains("Error") or message.contains("Fondo eliminado") or message.contains("Calidad mejorada") or message.contains("⏳")):
		c_lbl.text = eta if message.contains("Antes:") else "%s · %s" % [message, eta]
	if done and message.contains("Antes:") and not timeline_clip_data.is_empty():
		var orig := str(timeline_clip_data[0].get("path", ""))
		var comp := orig.get_base_dir().path_join(orig.get_file().get_basename() + "_1080p_REDES.mp4")
		if FileAccess.file_exists(comp):
			timeline_clip_data[0]["path"] = comp
			_refresh_timeline()


func _parse_srt(path: String) -> Array:
	var cues: Array = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return cues
	var raw := f.get_as_text().replace("\r\n", "\n")
	f.close()
	for block in raw.split("\n\n"):
		var lines := block.strip_edges().split("\n")
		for i in range(lines.size()):
			if lines[i].contains("-->"):
				var parts := lines[i].split("-->")
				if parts.size() >= 2:
					var st := _srt_time_to_sec(parts[0].strip_edges())
					var en := _srt_time_to_sec(parts[1].strip_edges())
					var txt := "\n".join(lines.slice(i + 1))
					cues.append({"start": st, "end": en, "text": txt})
				break
	return cues


func _srt_time_to_sec(ts: String) -> float:
	var clean := ts.replace(",", ".").split(" ")[0]
	var parts := clean.split(":")
	if parts.size() == 3:
		return float(parts[0]) * 3600.0 + float(parts[1]) * 60.0 + float(parts[2])
	if parts.size() == 2:
		return float(parts[0]) * 60.0 + float(parts[1])
	return 0.0


func _refresh_subtitle_overlay(t: float) -> void:
	var sp := get_meta("sub_panel", null) as PanelContainer
	var sl := get_meta("sub_lbl", null) as Label
	if sp == null or sl == null:
		return
	if not bool(get_meta("sub_enabled", false)):
		sp.visible = false
		return
	var cues: Array = get_meta("sub_cues", [])
	if cues.is_empty():
		sl.text = "Subtítulos activados (carga un .srt/.vtt en 💬)"
		sp.visible = true
		return
	for c in cues:
		if t >= float(c["start"]) and t <= float(c["end"]):
			sl.text = str(c["text"])
			sp.visible = true
			return
	sp.visible = false


var publish_network_picker: OptionButton
var publish_title_edit: LineEdit
var publish_resolution_picker: OptionButton
var publish_description_edit: TextEdit
var publish_location_edit: LineEdit
var publish_mood_edit: LineEdit
var publish_privacy_picker: OptionButton
var publish_scheduled_check: CheckBox
var publish_scheduled_hours: SpinBox
var publish_fb_page_edit: LineEdit
var publish_fb_token_edit: LineEdit
var publish_publish_button: Button
var publish_progress: ProgressBar
var publish_progress_label: Label
var facebook_page_id := ""


func _on_publish_network_selected(index: int) -> void:
	if publish_publish_button == null:
		return
	var name := publish_network_picker.get_item_text(index)
	if name == "Facebook":
		publish_publish_button.text = "Publicar en Facebook"
	elif name == "OBS en vivo":
		publish_publish_button.text = "Publicar en vivo con OBS"
	else:
		publish_publish_button.text = "Publicar en " + name + " (requiere conexión)"


func _on_publish_facebook_pressed() -> void:
	var network := publish_network_picker.get_item_text(publish_network_picker.selected) if publish_network_picker != null else "Facebook"
	if network == "OBS en vivo":
		_on_publish_live_with_obs()
		return
	if network != "Facebook":
		if publish_progress_label != null:
			publish_progress_label.text = "La publicación directa de vídeo está cableada para Facebook ahora. %s necesita su propia conexión (token/app o n8n). No se publica sin conexión real." % network
		return
	if recorder == null:
		return
	var target := _obs_video_target()
	if target.is_empty():
		if publish_progress_label != null:
			publish_progress_label.text = "Graba, importa o completa un video en el editor antes de publicar."
		return
	var page_id := publish_fb_page_edit.text.strip_edges() if publish_fb_page_edit != null else facebook_page_id
	var token := publish_fb_token_edit.text.strip_edges() if publish_fb_token_edit != null else ""
	if page_id.is_empty() or token.is_empty():
		if publish_progress_label != null:
			publish_progress_label.text = "Falta Page ID o Page Access Token de Facebook. No puedo publicar sin conexión real."
		return
	var title := publish_title_edit.text.strip_edges() if publish_title_edit != null else ""
	var description := publish_description_edit.text.strip_edges() if publish_description_edit != null else ""
	var location := publish_location_edit.text.strip_edges() if publish_location_edit != null else ""
	var mood := publish_mood_edit.text.strip_edges() if publish_mood_edit != null else ""
	var resolution := publish_resolution_picker.get_item_text(publish_resolution_picker.selected) if publish_resolution_picker != null else "1080p"
	if not location.is_empty() and not description.contains(location):
		description += "\n📍 " + location
	if not mood.is_empty():
		description += "\n💭 " + mood
	facebook_page_id = page_id
	_save_settings()
	var privacy_value: String = (["EVERYONE", "ALL_FRIENDS", "FRIENDS_OF_FRIENDS", "SELF"][publish_privacy_picker.selected] if publish_privacy_picker != null else "EVERYONE")
	var payload := {
		"source": target,
		"page_id": page_id,
		"access_token": token,
		"title": title,
		"description": description,
		"resolution": resolution,
		"mood": mood,
		"place": location if location.is_valid_int() else "",
		"privacy": JSON.stringify({"value": privacy_value}),
	}
	if publish_scheduled_check != null and publish_scheduled_check.button_pressed:
		var when := int(Time.get_unix_time_from_system()) + int(publish_scheduled_hours.value * 3600.0)
		payload["published"] = "false"
		payload["scheduled_publish_time"] = str(when)
		payload["unpublished_content_type"] = "SCHEDULED"
	if publish_progress != null:
		publish_progress.value = 0.0
	if publish_progress_label != null:
		publish_progress_label.text = "Preparando publicación en Facebook…"
	if publish_publish_button != null:
		publish_publish_button.disabled = true
	if not recorder.publish_facebook(payload):
		if publish_progress_label != null:
			publish_progress_label.text = "No se pudo iniciar la publicación."
		if publish_publish_button != null:
			publish_publish_button.disabled = false


func _on_timeline_render_progress(fraction: float, message: String) -> void:
	var c_lbl := get_meta("compress_size_lbl", null) as Label
	if c_lbl != null:
		c_lbl.text = "⏳ Exportando: %d%%" % int(fraction * 100.0)
	if render_progress != null:
		render_progress.value = clampf(fraction, 0.0, 1.0)
	if render_status_label != null:
		render_status_label.text = message
	if status_label != null:
		status_label.text = message


func _on_timeline_render_finished(success: bool, message: String, output: String) -> void:
	if render_progress != null:
		render_progress.value = 1.0 if success else render_progress.value
	if render_status_label != null:
		render_status_label.text = message + (("\n" + output) if not output.is_empty() else "")
	if render_button != null:
		render_button.disabled = false
	if status_label != null:
		status_label.text = message
	if success and not output.is_empty():
		timeline_main_path = output
		completed_video_ready = true
		completed_video_path = output
		if last_recording_path.is_empty():
			last_recording_path = output


func _render_timeline_to_mp4() -> void:
	if recorder == null:
		return
	if timeline_clip_data.is_empty():
		if render_status_label != null:
			render_status_label.text = "No hay clips en la línea de tiempo para renderizar."
		_on_error("Añade clips a la línea de tiempo antes de renderizar.")
		return
	var output_dir := current_output if not current_output.is_empty() else default_output_dir
	var output := output_dir.path_join("LifeMovie_%s.mp4" % Time.get_datetime_string_from_system(false, false).replace(":", "-").replace(" ", "_"))
	var payload_clips: Array[Dictionary] = []
	for entry in timeline_clip_data:
		payload_clips.append({
			"id": int(entry.get("id", 0)),
			"kind": str(entry.get("kind", "video")),
			"path": str(entry.get("path", "")),
			"track": int(entry.get("track", 1)),
			"position": float(entry.get("position", 0.0)),
			"source_in": float(entry.get("source_in", 0.0)),
			"source_out": float(entry.get("source_out", 0.0)),
			"source_duration": float(entry.get("source_duration", 0.0)),
			"duration": float(entry.get("duration", 0.0)),
			"speed": float(entry.get("speed", 1.0)),
			"transition_after": float(entry.get("transition_after", 0.0)),
			"transition_after_id": str(entry.get("transition_after_id", "")),
			"volume": float(entry.get("volume", 1.0)),
			"opacity": float(entry.get("opacity", 1.0)),
			"pip_scale": float(entry.get("pip_scale", 0.5)),
			"pip_x": float(entry.get("pip_x", -1.0)),
			"pip_y": float(entry.get("pip_y", -1.0))
		})
	var width := video_width if video_width > 0 else 1920
	var height := video_height if video_height > 0 else 1080
	if render_progress != null:
		render_progress.value = 0.0
	if render_status_label != null:
		render_status_label.text = "Renderizando timeline a MP4…"
	if render_button != null:
		render_button.disabled = true
	if not recorder.render_timeline({
		"clips": payload_clips,
		"output": output,
		"width": width,
		"height": height,
		"fps": video_fps if video_fps > 0 else 30,
		"ffmpeg_path": FFMPEG_PATH,
		"transition": timeline_transition_duration,
	}):
		if render_button != null:
			render_button.disabled = false
		_on_error("No se pudo iniciar el render del timeline.")


func _on_publish_progress(fraction: float, phase: String, message: String, bytes_done: int, bytes_total: int) -> void:
	if publish_progress != null:
		publish_progress.value = clampf(fraction, 0.0, 1.0)
	if publish_progress_label != null:
		var extra := ""
		if bytes_total > 0:
			extra = " · %.1f / %.1f MB" % [bytes_done / 1048576.0, bytes_total / 1048576.0]
		publish_progress_label.text = message + extra


func _on_publish_finished(success: bool, message: String, video_id: String, url: String) -> void:
	if publish_progress != null:
		publish_progress.value = 1.0 if success else publish_progress.value
	if publish_progress_label != null:
		publish_progress_label.text = message + (("\n" + url) if not url.is_empty() else "")
	if publish_publish_button != null:
		publish_publish_button.disabled = false
	if status_label != null:
		status_label.text = message
	if success and not url.is_empty() and share_status_label != null:
		share_status_label.text = message + " · " + url


func _on_obs_connect_pressed() -> void:
	if obs_bridge == null:
		return
	if obs_bridge.is_connected_to_obs():
		obs_bridge.disconnect_from_obs()
		return
	obs_host = obs_host_edit.text.strip_edges() if obs_host_edit != null else "127.0.0.1"
	obs_port = int(obs_port_spin.value) if obs_port_spin != null else 4455
	obs_password = obs_password_edit.text if obs_password_edit != null else ""
	_save_settings()
	if obs_status_label != null:
		obs_status_label.text = "Conectando con OBS…"
	obs_bridge.connect_to_obs(obs_host, obs_port, obs_password)


func _on_obs_connected(version: String) -> void:
	if obs_status_label != null:
		obs_status_label.text = "OBS conectado%s. Elige la escena y carga el video." % ((" · " + version) if not version.is_empty() else "")
	if obs_connect_button != null:
		obs_connect_button.text = "Desconectar"
	for button in [obs_video_button, obs_stream_button, obs_record_button]:
		if button != null:
			button.disabled = false
	if obs_bridge != null:
		obs_bridge.refresh_scenes()
	if obs_publish_pending:
		obs_publish_pending = false
		_publish_live_now()


func _on_obs_disconnected() -> void:
	if obs_status_label != null:
		obs_status_label.text = "OBS desconectado."
	if obs_connect_button != null:
		obs_connect_button.text = "Conectar"
	for button in [obs_video_button, obs_stream_button, obs_record_button]:
		if button != null:
			button.disabled = true


func _on_obs_error(message: String) -> void:
	if obs_status_label != null:
		obs_status_label.text = message
	if status_label != null:
		status_label.text = message


func _on_obs_notice(message: String) -> void:
	if obs_status_label != null:
		obs_status_label.text = message


func _on_obs_scenes(list: Array) -> void:
	if obs_scene_picker == null:
		return
	var previous := obs_scene_picker.selected
	obs_scene_picker.clear()
	for scene_name in list:
		obs_scene_picker.add_item(str(scene_name))
	if previous >= 0 and previous < obs_scene_picker.item_count:
		obs_scene_picker.select(previous)


func _on_obs_stream_state(active: bool) -> void:
	if obs_stream_button != null:
		obs_stream_button.text = "Detener transmisión" if active else "Iniciar transmisión"


func _on_obs_record_state(active: bool) -> void:
	if obs_record_button != null:
		obs_record_button.text = "Detener grabación" if active else "Grabar en OBS"


func _obs_video_target() -> String:
	if completed_video_ready and not completed_video_path.is_empty() and FileAccess.file_exists(completed_video_path):
		return completed_video_path
	if not timeline_main_path.is_empty() and FileAccess.file_exists(timeline_main_path):
		return timeline_main_path
	if not last_recording_path.is_empty() and FileAccess.file_exists(last_recording_path):
		return last_recording_path
	return ""


func _on_obs_load_video() -> void:
	if obs_bridge == null:
		return
	var target := _obs_video_target()
	if target.is_empty():
		_on_obs_error("Graba, importa o completa un video antes de enviarlo a OBS.")
		return
	var scene_name := ""
	if obs_scene_picker != null and obs_scene_picker.item_count > 0:
		scene_name = obs_scene_picker.get_item_text(obs_scene_picker.selected)
	obs_bridge.load_video_source(target, scene_name)
	if obs_status_label != null:
		obs_status_label.text = "Cargando «%s» en OBS…" % target.get_file()


func _on_obs_toggle_stream() -> void:
	if obs_bridge == null:
		return
	if obs_bridge.streaming:
		obs_bridge.stop_stream()
	else:
		obs_bridge.start_stream()


func _on_obs_toggle_record() -> void:
	if obs_bridge == null:
		return
	if obs_bridge.recording:
		obs_bridge.stop_record()
	else:
		obs_bridge.start_record()


func _on_publish_live_with_obs() -> void:
	if obs_bridge == null:
		return
	if not obs_bridge.is_connected_to_obs():
		obs_publish_pending = true
		if share_status_label != null:
			share_status_label.text = "Conectando con OBS para publicar el video…"
		_on_obs_connect_pressed()
		return
	_publish_live_now()


func _publish_live_now() -> void:
	_on_obs_load_video()
	if share_status_label != null:
		share_status_label.text = "Cargando el video en OBS y preparando la transmisión…"
	await get_tree().create_timer(1.6).timeout
	if obs_bridge != null and obs_bridge.is_connected_to_obs():
		obs_bridge.start_stream()
		if share_status_label != null:
			share_status_label.text = "Publicando en vivo desde OBS. Revisa el panel de OBS para confirmar la salida."


func _save_publish_settings() -> void:
	share_webhook_url = share_webhook_edit.text.strip_edges()
	_save_settings()
	if share_status_label != null:
		share_status_label.text = "Webhook guardado. El botón envía tema, plataformas y tono para generar captions."


func _begin_complete_video() -> void:
	var source := timeline_main_path if not timeline_main_path.is_empty() and FileAccess.file_exists(timeline_main_path) else last_recording_path
	if source.is_empty() or not FileAccess.file_exists(source):
		_on_error("Graba o importa un video antes de completarlo.")
		return
	timeline_main_path = source
	completed_video_ready = false
	completed_video_path = ""
	if complete_video_button != null:
		complete_video_button.text = "Completar video"
	status_label.text = "Completa los ajustes y exporta la copia final para habilitar Compartir."
	_open_timeline_edit_dialog()


func _generate_social_copies() -> void:
	share_webhook_url = share_webhook_edit.text.strip_edges()
	if not share_webhook_url.begins_with("https://") and not share_webhook_url.begins_with("http://"):
		share_status_label.text = "Configura la URL del webhook de n8n."
		return
	var platforms: Array[String] = []
	for platform in share_network_checks:
		var check := share_network_checks[platform] as CheckBox
		if check != null and check.button_pressed:
			platforms.append(str(platform))
	if platforms.is_empty():
		share_status_label.text = "Selecciona al menos una red social."
		return
	var topic := share_title_edit.text.strip_edges()
	if not share_description_edit.text.strip_edges().is_empty():
		topic += "\n" + share_description_edit.text.strip_edges()
	if topic.is_empty():
		share_status_label.text = "Escribe el tema o título del video."
		return
	_save_publish_settings()
	var selected_tone := str(share_tone_picker.get_item_metadata(share_tone_picker.selected))
	var payload := {
		"webhook_url": share_webhook_url,
		"tema": topic,
		"plataformas": platforms,
		"tono": selected_tone,
	}
	if recorder == null or not recorder.generate_social_copies(payload):
		share_status_label.text = "No se pudo iniciar el envío a n8n."
		return
	share_publish_button.disabled = true
	share_status_label.text = "Generando textos con n8n…"


func _on_timeline_fade_toggled(enabled: bool) -> void:
	timeline_fade_enabled = enabled
	for transition in timeline_transition_buttons:
		transition.text = "↔\nFUNDIDO" if enabled else "↔\nCORTE"
		transition.modulate = Color.WHITE if enabled else Color("#8FA6C0")
	if timeline_fade_toggle != null and timeline_fade_toggle.button_pressed != enabled:
		timeline_fade_toggle.set_pressed_no_signal(enabled)


func _on_timeline_transition_pressed() -> void:
	_on_timeline_fade_toggled(not timeline_fade_enabled)


func _open_timeline_image_picker() -> void:
	timeline_image_dialog.popup_centered(Vector2i(900, 620))


func _on_timeline_image_selected(path: String) -> void:
	timeline_image_path = path
	_refresh_timeline()


func _open_timeline_audio_picker() -> void:
	timeline_audio_dialog.popup_centered(Vector2i(900, 620))


func _on_timeline_audio_selected(path: String) -> void:
	timeline_audio_path = path
	selected_music = path
	_refresh_timeline()


func _on_timeline_scrub_changed(seconds: float) -> void:
	if timeline_scrub_label == null:
		return
	var total := int(seconds)
	timeline_scrub_label.text = "%02d:%02d" % [int(total / 60.0), total % 60]


func _build_edit_dialog() -> void:
	edit_dialog = AcceptDialog.new()
	edit_dialog.title = "Edición rápida · copia de trabajo"
	edit_dialog.ok_button_text = "Exportar video"
	edit_dialog.confirmed.connect(_start_quick_edit)
	add_child(edit_dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(600, 0)
	column.add_theme_constant_override("separation", 8)
	edit_dialog.add_child(column)
	column.add_child(_label("Video de entrada", TEXT))
	var source_row := HBoxContainer.new()
	column.add_child(source_row)
	edit_source_edit = LineEdit.new()
	edit_source_edit.editable = false
	edit_source_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_source_edit.placeholder_text = "Selecciona el video que quieres recortar"
	source_row.add_child(edit_source_edit)
	var browse := _button("Elegir…", PANEL_2)
	browse.pressed.connect(_open_edit_source_picker)
	source_row.add_child(browse)
	edit_source_dialog = FileDialog.new()
	edit_source_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	edit_source_dialog.access = FileDialog.ACCESS_FILESYSTEM
	edit_source_dialog.use_native_dialog = true
	edit_source_dialog.title = "Elige el video que vas a editar"
	edit_source_dialog.add_filter("*.mp4, *.mov, *.mkv, *.avi, *.webm ; Videos")
	edit_source_dialog.file_selected.connect(_on_edit_source_selected)
	add_child(edit_source_dialog)
	edit_intro_edit = _build_edit_clip_picker(column, "Intro opcional", "Elige intro…", true)
	edit_outro_edit = _build_edit_clip_picker(column, "Outro opcional", "Elige outro…", false)
	edit_start_spin = _edit_number(column, "Inicio del recorte (segundos)", 0.0)
	edit_end_spin = _edit_number(column, "Fin (0 = final del video)", 0.0)
	edit_fade_in_spin = _edit_number(column, "Desvanecer imagen y sonido al inicio (segundos)", 0.5)
	edit_fade_out_spin = _edit_number(column, "Desvanecer imagen y sonido al final (segundos)", 0.5)
	edit_transition_spin = _edit_number(column, "Fundido cruzado entre clips (segundos)", 0.5)
	var note := _label("El original se conserva. Los clips se ajustan al tamaño y FPS del video principal.", MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)


func _build_edit_clip_picker(parent: VBoxContainer, caption: String, button_text: String, is_intro: bool) -> LineEdit:
	parent.add_child(_label(caption, TEXT))
	var row := HBoxContainer.new()
	parent.add_child(row)
	var path_edit := LineEdit.new()
	path_edit.editable = false
	path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_edit.placeholder_text = "Se omitirá si queda vacío"
	row.add_child(path_edit)
	var browse := _button(button_text, PANEL_2)
	row.add_child(browse)
	var clear := _button("Quitar", PANEL_2)
	row.add_child(clear)
	var picker := FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.use_native_dialog = true
	picker.title = "Elige el clip de " + ("intro" if is_intro else "outro")
	picker.add_filter("*.mp4, *.mov, *.mkv, *.avi, *.webm ; Videos")
	if is_intro:
		browse.pressed.connect(_open_intro_picker)
		clear.pressed.connect(_clear_intro)
		picker.file_selected.connect(_on_intro_selected)
		edit_intro_dialog = picker
	else:
		browse.pressed.connect(_open_outro_picker)
		clear.pressed.connect(_clear_outro)
		picker.file_selected.connect(_on_outro_selected)
		edit_outro_dialog = picker
	add_child(picker)
	return path_edit


func _open_edit_dialog() -> void:
	if not last_recording_path.is_empty() and FileAccess.file_exists(last_recording_path):
		edit_source_edit.text = last_recording_path
	else:
		edit_source_edit.clear()
	edit_start_spin.value = 0.0
	edit_end_spin.value = 0.0
	edit_fade_in_spin.value = 0.5
	edit_fade_out_spin.value = 0.5
	edit_transition_spin.value = 0.5
	edit_dialog.popup_centered(Vector2i(760, 760))


func _open_edit_source_picker() -> void:
	timeline_import_target = ""
	edit_source_dialog.popup_centered(Vector2i(900, 620))


func _on_edit_source_selected(path: String) -> void:
	edit_source_edit.text = path
	if timeline_import_target == "main":
		timeline_main_path = path
		timeline_main_duration = 0.0
		timeline_import_target = ""
		_refresh_timeline()


func _open_intro_picker() -> void:
	edit_intro_dialog.popup_centered(Vector2i(900, 620))


func _on_intro_selected(path: String) -> void:
	_invalidate_completed_video()
	edit_intro_edit.text = path
	_refresh_timeline()


func _clear_intro() -> void:
	_invalidate_completed_video()
	edit_intro_edit.clear()
	_refresh_timeline()


func _open_outro_picker() -> void:
	edit_outro_dialog.popup_centered(Vector2i(900, 620))


func _on_outro_selected(path: String) -> void:
	_invalidate_completed_video()
	edit_outro_edit.text = path
	_refresh_timeline()


func _clear_outro() -> void:
	_invalidate_completed_video()
	edit_outro_edit.clear()
	_refresh_timeline()


func _start_quick_edit() -> void:
	var source := edit_source_edit.text.strip_edges()
	if source.is_empty() or not FileAccess.file_exists(source):
		_on_error("Elige un video existente para editar.")
		return
	var source_file := source.get_file()
	var output := source.get_base_dir().path_join(source_file.get_basename() + "_editado.mp4")
	if not recorder.edit_video({
		"source": source,
		"intro": edit_intro_edit.text.strip_edges(),
		"outro": edit_outro_edit.text.strip_edges(),
		"output": output,
		"start": edit_start_spin.value,
		"end": edit_end_spin.value,
		"fade_in": edit_fade_in_spin.value,
		"fade_out": edit_fade_out_spin.value,
		"transition": edit_transition_spin.value,
		"transition_id": timeline_transition_id,
		"ffmpeg_path": FFMPEG_PATH,
	}):
		_on_error("No se pudo iniciar la edición.")
	else:
		status_label.text = "Exportando una copia editada; el original se mantiene intacto."
		if complete_video_button != null:
			complete_video_button.text = "Exportando…"
		edit_dialog.hide()


func _on_edit_finished(path: String) -> void:
	last_recording_path = path
	timeline_main_path = path
	completed_video_path = path
	completed_video_ready = FileAccess.file_exists(path)
	if complete_video_button != null:
		complete_video_button.text = "Video completado ✓" if completed_video_ready else "Completar video"
	_refresh_timeline()
	status_label.text = "Video editado guardado en: " + path
	if share_status_label != null and completed_video_ready:
		share_status_label.text = "Video final listo: " + path.get_file()


func _on_social_copy_finished(success: bool, message: String) -> void:
	if share_publish_button != null:
		share_publish_button.disabled = false
	if share_status_label != null:
		share_status_label.text = "Textos recibidos de n8n." if success else "Falló la solicitud a n8n."
	if share_result_text != null:
		share_result_text.text = message if not message.is_empty() else "n8n aceptó la solicitud sin cuerpo de respuesta."


func _invalidate_completed_video() -> void:
	completed_video_path = ""
	completed_video_ready = false
	if complete_video_button != null:
		complete_video_button.text = "Completar video"


func _edit_number(parent: VBoxContainer, caption: String, initial_value: float) -> SpinBox:
	var row := HBoxContainer.new()
	row.add_child(_label(caption, TEXT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var field := SpinBox.new()
	field.min_value = 0.0
	field.max_value = 86400.0
	field.step = 0.1
	field.value = initial_value
	field.custom_minimum_size.x = 110
	row.add_child(field)
	parent.add_child(row)
	return field


func _build_scene_source_panel(parent: Container) -> void:
	var panel := _panel()
	panel.custom_minimum_size.x = 280
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)
	column.add_child(_section_title("ESCENAS"))
	scene_list = ItemList.new()
	scene_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene_list.custom_minimum_size.y = 190
	scene_list.item_selected.connect(_on_scene_selected)
	column.add_child(scene_list)
	var scene_actions := HBoxContainer.new()
	column.add_child(scene_actions)
	var add_scene_button := _button("＋ Nueva", PANEL_2)
	add_scene_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_scene_button.pressed.connect(_add_scene)
	scene_actions.add_child(add_scene_button)
	scene_management_buttons.append(add_scene_button)
	var duplicate_button := _button("Duplicar", PANEL_2)
	duplicate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duplicate_button.pressed.connect(_duplicate_scene)
	scene_actions.add_child(duplicate_button)
	scene_management_buttons.append(duplicate_button)
	var delete_scene_button := _button("Eliminar escena", PANEL_2)
	delete_scene_button.pressed.connect(_delete_scene)
	column.add_child(delete_scene_button)
	scene_management_buttons.append(delete_scene_button)
	column.add_child(_section_title("FUENTES"))
	screen_source = _source_checkbox("Pantalla")
	camera_source = _source_checkbox("Cámara")
	mic_source = _source_checkbox("Micrófono")
	column.add_child(screen_source)
	column.add_child(camera_source)
	column.add_child(mic_source)
	screen_source.toggled.connect(_on_source_toggled.bind("screen"))
	camera_source.toggled.connect(_on_source_toggled.bind("camera"))
	mic_source.toggled.connect(_on_source_toggled.bind("microphone"))
	var source_hint := _label("Activa Pantalla, Cámara o ambas. Arrastra la cámara sobre el lienzo para cambiar su posición.", MUTED)
	source_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(source_hint)


func _build_preview_panel(parent: Container) -> void:
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 6)
	parent.add_child(center)
	var title_row := HBoxContainer.new()
	title_row.visible = false
	center.add_child(title_row)
	var title := _section_title("LIFE CAM · VISTA PREVIA")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var preview_fps := _label("PANTALLA 30 FPS · CÁMARA 30 FPS / 1280×720", MUTED)
	title_row.add_child(preview_fps)
	var outer := PanelContainer.new()
	var outer_style := StyleBoxFlat.new()
	outer_style.bg_color = Color("#03050A")
	outer_style.set_border_width_all(0)
	outer_style.set_corner_radius_all(0)
	outer_style.content_margin_left = 0
	outer_style.content_margin_right = 0
	outer_style.content_margin_top = 0
	outer_style.content_margin_bottom = 0
	outer.add_theme_stylebox_override("panel", outer_style)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.clip_contents = true
	center.add_child(outer)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 16.0 / 9.0
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aspect.stretch_mode = AspectRatioContainer.STRETCH_COVER
	outer.add_child(aspect)
	preview_canvas = Control.new()
	preview_canvas.clip_contents = true
	preview_canvas.custom_minimum_size = Vector2(480, 270)
	preview_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aspect.add_child(preview_canvas)
	var canvas_bg := ColorRect.new()
	canvas_bg.color = Color("#04070D")
	canvas_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_canvas.add_child(canvas_bg)
	screen_texture = TextureRect.new()
	screen_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_canvas.add_child(screen_texture)
	media_source = TextureRect.new()
	media_source.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	media_source.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	media_source.mouse_filter = Control.MOUSE_FILTER_STOP
	media_source.gui_input.connect(_on_media_source_input)
	preview_canvas.add_child(media_source)
	preview_message = _label("Pantalla lista para previsualizar", MUTED)
	preview_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	preview_message.position = Vector2(-180, -16)
	preview_message.custom_minimum_size = Vector2(360, 32)
	preview_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_canvas.add_child(preview_message)
	media_placeholder = _label("IMAGEN", TEXT)
	media_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	media_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	media_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	media_source.add_child(media_placeholder)
	camera_frame = PanelContainer.new()
	camera_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	camera_frame.gui_input.connect(_on_camera_frame_input)
	var camera_style := StyleBoxFlat.new()
	camera_style.bg_color = Color("#03050A")
	camera_style.border_color = Color(1, 1, 1, 0.16)
	camera_style.set_border_width_all(1)
	camera_style.set_corner_radius_all(0)
	camera_frame.add_theme_stylebox_override("panel", camera_style)
	preview_canvas.add_child(camera_frame)
	var camera_stack := Control.new()
	camera_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_frame.add_child(camera_stack)
	camera_texture = TextureRect.new()
	camera_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	camera_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	camera_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_stack.add_child(camera_texture)
	camera_placeholder = _label("LIFE CAM\nVista previa al activar la fuente", MUTED)
	camera_placeholder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	camera_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	camera_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_stack.add_child(camera_placeholder)
	var drag_help: Label = _label("⋱", ACCENT)
	camera_drag_help = drag_help
	drag_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	drag_help.position = Vector2(-24, -24)
	drag_help.custom_minimum_size = Vector2(20, 20)
	drag_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drag_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_stack.add_child(drag_help)
	_krc_build_camera_sidebar(self)


func _build_media_panel(parent: Container) -> void:
	var panel := _panel()
	panel.custom_minimum_size.x = 270
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	panel.add_child(column)
	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	var title := _section_title("MULTIMEDIA")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var add_button := _button("＋ Añadir", PANEL_2)
	add_button.pressed.connect(_open_media_picker)
	title_row.add_child(add_button)
	media_list = ItemList.new()
	media_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	media_list.custom_minimum_size.y = 110
	media_list.select_mode = ItemList.SELECT_MULTI
	media_list.item_selected.connect(_on_media_selected)
	media_list.item_activated.connect(_add_selected_media_to_canvas)
	column.add_child(media_list)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	var add_to_scene := _button("＋ Añadir a escena", PANEL_2)
	add_to_scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_to_scene.pressed.connect(_add_selected_media_to_canvas)
	actions.add_child(add_to_scene)
	var remove_button := _button("Quitar de biblioteca", PANEL_2)
	remove_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove_button.pressed.connect(_remove_selected_media)
	actions.add_child(remove_button)
	var import_hint := _label("Selecciona una imagen y añádela al lienzo. No se borran los archivos originales.", MUTED)
	import_hint.text = "Añade imágenes o clips como superposición. Los clips se repiten durante la grabación."
	import_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(import_hint)
	_populate_media_list()


func _populate_media_list() -> void:
	if media_list == null:
		return
	media_list.clear()
	for path in media_files:
		var index := media_list.add_item(path.get_file())
		media_list.set_item_tooltip(index, path)
		media_list.set_item_metadata(index, path)


func _open_media_picker() -> void:
	media_dialog.popup_centered(Vector2i(920, 620))


func _on_media_files_selected(paths: PackedStringArray) -> void:
	for path in paths:
		if not media_files.has(path):
			media_files.append(path)
	_populate_media_list()
	_save_settings()
	status_label.text = "Multimedia agregada a la biblioteca (%d archivos)." % media_files.size()


func _on_media_selected(index: int) -> void:
	if index < 0 or index >= media_files.size():
		return
	selected_media_path = media_files[index]
	media_list.select(index)
	if _is_image_path(selected_media_path):
		_load_media_image(selected_media_path)
	elif _is_video_path(selected_media_path):
		media_placeholder.text = "CLIP DE VIDEO\nPrevisualización durante la grabación"
		media_placeholder.visible = true
		status_label.text = "Clip seleccionado. Se añadirá al MP4; el monitor no reproduce clips en directo todavía."
	else:
		status_label.text = "Formato multimedia no compatible."


func _add_selected_media_to_canvas(_index: int = -1) -> void:
	if selected_media_path.is_empty() and media_list.get_selected_items().size() > 0:
		var selected := media_list.get_selected_items()[0]
		if selected >= 0 and selected < media_files.size():
			selected_media_path = media_files[selected]
	if selected_media_path.is_empty():
		status_label.text = "Selecciona una imagen o clip de la biblioteca primero."
		return
	if not _is_image_path(selected_media_path) and not _is_video_path(selected_media_path):
		status_label.text = "El formato seleccionado no se puede añadir a la escena."
		return
	var is_image := _is_image_path(selected_media_path)
	if is_image and not _load_media_image(selected_media_path):
		return
	if not is_image:
		media_image_texture = null
		media_source.texture = null
		media_placeholder.text = "CLIP DE VIDEO\nSe repite al grabar"
		media_placeholder.visible = true
	media_source.visible = true
	media_rect = {"x": 0.38, "y": 0.34, "w": 0.24, "h": 0.24}
	_layout_media_source()
	if active_scene_index >= 0 and active_scene_index < scenes.size():
		scenes[active_scene_index]["media_path"] = selected_media_path
		scenes[active_scene_index]["media_rect"] = media_rect.duplicate(true)
	_save_settings()
	status_label.text = "Fuente añadida. Arrástrala para ubicarla y usa la esquina para cambiar su tamaño."


func _load_media_image(path: String) -> bool:
	var image := Image.new()
	var error := image.load(path)
	if error != OK or image.is_empty():
		status_label.text = "No pude abrir esta imagen: " + path.get_file()
		return false
	var max_dimension := 2048
	var scale := minf(1.0, minf(float(max_dimension) / image.get_width(), float(max_dimension) / image.get_height()))
	if scale < 1.0:
		image.resize(maxi(1, roundi(image.get_width() * scale)), maxi(1, roundi(image.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	media_image_texture = ImageTexture.create_from_image(image)
	media_source.texture = media_image_texture
	media_placeholder.visible = false
	_layout_media_source()
	return true


func _is_image_path(path: String) -> bool:
	return path.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp", "bmp"]


func _is_video_path(path: String) -> bool:
	return path.get_extension().to_lower() in VIDEO_EXTENSIONS


func _on_media_template_selected(index: int) -> void:
	match index:
		1:
			media_rect = {"x": 0.03, "y": 0.04, "w": 0.20, "h": 0.20}
		2:
			media_rect = {"x": 0.78, "y": 0.78, "w": 0.18, "h": 0.18}
		3:
			media_rect = {"x": 0.25, "y": 0.20, "w": 0.50, "h": 0.60}
		_:
			return
	media_source.visible = not selected_media_path.is_empty()
	_layout_media_source()
	if active_scene_index >= 0 and active_scene_index < scenes.size():
		scenes[active_scene_index]["media_rect"] = media_rect.duplicate(true)
	_save_settings()


func _remove_selected_media() -> void:
	var selected := media_list.get_selected_items()
	if selected.is_empty():
		return
	for cursor in range(selected.size() - 1, -1, -1):
		var removed_path := media_files[selected[cursor]]
		media_files.remove_at(selected[cursor])
		if removed_path == selected_media_path:
			selected_media_path = ""
			media_image_texture = null
			media_source.texture = null
			media_source.visible = false
	_populate_media_list()
	_save_settings()


func _build_properties_panel(parent: Container) -> void:
	var panel := _panel()
	panel.custom_minimum_size.x = 280
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 9)
	scroll.add_child(column)
	column.add_child(_section_title("DISPOSITIVOS"))
	column.add_child(_label("Cámara", TEXT))
	var camera_mode_picker := OptionButton.new()
	camera_mode_picker.name = "CameraModePicker"
	camera_mode_picker.add_item("Modo cámara · automático", 0)
	camera_mode_picker.add_item("Modo cámara · MJPEG", 1)
	camera_mode_picker.add_item("Modo cámara · YUY2", 2)
	camera_mode_picker.add_item("NV12 · Full HD 30fps (recomendado)", 3)
	camera_mode_picker.select({"default":0,"mjpeg":1,"yuyv422":2,"nv12":3}.get(camera_mode, 3))
	camera_mode_picker.item_selected.connect(_set_camera_mode.bind(camera_mode_picker))
	column.add_child(camera_mode_picker)
	var camera_devices_row := HBoxContainer.new()
	camera_devices_row.add_theme_constant_override("separation", 6)
	column.add_child(camera_devices_row)
	camera_picker = OptionButton.new()
	camera_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camera_picker.item_selected.connect(_on_camera_device_selected)
	camera_devices_row.add_child(camera_picker)
	device_refresh_button = _button("Detectar", PANEL_2)
	device_refresh_button.tooltip_text = "Volver a buscar las cámaras conectadas"
	device_refresh_button.pressed.connect(_refresh_devices)
	camera_devices_row.add_child(device_refresh_button)
	column.add_child(_label("Micrófono", TEXT))
	mic_picker = OptionButton.new()
	mic_picker.add_item(microphone_name)
	mic_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mic_picker.item_selected.connect(_on_mic_device_selected)
	column.add_child(mic_picker)
	refresh_devices_button = _button("Actualizar dispositivos", PANEL_2)
	refresh_devices_button.pressed.connect(_refresh_devices)
	column.add_child(refresh_devices_button)
	column.add_child(HSeparator.new())
	column.add_child(_section_title("COMPOSICIÓN"))
	column.add_child(_label("Plantilla de posición", TEXT))
	var template_picker := OptionButton.new()
	template_picker.add_item("Personalizada", 0)
	template_picker.add_item("Logo · arriba a la izquierda", 1)
	template_picker.add_item("Marca de agua · esquina", 2)
	template_picker.add_item("Tarjeta · centro", 3)
	template_picker.item_selected.connect(_on_media_template_selected)
	column.add_child(template_picker)
	var placement_hint := _label("Cámara superpuesta", TEXT)
	column.add_child(placement_hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	_add_preset_button(grid, "Arriba izq.", 0.03, 0.04)
	_add_preset_button(grid, "Arriba der.", 0.71, 0.04)
	_add_preset_button(grid, "Abajo izq.", 0.03, 0.78)
	_add_preset_button(grid, "Abajo der.", 0.71, 0.78)
	camera_scale_label = _label("Tamaño de cámara: %d%%" % roundi(float(camera_rect.get("w", 0.26)) * 100.0), TEXT)
	column.add_child(camera_scale_label)
	camera_scale_slider = HSlider.new()
	camera_scale_slider.min_value = 0.05
	camera_scale_slider.max_value = 1.0
	camera_scale_slider.step = 0.01
	camera_scale_slider.value = clampf(float(camera_rect.get("w", 0.26)), 0.05, 1.0)
	camera_scale_slider.value_changed.connect(_on_camera_scale_changed)
	column.add_child(camera_scale_slider)
	var note := _label("Arrastra el recuadro en la vista previa. Usa su esquina inferior derecha para cambiar el tamaño.", MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	column.add_child(HSeparator.new())
	column.add_child(_section_title("GRABACIÓN"))
	var quality := _label("MP4 · H.264 / AAC\nCodificación acelerada cuando QSV está disponible.", MUTED)
	quality.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(quality)
	var future := _label("Edición y transmisión quedan para una etapa futura, separadas de la captura para cuidar el rendimiento.", MUTED)
	future.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(future)
	column.add_child(HSeparator.new())
	column.add_child(_section_title("AUDIO"))
	var gain_row := HBoxContainer.new()
	column.add_child(gain_row)
	gain_row.add_child(_label("Micrófono", TEXT))
	mic_gain_label = _label("100%", ACCENT)
	mic_gain_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mic_gain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gain_row.add_child(mic_gain_label)
	mic_gain_slider = HSlider.new()
	mic_gain_slider.min_value = 0.0
	mic_gain_slider.max_value = 2.0
	mic_gain_slider.step = 0.05
	mic_gain_slider.value = microphone_gain
	mic_gain_label.text = "%d%%" % roundi(microphone_gain * 100.0)
	mic_gain_slider.value_changed.connect(_on_mic_gain_changed)
	column.add_child(mic_gain_slider)
	var gain_note := _label("Nivel de entrada de 0 a 200%. Desactiva la fuente Micrófono para silenciarla.", MUTED)
	gain_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(gain_note)
	column.add_child(HSeparator.new())
	column.add_child(_section_title("MÚSICA DE FONDO"))
	var music_folder_row := HBoxContainer.new()
	column.add_child(music_folder_row)
	var choose_music_folder := _button("Elegir carpeta…", PANEL_2)
	choose_music_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choose_music_folder.pressed.connect(_open_music_folder)
	music_folder_row.add_child(choose_music_folder)
	music_folder_label = _label("Sin carpeta", MUTED)
	music_folder_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_folder_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	music_folder_row.add_child(music_folder_label)
	music_list = ItemList.new()
	music_list.custom_minimum_size.y = 100
	music_list.item_selected.connect(_on_music_selected)
	music_list.item_activated.connect(_on_music_activated)
	column.add_child(music_list)
	var music_actions := HBoxContainer.new()
	column.add_child(music_actions)
	music_preview_button = _button("▶  Preescuchar", PANEL_2)
	music_preview_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_preview_button.pressed.connect(_toggle_music_preview)
	music_actions.add_child(music_preview_button)
	var stop_music := _button("■", PANEL_2)
	stop_music.pressed.connect(_stop_music_preview)
	music_actions.add_child(stop_music)
	var music_gain_row := HBoxContainer.new()
	column.add_child(music_gain_row)
	music_gain_row.add_child(_label("Volumen de fondo", TEXT))
	music_volume_slider = HSlider.new()
	music_volume_slider.min_value = 0.0
	music_volume_slider.max_value = 1.0
	music_volume_slider.step = 0.01
	music_volume_slider.value = music_gain
	music_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_volume_slider.value_changed.connect(_on_music_gain_changed)
	music_gain_row.add_child(music_volume_slider)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)


func _build_footer(page: VBoxContainer, include_start: bool = true, include_actions: bool = true) -> void:
	if include_actions:
		var controls := GridContainer.new()
		controls.columns = 2
		controls.add_theme_constant_override("h_separation", 8)
		controls.add_theme_constant_override("v_separation", 8)
		page.add_child(controls)
		if include_start:
			start_button = _make_record_button(controls, "●  Iniciar", Color("#2E7D4F"))
			start_button.pressed.connect(_on_start)
		stop_button = _make_record_button(controls, "■  Parar", Color("#8B2020"))
		pause_button = _make_record_button(controls, "Ⅱ  Pausar", Color("#1E5C8A"))
		save_button = _make_record_button(controls, "▣  Abrir archivo", Color("#14375E"))
		delete_button = _make_record_button(controls, "Eliminar", Color("#4A2424"))
		edit_button = _make_record_button(controls, "✂  Edición rápida", PANEL_2)
		stop_button.pressed.connect(_on_stop)
		pause_button.pressed.connect(_on_pause)
		save_button.pressed.connect(_on_save)
		delete_button.pressed.connect(_confirm_delete)
		edit_button.pressed.connect(_open_edit_dialog)
		edit_button.disabled = false
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	page.add_child(footer)
	status_label = _label("Listo. Selecciona una escena y revisa las fuentes antes de grabar.", TEXT)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(status_label)
	timer_label = _label("00:00:00", ACCENT)
	timer_label.add_theme_font_size_override("font_size", 18)
	footer.add_child(timer_label)


func _connect_recorder() -> void:
	recorder = RecorderClientScript.new()
	add_child(recorder)
	recorder.state_changed.connect(_on_state_changed)
	recorder.progress_changed.connect(_on_progress)
	recorder.recording_finished.connect(_on_recording_finished)
	recorder.error_occurred.connect(_on_error)
	recorder.notice.connect(_on_notice)
	recorder.devices_found.connect(_on_devices_found)
	recorder.edit_finished.connect(_on_edit_finished)
	recorder.social_copy_finished.connect(_on_social_copy_finished)
	recorder.timeline_preview_ready.connect(_on_timeline_preview_ready)
	recorder.timeline_proxy_ready.connect(_on_timeline_proxy_ready)
	recorder.late_progress.connect(_on_late_progress)
	recorder.timeline_media_info.connect(_on_timeline_media_info)
	recorder.publish_progress.connect(_on_publish_progress)
	recorder.publish_finished.connect(_on_publish_finished)
	recorder.timeline_render_progress.connect(_on_timeline_render_progress)
	recorder.timeline_render_finished.connect(_on_timeline_render_finished)
	_setup_obs_bridge()


func _setup_obs_bridge() -> void:
	obs_bridge = ObsBridgeScript.new()
	obs_bridge.name = "ObsBridge"
	add_child(obs_bridge)
	obs_bridge.bridge_connected.connect(_on_obs_connected)
	obs_bridge.bridge_disconnected.connect(_on_obs_disconnected)
	obs_bridge.bridge_error.connect(_on_obs_error)
	obs_bridge.bridge_notice.connect(_on_obs_notice)
	obs_bridge.scenes_updated.connect(_on_obs_scenes)
	obs_bridge.stream_state_changed.connect(_on_obs_stream_state)
	obs_bridge.record_state_changed.connect(_on_obs_record_state)


func _open_live_cam() -> void:
	if current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		status_label.text = "Detén la grabación antes de cambiar a Live Cam."
		return
	if recorder != null:
		recorder.stop_camera_preview()
	var error := get_tree().change_scene_to_file("res://scenes/LifeCam.tscn")
	if error != OK:
		status_label.text = "No se pudo abrir Live Cam (error %d)." % error


func _build_theme() -> void:
	# --- Skin KRC: azul noche futurista (inspirada en CapCut, más oscura) ---
	var base := Color("#05070C")
	var surface := Color("#0A1220")
	var surface_2 := Color("#101C2E")
	var border := Color("#16233A")
	var border_strong := Color("#22385A")
	var accent := Color("#4A7BA6")
	var accent_soft := Color("#7CC4FF")
	var text_color := Color("#DCE9F7")
	var muted := Color("#7E93AB")
	var danger := Color("#E05A5A")

	krc_theme = Theme.new()
	krc_theme.default_font_size = 13
	krc_theme.set_color("font_color", "Label", text_color)
	krc_theme.set_color("font_color", "RichTextLabel", text_color)

	# Botón base
	var button := StyleBoxFlat.new()
	button.bg_color = Color("#0E1727")
	button.border_color = Color("#1B2B42")
	button.set_border_width_all(1)
	button.set_corner_radius_all(4)
	button.content_margin_left = 11
	button.content_margin_right = 11
	button.content_margin_top = 6
	button.content_margin_bottom = 6
	krc_theme.set_stylebox("normal", "Button", button)

	var button_hover := button.duplicate() as StyleBoxFlat
	button_hover.bg_color = Color("#152943")
	button_hover.border_color = accent
	button_hover.shadow_color = Color(0.18, 0.61, 1.0, 0.28)
	button_hover.shadow_size = 6
	krc_theme.set_stylebox("hover", "Button", button_hover)

	var button_pressed := button.duplicate() as StyleBoxFlat
	button_pressed.bg_color = Color("#0A1626")
	button_pressed.border_color = accent_soft
	krc_theme.set_stylebox("pressed", "Button", button_pressed)

	var button_disabled := button.duplicate() as StyleBoxFlat
	button_disabled.bg_color = Color("#080D16")
	button_disabled.border_color = Color("#131F31")
	krc_theme.set_stylebox("disabled", "Button", button_disabled)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = accent_soft
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(4)
	krc_theme.set_stylebox("focus", "Button", focus)
	krc_theme.set_color("font_color", "Button", text_color)
	krc_theme.set_color("font_hover_color", "Button", Color("#FFFFFF"))
	krc_theme.set_color("font_pressed_color", "Button", accent_soft)
	krc_theme.set_color("font_disabled_color", "Button", Color(0.49, 0.58, 0.67, 0.45))

	# Campos de texto
	for cls in ["LineEdit", "TextEdit", "SpinBox"]:
		var field := StyleBoxFlat.new()
		field.bg_color = Color("#070D18")
		field.border_color = border
		field.set_border_width_all(1)
		field.set_corner_radius_all(3)
		field.content_margin_left = 8
		field.content_margin_right = 8
		field.content_margin_top = 4
		field.content_margin_bottom = 4
		krc_theme.set_stylebox("normal", cls, field)
		var field_focus := field.duplicate() as StyleBoxFlat
		field_focus.border_color = accent
		field_focus.shadow_color = Color(0.18, 0.61, 1.0, 0.22)
		field_focus.shadow_size = 4
		krc_theme.set_stylebox("focus", cls, field_focus)
		krc_theme.set_color("font_color", cls, text_color)
		krc_theme.set_color("font_placeholder_color", cls, Color(0.49, 0.58, 0.67, 0.6))
		krc_theme.set_color("caret_color", cls, accent)
		krc_theme.set_color("selection_color", cls, Color(0.18, 0.61, 1.0, 0.35))

	# Paneles
	var panel := StyleBoxFlat.new()
	panel.bg_color = surface
	panel.border_color = border
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(5)
	krc_theme.set_stylebox("panel", "Panel", panel)
	krc_theme.set_stylebox("panel", "PanelContainer", panel)
	krc_theme.set_stylebox("panel", "PopupPanel", panel)
	krc_theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())

	# Menús contextuales
	var menu := StyleBoxFlat.new()
	menu.bg_color = Color("#080F1B")
	menu.border_color = border_strong
	menu.set_border_width_all(1)
	menu.set_corner_radius_all(5)
	menu.content_margin_left = 4
	menu.content_margin_right = 4
	menu.content_margin_top = 5
	menu.content_margin_bottom = 5
	menu.shadow_color = Color(0, 0, 0, 0.55)
	menu.shadow_size = 10
	krc_theme.set_stylebox("panel", "PopupMenu", menu)
	var menu_hover := StyleBoxFlat.new()
	menu_hover.bg_color = Color("#14304F")
	menu_hover.set_corner_radius_all(3)
	krc_theme.set_stylebox("hover", "PopupMenu", menu_hover)
	krc_theme.set_color("font_color", "PopupMenu", text_color)
	krc_theme.set_color("font_hover_color", "PopupMenu", Color("#FFFFFF"))
	krc_theme.set_color("font_accelerator_color", "PopupMenu", muted)
	krc_theme.set_color("font_disabled_color", "PopupMenu", Color(0.49, 0.58, 0.67, 0.4))
	krc_theme.set_color("font_separator_color", "PopupMenu", muted)
	krc_theme.set_constant("v_separation", "PopupMenu", 6)
	var separator := StyleBoxLine.new()
	separator.color = border
	separator.thickness = 1
	krc_theme.set_stylebox("separator", "PopupMenu", separator)

	# Barras de desplazamiento finas y azules
	for bar in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color("#070B14")
		track.set_corner_radius_all(2)
		track.content_margin_left = 2
		track.content_margin_right = 2
		krc_theme.set_stylebox("scroll", bar, track)
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = Color("#1E3550")
		grabber.set_corner_radius_all(3)
		krc_theme.set_stylebox("grabber", bar, grabber)
		var grabber_hover := grabber.duplicate() as StyleBoxFlat
		grabber_hover.bg_color = Color("#4A7BA6")
		krc_theme.set_stylebox("grabber_highlight", bar, grabber_hover)
		krc_theme.set_stylebox("grabber_pressed", bar, grabber_hover)
		krc_theme.set_constant("minimum_grab_thickness", bar, 18)

	# Casillas y deslizadores
	krc_theme.set_color("font_color", "CheckBox", text_color)
	krc_theme.set_color("font_hover_color", "CheckBox", Color("#FFFFFF"))
	krc_theme.set_color("font_pressed_color", "CheckBox", accent_soft)
	krc_theme.set_color("font_color", "CheckButton", text_color)
	krc_theme.set_color("font_hover_color", "CheckButton", Color("#FFFFFF"))
	krc_theme.set_color("font_pressed_color", "CheckButton", accent_soft)
	krc_theme.set_color("font_color", "OptionButton", text_color)
	krc_theme.set_color("font_hover_color", "OptionButton", Color("#FFFFFF"))
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color("#0B1626")
	slider.set_corner_radius_all(3)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	krc_theme.set_stylebox("slider", "HSlider", slider)
	var slider_grabber := StyleBoxFlat.new()
	slider_grabber.bg_color = accent
	slider_grabber.set_corner_radius_all(4)
	krc_theme.set_stylebox("grabber_area", "HSlider", slider_grabber)
	krc_theme.set_stylebox("grabber_area_highlight", "HSlider", slider_grabber)
	krc_theme.set_icon("grabber", "HSlider", _krc_slider_knob_texture(accent))

	# Listas
	krc_theme.set_color("font_color", "ItemList", text_color)
	krc_theme.set_color("font_selected_color", "ItemList", Color("#FFFFFF"))
	krc_theme.set_stylebox("selected", "ItemList", menu_hover)
	krc_theme.set_stylebox("selected_focus", "ItemList", menu_hover)
	krc_theme.set_stylebox("panel", "ItemList", panel)
	krc_theme.set_color("font_color", "Tree", text_color)
	krc_theme.set_color("font_selected_color", "Tree", Color("#FFFFFF"))
	krc_theme.set_stylebox("panel", "Tree", panel)
	krc_theme.set_stylebox("selected", "Tree", menu_hover)
	krc_theme.set_stylebox("selected_focus", "Tree", menu_hover)

	# Ventanas y tooltips
	var window := StyleBoxFlat.new()
	window.bg_color = surface
	window.border_color = border_strong
	window.set_border_width_all(1)
	window.set_corner_radius_all(6)
	krc_theme.set_stylebox("panel", "Window", window)
	var tooltip := StyleBoxFlat.new()
	tooltip.bg_color = Color("#0A1626")
	tooltip.border_color = accent
	tooltip.set_border_width_all(1)
	tooltip.set_corner_radius_all(3)
	tooltip.content_margin_left = 8
	tooltip.content_margin_right = 8
	tooltip.content_margin_top = 4
	tooltip.content_margin_bottom = 4
	krc_theme.set_stylebox("panel", "TooltipPanel", tooltip)
	krc_theme.set_color("font_color", "TooltipLabel", text_color)
	krc_theme.set_color("font_color", "ProgressBar", text_color)
	krc_theme.set_color("font_color", "TabBar", text_color)
	krc_theme.set_color("font_selected_color", "TabBar", accent_soft)
	krc_theme.set_color("font_unselected_color", "TabBar", muted)
	# Color de acento reutilizable por la UI
	krc_theme.set_color("accent", "KRC", accent)
	krc_theme.set_color("danger", "KRC", danger)
	krc_theme.set_color("surface", "KRC", surface_2)
	krc_theme.set_color("base", "KRC", base)
	krc_theme.set_color("muted", "KRC", muted)


func _krc_slider_knob_texture(color: Color) -> Texture2D:
	var image := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var center := Vector2(7, 7)
	for y in range(14):
		for x in range(14):
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if distance <= 6.2:
				var alpha := clampf(7.0 - distance, 0.0, 1.0)
				image.set_pixel(x, y, Color(color.r, color.g, color.b, alpha))
	return ImageTexture.create_from_image(image)


func _panel() -> PanelContainer:
	var result := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color("#16233A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	result.add_theme_stylebox_override("panel", style)
	return result


func _label(value: String, color: Color) -> Label:
	var result := Label.new()
	result.text = value
	result.add_theme_color_override("font_color", color)
	return result


func _section_title(value: String) -> Label:
	var result := _label(value, ACCENT)
	result.add_theme_font_size_override("font_size", 13)
	return result


func _button(caption: String, fill: Color) -> Button:
	var result := Button.new()
	result.text = caption
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color("#1B2B42")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	result.add_theme_stylebox_override("normal", style)
	result.add_theme_color_override("font_color", TEXT)
	return result


func _source_checkbox(caption: String) -> CheckBox:
	var result := CheckBox.new()
	result.text = caption
	result.add_theme_color_override("font_color", TEXT)
	return result


func _make_record_button(parent: Container, caption: String, fill: Color) -> Button:
	var result := _button(caption, fill)
	result.custom_minimum_size = Vector2(150, 46)
	result.add_theme_font_size_override("font_size", 14)
	parent.add_child(result)
	return result


func _add_preset_button(parent: GridContainer, caption: String, x: float, y: float) -> void:
	var preset := _button(caption, PANEL_2)
	preset.custom_minimum_size.x = 94
	preset.pressed.connect(_set_camera_position.bind(x, y))
	parent.add_child(preset)


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		_create_default_scenes()
		_create_default_profiles()
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		_create_default_scenes()
		_create_default_profiles()
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		_create_default_scenes()
		_create_default_profiles()
		return
	current_output = str(parsed.get("output_dir", default_output_dir))
	share_webhook_url = str(parsed.get("publish_webhook_url", ""))
	camera_name = str(parsed.get("camera_name", CAMERA_NAME))
	microphone_name = str(parsed.get("microphone_name", MIC_NAME))
	camera_mode = str(parsed.get("camera_mode", "nv12"))
	if camera_mode not in ["default", "mjpeg", "yuyv422", "nv12"]:
		camera_mode = "nv12"
	if int(parsed.get("profile_version", 0)) < 1:
		video_width = 1920
		video_height = 1080
		video_fps = 30
		active_profile_name = "1080p · 30 FPS"
	else:
		video_width = int(parsed.get("width", 1920))
		video_height = int(parsed.get("height", 1080))
		video_fps = int(parsed.get("fps", 30))
		active_profile_name = str(parsed.get("active_profile", "1080p · 30 FPS"))
	var stored_profiles: Variant = parsed.get("profiles", [])
	if stored_profiles is Array:
		for profile in stored_profiles:
			if profile is Dictionary and not str(profile.get("name", "")).is_empty():
				profiles.append(profile.duplicate(true))
	if profiles.is_empty():
		_create_default_profiles()
	else:
		for default_profile in [
			{"name": "Vertical 720p · 30 FPS", "width": 720, "height": 1280, "fps": 30},
			{"name": "Vertical 1080p · 30 FPS", "width": 1080, "height": 1920, "fps": 30},
		]:
			var profile_exists := false
			for existing_profile in profiles:
				if str(existing_profile.get("name", "")) == str(default_profile.name):
					profile_exists = true
					break
			if not profile_exists:
				profiles.append(default_profile)
	var active_profile_found := false
	for profile in profiles:
		if str(profile.get("name", "")) == active_profile_name:
			video_width = int(profile.get("width", video_width))
			video_height = int(profile.get("height", video_height))
			video_fps = int(profile.get("fps", video_fps))
			active_profile_found = true
			break
	if not active_profile_found and not profiles.is_empty():
		var fallback_profile: Dictionary = profiles[0]
		active_profile_name = str(fallback_profile.get("name", "1080p · 30 FPS"))
		video_width = int(fallback_profile.get("width", 1920))
		video_height = int(fallback_profile.get("height", 1080))
		video_fps = int(fallback_profile.get("fps", 30))
	microphone_gain = clampf(float(parsed.get("microphone_gain", 1.0)), 0.0, 2.0)
	music_folder = str(parsed.get("music_folder", ""))
	selected_music = str(parsed.get("selected_music", ""))
	music_gain = clampf(float(parsed.get("music_gain", 0.22)), 0.0, 1.0)
	var stored_media: Variant = parsed.get("media_files", [])
	if stored_media is Array:
		for item in stored_media:
			var media_path := str(item)
			if not media_path.is_empty() and not media_files.has(media_path):
				media_files.append(media_path)
	selected_media_path = str(parsed.get("selected_media", ""))
	library_width = clampf(float(parsed.get("library_width", 390.0)), 260.0, 760.0)
	timeline_zoom = clampf(float(parsed.get("timeline_zoom", 1.0)), TIMELINE_MIN_ZOOM, TIMELINE_MAX_ZOOM)
	timeline_px_per_second = TIMELINE_BASE_PX_PER_SECOND * timeline_zoom
	obs_host = str(parsed.get("obs_host", "127.0.0.1"))
	obs_port = int(parsed.get("obs_port", 4455))
	obs_password = str(parsed.get("obs_password", ""))
	facebook_page_id = str(parsed.get("facebook_page_id", ""))
	var saved_rect: Variant = parsed.get("camera_rect", {})
	if saved_rect is Dictionary and not saved_rect.is_empty():
		camera_rect = saved_rect.duplicate(true)
	var saved_media_rect: Variant = parsed.get("media_rect", {})
	if saved_media_rect is Dictionary and not saved_media_rect.is_empty():
		media_rect = saved_media_rect.duplicate(true)
	var stored_scenes: Variant = parsed.get("scenes", [])
	if stored_scenes is Array:
		for scene in stored_scenes:
			if scene is Dictionary and (bool(scene.get("screen", false)) or bool(scene.get("camera", false))):
				var stored_scene: Dictionary = scene.duplicate(true)
				if not (stored_scene.get("camera_rect") is Dictionary):
					stored_scene["camera_rect"] = camera_rect.duplicate(true)
				if not stored_scene.has("media_path"):
					stored_scene["media_path"] = ""
				scenes.append(stored_scene)
	if scenes.is_empty():
		_create_default_scenes()
	var active_name := "Cámara"
	for i in range(scenes.size()):
		if str(scenes[i].get("name", "")) == active_name:
			active_scene_index = i
			break
func _create_default_scenes() -> void:
	scenes = [
		{"name": "Pantalla", "screen": true, "camera": false, "microphone": true, "camera_rect": camera_rect.duplicate(true), "media_path": ""},
		{"name": "Cámara", "screen": false, "camera": true, "microphone": true, "camera_rect": camera_rect.duplicate(true), "media_path": ""},
		{"name": "Pantalla + cámara", "screen": true, "camera": true, "microphone": true, "camera_rect": camera_rect.duplicate(true), "media_path": ""},
	]
	active_scene_index = 1


func _create_default_profiles() -> void:
	profiles = [
		{"name": "720p · 30 FPS", "width": 1280, "height": 720, "fps": 30},
		{"name": "1080p · 30 FPS", "width": 1920, "height": 1080, "fps": 30},
		{"name": "1080p · 60 FPS", "width": 1920, "height": 1080, "fps": 60},
		{"name": "Vertical 720p · 30 FPS", "width": 720, "height": 1280, "fps": 30},
		{"name": "Vertical 1080p · 30 FPS", "width": 1080, "height": 1920, "fps": 30},
	]
	if active_profile_name.is_empty():
		active_profile_name = "1080p · 30 FPS"


func _save_settings() -> void:
	if scenes.is_empty():
		return
	var payload := {
		"profile_version": 1,
		"active_profile": active_profile_name,
		"profiles": profiles,
		"active_scene": str(scenes[active_scene_index].get("name", "Pantalla")),
		"scenes": scenes,
		"output_dir": current_output,
		"publish_webhook_url": share_webhook_url,
		"camera_name": camera_name,
		"camera_mode": camera_mode,
		"camera_width": 1920,
		"camera_height": 1080,
		"preview_width": 1280,
		"preview_height": 720,
		"preview_fps": 30,
		"camera_fps": 30,
		"microphone_name": microphone_name,
		"width": video_width,
		"height": video_height,
		"fps": video_fps,
		"record_compressed": _compressed_mode,
		"microphone_gain": microphone_gain,
		"music_folder": music_folder,
		"selected_music": selected_music,
		"music_gain": music_gain,
		"camera_rect": camera_rect,
		"media_rect": media_rect,
		"selected_media": selected_media_path,
		"media_files": media_files,
		"library_width": library_width,
		"timeline_zoom": timeline_zoom,
		"obs_host": obs_host,
		"obs_port": obs_port,
		"obs_password": obs_password,
		"facebook_page_id": facebook_page_id,
	}
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))
		file.close()


func _populate_scenes() -> void:
	if scene_list == null:
		return
	scene_guard = true
	scene_list.clear()
	for scene in scenes:
		scene_list.add_item(str(scene.get("name", "Escena")))
	if not scenes.is_empty():
		active_scene_index = clampi(active_scene_index, 0, scenes.size() - 1)
		scene_list.select(active_scene_index)
	scene_guard = false


func _apply_active_scene() -> void:
	if scenes.is_empty():
		_create_default_scenes()
		_populate_scenes()
	var scene: Dictionary = scenes[active_scene_index]
	selected_media_path = str(scene.get("media_path", selected_media_path))
	media_image_texture = null
	media_source.texture = null
	if not selected_media_path.is_empty():
		if _is_image_path(selected_media_path):
			_load_media_image(selected_media_path)
		elif _is_video_path(selected_media_path):
			media_placeholder.text = "CLIP DE VIDEO\nPrevisualización no disponible"
			media_placeholder.visible = true
	var saved_rect: Variant = scene.get("camera_rect", camera_rect)
	if saved_rect is Dictionary:
		camera_rect = saved_rect.duplicate(true)
	var saved_media: Variant = scene.get("media_rect", media_rect)
	if saved_media is Dictionary:
		media_rect = saved_media.duplicate(true)
	scene_guard = true
	screen_source.button_pressed = bool(scene.get("screen", true))
	camera_source.button_pressed = bool(scene.get("camera", false))
	mic_source.button_pressed = bool(scene.get("microphone", false))
	scene_guard = false
	_layout_camera_frame()
	_update_preview_visibility()
	_sync_camera_preview()
	_save_settings()
	_update_controls()


func _on_scene_selected(index: int) -> void:
	if scene_guard or index < 0 or index >= scenes.size():
		return
	active_scene_index = index
	selected_media_path = str(scenes[index].get("media_path", ""))
	media_image_texture = null
	media_source.texture = null
	if not selected_media_path.is_empty():
		if _is_image_path(selected_media_path):
			_load_media_image(selected_media_path)
		elif _is_video_path(selected_media_path):
			media_placeholder.text = "CLIP DE VIDEO\nPrevisualización no disponible"
			media_placeholder.visible = true
	_apply_active_scene()


func _add_scene() -> void:
	var number := scenes.size() + 1
	var candidate := "Escena %d" % number
	while _scene_name_exists(candidate):
		number += 1
		candidate = "Escena %d" % number
	scenes.append({"name": candidate, "screen": true, "camera": false, "microphone": false, "camera_rect": camera_rect.duplicate(true), "media_path": "", "media_rect": media_rect.duplicate(true)})
	active_scene_index = scenes.size() - 1
	_populate_scenes()
	_apply_active_scene()


func _duplicate_scene() -> void:
	var clone: Dictionary = scenes[active_scene_index].duplicate(true)
	clone["name"] = str(clone.get("name", "Escena")) + " copia"
	var base := str(clone["name"])
	var suffix := 2
	while _scene_name_exists(str(clone["name"])):
		clone["name"] = "%s %d" % [base, suffix]
		suffix += 1
	scenes.append(clone)
	active_scene_index = scenes.size() - 1
	_populate_scenes()
	_apply_active_scene()


func _delete_scene() -> void:
	if scenes.size() <= 1:
		status_label.text = "Deja al menos una escena guardada."
		return
	scenes.remove_at(active_scene_index)
	active_scene_index = clampi(active_scene_index, 0, scenes.size() - 1)
	_populate_scenes()
	_apply_active_scene()


func _scene_name_exists(candidate: String) -> bool:
	for scene in scenes:
		if str(scene.get("name", "")) == candidate:
			return true
	return false


func _on_source_toggled(enabled: bool, source_name: String) -> void:
	if scene_guard or scenes.is_empty():
		return
	var scene: Dictionary = scenes[active_scene_index]
	match source_name:
		"screen":
			scene["screen"] = enabled
		"camera":
			scene["camera"] = enabled
		"microphone":
			scene["microphone"] = enabled
	if not bool(scene.get("screen", false)) and not bool(scene.get("camera", false)):
		scene_guard = true
		if source_name == "screen":
			screen_source.button_pressed = true
			scene["screen"] = true
		else:
			camera_source.button_pressed = true
			scene["camera"] = true
		scene_guard = false
		status_label.text = "Activa Pantalla o Cámara; una escena necesita una fuente de video."
	scenes[active_scene_index] = scene
	scene["media_path"] = selected_media_path
	_layout_camera_frame()
	_update_preview_visibility()
	_sync_camera_preview()
	_save_settings()
	_update_controls()


func _update_preview_visibility() -> void:
	if screen_texture == null or preview_message == null:
		return
	screen_texture.visible = screen_source.button_pressed
	camera_frame.visible = camera_source.button_pressed
	media_source.visible = media_image_texture != null or _is_video_path(selected_media_path)
	preview_message.visible = not screen_source.button_pressed and not camera_source.button_pressed
	if camera_drag_help != null:
		camera_drag_help.visible = screen_source.button_pressed and camera_source.button_pressed
	if not camera_source.button_pressed:
		camera_texture.texture = null
		last_camera_frame = PackedByteArray()
		camera_placeholder.text = "LIFE CAM DESACTIVADA"
	elif camera_texture.texture == null:
		last_camera_frame = PackedByteArray()
		camera_placeholder.text = "CÁMARA\nConectando vista previa…"
	_layout_camera_frame()


func _sync_camera_preview(force_restart: bool = false) -> void:
	if recorder == null or current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		return
	if camera_source != null and camera_source.button_pressed:
		if force_restart:
			recorder.stop_camera_preview()
			call_deferred("_launch_camera_preview")
			return
		var preview_path := ProjectSettings.globalize_path(CAMERA_PREVIEW_PATH)
		if FileAccess.file_exists(preview_path):
			DirAccess.remove_absolute(preview_path)
		camera_placeholder.visible = true
		camera_placeholder.text = "LIFE CAM · VIDA\nAbriendo " + camera_name
		var camera_settings := _camera_preview_settings()
		camera_settings["camera_mode"] = camera_mode
		camera_settings["camera_width"] = 1920
		camera_settings["camera_height"] = 1080
		recorder.start_camera_preview(camera_settings)
	else:
		recorder.stop_camera_preview()


func _launch_camera_preview() -> void:
	if recorder == null or camera_source == null or not camera_source.button_pressed:
		return
	var preview_path := ProjectSettings.globalize_path(CAMERA_PREVIEW_PATH)
	if FileAccess.file_exists(preview_path):
		DirAccess.remove_absolute(preview_path)
	camera_placeholder.visible = true
	camera_placeholder.text = "LIFE CAM · VIDA\nAbriendo " + camera_name
	var camera_settings := _camera_preview_settings()
	camera_settings["camera_mode"] = camera_mode
	camera_settings["camera_width"] = 1920
	camera_settings["camera_height"] = 1080
	recorder.start_camera_preview(camera_settings)


func _camera_preview_settings() -> Dictionary:
	return {
		"camera_enabled": true,
		"camera_name": camera_name,
		"ffmpeg_path": FFMPEG_PATH,
		"preview_path": ProjectSettings.globalize_path(CAMERA_PREVIEW_PATH),
		"camera_mode": camera_mode,
		"camera_width": 1920,
		"camera_height": 1080,
	}


func _update_screen_preview() -> void:
	if not screen_source.button_pressed:
		return
	var image: Image = DisplayServer.screen_get_image()
	if image == null or image.is_empty():
		return
	var scale_factor := minf(1.0, minf(960.0 / image.get_width(), 540.0 / image.get_height()))
	if scale_factor < 1.0:
		image.resize(maxi(1, roundi(image.get_width() * scale_factor)), maxi(1, roundi(image.get_height() * scale_factor)), Image.INTERPOLATE_BILINEAR)
	if screen_image_texture == null or screen_image_texture.get_width() != image.get_width() or screen_image_texture.get_height() != image.get_height():
		screen_image_texture = ImageTexture.create_from_image(image)
	else:
		screen_image_texture.update(image)
	screen_texture.texture = screen_image_texture
	preview_message.text = "VISTA PREVIA DE PANTALLA"
	preview_message.visible = false


func _update_camera_preview() -> void:
	if not camera_source.button_pressed:
		return
	var path := ProjectSettings.globalize_path(CAMERA_PREVIEW_PATH)
	if not FileAccess.file_exists(path):
		return
	var frame_bytes := FileAccess.get_file_as_bytes(path)
	if frame_bytes.is_empty() or frame_bytes == last_camera_frame:
		return
	var image := Image.new()
	if image.load_jpg_from_buffer(frame_bytes) != OK or image.is_empty():
		return
	last_camera_frame = frame_bytes
	if camera_image_texture == null or camera_image_texture.get_width() != image.get_width() or camera_image_texture.get_height() != image.get_height():
		camera_image_texture = ImageTexture.create_from_image(image)
	else:
		camera_image_texture.update(image)
	camera_texture.texture = camera_image_texture
	camera_placeholder.visible = false


func _layout_camera_frame() -> void:
	if camera_frame == null or preview_canvas == null or preview_canvas.size.x <= 0 or preview_canvas.size.y <= 0:
		return
	if screen_source != null and not screen_source.button_pressed:
		camera_frame.position = Vector2.ZERO
		camera_frame.size = preview_canvas.size
		return
	var width := preview_canvas.size.x * float(camera_rect.get("w", 0.26))
	var height := width * 9.0 / 16.0
	width = minf(width, preview_canvas.size.x)
	height = minf(height, preview_canvas.size.y)
	camera_frame.size = Vector2(width, height)
	camera_frame.position = Vector2(
		clampf(float(camera_rect.get("x", 0.72)), 0.0, 1.0 - width / preview_canvas.size.x) * preview_canvas.size.x,
		clampf(float(camera_rect.get("y", 0.04)), 0.0, 1.0 - height / preview_canvas.size.y) * preview_canvas.size.y
	)
	_layout_media_source()


func _layout_media_source() -> void:
	if media_source == null or preview_canvas == null or preview_canvas.size.x <= 0 or preview_canvas.size.y <= 0:
		return
	var width := clampf(float(media_rect.get("w", 0.24)), 0.05, 1.0) * preview_canvas.size.x
	var height := clampf(float(media_rect.get("h", 0.24)), 0.05, 1.0) * preview_canvas.size.y
	if resizing_media:
		media_source.size = Vector2(width, height)
	else:
		media_source.position = Vector2(
			clampf(float(media_rect.get("x", 0.38)), 0.0, 1.0 - width / preview_canvas.size.x) * preview_canvas.size.x,
			clampf(float(media_rect.get("y", 0.34)), 0.0, 1.0 - height / preview_canvas.size.y) * preview_canvas.size.y
		)
	media_source.size = Vector2(width, height)
	media_placeholder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_media_source_input(event: InputEvent) -> void:
	if not media_source.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			resizing_media = event.position.x >= media_source.size.x - 24 and event.position.y >= media_source.size.y - 24
			dragging_media = not resizing_media
			media_source.accept_event()
		else:
			dragging_media = false
			resizing_media = false
			_save_settings()
			media_source.accept_event()
	elif event is InputEventMouseMotion and (dragging_media or resizing_media):
		if resizing_media:
			media_rect["w"] = clampf((media_source.size.x + event.relative.x) / preview_canvas.size.x, 0.05, 1.0)
			media_rect["h"] = clampf((media_source.size.y + event.relative.y) / preview_canvas.size.y, 0.05, 1.0)
			media_source.size = Vector2(media_rect["w"] * preview_canvas.size.x, media_rect["h"] * preview_canvas.size.y)
		else:
			var next_pos: Vector2 = media_source.position + event.relative
			media_rect["x"] = clampf(next_pos.x / preview_canvas.size.x, 0.0, 1.0 - media_source.size.x / preview_canvas.size.x)
			media_rect["y"] = clampf(next_pos.y / preview_canvas.size.y, 0.0, 1.0 - media_source.size.y / preview_canvas.size.y)
			media_source.position = next_pos
		media_source.accept_event()


func _on_camera_frame_input(event: InputEvent) -> void:
	if not screen_source.button_pressed or not camera_source.button_pressed:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			resizing_camera = event.position.x >= camera_frame.size.x - 24 and event.position.y >= camera_frame.size.y - 24
			dragging_camera = not resizing_camera
			camera_frame.accept_event()
		else:
			dragging_camera = false
			resizing_camera = false
			_store_camera_rect()
			camera_frame.accept_event()
	elif event is InputEventMouseMotion and (dragging_camera or resizing_camera):
		if resizing_camera:
			var new_width := clampf(camera_frame.size.x + event.relative.x, maxf(24.0, preview_canvas.size.x * 0.05), preview_canvas.size.x)
			var new_height := new_width * 9.0 / 16.0
			if new_height > preview_canvas.size.y:
				new_height = preview_canvas.size.y
				new_width = new_height * 16.0 / 9.0
			camera_frame.size = Vector2(new_width, new_height)
		else:
			camera_frame.position += event.relative
			camera_frame.position.x = clampf(camera_frame.position.x, 0.0, preview_canvas.size.x - camera_frame.size.x)
			camera_frame.position.y = clampf(camera_frame.position.y, 0.0, preview_canvas.size.y - camera_frame.size.y)
		camera_frame.accept_event()


func _store_camera_rect() -> void:
	if preview_canvas.size.x <= 0 or preview_canvas.size.y <= 0:
		return
	camera_rect = {
		"x": camera_frame.position.x / preview_canvas.size.x,
		"y": camera_frame.position.y / preview_canvas.size.y,
		"w": camera_frame.size.x / preview_canvas.size.x,
		"h": camera_frame.size.y / preview_canvas.size.y,
	}
	if camera_scale_slider != null:
		camera_scale_slider.set_value_no_signal(clampf(float(camera_rect.w), 0.05, 1.0))
		camera_scale_label.text = "Tamaño de cámara: %d%%" % roundi(float(camera_rect.w) * 100.0)
	if active_scene_index >= 0 and active_scene_index < scenes.size():
		scenes[active_scene_index]["camera_rect"] = camera_rect.duplicate(true)
		scenes[active_scene_index]["media_rect"] = media_rect.duplicate(true)
	_save_settings()


func _set_camera_position(x: float, y: float) -> void:
	camera_rect["x"] = x
	camera_rect["y"] = y
	_layout_camera_frame()
	_store_camera_rect()


func _on_camera_scale_changed(value: float) -> void:
	if preview_canvas == null or preview_canvas.size.x <= 0:
		return
	camera_rect["w"] = clampf(value, 0.05, 1.0)
	camera_rect["h"] = float(camera_rect["w"]) * 9.0 / 16.0
	camera_scale_label.text = "Tamaño de cámara: %d%%" % roundi(float(camera_rect["w"]) * 100.0)
	_layout_camera_frame()
	_store_camera_rect()


func _on_profile_selected(index: int) -> void:
	if index < 0 or index >= profiles.size():
		return
	var profile: Dictionary = profiles[index]
	active_profile_name = str(profile.get("name", "1080p · 30 FPS"))
	video_width = int(profile.get("width", 1920))
	video_height = int(profile.get("height", 1080))
	video_fps = int(profile.get("fps", 30))
	_save_settings()


func _save_named_profile() -> void:
	var name := profile_name_edit.text.strip_edges()
	if name.is_empty():
		status_label.text = "Escribe un nombre para guardar este perfil."
		return
	for profile in profiles:
		if str(profile.get("name", "")).to_lower() == name.to_lower():
			status_label.text = "Ese perfil ya existe; usa otro nombre para conservarlo."
			return
	profiles.append({"name": name, "width": video_width, "height": video_height, "fps": video_fps})
	active_profile_name = name
	profile_name_edit.clear()
	_refresh_profile_picker()
	_save_settings()
	status_label.text = "Perfil guardado: " + name


func _refresh_profile_picker() -> void:
	if profile_picker == null:
		return
	if profiles.is_empty():
		_create_default_profiles()
	profile_picker.clear()
	for profile in profiles:
		profile_picker.add_item(str(profile.get("name", "Perfil")))
	profile_picker.select(_profile_index())


func _on_mic_gain_changed(value: float) -> void:
	microphone_gain = clampf(value, 0.0, 2.0)
	if mic_gain_label != null:
		mic_gain_label.text = "%d%%" % roundi(microphone_gain * 100.0)
	_save_settings()


func _open_music_folder() -> void:
	if not music_folder.is_empty():
		music_folder_dialog.current_dir = music_folder
	music_folder_dialog.popup_centered(Vector2i(900, 600))


func _on_music_folder_selected(path: String) -> void:
	music_folder = path
	selected_music = ""
	_stop_music_preview()
	_refresh_music_list()
	_save_settings()


func _refresh_music_list() -> void:
	if music_list == null:
		return
	music_files.clear()
	music_list.clear()
	music_folder_label.text = music_folder if not music_folder.is_empty() else "Sin carpeta"
	if music_folder.is_empty():
		return
	var directory := DirAccess.open(music_folder)
	if directory == null:
		music_folder_label.text = "No se pudo abrir la carpeta"
		return
	var names := directory.get_files()
	names.sort()
	for filename in names:
		if filename.get_extension().to_lower() not in MUSIC_EXTENSIONS:
			continue
		var path := music_folder.path_join(filename)
		music_files.append(path)
		var index := music_list.add_item(filename)
		music_list.set_item_metadata(index, path)
	if music_files.is_empty():
		music_folder_label.text = music_folder + " · no hay MP3/OGG/WAV"
	else:
		var selected_index := music_files.find(selected_music)
		if selected_index >= 0:
			music_list.select(selected_index)


func _on_music_selected(index: int) -> void:
	if index < 0 or index >= music_files.size():
		return
	selected_music = music_files[index]
	_save_settings()


func _on_music_activated(index: int) -> void:
	if index >= 0 and index < music_files.size():
		selected_music = music_files[index]
		_play_music_preview()


func _toggle_music_preview() -> void:
	if music_player.playing:
		music_player.stream_paused = not music_player.stream_paused
		music_preview_button.text = "▶  Reanudar" if music_player.stream_paused else "Ⅱ  Pausar"
	else:
		_play_music_preview()


func _play_music_preview() -> void:
	if selected_music.is_empty() or not FileAccess.file_exists(selected_music):
		status_label.text = "Elige una pista de la lista para preescucharla."
		return
	var stream: AudioStream
	match selected_music.get_extension().to_lower():
		"mp3": stream = AudioStreamMP3.load_from_file(selected_music)
		"ogg": stream = AudioStreamOggVorbis.load_from_file(selected_music)
		"wav": stream = AudioStreamWAV.load_from_file(selected_music)
		_: return
	if stream == null:
		status_label.text = "No pude cargar la pista seleccionada."
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	music_player.stream = stream
	music_player.volume_db = linear_to_db(maxf(0.001, music_gain))
	music_player.play()
	music_preview_button.text = "Ⅱ  Pausar"


func _stop_music_preview() -> void:
	if music_player != null:
		music_player.stop()
	if music_preview_button != null:
		music_preview_button.text = "▶  Preescuchar"


func _on_music_preview_finished() -> void:
	if music_preview_button != null:
		music_preview_button.text = "▶  Preescuchar"


func _on_music_gain_changed(value: float) -> void:
	music_gain = clampf(value, 0.0, 1.0)
	if music_player != null:
		music_player.volume_db = linear_to_db(maxf(0.001, music_gain))
	_save_settings()


func _on_camera_device_selected(index: int) -> void:
	if index < 0 or index >= camera_device_names.size() or camera_device_names[index].begins_with("Sin "):
		return
	if current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		status_label.text = "Detén la grabación antes de cambiar de cámara."
		var camera_index := camera_device_names.find(camera_name)
		camera_picker.select(maxi(0, camera_index))
		return
	camera_name = camera_device_names[index]
	_save_settings()
	if camera_source.button_pressed:
		var preview_path := ProjectSettings.globalize_path(CAMERA_PREVIEW_PATH)
		if FileAccess.file_exists(preview_path):
			DirAccess.remove_absolute(preview_path)
		last_camera_frame = PackedByteArray()
		camera_texture.texture = null
		camera_placeholder.text = "CÁMARA\nAbriendo " + camera_name
		_sync_camera_preview(true)


func _on_mic_device_selected(index: int) -> void:
	if index < 0:
		return
	microphone_name = mic_picker.get_item_text(index)
	_save_settings()


func _refresh_devices() -> void:
	status_label.text = "Buscando cámaras y micrófonos de Windows…"
	if device_refresh_button != null:
		device_refresh_button.disabled = true
	if not recorder.list_devices({"ffmpeg_path": FFMPEG_PATH}):
		if device_refresh_button != null:
			device_refresh_button.disabled = false
		status_label.text = "No pude iniciar la consulta de dispositivos."


func _on_devices_found(cameras: PackedStringArray, microphones: PackedStringArray) -> void:
	if device_refresh_button != null:
		device_refresh_button.disabled = false
	camera_device_names = cameras if not cameras.is_empty() else PackedStringArray(["Sin cámara detectada"])
	microphone_device_names = microphones if not microphones.is_empty() else PackedStringArray(["Sin micrófono detectado"])
	_fill_device_picker(camera_picker, camera_device_names, camera_name)
	_fill_device_picker(mic_picker, microphone_device_names, microphone_name)
	var stored_camera_mode := 0
	if camera_mode == "mjpeg":
		stored_camera_mode = 1
	elif camera_mode == "yuyv422":
		stored_camera_mode = 2
	var mode_picker: OptionButton = null
	if get_tree().current_scene != null:
		mode_picker = get_tree().current_scene.find_child("CameraModePicker", true, false) as OptionButton
	if mode_picker == null:
		mode_picker = find_child("CameraModePicker", true, false) as OptionButton
	if mode_picker != null:
		mode_picker.select(stored_camera_mode)
	if cameras.is_empty() and microphones.is_empty():
		status_label.text = "No se detectaron dispositivos. Comprueba permisos de cámara y FFmpeg."
	else:
		status_label.text = "Detectados: %d cámaras · %d micrófonos." % [cameras.size(), microphones.size()]
	if not cameras.is_empty() and camera_source.button_pressed and current_state == "idle":
		_sync_camera_preview(true)
	_save_settings()


func _fill_device_picker(picker: OptionButton, devices: PackedStringArray, selected_name: String) -> void:
	picker.clear()
	var selected := 0
	for index in range(devices.size()):
		picker.add_item(devices[index])
		if devices[index] == selected_name:
			selected = index
	picker.select(selected)
	picker.disabled = devices.is_empty() or devices[0].begins_with("Sin ")
	if not devices.is_empty() and not devices[0].begins_with("Sin "):
		if picker == camera_picker:
			camera_name = picker.get_item_text(selected)
		else:
			microphone_name = picker.get_item_text(selected)


func _profile_index() -> int:
	for index in range(profiles.size()):
		if str(profiles[index].get("name", "")) == active_profile_name:
			return index
	return 0


func _current_bitrate() -> String:
	if video_width >= 1920 and video_fps >= 60:
		return "20M"
	if video_width >= 1920:
		return "12M"
	return "7M"


func _toggle_compressed_mode(on: int = -1) -> void:
	if on < 0:
		_compressed_mode = not _compressed_mode
	else:
		_compressed_mode = (on == 1)
	if status_label != null:
		status_label.text = "Modo COMPRIMIDO al grabar (alta calidad HD, comprimido, sin 2º paso): " + ("ON" if _compressed_mode else "OFF")


func _on_start() -> void:
	if current_state in ["recording", "paused"]:
		_on_stop()
		return
	if current_state in ["starting", "pausing", "resuming", "stopping", "finalizing"]:
		return
	_stop_music_preview()
	current_output = output_edit.text.strip_edges()
	if current_output.is_empty():
		_on_error("Elige una carpeta para guardar el video.")
		return
	if not screen_source.button_pressed and not camera_source.button_pressed:
		_on_error("Activa Pantalla o Cámara para iniciar una grabación.")
		return
	var capture_mode := "screen_camera"
	if screen_source.button_pressed and not camera_source.button_pressed:
		capture_mode = "screen"
	elif camera_source.button_pressed and not screen_source.button_pressed:
		capture_mode = "camera"
	var settings := {
		"output_dir": current_output,
		"screen_enabled": screen_source.button_pressed,
		"camera_enabled": camera_source.button_pressed,
		"microphone_enabled": mic_source.button_pressed,
		"camera_name": camera_name,
		"camera_mode": camera_mode,
		"camera_width": 1920,
		"camera_height": 1080,
		"camera_fps": 30,
		"preview_width": 1280,
		"preview_height": 720,
		"preview_fps": 30,
		"microphone_name": microphone_name,
		"microphone_gain": microphone_gain,
		"music_file": selected_music if not selected_music.is_empty() and FileAccess.file_exists(selected_music) else "",
		"music_gain": music_gain,
		"capture_mode": capture_mode,
		"camera_rect": camera_rect,
		"media_file": selected_media_path if (media_image_texture != null or _is_video_path(selected_media_path)) and FileAccess.file_exists(selected_media_path) else "",
		"media_rect": media_rect,
		"preview_path": ProjectSettings.globalize_path(CAMERA_PREVIEW_PATH),
		"width": video_width,
		"height": video_height,
		"fps": video_fps,
		"encoder": "h264_qsv",
		"video_bitrate": _current_bitrate(),
	}
	_save_settings()
	current_state = "starting"
	recorder.stop_camera_preview()
	if recorder.start_recording(settings):
		status_label.text = "Preparando FFmpeg y las fuentes seleccionadas…"
		_update_controls()
	else:
		current_state = "error"
		_update_controls()


func _on_stop() -> void:
	recorder.stop_recording()
	current_state = "stopping"
	status_label.text = "Cerrando el archivo MP4…"
	_update_controls()


func _on_pause() -> void:
	recorder.pause_recording()
	current_state = "pausing" if current_state == "recording" else "resuming"
	status_label.text = "Cerrando el segmento para pausar o reanudar…"
	_update_controls()


func _on_save() -> void:
	recorder.open_recording()


func _confirm_delete() -> void:
	if current_state == "done":
		delete_dialog.popup_centered(Vector2i(520, 180))


func _on_confirm_delete() -> void:
	recorder.delete_recording()


func _open_folder_picker() -> void:
	folder_dialog.current_dir = current_output
	folder_dialog.popup_centered(Vector2i(900, 600))


func _on_folder_selected(path: String) -> void:
	current_output = path
	output_edit.text = path
	_save_settings()


func _on_state_changed(state: String, message: String) -> void:
	_krc_log("STATE:" + state, message, Color("#98C379"))
	current_state = state
	status_label.text = message
	if state == "recording":
		preview_message.text = "GRABANDO · VISTA EN VIVO"
	elif state == "paused":
		preview_message.text = "PAUSADO · Pulsa Reanudar para continuar"
	elif state == "done":
		preview_message.text = "VIDEO GUARDADO"
	elif state == "error":
		preview_message.text = "NO SE PUDO INICIAR LA CAPTURA"
	elif state == "idle":
		preview_message.text = "LISTO PARA GRABAR"
	if state == "done":
		_sync_camera_preview()
	if state == "idle" and camera_source.button_pressed:
		_sync_camera_preview()
	_update_controls()
	if state == "done" and close_after_save and not _closing:
		_closing = true
		close_after_save = false
		if recorder:
			recorder.shutdown()
		get_tree().quit()


func _on_progress(seconds: float) -> void:
	active_seconds = seconds
	var total := int(seconds)
	timer_label.text = "%02d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]


func _on_recording_finished(path: String, seconds: float) -> void:
	last_recording_path = path
	_invalidate_completed_video()
	timeline_main_path = path
	timeline_main_duration = seconds
	_add_media_to_library(path, "video")
	status_label.text = "MP4 listo en la biblioteca · arrástralo a cualquier pista para editarlo: " + path.get_file()
	_on_progress(seconds)
	_update_controls()


func _on_error(message: String) -> void:
	status_label.text = "Error: " + message
	_krc_log("ERROR", message, Color("#E06C75"))
	current_state = "error"
	if message.to_lower().contains("cámara") or message.to_lower().contains("camera"):
		camera_placeholder.text = message
		camera_placeholder.visible = true
	_update_controls()
	if error_dialog:
		error_dialog.dialog_text = message
		error_dialog.popup_centered(Vector2i(820, 360))


func _on_notice(message: String) -> void:
	if not message.is_empty():
		_krc_log("NOTA", message, Color("#7CC4FF"))
	if not message.is_empty() and current_state not in ["recording", "paused", "finalizing"]:
		status_label.text = message
		var lower_message := message.to_lower()
		if lower_message.contains("no llegan cuadros") or lower_message.contains("no entregó video") or lower_message.contains("no se pudo iniciar la vista previa"):
			camera_placeholder.text = message
			camera_placeholder.visible = true


func _set_camera_mode(index: int, picker: OptionButton) -> void:
	if current_state in ["starting", "recording", "pausing", "paused", "resuming", "stopping", "finalizing"]:
		status_label.text = "Detén la grabación antes de cambiar el modo de cámara."
		picker.select(0 if camera_mode == "default" else 1 if camera_mode == "mjpeg" else 2)
		return
	match index:
		0:
			camera_mode = "default"
		1:
			camera_mode = "mjpeg"
		2:
			camera_mode = "yuyv422"
	_save_settings()
	_sync_camera_preview(true)


func _update_controls() -> void:
	if start_button == null:
		return
	var is_recording := current_state == "recording"
	var is_paused := current_state == "paused"
	var busy := current_state in ["starting", "pausing", "resuming", "stopping", "finalizing"]
	var capture_busy := busy or is_recording or is_paused
	start_button.disabled = busy
	if is_paused:
		start_button.text = "En pausa"
	elif is_recording:
		start_button.text = "Grabando"
	else:
		start_button.text = "Grabar"
	start_button.tooltip_text = "Detener y guardar" if is_recording or is_paused else "Grabando…" if busy else "Iniciar grabación"
	_style_studio_record_button(is_recording or is_paused, busy)
	if stop_button != null:
		stop_button.disabled = not (is_recording or is_paused)
	if pause_button != null:
		pause_button.disabled = not (is_recording or is_paused)
		pause_button.text = "Reanudar" if is_paused else "Pausar"
		pause_button.tooltip_text = "Reanudar la grabación" if is_paused else "Pausar la grabación"
	if save_button != null:
		save_button.disabled = current_state != "done"
	if delete_button != null:
		delete_button.disabled = current_state != "done"
	if edit_button != null:
		edit_button.disabled = capture_busy
	output_edit.editable = not capture_busy
	profile_picker.disabled = capture_busy
	profile_name_edit.editable = not capture_busy
	save_profile_button.disabled = capture_busy
	camera_picker.disabled = capture_busy
	if device_refresh_button != null:
		device_refresh_button.disabled = capture_busy
	mic_picker.disabled = capture_busy
	refresh_devices_button.disabled = capture_busy
	scene_list.mouse_filter = Control.MOUSE_FILTER_IGNORE if capture_busy else Control.MOUSE_FILTER_STOP
	for scene_button in scene_management_buttons:
		scene_button.disabled = capture_busy
	screen_source.disabled = capture_busy
	camera_source.disabled = capture_busy
	mic_source.disabled = capture_busy
	mic_gain_slider.editable = not capture_busy
	camera_scale_slider.editable = not capture_busy and screen_source.button_pressed and camera_source.button_pressed
	if krc_rec_button != null:
		var rec_live := is_recording or is_paused
		krc_rec_button.disabled = busy
		krc_rec_button.text = "■" if rec_live else "●"
		krc_rec_button.tooltip_text = "Detener y guardar" if rec_live else "Grabar"
		krc_rec_button.add_theme_color_override("font_color", Color("#FFFFFF") if rec_live else Color("#05070C"))
		for state_name in ["normal", "hover", "pressed"]:
			var rec_style := krc_rec_button.get_theme_stylebox(state_name) as StyleBoxFlat
			if rec_style != null:
				rec_style.bg_color = Color("#D64545") if rec_live else KRC_WHITE
				rec_style.border_color = Color("#D64545") if rec_live else KRC_WHITE


func _style_studio_record_button(is_recording: bool, busy: bool) -> void:
	if start_button == null:
		return
	var bg := Color("#8E2020") if is_recording else Color("#0A111C")
	var border := Color("#E05A5A") if is_recording else Color("#1B2B42")
	var fg := Color("#FFE3E3") if is_recording else Color("#F06A6A")
	if busy:
		bg = Color("#0A111C")
		border = Color("#4A4A55")
	start_button.add_theme_color_override("font_color", fg)
	start_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var style := start_button.get_theme_stylebox(state_name) as StyleBoxFlat
		if style != null:
			style.bg_color = bg
			style.border_color = border


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	if _closing:
		return
	if current_state in ["recording", "paused", "pausing", "stopping", "finalizing"]:
		if current_state in ["pausing", "stopping", "finalizing"]:
			if status_label != null:
				status_label.text = "Espera a que termine de cerrar el video antes de salir."
			return
		if close_dialog != null:
			close_dialog.popup_centered()
	else:
		_closing = true
		_stop_music_preview()
		if recorder:
			recorder.stop_camera_preview()
			recorder.shutdown()
		get_tree().quit()


func _exit_tree() -> void:
	_stop_music_preview()
	if recorder:
		recorder.stop_camera_preview()
		recorder.shutdown()


func _on_confirm_close() -> void:
	close_after_save = true
	if current_state == "paused":
		recorder.stop_recording()
	else:
		_on_stop()
