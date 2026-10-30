extends Area3D
## Punto de interacción: anticuchera, quiosco, taxi, Lourdes... y triggers automáticos
## (TERM_JALADORES). Al entrar el jugador muestra el prompt y, al pulsar E, reproduce el
## nodo de diálogo. Con auto_trigger lo reproduce al entrar (una sola vez).
## Necesita un CollisionShape3D hijo.

signal interacted(player: Node3D)

## Variante del nodo cuando el jugador llega tarde (ver MissionClock): PAR_LOURDES -> PAR_LOURDES_TARDE.
const LATE_SUFFIX := "_TARDE"

@export var dialogue_node := ""
@export var prompt_text := "Interactuar"
## Dispara solo al entrar al volumen (jaladores). Siempre es de un solo uso.
@export var auto_trigger := false
@export var single_use := false
## Si no está vacío, reemplaza el objetivo del HUD al interactuar.
@export var objective_on_interact := ""
## Nodos de diálogo en curso que este disparo automático puede cortar (con un fundido de la voz y del subtítulo) para empezar ya, en vez
## de esperar a que terminen: los mineros de la entrada al entrar a la oficina, para que Lourdes reciba a Nash de inmediato.
@export var interrupts: PackedStringArray = []

var _player: Node3D = null
var _consumed := false
var _retry := Timer.new()
var _cutting := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # el jugador vive en la capa 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_retry.wait_time = 0.5
	_retry.timeout.connect(_try_auto_trigger)
	add_child(_retry)


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or auto_trigger or not event.is_action_pressed("interact"):
		return
	if DialogueManager.is_playing() or GameFlow.is_player_locked() or (_consumed and single_use):
		return
	get_viewport().set_input_as_handled()
	_fire()


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or _consumed and (single_use or auto_trigger):
		return
	_player = body
	if auto_trigger:
		_try_auto_trigger()
		if not _consumed:
			_retry.start()  # había otro diálogo en curso: reintentar mientras el jugador siga dentro
		return
	GameFlow.show_prompt(prompt_text)


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	_player = null
	_retry.stop()
	GameFlow.hide_prompt()


func _try_auto_trigger() -> void:
	if _player == null or _consumed:
		_retry.stop()
		return
	if DialogueManager.is_playing():
		if interrupts.has(DialogueManager.current_node_id) and not _cutting:
			_cut_then_fire()
		return
	_retry.stop()
	_fire()


## Baja la voz del diálogo que estorba y arranca el nuestro apenas queda libre.
func _cut_then_fire() -> void:
	_cutting = true
	await DialogueManager.fade_out_dialogue()
	_cutting = false
	if _player != null and not _consumed and not DialogueManager.is_playing():
		_retry.stop()
		_fire()


func _fire() -> void:
	_consumed = true
	if not auto_trigger:
		Sfx.play("interact", -8.0)
	GameFlow.hide_prompt()
	var node_id := dialogue_node
	# Si el reloj pasó el límite (10:30 p.m.) y existe la variante <NODO>_TARDE, se reproduce esa (Lourdes comenta la demora)
	if node_id != "" and MissionClock.is_late() and DialogueManager.has_node_id(node_id + LATE_SUFFIX):
		node_id += LATE_SUFFIX
	if node_id != "":
		DialogueManager.play_node(node_id)
		if not auto_trigger and not single_use:
			# al terminar, si el jugador sigue aquí vuelve el aviso (si no, E parecía "no responder" hasta salir y volver a entrar)
			DialogueManager.node_finished.connect(_restore_prompt, CONNECT_ONE_SHOT)
	if objective_on_interact != "":
		GameFlow.set_objective(objective_on_interact)
	interacted.emit(_player)


func _restore_prompt(_node_id: String = "") -> void:
	if _player != null and is_inside_tree() and not DialogueManager.is_playing():
		GameFlow.show_prompt(prompt_text)
