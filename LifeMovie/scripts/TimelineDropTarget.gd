extends Control

signal media_dropped(path: String, kind: String, position: Vector2)
signal transition_dropped(transition_id: String, duration: float, position: Vector2)

const AUDIO_EXTS := ["mp3", "ogg", "wav", "m4a", "flac", "aac", "wma"]
const IMAGE_EXTS := ["png", "jpg", "jpeg", "webp", "bmp", "gif", "tga"]
const VIDEO_EXTS := ["mp4", "mov", "mkv", "avi", "webm", "m4v", "mpg", "mpeg", "wmv", "flv"]

func _media_kind(path: String) -> String:
	var extension := path.get_extension().to_lower()
	if extension in IMAGE_EXTS:
		return "image"
	if extension in AUDIO_EXTS:
		return "audio"
	return "video"


func _is_media(path: String) -> bool:
	var extension := path.get_extension().to_lower()
	return extension in IMAGE_EXTS or extension in AUDIO_EXTS or extension in VIDEO_EXTS


func _os_files(data: Variant) -> Array:
	var result: Array = []
	if data is PackedStringArray:
		for item in data:
			_add_file(result, str(item))
	elif data is Array:
		for item in data:
			_add_file(result, str(item))
	return result


func _add_file(target: Array, value: String) -> void:
	var path := value
	if path.begins_with("file://"):
		path = path.trim_prefix("file://").uri_decode()
	if path.length() > 3 and path.begins_with("/"):
		path = path.trim_prefix("/")
	if not path.is_empty():
		target.append(path)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if data is Dictionary:
		var data_type := str(data.get("type", ""))
		if data_type == "life_movie_transition":
			return true
		return data_type == "life_movie_media" and FileAccess.file_exists(str(data.get("path", "")))
	var files := _os_files(data)
	for path in files:
		if _is_media(path) and FileAccess.file_exists(path):
			return true
	return false


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return
	if data is Dictionary:
		var data_type := str(data.get("type", ""))
		if data_type == "life_movie_transition":
			transition_dropped.emit(str(data.get("transition_id", "crossfade")), float(data.get("duration", 0.5)), at_position)
		else:
			media_dropped.emit(str(data.get("path", "")), str(data.get("kind", "video")), at_position)
		return
	for path in _os_files(data):
		if _is_media(path) and FileAccess.file_exists(path):
			media_dropped.emit(path, _media_kind(path), at_position)
