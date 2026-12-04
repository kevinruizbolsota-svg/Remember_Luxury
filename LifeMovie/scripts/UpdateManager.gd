extends Node
class_name UpdateManager
## KRC Studio — gestor de actualizaciones no intrusivo.
## No cierra ni interrumpe la grabación. Si algo falla, rollback automático.

signal update_available(count: int, list: Array)
signal update_applied(version: String, applied_count: int)
signal update_error(message: String)

const UPD_DIR := "user://updates"
const PENDING := UPD_DIR + "/pending.json"
const VERSION_FILE := UPD_DIR + "/version.txt"

var available_updates: Array = []
var _scanning := false


## Buscar nuevas actualizaciones (no aplica nada)
func check_for_updates() -> Array:
    if _scanning:
        return available_updates
    _scanning = true
    available_updates = []
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UPD_DIR))
    var f := FileAccess.open(PENDING, FileAccess.READ)
    if f != null:
        var txt := f.get_as_text(); f.close()
        var data: Variant = JSON.parse_string(txt)
        if typeof(data) == TYPE_DICTIONARY:
            available_updates = data.get("updates", [])
    _scanning = false
    update_available.emit(available_updates.size(), available_updates)
    return available_updates


## Aplicar TODO lo pendiente con respaldo + verificación + rollback
func apply_updates() -> bool:
    var pending := check_for_updates()
    if pending.is_empty():
        update_error.emit("No hay actualizaciones pendientes.")
        return false
    var applied := 0
    for upd in pending:
        var files = upd.get("files", [])
        for file in files:
            _backup_file(str(file.get("target", "")))
            var ok := _apply_file_change(file)
            if not ok:
                _rollback_file(str(file.get("target", "")))
                update_error.emit("Fallo aplicando " + str(file.get("target","")) + " — revertido.")
            else:
                applied += 1
    # Limpiar pendientes y mover a aplicadas
    _mark_applied(pending)
    var new_version := str(pending[0].get("version", _current_version()))
    _set_version(new_version)
    update_applied.emit(new_version, applied)
    # Recargar scripts sin cerrar la app; si se está grabando, no recargamos.
    if not _is_recording():
        get_tree().call_deferred("reload_current_scene")
    return true


func _apply_file_change(file: Dictionary) -> bool:
    var target := _safe_target_path(str(file.get("target", "")))
    if target.is_empty():
        return false
    var content := str(file.get("content", ""))
    var f := FileAccess.open(target, FileAccess.WRITE)
    if f == null:
        return false
    f.store_string(content); f.close()
    return true


func _backup_file(target_rel: String) -> void:
    target_rel = target_rel.replace("\\", "/")
    var src := _safe_target_path(target_rel)
    if src.is_empty(): return
    if not FileAccess.file_exists(src): return
    var name := target_rel.get_file()
    var backup_dir := ProjectSettings.globalize_path(UPD_DIR + "/backups")
    DirAccess.make_dir_recursive_absolute(backup_dir)
    DirAccess.copy_absolute(src, backup_dir.path_join(name))


func _rollback_file(target_rel: String) -> void:
    target_rel = target_rel.replace("\\", "/")
    var name := target_rel.get_file()
    var bak := ProjectSettings.globalize_path(UPD_DIR + "/backups").path_join(name)
    var target := _safe_target_path(target_rel)
    if not target.is_empty() and FileAccess.file_exists(bak):
        DirAccess.copy_absolute(bak, target)


func _safe_target_path(target_rel: String) -> String:
    var relative := target_rel.replace("\\", "/")
    if relative.is_empty() or relative.begins_with("/") or relative.contains(":") or relative.contains(".."):
        return ""
    var project_dir := ProjectSettings.globalize_path("res://")
    if not FileAccess.file_exists(project_dir.path_join("project.godot")):
        return ""
    return project_dir.path_join(relative)


func _mark_applied(pending: Array) -> void:
    var applied_dir := ProjectSettings.globalize_path(UPD_DIR + "/applied")
    DirAccess.make_dir_recursive_absolute(applied_dir)
    var pf := FileAccess.open(PENDING, FileAccess.WRITE)
    if pf != null: pf.store_string('{"updates":[]}'); pf.close()
    for upd in pending:
        var stamp := Time.get_datetime_string_from_system(false, true).replace(":","-")
        var name := str(upd.get("name", "update")) + "_" + stamp + ".json"
        var af := FileAccess.open(UPD_DIR + "/applied/" + name, FileAccess.WRITE)
        if af != null: af.store_string(JSON.stringify(upd, "\t")); af.close()


func _is_recording() -> bool:
    var g = get_tree().root.get_node_or_null("Main")
    return g != null and g.has_method("is_recording") and g.is_recording()

func _set_version(v: String) -> void:
    var f := FileAccess.open(VERSION_FILE, FileAccess.WRITE)
    if f != null: f.store_string(v); f.close()


func _current_version() -> String:
    var f := FileAccess.open(VERSION_FILE, FileAccess.READ)
    if f == null: return "0.0.0"
    var v := f.get_as_text().strip_edges(); f.close(); return v
