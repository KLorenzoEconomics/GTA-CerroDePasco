extends CanvasLayer
## Subtítulos: retrato del hablante + nombre + texto (los pensamientos: cursiva, otro color y "piensa" junto al nombre), línea de traducción
## en lenguaje simple (solo mientras la Visión está activa) y texto de pantalla
## (títulos de intro, pantallas finales, créditos). Escucha a DialogueManager.

@onready var _box: Control = %SubtitleBox
@onready var _portrait_frame: Control = %PortraitFrame
@onready var _portrait: TextureRect = %Portrait
@onready var _speaker: Label = %SpeakerLabel
@onready var _line: Label = %LineLabel
@onready var _translation: Label = %TranslationLabel
@onready var _screen: Label = %ScreenTextLabel

## Un pensamiento no se confunde con una frase dicha: cursiva, violeta pálido y el retrato apagado.
const THOUGHT_COLOR := Color(0.82, 0.74, 1.0)
const THOUGHT_NAME_COLOR := Color(0.72, 0.64, 0.95)
const THOUGHT_PORTRAIT := Color(0.8, 0.75, 1.0, 0.85)

var _italic := FontVariation.new()
var _hide_timer := Timer.new()
var _translation_text := ""
var _speaker_color := Color.WHITE
var _line_color := Color.WHITE


func _ready() -> void:
	_box.hide()
	_screen.hide()
	_translation.hide()
	_italic.base_font = _line.get_theme_default_font()
	_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.25, 1), Vector2.ZERO)
	_speaker_color = _speaker.get_theme_color("font_color")
	_line_color = _line.get_theme_color("font_color")
	_hide_timer.one_shot = true
	_hide_timer.timeout.connect(_box.hide)  # respaldo: si nadie avisa que la línea terminó
	add_child(_hide_timer)
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.line_ended.connect(_on_line_ended)
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(func(_id: String) -> void: _set_translation(""))
	DialogueManager.dialogue_stopped.connect(_on_dialogue_stopped)
	DialogueManager.screen_text.connect(_on_screen_text)
	DialogueManager.translation_changed.connect(func(text: String, _id: String) -> void: _set_translation(text))
	GameFlow.vision_changed.connect(func(_active: bool) -> void: _refresh_translation())
	DialogueManager.fast_forward_changed.connect(_on_fast_forward)


func _on_node_started(_node_id: String) -> void:
	_screen.hide()


func _on_dialogue_stopped() -> void:
	_screen.hide()
	_box.hide()
	_set_translation("")


func _on_fast_forward(active: bool) -> void:
	if active:  # saltando una cinemática: nada de subtítulos parpadeando
		_box.hide()
		_screen.hide()
		_set_translation("")


func _on_line_started(speaker: String, text: String, duration: float, thought: bool) -> void:
	if DialogueManager.fast_forward:
		return
	_speaker.text = DialogueManager.get_speaker_name(speaker) + (" · piensa" if thought else "")
	_line.text = text
	apply_thought_style(thought)

	# Retrato junto al subtítulo. En una llamada, el retrato del que llama ya está en su propia interfaz.
	var portrait := DialogueManager.get_portrait(speaker)
	var on_call_ui := speaker != "" and speaker == DialogueManager.current_call_caller
	_portrait.texture = portrait
	_portrait_frame.visible = portrait != null and not on_call_ui

	_box.show()
	# El subtítulo dura exactamente lo que dura la línea (su audio): DialogueManager avisa con line_ended. El temporizador
	# es solo un respaldo, un poco más largo, por si la línea se corta sin aviso.
	_hide_timer.start(duration / DialogueManager.speed_scale + 0.5)


func _on_line_ended(_speaker_id: String) -> void:
	_box.hide()
	_hide_timer.stop()


## Pensamiento = cursiva + otro color (nombre, texto y retrato); frase dicha = estilo normal.
func apply_thought_style(thought: bool) -> void:
	if thought:
		_line.add_theme_font_override("font", _italic)
	else:
		_line.remove_theme_font_override("font")
	_line.add_theme_color_override("font_color", THOUGHT_COLOR if thought else _line_color)
	_speaker.add_theme_color_override("font_color", THOUGHT_NAME_COLOR if thought else _speaker_color)
	_portrait_frame.modulate = THOUGHT_PORTRAIT if thought else Color.WHITE


func _on_screen_text(lines: Array, _node_id: String) -> void:
	_screen.text = "\n".join(PackedStringArray(lines))
	_screen.show()


func _set_translation(text: String) -> void:
	_translation_text = text
	_refresh_translation()


func _refresh_translation() -> void:
	_translation.text = _translation_text
	_translation.visible = GameFlow.vision_active and _translation_text != ""
