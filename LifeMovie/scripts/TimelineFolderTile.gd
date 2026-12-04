extends PanelContainer

signal activated(path: String)

var folder_path := ""
var folder_title := "Carpeta"
var card_size := Vector2(126, 126)
var hover_tween: Tween
var card_style: StyleBoxFlat
var body_panel: PanelContainer
var body_style: StyleBoxFlat
var hovered := false


func _ready() -> void:
	custom_minimum_size = card_size
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = card_size * 0.5
	card_style = StyleBoxFlat.new()
	card_style.bg_color = Color("#0A1424")
	card_style.border_color = Color("#16233A")
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(7)
	card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	card_style.shadow_size = 3
	card_style.content_margin_left = 9
	card_style.content_margin_right = 9
	card_style.content_margin_top = 9
	card_style.content_margin_bottom = 9
	add_theme_stylebox_override("panel", card_style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	# Icono de carpeta dibujado con formas (sin glifos que puedan faltar en la fuente)
	var icon_holder := Control.new()
	icon_holder.custom_minimum_size = Vector2(card_size.x - 18, 58)
	icon_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(icon_holder)
	var tab := Panel.new()
	tab.position = Vector2(14, 6)
	tab.size = Vector2(34, 12)
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tab_style := StyleBoxFlat.new()
	tab_style.bg_color = Color("#2F9BFF")
	tab_style.set_corner_radius_all(3)
	tab.add_theme_stylebox_override("panel", tab_style)
	icon_holder.add_child(tab)
	body_panel = PanelContainer.new()
	body_panel.position = Vector2(6, 14)
	body_panel.size = Vector2(card_size.x - 30, 44)
	body_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_style = StyleBoxFlat.new()
	body_style.bg_color = Color("#12233A")
	body_style.border_color = Color("#2F9BFF")
	body_style.set_border_width_all(1)
	body_style.set_corner_radius_all(5)
	body_style.shadow_color = Color(0.18, 0.61, 1.0, 0.10)
	body_style.shadow_size = 4
	body_panel.add_theme_stylebox_override("panel", body_style)
	icon_holder.add_child(body_panel)
	var shine := ColorRect.new()
	shine.color = Color(0.42, 0.78, 1.0, 0.14)
	shine.position = Vector2(10, 18)
	shine.size = Vector2(card_size.x - 38, 2)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_holder.add_child(shine)

	var title := Label.new()
	title.text = folder_title
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#DCE9F7"))
	title.add_theme_font_size_override("font_size", 14)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "CARPETA"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color("#4FA8FF"))
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(subtitle)

	tooltip_text = folder_path
	mouse_entered.connect(_animate_hover.bind(true))
	mouse_exited.connect(_animate_hover.bind(false))
	gui_input.connect(_on_gui_input)


func _on_gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
		if mouse.double_click:
			activated.emit(folder_path)
		else:
			_animate_hover(true)
		accept_event()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		activated.emit(folder_path)
		accept_event()


func _animate_hover(hovering: bool) -> void:
	hovered = hovering
	if hover_tween != null and hover_tween.is_running():
		hover_tween.kill()
	hover_tween = create_tween()
	hover_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	hover_tween.tween_property(self, "scale", Vector2(1.05, 1.05) if hovering else Vector2.ONE, 0.13)
	if card_style != null:
		card_style.border_color = Color("#4FA8FF") if hovering else Color("#16233A")
		card_style.bg_color = Color("#0F1E33") if hovering else Color("#0A1424")
		card_style.shadow_color = Color(0.18, 0.61, 1.0, 0.42) if hovering else Color(0.0, 0.0, 0.0, 0.25)
		card_style.shadow_size = 14 if hovering else 3
		add_theme_stylebox_override("panel", card_style)
	if body_style != null:
		body_style.bg_color = Color("#17395E") if hovering else Color("#12233A")
		body_style.shadow_color = Color(0.24, 0.72, 1.0, 0.55) if hovering else Color(0.18, 0.61, 1.0, 0.10)
		body_style.shadow_size = 10 if hovering else 4
		body_panel.add_theme_stylebox_override("panel", body_style)
