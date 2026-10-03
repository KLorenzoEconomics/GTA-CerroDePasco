extends CanvasLayer
## Opciones con tiempo: botones numerados (clic o teclas 1-3) y barra que se consume.
## Al agotarse el tiempo, DialogueManager toma la opción "timeoutChoice" del JSON.

@onready var _panel: Control = %ChoicesPanel
@onready var _buttons: VBoxContainer = %ButtonBox
@onready var _time_bar: ProgressBar = %TimeBar

var _time_limit := 0.0
var _remaining := 0.0
var _open := false


func _ready() -> void:
	_panel.hide()
	DialogueManager.choices_presented.connect(_on_choices_presented)
	DialogueManager.choice_made.connect(func(_c: Dictionary, _n: String) -> void: _close())


func _on_choices_presented(choices: Array, time_limit: float) -> void:
	for child in _buttons.get_children():
		child.queue_free()
	for i in choices.size():
		var button := Button.new()
		button.text = "%d.  %s" % [i + 1, choices[i].get("text", "")]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 24)
		button.pressed.connect(DialogueManager.choose.bind(i))
		_buttons.add_child(button)
	_time_limit = time_limit
	_remaining = time_limit
	_time_bar.visible = time_limit > 0.0
	_time_bar.max_value = maxf(time_limit, 0.01)
	_time_bar.value = time_limit
	_open = true
	_panel.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if _open and _time_limit > 0.0:
		_remaining = maxf(_remaining - delta * DialogueManager.speed_scale, 0.0)
		_time_bar.value = _remaining


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey and event.pressed):
		return
	var index: int = (event as InputEventKey).keycode - KEY_1
	if index >= 0 and index < _buttons.get_child_count():
		DialogueManager.choose(index)


func _close() -> void:
	_open = false
	_panel.hide()
	if get_tree().get_first_node_in_group("player") != null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
