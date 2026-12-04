extends RefCounted
## PINSEL ART — lanzador de la app HTML en ventana tipo aplicación.
## Abre Chrome/Edge/Brave en modo --app (sin pestañas, sin barra de direcciones,
## maximizado) para que se sienta como una pestaña más de LifeMovie.
## Si LifeMovie tiene una foto seleccionada, se copia junto al HTML y el editor
## la carga automáticamente al abrir (?img=pinsel_media/current.png).

const HTML_RES := "res://web/pinsel_art.html"
const HTML_USER := "user://pinsel_art.html"
const MEDIA_DIR := "user://pinsel_media"
const MEDIA_REL := "pinsel_media/current.png"

const BROWSERS := [
	"C:/Program Files/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
	"C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
	"C:/Program Files/Microsoft/Edge/Application/msedge.exe",
	"C:/Program Files/BraveSoftware/Brave-Browser/Application/brave.exe",
	"C:/Program Files (x86)/BraveSoftware/Brave-Browser/Application/brave.exe",
]


static func ensure_html() -> bool:
	# Copia el HTML del proyecto a user:// para que también funcione en el .exe exportado.
	if FileAccess.file_exists(HTML_RES):
		var src := FileAccess.get_file_as_string(HTML_RES)
		if src.is_empty():
			return FileAccess.file_exists(HTML_USER)
		if not FileAccess.file_exists(HTML_USER) or FileAccess.get_file_as_string(HTML_USER) != src:
			var w := FileAccess.open(HTML_USER, FileAccess.WRITE)
			if w == null:
				return FileAccess.file_exists(HTML_USER)
			w.store_string(src)
			w.close()
		return true
	return FileAccess.file_exists(HTML_USER)


static func _prepare_image(image_path: String) -> String:
	# Convierte la imagen elegida en LifeMovie a PNG junto al HTML.
	if image_path.is_empty() or not FileAccess.file_exists(image_path):
		return ""
	var img := Image.load_from_file(image_path)
	if img == null or img.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MEDIA_DIR))
	if img.save_png(ProjectSettings.globalize_path(MEDIA_DIR).path_join("current.png")) != OK:
		return ""
	return MEDIA_REL


static func launch(image_path: String = "") -> bool:
	if not ensure_html():
		return false

	var params := ""
	var rel := _prepare_image(image_path)
	if not rel.is_empty():
		params = "?img=" + rel.uri_encode()

	var html_path := ProjectSettings.globalize_path(HTML_USER)
	var url := "file:///" + html_path.replace("\\", "/") + params
	var profile := ProjectSettings.globalize_path("user://pinsel_profile")

	var args := [
		"--app=" + url,
		"--start-maximized",
		"--allow-file-access-from-files",
		"--user-data-dir=" + profile,
		"--no-first-run",
		"--no-default-browser-check",
		"--disable-features=Translate,MediaRouter",
	]

	for b in BROWSERS:
		if FileAccess.file_exists(b):
			if OS.create_process(b, args) > 0:
				return true

	# Respaldo: navegador por defecto (con pestañas, pero abre igual).
	return OS.shell_open(html_path) == OK
