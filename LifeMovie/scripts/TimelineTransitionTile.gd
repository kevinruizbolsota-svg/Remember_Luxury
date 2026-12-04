extends PanelContainer

signal activated(transition_id: String, duration: float)

var transition_id := "crossfade"
var transition_title := "Desvanecimiento suave"
var transition_duration := 0.6
var transition_icon := ""
var transition_image: Texture2D
var transition_subtitle := "TRANSICIÓN"


func _ready() -> void:
	custom_minimum_size = Vector2(150, 150)
	pivot_offset = Vector2(75, 75)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0A1424")
	style.border_color = Color("#16233A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 3
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(130, 96)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.clip_contents = true
	var preview_style := StyleBoxFlat.new()
	preview_style.bg_color = Color("#050A14")
	preview_style.border_color = Color("#1E4E79")
	preview_style.set_border_width_all(1)
	preview_style.set_corner_radius_all(4)
	preview.add_theme_stylebox_override("panel", preview_style)
	column.add_child(preview)
	if transition_image != null:
		var image_rect := TextureRect.new()
		image_rect.texture = transition_image
		image_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.add_child(image_rect)
		var sheen := ColorRect.new()
		sheen.color = Color(0.24, 0.72, 1.0, 0.10)
		sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.add_child(sheen)
	elif not transition_icon.is_empty():
		var icon := Label.new()
		icon.text = transition_icon
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.add_theme_color_override("font_color", Color("#2F9BFF"))
		icon.add_theme_font_size_override("font_size", 38)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.add_child(icon)
	var title := Label.new()
	title.text = transition_title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_color_override("font_color", Color("#DCE9F7"))
	title.add_theme_font_size_override("font_size", 11)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title)
	var duration_label := Label.new()
	duration_label.text = "%.2f s · %s" % [transition_duration, transition_subtitle]
	duration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duration_label.add_theme_color_override("font_color", Color("#4FA8FF"))
	duration_label.add_theme_font_size_override("font_size", 9)
	duration_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(duration_label)
	# Hover: luz + expansión
	mouse_entered.connect(_animate_hover.bind(true))
	mouse_exited.connect(_animate_hover.bind(false))


func _animate_hover(hovering: bool) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2(1.05, 1.05) if hovering else Vector2.ONE, 0.13)
	var style := get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = Color("#4FA8FF") if hovering else Color("#16233A")
		style.shadow_color = Color(0.18, 0.61, 1.0, 0.42) if hovering else Color(0.0, 0.0, 0.0, 0.25)
		style.shadow_size = 12 if hovering else 3
		add_theme_stylebox_override("panel", style)


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(150, 150)
	preview.modulate.a = 0.68
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0A1626")
	style.border_color = Color("#2F9BFF")
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	preview.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = transition_title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.WHITE)
	preview.add_child(label)
	set_drag_preview(preview)
	return {"type": "life_movie_transition", "transition_id": transition_id, "duration": transition_duration}


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and mouse.double_click:
		activated.emit(transition_id, transition_duration)
