extends Node
## Un personaje que habla (hijo de su cuerpo: NPC o el jugador). Hace dos cosas:
##  * le da a DialogueCamera dónde está su cara (`focus_point()`) y hacia dónde mira (`front_direction()`), para el plano
##    cinematográfico sobre quien habla;
##  * mueve la boca mientras dice una línea suya. Un PENSAMIENTO (`thought: true` en el JSON) NO mueve la boca: se oye
##    "dentro de la cabeza" y se ve en cursiva (ver subtitles.gd y el bus de voz interior de DialogueManager).
## La boca es una caja pequeña que se arma sola sobre el nodo "Head" del cuerpo (no hace falta ponerla en la escena).

## Clave del hablante en Dialogues.json ("WILMER", "LUCIA"...).
@export var speaker_id := ""
## Altura (m) de la cara sobre el cuerpo.
@export var focus_height := 1.75
## Nodo (ruta relativa a este, p. ej. "../Visual") cuyo -Z es el frente del personaje; vacío = el cuerpo (el padre).
@export var front_node := NodePath("")
@export var has_mouth := true
## Qué tanto se abre la boca al hablar (escala vertical máxima).
@export var mouth_open_scale := 2.4

## ¿Está diciendo una línea suya ahora? (los pensamientos no cuentan: la boca queda quieta)
var speaking := false

var _mouth: MeshInstance3D
var _talk_time := 0.0


func _ready() -> void:
	add_to_group("speaker_actors")
	if has_mouth:
		_build_mouth()
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.line_ended.connect(func(_s: String) -> void: _stop_talking())
	DialogueManager.dialogue_stopped.connect(_stop_talking)
	set_process(false)


func _process(delta: float) -> void:
	_talk_time += delta
	if _mouth != null:
		# abre y cierra con ritmo de habla, nunca del todo regular
		var wave := absf(sin(_talk_time * 13.0)) * (0.65 + 0.35 * sin(_talk_time * 4.3))
		_mouth.scale.y = lerpf(0.5, mouth_open_scale, clampf(wave, 0.0, 1.0))


## Posición de la cara en el mundo.
func focus_point() -> Vector3:
	var body := get_parent() as Node3D
	return body.global_position + Vector3(0.0, focus_height, 0.0)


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
	return _mouth.scale.y if _mouth != null else 0.0


func _on_line_started(speaker: String, _text: String, _duration: float, thought: bool) -> void:
	if speaker != speaker_id or thought:
		_stop_talking()
		return
	speaking = true
	_talk_time = randf() * 3.0
	set_process(true)


func _stop_talking() -> void:
	speaking = false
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
