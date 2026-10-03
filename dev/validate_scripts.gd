extends Node
## Carga todos los .gd de scripts/, dev/ y tests/ y falla si alguno no compila.
## Ejecutar:  Godot --headless --path . res://dev/Validate.tscn

const DIRS := ["res://scripts", "res://dev", "res://tests"]

var _failed := 0
var _checked := 0


func _ready() -> void:
	for dir in DIRS:
		_scan(dir)
	print("validate_scripts: %d scripts, %d con errores" % [_checked, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _scan(dir_path: String) -> void:
	for sub in DirAccess.get_directories_at(dir_path):
		_scan(dir_path.path_join(sub))
	for file in DirAccess.get_files_at(dir_path):
		if file.get_extension() != "gd":
			continue
		var path := dir_path.path_join(file)
		_checked += 1
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			_failed += 1
			print("  ERROR  ", path)
