extends Node
## Qué Lucía ve el jugador: la del inicio (chaleco naranja) hasta que llega a un final y la nueva desde la partida siguiente.
## Prueba: sin progreso es la del inicio (Paragsha, epílogo y altura de su cara); al llegar a un final sigue siéndolo hasta que empieza
## otra partida; con el progreso guardado es la nueva; y la carrera siempre usa la nueva.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestLuciaLook.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const LuciaLook := preload("res://scripts/lucia_look.gd")
const SAVE := "user://test_lucia_look.cfg"


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	DialogueManager.voice_enabled = false
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	LuciaLook.path = SAVE

	# 1. Primera partida: la del inicio
	LuciaLook.begin_run()
	if LuciaLook.use_new() or LuciaLook.scene_path() != LuciaLook.OLD_SCENE:
		return _fail("sin progreso debía ser la Lucía del inicio")
	var first := await _paragsha_lucia(stage)
	if first.is_empty():
		return _fail("Paragsha no trae a Lucía")
	if first["scene"] != LuciaLook.OLD_SCENE or first["character_id"] != "lucia" or not is_equal_approx(first["focus"], LuciaLook.FACE_HEIGHT_OLD):
		return _fail("en la primera partida Lucía debía ser la del inicio con su altura de cámara (%s)" % [first])
	if not first["actor_model"]:
		return _fail("el SpeakerActor de la Lucía del inicio debía apuntar a su modelo actual (si no, no hace gestos al hablar)")
	for anim: String in ["idle", "talk", "walk", "argue", "phone"]:
		if not first["anims"].has(anim):
			return _fail("a la Lucía del inicio le falta la animación %s" % anim)

	# 2. Llegar a un final no le cambia la Lucía a la partida en curso
	LuciaLook.mark_completed()
	if not LuciaLook.completed_once():
		return _fail("llegar a un final debía quedar guardado")
	if LuciaLook.use_new():
		return _fail("la Lucía de la partida en curso no debía cambiar al llegar al final")

	# 3. La partida siguiente: la nueva
	LuciaLook.begin_run()
	if not LuciaLook.use_new() or LuciaLook.scene_path() != LuciaLook.NEW_SCENE:
		return _fail("después de un final debía ser la Lucía nueva")
	var second := await _paragsha_lucia(stage)
	if second["scene"] != LuciaLook.NEW_SCENE or second["character_id"] != "lucia" or not is_equal_approx(second["focus"], LuciaLook.FACE_HEIGHT_NEW):
		return _fail("en la segunda partida Lucía debía ser la nueva con su altura de cámara (%s)" % [second])
	if not second["actor_model"]:
		return _fail("el SpeakerActor de la Lucía nueva debía apuntar a su modelo")
	for anim: String in ["idle", "talk", "walk", "argue", "phone", "drive"]:
		if not second["anims"].has(anim):
			return _fail("a la Lucía nueva le falta la animación %s" % anim)

	# 4. El epílogo toma la Lucía de la partida y la carrera siempre lleva a la nueva
	if not FileAccess.get_file_as_string("res://scripts/dawn.gd").contains("LuciaLook.scene_path()"):
		return _fail("el epílogo debía tomar la Lucía de la partida (LuciaLook.scene_path())")
	var race_source := FileAccess.get_file_as_string("res://scripts/race/race_level.gd")
	if not race_source.contains('const DRIVER_MODEL := "lucia"'):
		return _fail("la carrera debía usar la Lucía nueva (scenes/models/lucia.scn)")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	LuciaLook.path = LuciaLook.DEFAULT_PATH
	print("PASS  Lucía: la del inicio en la primera partida (Paragsha y epílogo), la nueva desde la segunda y en la carrera; altura de cámara de cada una")
	get_tree().quit(0)


## Arma Paragsha y devuelve qué modelo de Lucía trae: {"scene", "character_id", "focus", "anims"}.
func _paragsha_lucia(stage: Node) -> Dictionary:
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	var model := level.get_node_or_null("Sala/Lucia/Model") as CharacterModel
	var actor := level.get_node_or_null("Sala/Lucia/SpeakerActor")
	var result := {}
	if model != null and actor != null:
		result = {"scene": model.scene_file_path, "character_id": model.character_id, "focus": float(actor.get("focus_height")),
			"anims": Array(model.player.get_animation_list()), "actor_model": actor.call("model") == model}
	level.queue_free()
	await get_tree().process_frame
	return result


func _fail(reason: String) -> void:
	print("FAIL  Lucía: ", reason)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	LuciaLook.path = LuciaLook.DEFAULT_PATH
	get_tree().quit(1)
