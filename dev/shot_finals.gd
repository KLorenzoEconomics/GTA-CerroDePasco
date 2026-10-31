extends Node
## Capturas de las tarjetas de los finales del menú (NO headless): "FINAL X/4 DESBLOQUEADO", la ventana de progreso al pulsar JUGAR (con pistas) y el menú.
## Ejecutar:  Godot --path . --resolution 1280x720 res://dev/ShotFinals.tscn -- --out=<carpeta>

const RaceSave := preload("res://scripts/race/race_save.gd")
var _out := "res://_shots"


func _ready() -> void:
	await get_tree().process_frame  # (la raíz aún está armando sus hijos)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	RaceSave.path = "user://shot_finals_progress.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RaceSave.path))
	GameFlow.loading_seconds = 0.1
	# 0/4: la ventana de progreso de la primera vez
	var first: Control = await _menu()
	first._on_pressed("play")
	await get_tree().create_timer(1.6).timeout
	_shot("0_progreso_0de4")
	first.free()
	# 1/4: tarjeta de logro, menú con el cuadro y progreso al pulsar JUGAR
	RaceSave.record_ending("END_PAZFRIA")
	var menu: Control = await _menu()
	await get_tree().create_timer(2.0).timeout
	_shot("1_logro_1de4")
	menu._on_card_finished(true, 0)
	await get_tree().create_timer(0.6).timeout
	_shot("2_menu_con_finales")
	menu._on_pressed("play")
	await get_tree().create_timer(1.6).timeout
	_shot("3_progreso_1de4")
	menu.get_node("FinalsCard")._select_hint("END_APAGADA")
	await get_tree().process_frame
	_shot("3b_pista")
	menu.free()
	# 2/4 (el progreso con más trucos) y 4/4 (carrera desbloqueada)
	RaceSave.record_ending("END_APAGADA")
	RaceSave.clear_pending()
	menu = await _menu()
	menu._on_pressed("play")
	await get_tree().create_timer(1.6).timeout
	menu.get_node("FinalsCard")._select_hint("END_PAZFRIA")
	await get_tree().process_frame
	_shot("4_progreso_2de4")
	menu.free()
	RaceSave.record_ending("END_ORGULLO")
	RaceSave.record_ending("END_VERDADERO")
	RaceSave.clear_pending()
	RaceSave.record_ending("END_VERDADERO")  # (ya estaba: no cambia nada) 
	var card := load("res://scripts/race/finals_card.gd").new() as Control
	card.mode = 0
	card.ending = "END_VERDADERO"
	get_tree().root.add_child(card)
	await get_tree().create_timer(2.0).timeout
	_shot("5_logro_4de4")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RaceSave.path))
	get_tree().quit()


func _menu() -> Control:
	var menu: Control = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(menu)  # como la escena real: hija directa de la ventana
	get_tree().current_scene = menu
	await get_tree().process_frame
	return menu


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/finales_%s.png" % [_out, name])
