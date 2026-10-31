extends CanvasLayer
## HUD (fiel a reference/ui/): objetivo con barra naranja, aviso de memoria con icono, reloj de la misión y Termómetro Social
## con riel degradado. El reloj avanza en tiempo de juego y se pone rojo cerca del límite de las 10:30 p.m. (ver MissionClock).

const CLOCK_NORMAL := UiStyle.WHITE
const CLOCK_WARNING := UiStyle.RED
## Márgenes y anchos (unidades del proyecto, 1280×720) tomados de la hoja.
const MARGIN := 43.0
const THERMO_WIDTH := 227.0
## El Termómetro Social (06 del UI Kit) se arma y sigue contando, pero no se muestra mientras sea false.
const SHOW_THERMOMETER := false
const KICKER_COLOR := Color("9a9ca8")

@onready var _objective: Label = %ObjectiveLabel
@onready var _prompt: Label = %PromptLabel
@onready var _thermo: ProgressBar = %ThermoBar
@onready var _memory: Label = %MemoryLabel

var _memory_tween: Tween
var _memory_row: HBoxContainer
var _clock_box: PanelContainer
var _clock_row: HBoxContainer
var _clock_frame: StyleBoxFlat
var _clock_label: Label
var _clock_caption: Label
var _clock_icon: UiIcon
var _thermo_state: Label
var _clock_shown := ""
var _side: VBoxContainer
var _remain_row: HBoxContainer
var _remain_label: Label
var _remain_value: Label
var _remain_bar: ColorRect
var _remain_back: ColorRect
var _remain_icon: UiIcon
var _minimap: MapView
var _market: MarketPanel
var _hints: HBoxContainer
var _map_hint: Control
var _think_hint: Control  # Q PENSAR: a pie en el terminal y la empresa (los factos de Nash)
var _skip_hint: Control
var _map_layer: CanvasLayer
var _map_full: MapView
var _map_open := false
var _mouse_before := Input.MOUSE_MODE_VISIBLE
## La ventana del mapa ocupa la parte izquierda de la pantalla (escala sobre sus 1400×1130 de diseño); el juego se ve al lado.
const MAP_WINDOW_SCALE := 0.5


func _ready() -> void:
	_prompt.hide()
	_style_objective()
	_style_memory()
	_style_thermometer()
	_thermo.get_parent().visible = SHOW_THERMOMETER  # el Termómetro Social no se muestra (sigue contando en ConsequenceManager)
	UiStyle.style(_prompt, UiStyle.semi(), UiStyle.px(30), UiStyle.WHITE, 4)
	_memory_row.modulate.a = 0.0
	_objective.text = GameFlow.objective
	_thermo.value = ConsequenceManager.thermometer
	_refresh_thermo_state(_thermo.value)
	GameFlow.objective_changed.connect(func(text: String) -> void: _objective.text = text)
	GameFlow.prompt_changed.connect(_on_prompt_changed)
	ConsequenceManager.thermometer_changed.connect(_on_thermometer_changed)
	ConsequenceManager.memory_notice.connect(_on_memory_notice)
	_build_clock()
	_build_side_column()
	_build_minimap()
	_build_hints()
	_build_full_map()
	MissionClock.clock_changed.connect(func(_m: float) -> void: _refresh_clock())
	GameFlow.state_changed.connect(func(_new: int, _old: int) -> void: _refresh_clock())
	GameFlow.state_changed.connect(func(_n: int, _o: int) -> void: _close_map())
	_refresh_clock()
	_refresh_widgets()


## Objetivo (UI Kit 04): rótulo "OBJETIVO DE MISIÓN" en gris espaciado y debajo la barra roja con el texto en Barlow Condensed SemiBold.
func _style_objective() -> void:
	var top_left: Control = _objective.get_parent()
	top_left.offset_left = MARGIN
	top_left.offset_top = 28.0
	(top_left as VBoxContainer).add_theme_constant_override("separation", 6)
	var caption := top_left.get_node("ObjectiveCaption") as Label
	caption.text = "OBJETIVO DE MISIÓN"
	UiStyle.style(caption, UiStyle.cond_semi(3.0), UiStyle.px(17), KICKER_COLOR, 0)
	caption.show()
	var row := HBoxContainer.new()
	row.name = "ObjectiveRow"
	row.add_theme_constant_override("separation", 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(row)
	var bar := ColorRect.new()
	bar.color = UiStyle.ORANGE
	bar.custom_minimum_size = Vector2(3, 0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	_objective.reparent(row)
	UiStyle.style(_objective, UiStyle.cond_semi(), UiStyle.px(31), UiStyle.WHITE, 0)
	_objective.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_objective.add_theme_constant_override("shadow_offset_y", 1)


## Aviso de memoria: icono de cerebro ámbar + frase en Barlow Italic.
func _style_memory() -> void:
	_memory_row = HBoxContainer.new()
	_memory_row.name = "MemoryRow"
	_memory_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_memory_row.add_theme_constant_override("separation", 10)
	_memory_row.position = Vector2(MARGIN, 118.0)
	_memory.get_parent().add_child(_memory_row)
	_memory_row.add_child(UiIcon.new("brain", UiStyle.AMBER, 20.0))
	_memory.reparent(_memory_row)
	UiStyle.style(_memory, UiStyle.italic(), UiStyle.px(30), UiStyle.WHITE, 0)
	_memory.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_memory.add_theme_constant_override("shadow_offset_y", 1)


## Termómetro social: rótulo + estado (TENSO...) arriba y un riel degradado verde → ámbar → rojo con una marca blanca.
func _style_thermometer() -> void:
	var box: Control = _thermo.get_parent()
	box.offset_left = -(MARGIN + THERMO_WIDTH)
	box.offset_right = -MARGIN
	box.offset_top = 146.0
	(box as VBoxContainer).add_theme_constant_override("separation", 5)
	var caption: Label = box.get_node("ThermoCaption")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style(caption, UiStyle.cond_semi(2.0), UiStyle.px(17), UiStyle.WHITE, 0)
	_thermo_state = Label.new()
	_thermo_state.name = "ThermoState"
	_thermo_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := HBoxContainer.new()
	head.name = "ThermoHead"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	box.move_child(head, 0)
	caption.reparent(head)
	head.add_child(_thermo_state)
	UiStyle.style(_thermo_state, UiStyle.cond_semi(2.0), UiStyle.px(17), UiStyle.AMBER, 0)
	_thermo.custom_minimum_size = Vector2(THERMO_WIDTH, 12)
	for sb in ["background", "fill"]:
		_thermo.add_theme_stylebox_override(sb, StyleBoxEmpty.new())
	var rail := Control.new()
	rail.name = "Rail"
	rail.set_anchors_preset(Control.PRESET_FULL_RECT)
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.draw.connect(_draw_rail.bind(rail))
	_thermo.add_child(rail)
	_thermo.value_changed.connect(func(v: float) -> void:
		rail.queue_redraw()
		_refresh_thermo_state(v))


func _draw_rail(rail: Control) -> void:
	var y := rail.size.y / 2.0 - 3.0
	var width := rail.size.x
	var steps := int(width / 2.0)
	for i in steps:
		var t := float(i) / float(maxi(steps - 1, 1))
		var color := UiStyle.GREEN.lerp(UiStyle.AMBER, t * 2.0) if t < 0.5 else UiStyle.AMBER.lerp(UiStyle.RED, (t - 0.5) * 2.0)
		rail.draw_rect(Rect2(i * 2.0, y, 2.0, 6.0), color)
	var x := width * clampf(_thermo.value / maxf(_thermo.max_value, 0.001), 0.0, 1.0)
	rail.draw_rect(Rect2(x - 1.5, y - 4.0, 3.0, 14.0), Color(0, 0, 0, 0.6))
	rail.draw_rect(Rect2(x - 1.0, y - 3.0, 2.0, 12.0), Color.WHITE)


## Estado del termómetro: la palabra de la derecha cambia de color con el nivel.
func _refresh_thermo_state(value: float) -> void:
	var words := [[25.0, "CALMO", UiStyle.GREEN], [50.0, "ESTABLE", UiStyle.GREEN.lerp(UiStyle.AMBER, 0.5)],
			[85.0, "TENSO", UiStyle.AMBER], [101.0, "CRÍTICO", UiStyle.RED]]
	for entry: Array in words:
		if value < float(entry[0]):
			_thermo_state.text = entry[1]
			_thermo_state.add_theme_color_override("font_color", entry[2])
			return


func _on_prompt_changed(is_shown: bool, text: String) -> void:
	_prompt.text = "Pulsar %s para %s" % [GameSettings.key_label("interact"), text.to_lower()]
	_prompt.visible = is_shown


func _on_thermometer_changed(value: float) -> void:
	create_tween().tween_property(_thermo, "value", value, 0.6)


func _on_memory_notice(text: String) -> void:
	_memory.text = text
	if _memory_tween:
		_memory_tween.kill()
	_memory_tween = create_tween()
	_memory_tween.tween_property(_memory_row, "modulate:a", 1.0, 0.3)
	_memory_tween.tween_interval(3.0)
	_memory_tween.tween_property(_memory_row, "modulate:a", 0.0, 0.6)


## El reloj (UI Kit 05) se arma aquí (no en la escena) para que HUD.tscn no cambie. Arriba a la derecha: la hora en Barlow Condensed Bold
## (blanca, sin marco). Desde las 10:20 p.m. pasa a ALERTA: un recuadro de borde rojo con el triángulo de advertencia, la hora en rojo
## y la palabra ALERTA (TARDE si ya pasó el límite de las 10:30).
func _build_clock() -> void:
	_clock_box = PanelContainer.new()
	_clock_box.name = "ClockBox"
	_clock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_box.anchor_left = 1.0
	_clock_box.anchor_right = 1.0
	_clock_box.offset_left = -(MARGIN + 300.0)
	_clock_box.offset_right = -MARGIN
	_clock_box.offset_top = 22.0
	_clock_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock_frame = StyleBoxFlat.new()
	_clock_frame.bg_color = Color(0, 0, 0, 0)
	_clock_frame.border_color = Color(0, 0, 0, 0)
	_clock_frame.set_border_width_all(1)
	_clock_frame.content_margin_left = 14.0
	_clock_frame.content_margin_right = 14.0
	_clock_frame.content_margin_top = 4.0
	_clock_frame.content_margin_bottom = 4.0
	_clock_box.add_theme_stylebox_override("panel", _clock_frame)
	_clock_row = HBoxContainer.new()
	_clock_row.name = "Row"
	_clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_row.alignment = BoxContainer.ALIGNMENT_END
	_clock_row.add_theme_constant_override("separation", 10)
	_clock_box.add_child(_clock_row)
	_clock_icon = UiIcon.new("warning", UiStyle.RED, 24.0)
	_clock_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clock_icon.hide()
	_clock_row.add_child(_clock_icon)
	_clock_label = Label.new()
	_clock_label.name = "ClockLabel"
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_clock_label(_clock_label, UiStyle.px(58))
	_clock_row.add_child(_clock_label)
	_clock_caption = Label.new()
	_clock_caption.name = "ClockCaption"
	_clock_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(_clock_caption, UiStyle.cond_bold(3.0), UiStyle.px(21), UiStyle.WHITE, 0)
	_clock_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_caption.hide()
	_clock_row.add_child(_clock_caption)
	add_child(_clock_box)


func _style_clock_label(label: Label, size: int) -> void:
	UiStyle.style(label, UiStyle.cond_bold(), size, CLOCK_NORMAL, 0)
	label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


## En la reunión el reloj sigue corriendo: si Nash llegó a tiempo y la negociación pasa de las 10:30, el HUD solo muestra la hora (nada de
## ALERTA ni TARDE ni rojo). Solo si llegó tarde de verdad (flag LlegoTarde, que escribe PAR_LOURDES_TARDE) se queda la alerta.
func _clock_alarm() -> bool:
	var in_meeting: bool = GameFlow.state == GameFlow.State.NEGOTIATION or GameFlow.state == GameFlow.State.ENDING
	if in_meeting and not ConsequenceManager.has_flag("LlegoTarde"):
		return false
	return MissionClock.is_warning()


func _refresh_clock() -> void:
	var text := MissionClock.clock_text()
	var warning := _clock_alarm()
	var look := "%s|%s|%s" % [text, warning, MissionClock.is_late()]
	if look == _clock_shown:
		return  # solo cambia al pasar el minuto
	_clock_shown = look
	_clock_label.text = text
	_clock_label.add_theme_color_override("font_color", CLOCK_WARNING if warning else CLOCK_NORMAL)
	_clock_label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_clock_label.add_theme_constant_override("shadow_offset_y", 2)
	# el recuadro de ALERTA: borde rojo y fondo oscuro; normal: sin marco
	_clock_frame.border_color = CLOCK_WARNING if warning else Color(0, 0, 0, 0)
	_clock_frame.bg_color = Color(0.043, 0.05, 0.085, 0.82) if warning else Color(0, 0, 0, 0)
	_clock_icon.visible = warning
	_clock_caption.visible = warning
	_clock_caption.text = "TARDE" if MissionClock.is_late() else "ALERTA"


## ¿El reloj está en rojo? (lo comprueban las pruebas)
func clock_is_red() -> bool:
	return _clock_label.get_theme_color("font_color").is_equal_approx(CLOCK_WARNING)


# ---------- HUD de Nash (reference/ui/HUD NASH.html): tiempo restante, mercado, radar, mapa y atajos ----------

## Estados donde se ven el radar, el mercado y los atajos (en la intro, la sala y el epílogo el HUD queda limpio).
func _gameplay_state() -> bool:
	return GameFlow.state in [GameFlow.State.TERMINAL, GameFlow.State.TAXI, GameFlow.State.PARAGSHA, GameFlow.State.NEGOTIATION,
			GameFlow.State.ENDING]


## Columna derecha bajo la hora: "PLAZO · 10:30 p.m." (o la prórroga hasta las 12:00 a.m.) con el tiempo que queda, su barra y el
## panel MERCADO.
func _build_side_column() -> void:
	var k := UiStyle.DESIGN_SCALE
	_side = VBoxContainer.new()
	_side.name = "SideColumn"
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.anchor_left = 1.0
	_side.anchor_right = 1.0
	_side.offset_left = -(MARGIN + 380.0 * k)
	_side.offset_right = -MARGIN
	_side.offset_top = 74.0
	_side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_side.add_theme_constant_override("separation", 5)
	add_child(_side)
	_remain_row = HBoxContainer.new()
	_remain_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_remain_row.add_theme_constant_override("separation", 6)
	_side.add_child(_remain_row)
	_remain_icon = UiIcon.new("warning", UiStyle.NAME_RED, 14.0)
	_remain_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_remain_icon.hide()
	_remain_row.add_child(_remain_icon)
	_remain_label = Label.new()
	_remain_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style(_remain_label, UiStyle.cond_bold(2.0), UiStyle.px(16), UiStyle.WHITE, 0)
	_remain_label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_remain_row.add_child(_remain_label)
	_remain_value = Label.new()
	_remain_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiStyle.style(_remain_value, UiStyle.cond_bold(), UiStyle.px(28), UiStyle.WHITE, 0)
	_remain_value.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_remain_row.add_child(_remain_value)
	_remain_back = ColorRect.new()
	_remain_back.color = Color(0.835, 0.843, 0.855, 0.22)
	_remain_back.custom_minimum_size = Vector2(0, 3)
	_remain_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(_remain_back)
	_remain_bar = ColorRect.new()
	_remain_bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_remain_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_remain_back.add_child(_remain_bar)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(gap)
	_market = MarketPanel.new()
	_side.add_child(_market)


## Tiempo que queda: hasta las 10:30 p.m. corre el plazo de la conciliación (lo que dicen la intro, Lucía y Lourdes); pasado ese límite
## Lourdes consigue una prórroga y la cuenta pasa a la medianoche (cuando empieza la huelga sin remedio). Texto, color y barra.
func _refresh_remaining() -> void:
	var extension := MissionClock.minutes >= float(MissionClock.DEADLINE_MINUTES)
	var goal := MissionClock.MIDNIGHT_MINUTES if extension else MissionClock.DEADLINE_MINUTES
	var left := float(goal) - MissionClock.minutes
	var level := 4 if left <= 0.0 else (3 if left <= 10.0 else (2 if left <= 30.0 else (1 if left <= 60.0 or extension else 0)))
	var labels := ["PLAZO", "POCO TIEMPO", "CRÍTICO", "ÚLTIMOS MINUTOS", "AGOTADO"]
	if extension and level == 1:
		labels[1] = "PRÓRROGA"
	var color: Color = UiStyle.WHITE if level == 0 else UiStyle.NAME_RED
	var whole := int(ceil(maxf(left, 0.0)))
	var text := "00:00"
	if left > 0.0:
		text = "%d h %02d min" % [whole / 60, whole % 60] if whole >= 60 else "%d min" % whole
	_remain_label.text = "%s · %s" % [labels[level], MissionClock.format_minutes(goal)]
	_remain_value.text = text
	for label: Label in [_remain_label, _remain_value]:
		label.add_theme_color_override("font_color", color)
	_remain_icon.visible = level >= 1
	_remain_bar.color = color if level > 0 else Color("d5d7da")
	var total := float(goal - (MissionClock.DEADLINE_MINUTES if extension else MissionClock.START_MINUTES))
	_remain_bar.anchor_right = clampf(left / total, 0.0, 1.0)
	_remain_bar.offset_right = 0.0


## Radar abajo a la izquierda (360×230 de la hoja).
func _build_minimap() -> void:
	var k := UiStyle.DESIGN_SCALE
	_minimap = MapView.new()
	_minimap.name = "Minimap"
	_minimap.mode = MapView.Mode.MINI
	_minimap.anchor_top = 1.0
	_minimap.anchor_bottom = 1.0
	_minimap.offset_left = 24.0
	_minimap.offset_right = 24.0 + 360.0 * k
	_minimap.offset_bottom = -24.0
	_minimap.offset_top = -(24.0 + 230.0 * k)
	add_child(_minimap)
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.03, 0.05, 0.09, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", sb)
	_minimap.add_child(frame)


## Atajos abajo a la derecha: M MAPA siempre; ESPACIO SALTAR ANIMACIÓN solo en una cinemática.
func _build_hints() -> void:
	_hints = HBoxContainer.new()
	_hints.name = "Hints"
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints.anchor_left = 1.0
	_hints.anchor_right = 1.0
	_hints.anchor_top = 1.0
	_hints.anchor_bottom = 1.0
	_hints.offset_right = -24.0
	_hints.offset_left = -24.0
	_hints.offset_bottom = -24.0
	_hints.offset_top = -24.0
	_hints.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.add_theme_constant_override("separation", 17)
	add_child(_hints)
	_think_hint = _hint("vision", "PENSAR")
	_hints.add_child(_think_hint)
	_map_hint = _hint("map", "MAPA")
	_hints.add_child(_map_hint)
	_skip_hint = _hint("advance", "SALTAR ANIMACIÓN")
	(_skip_hint.find_child("Key", true, false) as Label).text = "CLIC"  # los diálogos y las cinemáticas se saltan con el clic
	_skip_hint.hide()
	_hints.add_child(_skip_hint)


func _hint(action: String, text: String) -> Control:
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 7)
	var key := PanelContainer.new()
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color.WHITE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	key.add_theme_stylebox_override("panel", sb)
	var key_label := Label.new()
	key_label.name = "Key"
	key_label.text = GameSettings.key_label(action)
	UiStyle.style(key_label, UiStyle.cond_bold(1.0), UiStyle.px(16), UiStyle.WHITE, 0)
	key.add_child(key_label)
	box.add_child(key)
	var label := Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(label, UiStyle.cond_semi(2.5), UiStyle.px(17), Color("d5d7da"), 0)
	label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	box.add_child(label)
	return box


## Mapa completo (M): una capa por encima de todo el HUD y de los subtítulos.
func _build_full_map() -> void:
	_map_layer = CanvasLayer.new()
	_map_layer.layer = 50
	_map_layer.visible = false
	add_child(_map_layer)
	_map_full = MapView.new()
	_map_full.name = "FullMap"
	_map_full.mode = MapView.Mode.FULL
	_map_full.mouse_filter = Control.MOUSE_FILTER_STOP  # solo la ventana del mapa recibe el ratón; el resto sigue siendo el juego
	var window := MapView.WINDOW * MAP_WINDOW_SCALE
	_map_full.position = Vector2(24.0, 52.0)
	_map_full.size = window
	_map_layer.add_child(_map_full)


func is_map_open() -> bool:
	return _map_open


func toggle_map() -> void:
	if _map_open:
		_close_map()
	elif _gameplay_state() and not GameFlow.is_cinematic():
		_map_open = true
		_map_layer.visible = true
		_mouse_before = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # el ratón se mueve libre sobre el mapa; el juego sigue detrás


func _close_map() -> void:
	if not _map_open:
		return
	_map_open = false
	_map_layer.visible = false
	if _mouse_before == Input.MOUSE_MODE_CAPTURED and not GameFlow.choice_lock:  # con opciones en pantalla el ratón sigue libre
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		toggle_map()
		get_viewport().set_input_as_handled()
	elif _map_open and event.is_action_pressed("ui_cancel"):
		_close_map()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_refresh_widgets()


## Visibilidad según el estado y la posición de Nash en el plano.
func _refresh_widgets() -> void:
	var playing := _gameplay_state() and not GameFlow.is_cinematic()
	_minimap.visible = playing
	var stakes := get_tree().get_first_node_in_group("stakes_ui")
	_market.visible = playing and not (stakes != null and stakes.is_showing())  # el panel de apuestas va en la misma columna
	_remain_row.visible = playing
	_remain_back.visible = playing
	_hints.visible = _gameplay_state() or GameFlow.is_cinematic()
	_map_hint.visible = playing
	var on_foot := GameFlow.state == GameFlow.State.TERMINAL or GameFlow.state == GameFlow.State.PARAGSHA
	_think_hint.visible = playing and on_foot and not DialogueManager.is_playing()
	var lift := -24.0
	if GameFlow.state == GameFlow.State.TAXI:
		lift = -96.0  # al manejar, sobre el velocímetro
	elif GameFlow.is_cinematic() and DialogueManager.is_playing():
		lift = -124.0  # en una cinemática con voz, sobre la caja de subtítulos (que llega hasta aquí)
	_hints.offset_top = lift
	_hints.offset_bottom = lift
	_skip_hint.visible = GameFlow.is_cinematic()
	if not playing and not _map_open:
		return
	_refresh_remaining()
	var where := _nash_on_map()
	for view: MapView in [_minimap, _map_full]:
		view.nash = where["pos"]
		view.nash_angle = where["angle"]


## Dónde está Nash en el plano: en el patio del terminal, a lo largo de la ruta del taxi o ante la garita de Cráter.
func _nash_on_map() -> Dictionary:
	match GameFlow.state:
		GameFlow.State.TAXI:
			var scene := get_tree().current_scene
			var car: Variant = scene.get("_car") if scene != null else null
			var road: Variant = scene.get("road") if scene != null else null
			if car != null and road != null and float(road.length) > 1.0:
				return _minimap.route_point(clampf(float(car.s) / float(road.length), 0.0, 1.0))
			return _minimap.route_point(0.0)
		GameFlow.State.PARAGSHA, GameFlow.State.NEGOTIATION, GameFlow.State.ENDING:
			return _minimap.route_point(1.0)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return {"pos": MapView.TERMINAL_MARK + Vector2(54, -5), "angle": 0.0}
	var fwd := -player.global_basis.z
	return {"pos": MapView.TERMINAL_MARK + Vector2(player.global_position.x, player.global_position.z) * 0.5,
			"angle": atan2(fwd.x, -fwd.z)}
