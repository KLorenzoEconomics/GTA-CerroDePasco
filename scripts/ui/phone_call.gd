extends CanvasLayer
## Interfaz de llamada estilo GTA: retrato, nombre y cargo de quien llama.
## "LLAMADA ENTRANTE…" mientras suena -> "EN LLAMADA 00:07" -> "LLAMADA FINALIZADA".
## Se activa con los nodos de Dialogues.json que tienen  "call": {"caller": "LUCIA", "ring": 2.5}.

## Medidas de la hoja (reference/ui/, unidades del proyecto): tarjeta de 279×77 con el retrato a ras, a 54 px del borde.
const WIDTH := 279.0
const TOP := 237.0
const PORTRAIT_SIZE := Vector2(79, 77)
const SHOWN_LEFT := 54.0
const HIDDEN_LEFT := -340.0
const RINGING_COLOR := UiStyle.NAME_RED
const CONNECTED_COLOR := UiStyle.GREEN
const ENDED_COLOR := UiStyle.RED

@onready var _panel: Control = %CallPanel
@onready var _portrait_frame: Control = %CallPortraitFrame
@onready var _portrait: TextureRect = %CallPortrait
@onready var _name: Label = %CallName
@onready var _role: Label = %CallRole
@onready var _status: Label = %CallStatus
@onready var _clock: Label = %CallTimer

var _icon: UiIcon
var _node_id := ""
var _connected := false
var _elapsed := 0.0
var _slide: Tween
var _pulse: Tween


func _ready() -> void:
	_apply_style()
	_panel.hide()
	DialogueManager.call_started.connect(_on_call_started)
	DialogueManager.call_connected.connect(_on_call_connected)
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.dialogue_stopped.connect(_hide_now)


## Aspecto de la hoja: fondo oscuro con barra naranja a la izquierda, retrato a ras, nombre en Barlow Condensed Bold,
## cargo en Barlow normal y el estado ("LLAMADA ENTRANTE…") en naranja con un teléfono.
func _apply_style() -> void:
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_top = TOP
	_panel.offset_bottom = TOP
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	_panel.add_theme_stylebox_override("panel", UiStyle.box(Color(0.059, 0.063, 0.086, 0.93), UiStyle.ACCENT, 4, Vector4(0, 0, 0, 0)))
	var row: HBoxContainer = _panel.get_child(0)
	row.add_theme_constant_override("separation", 0)
	var frame_box := StyleBoxEmpty.new()
	_portrait_frame.add_theme_stylebox_override("panel", frame_box)
	_portrait_frame.custom_minimum_size = PORTRAIT_SIZE
	_portrait_frame.size_flags_vertical = Control.SIZE_FILL
	_portrait.custom_minimum_size = Vector2.ZERO
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_frame.clip_contents = true

	var texts: VBoxContainer = _name.get_parent()
	var margin := MarginContainer.new()
	margin.name = "CallTexts"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 13)
	margin.add_theme_constant_override("margin_right", 10)
	row.add_child(margin)
	texts.reparent(margin)
	texts.add_theme_constant_override("separation", 1)
	UiStyle.style(_name, UiStyle.cond_bold(1.0), UiStyle.px(28), UiStyle.WHITE, 0)
	UiStyle.style(_role, UiStyle.body(), UiStyle.px(16), UiStyle.TEXT_DIM, 0)

	var status_row := HBoxContainer.new()
	status_row.name = "CallStatusRow"
	status_row.add_theme_constant_override("separation", 6)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(status_row)
	_icon = UiIcon.new("phone", RINGING_COLOR, 13.0)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_row.add_child(_icon)
	_status.reparent(status_row)
	_clock.reparent(status_row)
	UiStyle.style(_status, UiStyle.cond_semi(2.0), UiStyle.px(22), RINGING_COLOR, 0)
	UiStyle.style(_clock, UiStyle.cond_semi(2.0), UiStyle.px(22), UiStyle.WHITE, 0)


func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
	_icon.color = color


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
	_name.text = DialogueManager.get_speaker_name(caller).to_upper()
	_role.text = DialogueManager.get_speaker_card_role(caller)
	_set_status("LLAMADA ENTRANTE…", RINGING_COLOR)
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
	_set_status("EN LLAMADA", CONNECTED_COLOR)


func _on_node_started(node_id: String) -> void:
	if node_id != _node_id and _panel.visible:
		_hide_now()


func _on_node_finished(node_id: String) -> void:
	if node_id != _node_id or not _panel.visible:
		return
	_connected = false
	_set_status("LLAMADA FINALIZADA", ENDED_COLOR)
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
