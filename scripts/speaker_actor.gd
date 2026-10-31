extends Node
## Un personaje que habla (hijo de su cuerpo: NPC o el jugador). Hace dos cosas:
##  * le da a DialogueCamera dónde está su cara (`focus_point()`) y hacia dónde mira (`front_direction()`), para el plano
##    cinematográfico sobre quien habla;
##  * mueve la boca mientras dice una línea suya. Un PENSAMIENTO (`thought: true` en el JSON) NO mueve la boca: se oye
##    "dentro de la cabeza" y se ve en cursiva (ver subtitles.gd y el bus de voz interior de DialogueManager).
## La boca es una caja pequeña que se arma sola sobre el nodo "Head" del cuerpo (no hace falta ponerla en la escena).
## Si el cuerpo trae un modelo (CharacterModel: Meshy + Mixamo), no hay caja: el modelo hace su animación de hablar (o la
## que pida la línea, campo "anim" del JSON) y mantiene la pose del nodo (campo "poses").

## Clave del hablante en Dialogues.json ("WILMER", "LUCIA"...).
@export var speaker_id := ""
## Altura (m) de la cara sobre el cuerpo.
@export var focus_height := 1.75
## Nodo (ruta relativa a este, p. ej. "../Visual") cuyo -Z es el frente del personaje; vacío = el cuerpo (el padre).
@export var front_node := NodePath("")
## Ruta (relativa a este nodo) del CharacterModel cuando no cuelga del cuerpo del actor; vacío = el primero bajo el cuerpo.
@export var model_node := NodePath("")
## true = la cara se toma del hueso de la cabeza del modelo en vez de `focus_height` (personajes sentados).
@export var track_head := false
@export var has_mouth := true
## Qué tanto se abre la boca al hablar (escala vertical máxima).
@export var mouth_open_scale := 2.4

## ¿Está diciendo una línea suya ahora? (los pensamientos no cuentan: la boca queda quieta)
var speaking := false

var _mouth: MeshInstance3D
var _model: CharacterModel
var _skeleton: Skeleton3D
var _head_bone := -1
var _talk_time := 0.0


func _ready() -> void:
	add_to_group("speaker_actors")
	_model = _find_model()
	if has_mouth and _model == null:
		_build_mouth()
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.poses_changed.connect(_on_poses_changed)
	DialogueManager.line_ended.connect(func(_s: String) -> void: _stop_talking())
	DialogueManager.dialogue_stopped.connect(_stop_talking)
	set_process(false)


func _process(delta: float) -> void:
	_talk_time += delta
	if _mouth != null:
		# abre y cierra con ritmo de habla, nunca del todo regular
		var wave := absf(sin(_talk_time * 13.0)) * (0.65 + 0.35 * sin(_talk_time * 4.3))
		_mouth.scale.y = lerpf(0.5, mouth_open_scale, clampf(wave, 0.0, 1.0))


## Posición de la cara en el mundo (con `track_head`, donde está el hueso de la cabeza: sirve sentado, al volante, etc.).
func focus_point() -> Vector3:
	if track_head and _model != null:
		var head := _head_position()
		if head != Vector3.INF:
			return head
	var body := get_parent() as Node3D
	return body.global_position + Vector3(0.0, focus_height, 0.0)


func _head_position() -> Vector3:
	if _skeleton == null:
		_skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D
		if _skeleton != null:
			for i in _skeleton.get_bone_count():
				if _skeleton.get_bone_name(i).to_lower().ends_with("head"):
					_head_bone = i
	if _skeleton == null or _head_bone < 0:
		return Vector3.INF
	var pos := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone).origin
	return pos + Vector3(0.0, 0.1, 0.0)  # el hueso está en la base del cráneo: la cara queda un poco más arriba


## Hacia dónde mira (horizontal, unitario).
func front_direction() -> Vector3:
	var node: Node3D = (get_node_or_null(front_node) if not front_node.is_empty() else null) as Node3D
	if node == null:
		node = get_parent() as Node3D
	var dir := -node.global_transform.basis.z
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD


## Escala vertical actual de la boca (1 = reposo). Lo lee la prueba.
func mouth_scale() -> float:
	if _model != null:  # con modelo animado "boca abierta" = está haciendo su animación de hablar
		return 2.0 if speaking else 0.5
	return _mouth.scale.y if _mouth != null else 0.0


## El modelo animado de este personaje (null si es de blockout).
func model() -> CharacterModel:
	return _model


## Vuelve a buscar el modelo (si el nivel cambió el modelo del personaje después de que este actor arrancara: Lucía de la primera partida).
func rebind_model() -> void:
	_model = _find_model()


func _on_line_started(speaker: String, _text: String, _duration: float, thought: bool) -> void:
	if speaker != speaker_id or thought:
		_stop_talking()
		return
	speaking = true
	if _model != null:
		_model.start_line(StringName(DialogueManager.current_line_anim))
		return
	_talk_time = randf() * 3.0
	set_process(true)


func _on_poses_changed(poses: Dictionary, _node_id: String) -> void:
	if _model != null:
		_model.set_pose(StringName(str(poses.get(speaker_id, ""))))


## El modelo animado del personaje (el primer CharacterModel bajo el cuerpo), si lo tiene.
func _find_model() -> CharacterModel:
	if not model_node.is_empty():  # el modelo está en otro lado (los ocupantes del taxi, hermanos del actor)
		return get_node_or_null(model_node) as CharacterModel
	var found := get_parent().find_children("*", "CharacterModel", true, false)
	return found[0] as CharacterModel if not found.is_empty() else null


func _stop_talking() -> void:
	speaking = false
	if _model != null:
		_model.stop_line()
	set_process(false)
	if _mouth != null:
		_mouth.scale.y = 0.5


func _build_mouth() -> void:
	var head := get_parent().find_child("Head", true, false) as Node3D
	if head == null:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.1, 0.03, 0.03)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.22, 0.04, 0.05)
	material.roughness = 0.8
	_mouth = MeshInstance3D.new()
	_mouth.name = "Mouth"
	_mouth.mesh = mesh
	_mouth.material_override = material
	_mouth.position = Vector3(0.0, -0.075, -0.185)  # en la cara, hacia -Z (el frente del personaje)
	_mouth.scale.y = 0.5
	head.add_child(_mouth)
