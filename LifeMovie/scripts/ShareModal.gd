## ShareModal.gd — Modal profesional de Compartir / Publicar (Horizontal + Vertical)
extends Window
class_name ShareModal

signal publish_requested(payload: Dictionary)
signal compress_requested

var chk_horizontal: CheckBox
var chk_vertical: CheckBox
var thumb_h_label: Label
var thumb_v_label: Label
var thumb_h_path := ""
var thumb_v_path := ""

var title_edit: LineEdit
var desc_edit: TextEdit
var brand_picker: OptionButton
var res_picker: OptionButton
var audio_picker: OptionButton
var net_checks: Dictionary = {}
var progress_bar: ProgressBar
var eta_label: Label
var status_label: Label
var btn_publish: Button
var file_dialog: FileDialog
var _picking_for := ""


func _init() -> void:
	title = "KRC STUDIO · Compartir y Publicar"
	size = Vector2i(980, 640)
	borderless = false
	unresizable = false
	visible = false
	close_requested.connect(func(): visible = false)


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.07, 0.075, 0.095, 1.0)
	fsb.border_color = Color(0.0, 0.83, 1.0, 0.55)
	fsb.set_border_width_all(2)
	fsb.set_corner_radius_all(12)
	frame.add_theme_stylebox_override("panel", fsb)
	add_child(frame)

	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 0)
	frame.add_child(outer)

	# Barra superior personalizada estilo CapCut Studio
	var header := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.10, 0.11, 0.145, 1.0)
	hsb.set_content_margin_all(10)
	header.add_theme_stylebox_override("panel", hsb)
	outer.add_child(header)

	var hrow := HBoxContainer.new()
	header.add_child(hrow)
	var h_lbl := Label.new()
	h_lbl.text = "🎬  KRC STUDIO  ·  Compartir y Publicar"
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	h_lbl.add_theme_font_size_override("font_size", 15)
	hrow.add_child(h_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 28)
	close_btn.pressed.connect(func(): visible = false)
	hrow.add_child(close_btn)

	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 18)
	outer.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	margin.add_child(hbox)

	# ── IZQUIERDA: Formatos Horizontal (16:9) y Vertical (9:16) ──
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 10)
	hbox.add_child(left)

	var fmt_title := Label.new()
	fmt_title.text = "📐 FORMATOS DE VIDEO"
	fmt_title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.15, 1.0))
	fmt_title.add_theme_font_size_override("font_size", 16)
	left.add_child(fmt_title)

	# Tarjeta Horizontal
	var card_h := _make_format_card("Horizontal (16:9)", Vector2(320, 140), true)
	left.add_child(card_h)

	# Tarjeta Vertical
	var card_v := _make_format_card("Vertical (9:16)", Vector2(120, 170), false)
	left.add_child(card_v)

	# ── DERECHA: Título, Descripción, Redes y Progreso ──
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	hbox.add_child(right)

	var cfg_title := Label.new()
	cfg_title.text = "📝 DETALLES DE PUBLICACIÓN"
	cfg_title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.15, 1.0))
	cfg_title.add_theme_font_size_override("font_size", 16)
	right.add_child(cfg_title)

	title_edit = LineEdit.new()
	title_edit.placeholder_text = "Título del video..."
	right.add_child(title_edit)

	desc_edit = TextEdit.new()
	desc_edit.placeholder_text = "Descripción, hashtags, enlaces..."
	desc_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	right.add_child(desc_edit)

	var net_lbl := Label.new()
	net_lbl.text = "👤 Cuenta / Marca y Calidad:"
	net_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.92, 1.0))
	right.add_child(net_lbl)

	var cfg_row := HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 8)
	right.add_child(cfg_row)

	brand_picker = OptionButton.new()
	brand_picker.add_item("KRC Original (Personal)")
	brand_picker.add_item("Las Crónicas de KRC (Profesional)")
	brand_picker.add_item("LosCalleTV (24/7)")
	brand_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cfg_row.add_child(brand_picker)

	res_picker = OptionButton.new()
	res_picker.add_item("1080p Full HD")
	res_picker.add_item("720p HD")
	cfg_row.add_child(res_picker)

	audio_picker = OptionButton.new()
	audio_picker.add_item("AAC 192 kbps")
	audio_picker.add_item("AAC 320 kbps")
	cfg_row.add_child(audio_picker)

	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 12)
	right.add_child(net_row)
	for net_name in ["YouTube", "Facebook", "Instagram", "TikTok"]:
		var cb := CheckBox.new()
		cb.text = net_name
		cb.button_pressed = (net_name in ["YouTube", "Facebook"])
		net_checks[net_name] = cb
		net_row.add_child(cb)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.custom_minimum_size = Vector2(0, 24)
	right.add_child(progress_bar)

	var info_row := HBoxContainer.new()
	right.add_child(info_row)
	status_label = Label.new()
	status_label.text = "Listo para publicar"
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(status_label)

	eta_label = Label.new()
	eta_label.text = "⏱ ~0 min"
	eta_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.15, 1.0))
	info_row.add_child(eta_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	right.add_child(btn_row)

	var btn_compress := Button.new()
	btn_compress.text = "⚡ Optimizar Peso (1080p ~7GB)"
	btn_compress.custom_minimum_size = Vector2(220, 44)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.16, 0.18, 0.24, 1.0)
	csb.border_color = Color(0.0, 0.83, 1.0, 0.6)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(8)
	btn_compress.add_theme_stylebox_override("normal", csb)
	btn_compress.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
	btn_compress.pressed.connect(func():
		progress_bar.value = 5.0
		eta_label.text = "⏱ Optimizando..."
		status_label.text = "Comprimiendo para subida rápida..."
		compress_requested.emit()
	)
	_wire_btn_anim(btn_compress)
	btn_row.add_child(btn_compress)

	btn_publish = Button.new()
	btn_publish.text = "Exportar y Compartir"
	btn_publish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_publish.custom_minimum_size = Vector2(0, 44)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.0, 0.83, 1.0, 1.0) # CapCut Cyan
	bsb.set_corner_radius_all(8)
	btn_publish.add_theme_stylebox_override("normal", bsb)
	var bsh := bsb.duplicate() as StyleBoxFlat
	bsh.bg_color = Color(0.25, 0.90, 1.0, 1.0)
	btn_publish.add_theme_stylebox_override("hover", bsh)
	btn_publish.add_theme_stylebox_override("pressed", bsh)
	btn_publish.add_theme_color_override("font_color", Color(0.04, 0.05, 0.08, 1.0))
	btn_publish.add_theme_font_size_override("font_size", 15)
	btn_publish.pressed.connect(_on_publish_pressed)
	_wire_btn_anim(btn_publish)
	btn_row.add_child(btn_publish)

	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg ; Imágenes"])
	file_dialog.file_selected.connect(_on_thumb_selected)
	add_child(file_dialog)


func _make_format_card(label_txt: String, preview_sz: Vector2, is_horizontal: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.11, 0.14, 1.0)
	sb.border_color = Color(0.22, 0.24, 0.30, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)

	var cb := CheckBox.new()
	cb.text = label_txt
	cb.button_pressed = true
	v.add_child(cb)
	if is_horizontal:
		chk_horizontal = cb
	else:
		chk_vertical = cb

	var box := ColorRect.new()
	box.color = Color(0.04, 0.04, 0.08, 1.0)
	box.custom_minimum_size = preview_sz
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(box)

	var row := HBoxContainer.new()
	v.add_child(row)
	var btn := Button.new()
	btn.text = "🖼 Imagen"
	btn.pressed.connect(func():
		_picking_for = "h" if is_horizontal else "v"
		file_dialog.popup_centered(Vector2i(700, 480))
	)
	row.add_child(btn)

	var lbl := Label.new()
	lbl.text = "Sin portada"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	row.add_child(lbl)
	if is_horizontal:
		thumb_h_label = lbl
	else:
		thumb_v_label = lbl

	return pc


func _on_thumb_selected(path: String) -> void:
	if _picking_for == "h":
		thumb_h_path = path
		thumb_h_label.text = path.get_file()
	else:
		thumb_v_path = path
		thumb_v_label.text = path.get_file()


func _on_publish_pressed() -> void:
	var nets: Array[String] = []
	for k in net_checks.keys():
		if (net_checks[k] as CheckBox).button_pressed:
			nets.append(str(k))
	if not chk_horizontal.button_pressed and not chk_vertical.button_pressed:
		status_label.text = "⚠️ Elige Horizontal, Vertical o ambos."
		return
	if nets.is_empty():
		status_label.text = "⚠️ Elige al menos una red social."
		return
	progress_bar.value = 10.0
	eta_label.text = "⏱ ~2 min"
	status_label.text = "Publicando..."
	publish_requested.emit({
		"brand": brand_picker.get_item_text(brand_picker.selected),
		"resolution": res_picker.get_item_text(res_picker.selected),
		"audio": audio_picker.get_item_text(audio_picker.selected),
		"horizontal": chk_horizontal.button_pressed,
		"vertical": chk_vertical.button_pressed,
		"thumb_h": thumb_h_path,
		"thumb_v": thumb_v_path,
		"title": title_edit.text.strip_edges(),
		"description": desc_edit.text.strip_edges(),
		"networks": nets,
	})


func set_progress(pct: float, eta_text: String, msg: String) -> void:
	progress_bar.value = clampf(pct, 0.0, 100.0)
	eta_label.text = eta_text
	status_label.text = msg


func _wire_btn_anim(b: Button) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(1.05, 1.05), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	b.mouse_exited.connect(func():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.11)
	)
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06)
	)
	b.button_up.connect(func():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(1.03, 1.03), 0.08)
	)
