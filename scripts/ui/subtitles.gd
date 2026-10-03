extends CanvasLayer
## Subtítulos: hablante + texto (cursiva para pensamientos) y texto de pantalla
## (títulos de intro, pantallas finales, créditos). Escucha a DialogueManager.

@onready var _box: Control = %SubtitleBox
@onready var _speaker: Label = %SpeakerLabel
@onready var _line: Label = %LineLabel
@onready var _screen: Label = %ScreenTextLabel

var _italic := FontVariation.new()
var _hide_timer := Timer.new()


func _ready() -> void:
	_box.hide()
	_screen.hide()
	_italic.base_font = _line.get_theme_default_font()
	_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.25, 1), Vector2.ZERO)
	_hide_timer.one_shot = true
	_hide_timer.timeout.connect(_box.hide)
	add_child(_hide_timer)
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.screen_text.connect(_on_screen_text)


func _on_node_started(_node_id: String) -> void:
	_screen.hide()


func _on_line_started(speaker: String, text: String, duration: float, thought: bool) -> void:
	_speaker.text = DialogueManager.get_speaker_name(speaker)
	_line.text = text
	if thought:
		_line.add_theme_font_override("font", _italic)
	else:
		_line.remove_theme_font_override("font")
	_box.show()
	# Holgura: si la siguiente línea llega a tiempo, este timer se reinicia.
	_hide_timer.start(duration / DialogueManager.speed_scale + 0.15)


func _on_screen_text(lines: Array, _node_id: String) -> void:
	_screen.text = "\n".join(PackedStringArray(lines))
	_screen.show()
