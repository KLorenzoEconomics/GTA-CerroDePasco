extends CanvasLayer
## Menú de pausa (Esc durante la partida): REANUDAR, OPCIONES, MENÚ PRINCIPAL y SALIR DEL JUEGO. Lo crea GameFlow.
## Pausa de verdad: el árbol se pausa (nodos, temporizadores `Timer`, animaciones, audio de la escena, voces y música) y `Engine.time_scale`
## baja a 0 (las cinemáticas por fotograma y los `create_timer` de los niveles no avanzan); los efectos de Sfx se detienen con `Sfx.set_paused`.
## Al reanudar todo vuelve como estaba (incluida la escala de tiempo, que el "facto" de Nash baja a 0.7, y el ratón capturado).
## No se abre en el arranque ni en el menú principal, ni durante un fundido, los créditos o con el mapa abierto.

signal opened
signal closed

const OptionsPanel := preload("res://scripts/ui/options_panel.gd")
const BLOCKED_SCENES := ["Boot.tscn", "MainMenu.tscn"]

var is_open := false
## Abre el cierre confirmado ("¿Volver al menú principal?"): qué botón lo pidió.
var confirming := ""

var _dim: ColorRect
var _panel: PanelContainer
var _column: VBoxContainer
var _buttons: Array[Button] = []
var _confirm_box: VBoxContainer
var _confirm_label: Label
var _options: Control = null
var _prev_mouse := Input.MOUSE_MODE_VISIBLE
var _prev_scale := 1.0
var _prev_paused := false
var _hint: Label


func _ready() -> void:
	name = "PauseMenu"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


# ---------------------------------------------------------------- abrir y cerrar

## ¿Se puede pausar ahora? (la partida corre y nada más tiene la pantalla)
func can_open() -> bool:
	if is_open or GameFlow.is_transitioning() or GameFlow.is_map_open():
		return false
	if GameFlow.state == GameFlow.State.CREDITS:
		return false
	var scene := get_tree().current_scene
	if scene == null:
		return false
	for blocked: String in BLOCKED_SCENES:
		if scene.scene_file_path.ends_with(blocked):
			return false
	return true


func open() -> void:
	if is_open:
		return
	is_open = true
	_prev_mouse = Input.mouse_mode
	_prev_scale = Engine.time_scale
	_prev_paused = get_tree().paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	Engine.time_scale = 0.0
	Sfx.set_paused(true)
	_freeze_audio()
	_show_main()
	visible = true
	opened.emit()


func close() -> void:
	if not is_open:
		return
	_close_options()
	is_open = false
	visible = false
	confirming = ""
	Engine.time_scale = _prev_scale
	get_tree().paused = _prev_paused
	_thaw_audio()
	Sfx.set_paused(false)
	Sfx.play("ui_click", -8.0)
	if _prev_mouse == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


## Todo lo que está sonando se calla mientras dura la pausa (la voz del diálogo en curso, la música, la radio, los motores y la lluvia de la escena) y sigue por
## donde iba al reanudar. Los subtítulos y los temporizadores del diálogo se detienen con el árbol: así la voz y el texto siguen juntos.
var _frozen_audio: Array = []


func _freeze_audio() -> void:
	_frozen_audio.clear()
	for type_name: String in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		for node: Node in get_tree().root.find_children("*", type_name, true, false):
			if node.get("playing") == true and node.get("stream_paused") == false:
				node.set("stream_paused", true)
				_frozen_audio.append(node)


func _thaw_audio() -> void:
	for node: Variant in _frozen_audio:
		if is_instance_valid(node):
			(node as Node).set("stream_paused", false)
	_frozen_audio.clear()
	GameSettings.sync_radio_mute()  # la radio pudo apagarse en OPCIONES durante la pausa


func _input(event: InputEvent) -> void:
	if is_open and GameFlow.is_fullscreen_shortcut(event):
		GameFlow.toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if not is_open or not event.is_action_pressed("ui_cancel"):
		return
	if _options != null:
		return  # Esc lo cierra el propio panel de opciones (en su _unhandled_input: aquí no se marca como atendida)
	get_viewport().set_input_as_handled()
	if confirming != "":
		_show_main()
	else:
		close()


# ---------------------------------------------------------------- pantallas

func _show_main() -> void:
	confirming = ""
	_confirm_box.visible = false
	_column.visible = true
	_hint.text = "ESC  reanudar"
	_buttons[0].grab_focus()


func _ask(kind: String) -> void:
	confirming = kind
	_column.visible = false
	_confirm_box.visible = true
	_hint.text = "ESC  volver"
	_confirm_label.text = "¿Volver al menú principal?\nSe pierde el avance de esta partida." if kind == "menu" \
			else "¿Salir del juego?\nSe pierde el avance de esta partida."
	(_confirm_box.get_node("Yes") as Button).grab_focus()


func _confirmed() -> void:
	var kind := confirming
	_prev_scale = 1.0  # el menú y las demás escenas arrancan a velocidad normal
	_prev_paused = false
	close()
	if kind == "menu":
		GameFlow.go_main_menu()
	else:
		get_tree().quit()


func _open_options() -> void:
	if _options != null:
		return
	_column.visible = false
	_options = OptionsPanel.new() as Control
	_options.closed.connect(_close_options)
	add_child(_options)


func _close_options() -> void:
	if _options == null:
		return
	_options.queue_free()
	_options = null
	if is_open:
		_column.visible = true
		_buttons[1].grab_focus()


# ---------------------------------------------------------------- construcción

func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.01, 0.015, 0.03, 0.72)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(520.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.box(Color(0.058, 0.063, 0.086, 0.97), UiStyle.ACCENT, 6, Vector4(36, 26, 36, 28)))
	center.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	_panel.add_child(stack)
	var kicker := Label.new()
	kicker.text = "GRAND THEORY AUTO: CERRO DE PASCO"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(kicker, UiStyle.cond_semi(4.0), 18, UiStyle.CAPTION)
	stack.add_child(kicker)
	var title := Label.new()
	title.text = "PAUSA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(title, UiStyle.title(), UiStyle.title_px(UiStyle.px(110)), UiStyle.WHITE, 6)
	stack.add_child(title)

	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 8)
	stack.add_child(_column)
	_buttons.append(_button(_column, "REANUDAR", close))
	_buttons.append(_button(_column, "OPCIONES", _open_options))
	_buttons.append(_button(_column, "MENÚ PRINCIPAL", _ask.bind("menu")))
	_buttons.append(_button(_column, "SALIR DEL JUEGO", _ask.bind("quit")))
	for i in _buttons.size():
		_buttons[i].focus_neighbor_top = _buttons[(i + _buttons.size() - 1) % _buttons.size()].get_path()
		_buttons[i].focus_neighbor_bottom = _buttons[(i + 1) % _buttons.size()].get_path()

	_confirm_box = VBoxContainer.new()
	_confirm_box.add_theme_constant_override("separation", 12)
	_confirm_box.visible = false
	stack.add_child(_confirm_box)
	_confirm_label = Label.new()
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(_confirm_label, UiStyle.semi(), 24, UiStyle.WHITE, 0)
	_confirm_box.add_child(_confirm_label)
	var yes := _button(_confirm_box, "SÍ", _confirmed)
	yes.name = "Yes"
	var no := _button(_confirm_box, "NO, SEGUIR AQUÍ", _show_main)
	no.name = "No"
	yes.focus_neighbor_bottom = no.get_path()
	no.focus_neighbor_top = yes.get_path()

	_hint = Label.new()
	_hint.text = "ESC  reanudar"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(_hint, UiStyle.cond_semi(2.0), 18, UiStyle.TEXT_DIM, 0)
	stack.add_child(_hint)


func _button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", UiStyle.cond_semi(3.0))
	button.add_theme_font_size_override("font_size", 32)
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, UiStyle.WHITE)
	button.add_theme_stylebox_override("normal", UiStyle.box(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.18), 4, Vector4(22, 8, 22, 10)))
	button.add_theme_stylebox_override("hover", UiStyle.box(Color(0.5, 0.07, 0.12, 0.92), UiStyle.ACCENT, 4, Vector4(22, 8, 22, 10)))
	button.add_theme_stylebox_override("focus", UiStyle.box(Color(0.5, 0.07, 0.12, 0.92), UiStyle.ACCENT, 4, Vector4(22, 8, 22, 10)))
	button.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.ACCENT, UiStyle.WHITE, 4, Vector4(22, 8, 22, 10)))
	button.mouse_entered.connect(button.grab_focus)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
