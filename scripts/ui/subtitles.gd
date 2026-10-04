extends CanvasLayer
## Subtítulos: retrato del hablante + nombre + texto (cursiva para pensamientos), línea de traducción
## en lenguaje simple (solo mientras la Visión está activa) y texto de pantalla
## (títulos de intro, pantallas finales, créditos). Escucha a DialogueManager.

@onready var _box: Control = %SubtitleBox
@onready var _portrait_frame: Control = %PortraitFrame
@onready var _portrait: TextureRect = %Portrait
@onready var _speaker: Label = %SpeakerLabel
@onready var _line: Label = %LineLabel
@onready var _translation: Label = %TranslationLabel
@onready var _screen: Label = %ScreenTextLabel

var _italic := FontVariation.new()
var _hide_timer := Timer.new()
var _translation_text := ""


func _ready() -> void:
	_box.hide()
	_screen.hide()
	_translation.hide()
	_italic.base_font = _line.get_theme_default_font()
	_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.25, 1), Vector2.ZERO)
	_hide_timer.one_shot = true
	_hide_timer.timeout.connect(_box.hide)
	add_child(_hide_timer)
	DialogueManager.line_started.connect(_on_line_started)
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
	_speaker.text = DialogueManager.get_speaker_name(speaker)
	_line.text = text
	if thought:
		_line.add_theme_font_override("font", _italic)
	else:
		_line.remove_theme_font_override("font")

	# Retrato junto al subtítulo. En una llamada, el retrato del que llama ya está en su propia interfaz.
	var portrait := DialogueManager.get_portrait(speaker)
	var on_call_ui := speaker != "" and speaker == DialogueManager.current_call_caller
	_portrait.texture = portrait
	_portrait_frame.visible = portrait != null and not on_call_ui

	_box.show()
	# Holgura: si la siguiente línea llega a tiempo, este timer se reinicia.
	_hide_timer.start(duration / DialogueManager.speed_scale + 0.15)


func _on_screen_text(lines: Array, _node_id: String) -> void:
	_screen.text = "\n".join(PackedStringArray(lines))
	_screen.show()


func _set_translation(text: String) -> void:
	_translation_text = text
	_refresh_translation()


func _refresh_translation() -> void:
	_translation.text = _translation_text
	_translation.visible = GameFlow.vision_active and _translation_text != ""
