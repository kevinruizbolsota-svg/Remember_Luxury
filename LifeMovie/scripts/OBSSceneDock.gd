## OBSSceneDock.gd — Sistema de Escenas, Fuentes y Filtros estilo OBS Studio para LifeMovie
extends Window
class_name OBSSceneDock

signal scene_switched(scene_name: String, transition: String, duration_ms: int)
signal filter_toggled(source_name: String, filter_name: String, enabled: bool)

var scenes: Array[Dictionary] = [
	{"name": "Principal (Juego + Cam)", "sources": ["Pantalla", "Cámara", "Micrófono"]},
	{"name": "Solo Cámara", "sources": ["Cámara", "Micrófono"]},
	{"name": "Pausa / Charla", "sources": ["Imagen Fondo", "Cámara", "Micrófono"]},
]
var filters_by_source: Dictionary = {
	"Cámara": {"Máscara Ovalada": true, "Brillo/Contraste": false, "Chroma Key": false},
	"Pantalla": {"Nitidez 1080p": true, "Corrección Color": false},
	"Micrófono": {"Supresión de Ruido": true, "Ganancia Voz +6dB": true},
}

var scene_list: ItemList
var source_list: ItemList
var filter_box: VBoxContainer
var trans_picker: OptionButton
var status_lbl: Label
var _selected_scene := 0
var _selected_source := "Cámara"


func _init() -> void:
	title = "🎬 Escenas y Filtros — Estilo OBS Studio"
	size = Vector2i(760, 440)
	visible = false
	close_requested.connect(func(): visible = false)


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.075, 0.095, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	root_v.add_child(cols)

	# 1. ESCENAS
	var v1 := _col_box("ESCENAS")
	cols.add_child(v1)
	scene_list = ItemList.new()
	scene_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for s in scenes:
		scene_list.add_item(str(s["name"]))
	scene_list.select(0)
	scene_list.item_selected.connect(_on_scene_selected)
	v1.add_child(scene_list)

	var add_scene_btn := Button.new()
	add_scene_btn.text = "+ Nueva Escena"
	add_scene_btn.pressed.connect(func():
		var n := "Escena %d" % (scenes.size() + 1)
		scenes.append({"name": n, "sources": ["Pantalla", "Cámara", "Micrófono"]})
		scene_list.add_item(n)
	)
	v1.add_child(add_scene_btn)

	# 2. FUENTES
	var v2 := _col_box("FUENTES")
	cols.add_child(v2)
	source_list = ItemList.new()
	source_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	source_list.item_selected.connect(_on_source_selected)
	v2.add_child(source_list)

	# 3. FILTROS Y TRANSICIÓN
	var v3 := _col_box("FILTROS Y TRANSICIÓN")
	cols.add_child(v3)
	filter_box = VBoxContainer.new()
	filter_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v3.add_child(filter_box)

	var tr_lbl := Label.new()
	tr_lbl.text = "Transición:"
	v3.add_child(tr_lbl)
	trans_picker = OptionButton.new()
	trans_picker.add_item("Desvanecimiento (fade)")
	trans_picker.add_item("Corte directo (cut)")
	v3.add_child(trans_picker)

	status_lbl = Label.new()
	status_lbl.text = "Escena activa: Principal (Juego + Cam)"
	status_lbl.add_theme_color_override("font_color", Color(0.0, 0.83, 1.0, 1.0))
	root_v.add_child(status_lbl)

	_refresh_sources()
	_refresh_filters()


func _col_box(header_txt: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = header_txt
	l.add_theme_color_override("font_color", Color(0.98, 0.82, 0.15, 1.0))
	l.add_theme_font_size_override("font_size", 13)
	v.add_child(l)
	return v


func _on_scene_selected(idx: int) -> void:
	_selected_scene = idx
	_refresh_sources()
	var sname := str(scenes[idx]["name"])
	var tr := trans_picker.get_item_text(trans_picker.selected)
	status_lbl.text = "Escena activa: %s (%s)" % [sname, tr]
	scene_switched.emit(sname, tr, 450)


func _refresh_sources() -> void:
	source_list.clear()
	var srcs: Array = scenes[_selected_scene]["sources"]
	for src in srcs:
		source_list.add_item(str(src))
	if source_list.item_count > 0:
		source_list.select(0)
		_selected_source = str(srcs[0])


func _on_source_selected(idx: int) -> void:
	_selected_source = source_list.get_item_text(idx)
	_refresh_filters()


func _refresh_filters() -> void:
	for c in filter_box.get_children():
		c.queue_free()
	var fdict: Dictionary = filters_by_source.get(_selected_source, {})
	for fname in fdict.keys():
		var cb := CheckBox.new()
		cb.text = str(fname)
		cb.button_pressed = bool(fdict[fname])
		var fn := str(fname)
		cb.toggled.connect(func(on: bool):
			fdict[fn] = on
			filter_toggled.emit(_selected_source, fn, on)
		)
		filter_box.add_child(cb)
