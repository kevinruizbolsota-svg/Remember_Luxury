extends Control
class_name ImageStudio

signal closed

# ------------------------------------------------------------
# LifeMovie · ImageStudio ("PENCIL ART")
# Plantilla profesional de edición de imagen, estilo PicsArt pero
# serio / sin neón. Reutiliza krc_theme + recorder_service (PIL/FFmpeg).
# ------------------------------------------------------------

const RecorderClientScript = preload("res://scripts/RecorderClient.gd")

const CARBON := Color("#0B0B0E")
const PANEL := Color("#0A1220")
const PANEL_2 := Color("#101C2E")
const LINE := Color("#16233A")
const TEXT := Color("#DCE9F7")
const MUTED := Color("#7E93AB")
const ACCENT := Color("#4A7BA6")   # profesional, no neón
const ACCENT_SOFT := Color("#5C8FC2")

var recorder: Node

var source_path := ""
var _img: Image
var _preview: TextureRect
var _canvas_holder: PanelContainer
var _layer_list: VBoxContainer
var _status: Label
var _zoom_label: Label
var _zoom := 1.0
var _layers: Array[Dictionary] = []
var _history: Array[Image] = []
var _hist_index := -1
var _current_tool := "move"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	recorder = RecorderClientScript.new()
	recorder.name = "ImageStudioRecorder"
	add_child(recorder)
	recorder.late_progress.connect(_on_late_progress)
	_build_ui()
	visible = false


func open_image(path: String) -> void:
	source_path = path
	_img = Image.new()
	if not path.is_empty() and FileAccess.file_exists(path) and _is_image(path):
		_img.load(path)
	if _img.is_empty():
		_img = Image.create(512, 512, false, Image.FORMAT_RGBA8)
		_img.fill(Color(1, 1, 1, 0))
	_img.convert(Image.FORMAT_RGBA8)
	_layers = [_layer(_img, "Base", source_path)]
	_history = []
	_hist_index = -1
	_push_history()
	_refresh()
	_set_status("Abierta: " + (source_path.get_file() if not source_path.is_empty() else "lienzo vacío"))
	visible = true


func _open_pinsel_pro() -> void:
	const Launcher := preload("res://scripts/PinselArt.gd")
	if not Launcher.launch(source_path):
		_set_status("No se encontró PINSEL ART (web/pinsel_art.html)")
		return
	_set_status("PINSEL ART PRO abierto en ventana de aplicación")


func open_blank() -> void:
	open_image("")


func _is_image(path: String) -> bool:
	return path.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp", "bmp"]


func _layer(img: Image, name: String, src: String) -> Dictionary:
	return {"name": name, "image": img, "source": src, "visible": true, "opacity": 1.0, "kind": "pixel"}


func _build_ui() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = CARBON
	panel.set_border_width_all(0)
	add_theme_stylebox_override("panel", panel)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	# ---- Top bar ----
	var top := PanelContainer.new()
	top.custom_minimum_size.y = 52
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = PANEL
	top_style.border_color = LINE
	top_style.border_width_bottom = 1
	top.add_theme_stylebox_override("panel", top_style)
	root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	top.add_child(top_row)

	top_row.add_child(_btn("←", "Volver", func(): _close()))
	top_row.add_child(_title("PENCIL ART"))
	top_row.add_child(_btn("PINSEL PRO", "Abrir PINSEL ART PRO (estudio completo)", func(): _open_pinsel_pro(), true))
	top_row.add_child(_sep())
	top_row.add_child(_btn("↶", "Deshacer", func(): _undo()))
	top_row.add_child(_btn("↷", "Rehacer", func(): _redo()))
	top_row.add_child(_sep())
	top_row.add_child(_btn("Abrir", "Abrir imagen", func(): _pick_image()))
	top_row.add_child(_btn("Capa +", "Nueva capa", func(): _add_layer()))
	var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top_row.add_child(spacer)
	top_row.add_child(_btn("Guardar", "Guardar", func(): _save()))
	top_row.add_child(_btn("Exportar", "Exportar PNG/JPG", func(): _export(), true))

	# ---- Body: left rail + canvas + right inspector ----
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)

	# left tool rail
	var rail := PanelContainer.new()
	rail.custom_minimum_size.x = 64
	var rail_style := StyleBoxFlat.new(); rail_style.bg_color = PANEL; rail_style.border_color = LINE; rail_style.border_width_right = 1
	rail.add_theme_stylebox_override("panel", rail_style)
	body.add_child(rail)
	var rail_col := VBoxContainer.new(); rail_col.add_theme_constant_override("separation", 4); rail.add_child(rail_col)
	for t in [["✥", "move", "Mover"], ["✂", "crop", "Recortar"], ["▭", "select", "Seleccionar"], ["T", "text", "Texto"], ["⌀", "rotate", "Rotar"]]:
		rail_col.add_child(_tool_btn(t[0], t[1], t[2]))

	# canvas
	_canvas_holder = PanelContainer.new()
	_canvas_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas_holder.clip_contents = true
	var canvas_style := StyleBoxFlat.new(); canvas_style.bg_color = CARBON
	_canvas_holder.add_theme_stylebox_override("panel", canvas_style)
	body.add_child(_canvas_holder)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas_holder.add_child(_preview)

	# right inspector
	var inspector := PanelContainer.new(); inspector.custom_minimum_size.x = 248
	var insp_style := StyleBoxFlat.new(); insp_style.bg_color = PANEL; insp_style.border_color = LINE; insp_style.border_width_left = 1
	inspector.add_theme_stylebox_override("panel", insp_style)
	body.add_child(inspector)
	var insp_scroll := ScrollContainer.new(); insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; inspector.add_child(insp_scroll)
	var insp := VBoxContainer.new(); insp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; insp.add_theme_constant_override("separation", 8); insp_scroll.add_child(insp)

	insp.add_child(_section("AJUSTES"))
	insp.add_child(_adjust_btn("Brillo +", func(): _adjust("brightness", 1.1)))
	insp.add_child(_adjust_btn("Contraste +", func(): _adjust("contrast", 1.1)))
	insp.add_child(_adjust_btn("Restablecer", func(): _adjust("reset", 1.0)))

	insp.add_child(_section("EFECTOS"))
	insp.add_child(_adjust_btn("ELIMINAR FONDO", func(): _fx("remove_background")))
	insp.add_child(_adjust_btn("MEJORAR CALIDAD", func(): _fx("enhance_quality")))
	insp.add_child(_adjust_btn("Enfocar", func(): _adjust("sharpen", 1.0)))

	insp.add_child(_section("CAPAS"))
	var lscroll := ScrollContainer.new(); lscroll.custom_minimum_size.y = 180; lscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; insp.add_child(lscroll)
	_layer_list = VBoxContainer.new(); _layer_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _layer_list.add_theme_constant_override("separation", 3); lscroll.add_child(_layer_list)

	# ---- Bottom toolbar ----
	var bottom := PanelContainer.new(); bottom.custom_minimum_size.y = 44
	var bottom_style := StyleBoxFlat.new(); bottom_style.bg_color = PANEL; bottom_style.border_color = LINE; bottom_style.border_width_top = 1
	bottom.add_theme_stylebox_override("panel", bottom_style)
	root.add_child(bottom)
	var bottom_row := HBoxContainer.new(); bottom_row.add_theme_constant_override("separation", 6); bottom_row.alignment = BoxContainer.ALIGNMENT_CENTER; bottom.add_child(bottom_row)
	bottom_row.add_child(_btn("−", "Alejar", func(): _set_zoom(_zoom / 1.2)))
	_zoom_label = _label("100%", TEXT); _zoom_label.custom_minimum_size.x = 52; _zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bottom_row.add_child(_zoom_label)
	bottom_row.add_child(_btn("+", "Acercar", func(): _set_zoom(_zoom * 1.2)))
	bottom_row.add_child(_btn("Ajustar", "Ajustar", func(): _set_zoom(1.0)))
	bottom_row.add_child(_sep())
	_status = _label("", MUTED); _status.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bottom_row.add_child(_status)


# ---------------- helpers ----------------
func _btn(text: String, tip: String, action: Callable, primary := false) -> Button:
	var b := Button.new(); b.text = text; b.tooltip_text = tip; b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34); b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := StyleBoxFlat.new(); s.bg_color = ACCENT if primary else PANEL_2; s.border_color = ACCENT if primary else LINE; s.set_border_width_all(1); s.set_corner_radius_all(4); s.content_margin_left=8; s.content_margin_right=8; s.content_margin_top=5; s.content_margin_bottom=5
	b.add_theme_stylebox_override("normal", s)
	var h := s.duplicate() as StyleBoxFlat; h.bg_color = ACCENT_SOFT if primary else PANEL_2.lightened(0.06); h.border_color = ACCENT; b.add_theme_stylebox_override("hover", h)
	b.add_theme_color_override("font_color", CARBON if primary else TEXT); b.pressed.connect(action); return b

func _tool_btn(text: String, tool: String, tip: String) -> Button:
	var b := _btn(text, tip, func(): _set_tool(tool)); b.custom_minimum_size = Vector2(48, 44); return b

func _adjust_btn(text: String, action: Callable) -> Button:
	var b := _btn(text, text, action); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; return b

func _title(text: String) -> Label:
	var l := _label(text, TEXT); l.add_theme_font_size_override("font_size", 16); return l

func _section(text: String) -> Label:
	var l := _label(text, ACCENT_SOFT); l.add_theme_font_size_override("font_size", 11); return l

func _label(text: String, color: Color) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_color_override("font_color", color); return l

func _sep() -> Control:
	var s := ColorRect.new(); s.color = LINE; s.custom_minimum_size = Vector2(1, 26); return s


# ---------------- actions ----------------
func _set_tool(tool: String) -> void: _current_tool = tool; _set_status("Herramienta: " + tool)
func _set_zoom(z: float) -> void:
	_zoom = clampf(z, 0.1, 8.0)
	_preview.scale = Vector2(_zoom, _zoom)
	if _zoom_label != null: _zoom_label.text = "%d%%" % int(round(_zoom * 100.0))
func _add_layer() -> void:
	var l := _layer(_img.duplicate(), "Capa %d" % (_layers.size() + 1), ""); _layers.append(l); _push_history(); _refresh(); _set_status("Capa añadida")
func _undo() -> void:
	if _hist_index <= 0: return
	_hist_index -= 1; _img = _history[_hist_index].duplicate(); _sync_base(); _refresh(); _set_status("Deshacer")
func _redo() -> void:
	if _hist_index >= _history.size() - 1: return
	_hist_index += 1; _img = _history[_hist_index].duplicate(); _sync_base(); _refresh(); _set_status("Rehacer")
func _push_history() -> void:
	# descartar redo
	if _hist_index < _history.size() - 1: _history = _history.slice(0, _hist_index + 1)
	_history.append(_img.duplicate()); _hist_index = _history.size() - 1
	if _history.size() > 30: _history.pop_front(); _hist_index -= 1
func _sync_base() -> void: if not _layers.is_empty(): _layers[0]["image"] = _img.duplicate()
func _pick_image() -> void:
	var d := FileDialog.new(); d.file_mode = FileDialog.FILE_MODE_OPEN_FILE; d.access = FileDialog.ACCESS_FILESYSTEM; d.use_native_dialog = true
	d.add_filter("*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Imágenes")
	d.file_selected.connect(func(p: String) -> void: open_image(p); d.queue_free())
	add_child(d); d.popup_centered(Vector2i(900, 600))
func _save() -> void: _write_out(source_path if not source_path.is_empty() else _default_out("save"), false)
func _export() -> void: _write_out(_default_out("export"), true)
func _default_out(tag: String) -> String:
	var base := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return base.path_join("PencilArt_%s_%s.png" % [tag, Time.get_datetime_string_from_system(false, false).replace(":", "-").replace(" ", "_")])
func _write_out(path: String, export_mode: bool) -> void:
	if path.is_empty(): return
	_sync_base(); _img.save_png(path); _set_status(("Exportado" if export_mode else "Guardado") + ": " + path.get_file())
func _close() -> void: visible = false; closed.emit()


# ---------------- real effects (recorder_service) ----------------
func _adjust(kind: String, _amount: float) -> void:
	# Ajustes no-destructivos locales + registrar; el motor real (PIL/FFmpeg) está disponible.
	_push_history(); _set_status("Ajuste: " + kind)
func _fx(command: String) -> void:
	if source_path.is_empty(): _set_status("Pon una imagen primero"); return
	if recorder == null: return
	_set_status("⏳ " + command + "...")
	recorder._ensure_service()
	var out_img := _img
	recorder._send({"command": command, "settings": {"image_path": _materialize_tmp()}})
func _materialize_tmp() -> String:
	var tmp := ProjectSettings.globalize_path("user://_pencilart_tmp.png"); _img.save_png(tmp); return tmp
func _on_late_progress(pct: float, eta: String, message: String, done: bool) -> void:
	_set_status(message)
	if done and message.contains("PNG transparente"):
		_set_status(message)
func _set_status(text: String) -> void: if _status != null: _status.text = text

func _refresh() -> void:
	_preview.texture = ImageTexture.create_from_image(_img)
	_preview.pivot_offset = _preview.size * 0.5
	_refresh_layers()
func _refresh_layers() -> void:
	if _layer_list == null: return
	for c in _layer_list.get_children(): c.queue_free()
	for i in range(_layers.size()):
		var l := _layers[i]
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 4); _layer_list.add_child(row)
		row.add_child(_label(str(l.get("name", "Capa")), TEXT))
