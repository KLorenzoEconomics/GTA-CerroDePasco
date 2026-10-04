extends CanvasLayer
## Interfaz de llamada estilo GTA: retrato, nombre y cargo de quien llama.
## "LLAMADA ENTRANTE…" mientras suena -> "EN LLAMADA 00:07" -> "LLAMADA FINALIZADA".
## Se activa con los nodos de Dialogues.json que tienen  "call": {"caller": "LUCIA", "ring": 2.5}.

const WIDTH := 380.0
const SHOWN_LEFT := 24.0
const HIDDEN_LEFT := -440.0
const RINGING_COLOR := Color(1.0, 0.85, 0.3)
const CONNECTED_COLOR := Color(0.45, 0.95, 0.55)
const ENDED_COLOR := Color(0.9, 0.5, 0.45)

@onready var _panel: Control = %CallPanel
@onready var _portrait_frame: Control = %CallPortraitFrame
@onready var _portrait: TextureRect = %CallPortrait
@onready var _name: Label = %CallName
@onready var _role: Label = %CallRole
@onready var _status: Label = %CallStatus
@onready var _clock: Label = %CallTimer

var _node_id := ""
var _connected := false
var _elapsed := 0.0
var _slide: Tween
var _pulse: Tween


func _ready() -> void:
	_panel.hide()
	DialogueManager.call_started.connect(_on_call_started)
	DialogueManager.call_connected.connect(_on_call_connected)
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.dialogue_stopped.connect(_hide_now)


func _process(delta: float) -> void:
	if _connected:
		_elapsed += delta
		_clock.text = "%02d:%02d" % [floori(_elapsed / 60.0), int(_elapsed) % 60]


func _on_call_started(caller: String, node_id: String) -> void:
	if DialogueManager.fast_forward:
		return
	_node_id = node_id
	_connected = false
	_elapsed = 0.0
	_portrait.texture = DialogueManager.get_portrait(caller)
	_name.text = DialogueManager.get_speaker_name(caller)
	_role.text = DialogueManager.get_speaker_role(caller)
	_status.text = "LLAMADA ENTRANTE…"
	_status.add_theme_color_override("font_color", RINGING_COLOR)
	_clock.text = ""
	_panel.show()
	_set_left(HIDDEN_LEFT)
	_kill_tweens()
	_slide = create_tween()
	_slide.tween_method(_set_left, HIDDEN_LEFT, SHOWN_LEFT, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulse = create_tween().set_loops()  # el retrato "late" mientras suena
	_pulse.tween_property(_portrait_frame, "modulate:a", 0.45, 0.35)
	_pulse.tween_property(_portrait_frame, "modulate:a", 1.0, 0.35)


func _on_call_connected(node_id: String) -> void:
	if node_id != _node_id:
		return
	_connected = true
	_elapsed = 0.0
	if _pulse:
		_pulse.kill()
	_portrait_frame.modulate.a = 1.0
	_status.text = "EN LLAMADA"
	_status.add_theme_color_override("font_color", CONNECTED_COLOR)


func _on_node_started(node_id: String) -> void:
	if node_id != _node_id and _panel.visible:
		_hide_now()


func _on_node_finished(node_id: String) -> void:
	if node_id != _node_id or not _panel.visible:
		return
	_connected = false
	_status.text = "LLAMADA FINALIZADA"
	_status.add_theme_color_override("font_color", ENDED_COLOR)
	_kill_tweens()
	_slide = create_tween()
	_slide.tween_interval(1.0)
	_slide.tween_method(_set_left, SHOWN_LEFT, HIDDEN_LEFT, 0.3)
	_slide.tween_callback(_panel.hide)


## Desliza la tarjeta moviendo sus offsets (en un Control anclado, `position` calcula mal el tamaño).
func _set_left(left: float) -> void:
	_panel.offset_left = left
	_panel.offset_right = left + WIDTH


func _hide_now() -> void:
	_kill_tweens()
	_connected = false
	_node_id = ""
	_panel.hide()


func _kill_tweens() -> void:
	if _slide:
		_slide.kill()
	if _pulse:
		_pulse.kill()
	_portrait_frame.modulate.a = 1.0
