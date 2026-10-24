extends CanvasLayer
## Opciones con tiempo: botones numerados (clic o teclas 1-3) y barra que se consume.
## Al agotarse el tiempo, DialogueManager toma la opción "timeoutChoice" del JSON.

## Borde inferior del panel (px desde abajo). Con apuestas en pantalla baja al fondo para no tapar el ventanal de la sala.
const BOTTOM_NORMAL := -150.0
const BOTTOM_DOCKED := -24.0

@onready var _panel: Control = %ChoicesPanel
@onready var _buttons: VBoxContainer = %ButtonBox
@onready var _time_bar: ProgressBar = %TimeBar

## Panel de decisión (UI Kit 07): 430 px de ancho, filas de 50 px, rótulo "PANEL DE DECISIÓN" encima y la barra de tiempo roja en el borde
## superior; la fila resaltada lleva una banda roja a la izquierda, un fondo rojo oscuro, su número en rojo y la palabra SELECCIONADA;
## las demás, texto claro con el número gris. El resaltado sigue al ratón (la primera empieza resaltada). Las flechas no eligen: en
## la sala Nash camina mientras decide, y esas teclas son las suyas.
const PANEL_WIDTH := 430.0
const ROW_HEIGHT := 50.0
const SELECTED_BG := Color(0.9, 0.11, 0.2, 0.2)
const ROW_TEXT := Color("dcdde3")
const ROW_NUMBER := Color("6f7482")
const KICKER_COLOR := Color("9a9ca8")
var _kicker: Label
var _hint: Label
var _rows: Array[Button] = []
var _selected := 0

var _time_limit := 0.0
var _remaining := 0.0
var _open := false
var _docked := false


func _ready() -> void:
	_apply_style()
	_panel.hide()
	DialogueManager.stakes_presented.connect(func(_s: Dictionary, _n: String) -> void: _docked = true)
	DialogueManager.node_started.connect(func(_id: String) -> void: _docked = false)
	DialogueManager.choices_presented.connect(_on_choices_presented)
	DialogueManager.choice_made.connect(func(_c: Dictionary, _n: String) -> void: _close())


func _apply_style() -> void:
	_panel.offset_left = -PANEL_WIDTH / 2.0
	_panel.offset_right = PANEL_WIDTH / 2.0
	_panel.add_theme_stylebox_override("panel", UiStyle.box(Color(0.059, 0.063, 0.086, 0.9), Color(0, 0, 0, 0), 0, Vector4(0, 0, 0, 0)))
	_panel.get_child(0).add_theme_constant_override("separation", 0)
	_buttons.add_theme_constant_override("separation", 0)
	# rótulo sobre el panel y pista de teclas al pie
	_kicker = Label.new()
	_kicker.name = "Kicker"
	_kicker.text = "PANEL DE DECISIÓN"
	_kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(_kicker, UiStyle.cond_semi(3.0), UiStyle.px(17), KICKER_COLOR, 0)
	_kicker.hide()
	_panel.get_parent().add_child(_kicker)
	_hint = Label.new()
	_hint.name = "Hint"
	_hint.text = "1  2  3 atajo  ·  clic para elegir"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_constant_override("margin_left", 12)
	UiStyle.style(_hint, UiStyle.body(), UiStyle.px(19), Color("9a9ca8"), 0)
	var hint_pad := MarginContainer.new()
	hint_pad.add_theme_constant_override("margin_left", 20)
	hint_pad.add_theme_constant_override("margin_top", 8)
	hint_pad.add_theme_constant_override("margin_bottom", 10)
	hint_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_pad.add_child(_hint)
	_panel.get_child(0).add_child(hint_pad)
	# barra de tiempo: línea roja fina sobre un riel tenue
	_time_bar.custom_minimum_size = Vector2(0, 4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.ORANGE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.14)
	_time_bar.add_theme_stylebox_override("fill", fill)
	_time_bar.add_theme_stylebox_override("background", track)


func _on_choices_presented(choices: Array, time_limit: float) -> void:
	for child in _buttons.get_children():
		child.queue_free()
	_rows.clear()
	_selected = 0
	for i in choices.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, ROW_HEIGHT)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(DialogueManager.choose.bind(i))
		button.mouse_entered.connect(_select.bind(i))
		var row := HBoxContainer.new()
		row.name = "Row"
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 0)
		var number := Label.new()
		number.name = "Number"
		number.text = str(i + 1)
		number.custom_minimum_size = Vector2(24, 0)
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var text := Label.new()
		text.name = "Text"
		text.text = str(choices[i].get("text", ""))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 18)
		pad.add_theme_constant_override("margin_right", 14)
		var tag := Label.new()
		tag.name = "Tag"
		tag.text = "SELECCIONADA"
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiStyle.style(tag, UiStyle.cond_bold(3.0), UiStyle.px(17), UiStyle.WHITE, 0)
		row.add_child(number)
		row.add_child(text)
		row.add_child(tag)
		pad.add_child(row)
		button.add_child(pad)
		_buttons.add_child(button)
		_rows.append(button)
	_refresh_rows()
	_panel.offset_bottom = BOTTOM_DOCKED if _docked else BOTTOM_NORMAL
	_panel.offset_top = _panel.offset_bottom - 10.0  # el alto lo da el contenido (crece hacia arriba)
	_time_limit = time_limit
	_remaining = time_limit
	_time_bar.visible = time_limit > 0.0
	_time_bar.max_value = maxf(time_limit, 0.01)
	_time_bar.value = time_limit
	_open = true
	_panel.show()
	_kicker.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _select(index: int) -> void:
	if index != _selected:
		_selected = index
		Sfx.play("ui_click", -12.0)
		_refresh_rows()


## Fila resaltada: fondo naranja tenue, banda naranja a la izquierda, número naranja y texto blanco.
func _refresh_rows() -> void:
	for i in _rows.size():
		var selected := i == _selected
		var sb := UiStyle.box(SELECTED_BG if selected else Color(0, 0, 0, 0), UiStyle.ACCENT if selected else Color(0, 0, 0, 0), 4, Vector4(0, 0, 0, 0))
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			_rows[i].add_theme_stylebox_override(state, sb)
		UiStyle.style(_rows[i].get_child(0).get_node("Row/Number"),
				UiStyle.cond_bold(), UiStyle.px(34), UiStyle.ACCENT if selected else ROW_NUMBER, 0)
		UiStyle.style(_rows[i].get_child(0).get_node("Row/Text"), UiStyle.cond_semi(), UiStyle.px(30),
				UiStyle.WHITE if selected else ROW_TEXT, 0)
		(_rows[i].get_child(0).get_node("Row/Tag") as Label).visible = selected


func _process(delta: float) -> void:
	if _open and _kicker != null:  # el rótulo va pegado sobre el borde del panel
		_kicker.position = Vector2(_panel.global_position.x, _panel.global_position.y - _kicker.size.y - 6.0)
	if _open and _time_limit > 0.0:
		var before := ceili(_remaining)
		_remaining = maxf(_remaining - delta * DialogueManager.speed_scale, 0.0)
		_time_bar.value = _remaining
		if ceili(_remaining) < before and _remaining > 0.0 and _remaining <= 3.0:
			Sfx.play("ui_tick", -8.0)  # los últimos tres segundos suenan como un reloj


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey and event.pressed):
		return
	if (event as InputEventKey).echo:
		return
	var keycode := (event as InputEventKey).keycode
	var index: int = (keycode - KEY_KP_1) if keycode >= KEY_KP_1 and keycode <= KEY_KP_9 else keycode - KEY_1  # fila de números o teclado numérico
	if index >= 0 and index < _buttons.get_child_count():
		DialogueManager.choose(index)


func _close() -> void:
	_open = false
	_panel.hide()
	if _kicker != null:
		_kicker.hide()
	if get_tree().get_first_node_in_group("player") != null and not GameFlow.is_map_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
