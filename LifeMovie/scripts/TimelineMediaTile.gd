extends PanelContainer

signal activated(path: String, kind: String)

var media_path := ""
var media_kind := "video"
var card_size := Vector2(148, 148)
var hover_tween: Tween
var card_style: StyleBoxFlat
var cursor_glow: ColorRect
var cursor_glow_material: ShaderMaterial
var selected := false

func _ready() -> void:
	custom_minimum_size = card_size
	pivot_offset = card_size * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	var accent := Color("#2F9BFF") if media_kind == "video" else Color("#4A9AB8") if media_kind == "audio" else Color("#5A9FD0")
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101B29")
	style.border_color = Color("#28618A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.shadow_color = Color(0.12, 0.55, 0.95, 0.08)
	style.shadow_size = 3
	card_style = style
	add_theme_stylebox_override("panel", style)
	cursor_glow = ColorRect.new()
	cursor_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cursor_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor_glow.visible = false
	var glow_shader := Shader.new()
	glow_shader.code = "shader_type canvas_item; uniform vec2 glow_center = vec2(0.5, 0.5); void fragment() { float d = length((UV - glow_center) * vec2(1.0, 0.78)); float a = smoothstep(0.48, 0.0, d) * 0.24; COLOR = vec4(0.24, 0.72, 1.0, a); }"
	cursor_glow_material = ShaderMaterial.new()
	cursor_glow_material.shader = glow_shader
	cursor_glow.material = cursor_glow_material
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var thumbnail := TextureRect.new()
	thumbnail.custom_minimum_size = Vector2(card_size.x - 20, card_size.y - 55)
	thumbnail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if media_kind == "image":
		var image := Image.new()
		if image.load(media_path) == OK:
			if image.get_width() > 256 or image.get_height() > 256:
				image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
			thumbnail.texture = ImageTexture.create_from_image(image)
	if thumbnail.texture == null:
		var poster := PanelContainer.new()
		poster.custom_minimum_size = Vector2(card_size.x - 20, card_size.y - 55)
		poster.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var poster_style := StyleBoxFlat.new()
		poster_style.bg_color = Color("#0B1420")
		poster_style.set_corner_radius_all(4)
		poster.add_theme_stylebox_override("panel", poster_style)
		column.add_child(poster)
		var icon := Label.new()
		icon.text = "▶" if media_kind == "video" else "♫" if media_kind == "audio" else "▧"
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.add_theme_color_override("font_color", accent)
		icon.add_theme_font_size_override("font_size", 34)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		poster.add_child(icon)
	else:
		column.add_child(thumbnail)
	var text_column := VBoxContainer.new()
	text_column.add_theme_constant_override("separation", 2)
	text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(text_column)
	var title := Label.new()
	title.text = media_path.get_file()
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_color_override("font_color", Color("#E5E5E5"))
	title.add_theme_font_size_override("font_size", 12)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "VIDEO" if media_kind == "video" else "AUDIO" if media_kind == "audio" else "IMAGEN"
	subtitle.add_theme_color_override("font_color", accent)
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_child(subtitle)
	add_child(cursor_glow)
	mouse_entered.connect(_animate_hover.bind(true))
	mouse_exited.connect(_animate_hover.bind(false))
	tooltip_text = media_path


func _animate_hover(hovered: bool) -> void:
	if hover_tween != null and hover_tween.is_running():
		hover_tween.kill()
	hover_tween = create_tween()
	hover_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	hover_tween.tween_property(self, "scale", Vector2(1.03, 1.03) if hovered else Vector2.ONE, 0.14)
	if cursor_glow != null:
		cursor_glow.visible = hovered
	if card_style != null:
		if hovered:
			card_style.border_color = Color("#61C7FF")
			card_style.shadow_color = Color(0.08, 0.58, 1.0, 0.55)
			card_style.shadow_size = 12
		else:
			card_style.border_color = Color("#62C9FF") if selected else Color("#28618A")
			card_style.set_border_width_all(2 if selected else 1)
			card_style.shadow_color = Color(0.08, 0.58, 1.0, 0.45) if selected else Color(0.12, 0.55, 0.95, 0.08)
			card_style.shadow_size = 10 if selected else 3
		add_theme_stylebox_override("panel", card_style)


func _set_selected(value: bool) -> void:
	selected = value
	if card_style == null:
		return
	card_style.border_color = Color("#62C9FF") if value else Color("#28618A")
	card_style.set_border_width_all(2 if value else 1)
	card_style.shadow_color = Color(0.08, 0.58, 1.0, 0.45) if value else Color(0.12, 0.55, 0.95, 0.08)
	card_style.shadow_size = 10 if value else 3
	add_theme_stylebox_override("panel", card_style)


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#122D45")
	style.border_color = Color("#62C9FF")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	preview.add_theme_stylebox_override("panel", style)
	preview.custom_minimum_size = card_size
	preview.modulate.a = 0.68
	var label := Label.new()
	label.text = ("▶" if media_kind == "video" else "♫" if media_kind == "audio" else "▧") + "\n" + media_path.get_file()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.WHITE)
	preview.add_child(label)
	set_drag_preview(preview)
	_animate_hover(false)
	return {"type": "life_movie_media", "path": media_path, "kind": media_kind}


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and cursor_glow_material != null:
		var motion := event as InputEventMouseMotion
		cursor_glow_material.set_shader_parameter("glow_center", Vector2(motion.position.x / maxf(size.x, 1.0), motion.position.y / maxf(size.y, 1.0)))
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
		if mouse.double_click:
			activated.emit(media_path, media_kind)
		else:
			_set_selected(not selected)
		accept_event()
		return
	if mouse != null and mouse.button_index == MOUSE_BUTTON_RIGHT and mouse.pressed:
		_set_selected(true)
		accept_event()
