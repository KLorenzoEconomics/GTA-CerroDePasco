extends Node
## Flujo de la misión: INTRO -> TERMINAL -> TAXI -> PARAGSHA -> NEGOTIATION -> ENDING -> EPILOGUE -> CREDITS.
## Sobrevive a los cambios de escena. Mantiene objetivo, prompt, bloqueos del jugador,
## mapa de input y la pantalla de carga.

enum State { INTRO, TERMINAL, TAXI, PARAGSHA, NEGOTIATION, ENDING, EPILOGUE, CREDITS }

signal state_changed(new_state: int, old_state: int)
signal objective_changed(text: String)
signal prompt_changed(is_shown: bool, text: String)
signal transition_started(scene_path: String, target_state: int)
signal vision_changed(active: bool)

const MAIN_MENU := "res://scenes/MainMenu.tscn"
## Escena donde vive cada estado. CREDITS se queda donde esté.
const STATE_SCENES := {
	State.INTRO: "res://scenes/Terminal.tscn",
	State.TERMINAL: "res://scenes/Terminal.tscn",
	State.TAXI: "res://scenes/Taxi.tscn",
	State.PARAGSHA: "res://scenes/Paragsha.tscn",
	State.NEGOTIATION: "res://scenes/Paragsha.tscn",
	State.ENDING: "res://scenes/Paragsha.tscn",
	State.EPILOGUE: "res://scenes/Dawn.tscn",
}
const OBJECTIVES := {
	State.TERMINAL: "Toma un taxi a Paragsha",
	State.PARAGSHA: "Reúnete con Lourdes Ccanto",
	State.NEGOTIATION: "Logra un acuerdo antes de las 6:00 a.m.",
}
## Nodo que arranca al entrar a un estado. El del epílogo depende del final (ver _entry_node_for).
const ENTRY_NODES := {State.INTRO: "INTRO_00"}
## Al terminar el nodo (clave) se pasa al estado (valor).
const NODE_TRANSITIONS := {
	"INTRO_LLAMADA_LUCIA": State.TERMINAL,
	"TERM_TAXI": State.TAXI,
	"TAXI_LLEGADA": State.PARAGSHA,
	"PAR_LOURDES": State.NEGOTIATION,
	"END_VERDADERO": State.EPILOGUE,
	"END_PAZFRIA": State.EPILOGUE,
	"END_APAGADA": State.EPILOGUE,
	"END_ORGULLO": State.EPILOGUE,
	"VALIO_LA_PENA": State.CREDITS,
}
const LOADING_TITLES := {
	State.INTRO: "CERRO DE PASCO",
	State.PARAGSHA: "PARAGSHA",
	State.EPILOGUE: "PASCO, 6:00 A.M.",
}
const UI_SCENES := [
	"res://scenes/ui/Subtitles.tscn",
	"res://scenes/ui/PhoneCall.tscn",
	"res://scenes/ui/ZoomView.tscn",
	"res://scenes/ui/Stakes.tscn",
	"res://scenes/ui/Choices.tscn",
	"res://scenes/ui/HUD.tscn",
	"res://scenes/ui/WorthIt.tscn",
]

var state: int = State.INTRO
var objective := ""
var loading_seconds := 3.0
## La Visión de Equilibrio está activa (la pone EquilibriumVision).
var vision_active := false
## Bloqueos del jugador: cinemática (intro) y opciones en pantalla.
var cinematic_lock := false
var choice_lock := false

var _pending_state := -1
var _transitioning := false
var _hud: Node
var _fade: ColorRect
var _loading_label: Label


func _ready() -> void:
	_setup_input()
	_setup_loading_layer()
	for path in UI_SCENES:
		if ResourceLoader.exists(path):
			var ui: Node = (load(path) as PackedScene).instantiate()
			add_child(ui)
			if path.ends_with("HUD.tscn"):
				_hud = ui
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.choices_presented.connect(func(_c: Array, _t: float) -> void: choice_lock = true)
	DialogueManager.choice_made.connect(func(_c: Dictionary, _n: String) -> void: choice_lock = false)
	set_hud_visible(false)


func is_player_locked() -> bool:
	return cinematic_lock or choice_lock or _transitioning


# ---------- HUD ----------

func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)


func show_prompt(text: String) -> void:
	prompt_changed.emit(true, text)


func hide_prompt() -> void:
	prompt_changed.emit(false, "")


func set_hud_visible(value: bool) -> void:
	if _hud != null:
		_hud.visible = value


func set_vision_active(value: bool) -> void:
	if vision_active != value:
		vision_active = value
		vision_changed.emit(value)


# ---------- Flujo ----------

func start_new_game() -> void:
	ConsequenceManager.reset()
	_transition(STATE_SCENES[State.INTRO], State.INTRO)


func go_main_menu() -> void:
	_pending_state = -1
	_transition(MAIN_MENU, State.INTRO)


## Cambia de estado. Si el estado vive en otra escena, hace la transición con pantalla de carga.
func set_state(new_state: int) -> void:
	if new_state == state:
		return
	var path: String = STATE_SCENES.get(new_state, "")
	var scene := get_tree().current_scene
	var current_path := scene.scene_file_path if scene != null else ""
	if path != "" and path != current_path:
		_transition(path, new_state)
	else:
		_enter_state(new_state, true)


## Lo llama cada nivel en su _ready. Aplica el estado pendiente de una transición,
## o el estado por defecto del nivel (para ejecutar la escena sola desde el editor).
func level_loaded(default_state: int, show_hud := true) -> void:
	var target := default_state
	if _pending_state >= 0:
		target = _pending_state
		_pending_state = -1
	var test_node := _get_test_node()
	if test_node != "":
		target = State.TERMINAL
	set_vision_active(false)
	set_hud_visible(show_hud)
	_enter_state(target, test_node == "")
	if test_node != "":
		await get_tree().create_timer(0.5).timeout
		print("GameFlow: prueba de nodo '%s'" % test_node)
		DialogueManager.play_node(test_node)


func _entry_node_for(new_state: int) -> String:
	if new_state == State.EPILOGUE:
		# "END_APAGADA" -> "PASCO_APAGADA": cada final tiene su propia cinemática
		return "PASCO_" + ConsequenceManager.get_ending_or_default().trim_prefix("END_")
	return ENTRY_NODES.get(new_state, "")


func _enter_state(new_state: int, play_entry: bool) -> void:
	var old := state
	state = new_state
	cinematic_lock = (new_state == State.INTRO)
	set_objective(OBJECTIVES.get(new_state, ""))
	state_changed.emit(new_state, old)
	var entry := _entry_node_for(new_state)
	if play_entry and entry != "":
		DialogueManager.play_node(entry)


func _on_node_finished(node_id: String) -> void:
	if node_id == "CREDITS":
		go_main_menu()
	elif NODE_TRANSITIONS.has(node_id):
		set_state(NODE_TRANSITIONS[node_id])


func _on_choice_made(choice: Dictionary, _node_id: String) -> void:
	# Cualquier elección que lleve a un final entra al estado ENDING.
	if str(choice.get("next", "")).begins_with("END_"):
		set_state(State.ENDING)


func _transition(scene_path: String, target_state: int) -> void:
	if _transitioning:
		return
	_transitioning = true
	transition_started.emit(scene_path, target_state)
	DialogueManager.stop_dialogue()
	hide_prompt()
	_loading_label.text = LOADING_TITLES.get(target_state, "") if scene_path != MAIN_MENU else ""

	var fade_in := create_tween().set_parallel(true)
	fade_in.tween_property(_fade, "color:a", 1.0, 0.5)
	fade_in.tween_property(_loading_label, "modulate:a", 1.0, 0.5)
	await fade_in.finished
	await get_tree().create_timer(loading_seconds).timeout

	_pending_state = target_state if scene_path != MAIN_MENU else -1
	choice_lock = false
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame

	var fade_out := create_tween().set_parallel(true)
	fade_out.tween_property(_fade, "color:a", 0.0, 0.6)
	fade_out.tween_property(_loading_label, "modulate:a", 0.0, 0.6)
	await fade_out.finished
	_transitioning = false


func _get_test_node() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-node="):
			return arg.get_slice("=", 1)
	return ""


# ---------- Setup ----------

func _setup_loading_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_loading_label = Label.new()
	_loading_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 64)
	_loading_label.modulate.a = 0.0
	_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_loading_label)


func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E], "vision": [KEY_Q], "qte_press": [KEY_SPACE],
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode: int in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode as Key
			InputMap.action_add_event(action, ev)
