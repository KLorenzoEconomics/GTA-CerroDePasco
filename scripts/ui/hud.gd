extends CanvasLayer
## HUD (fiel a reference/ui/): objetivo con barra naranja, aviso de memoria con icono, reloj de la misión y Termómetro Social
## con riel degradado. El reloj avanza en tiempo de juego y se pone rojo cerca del límite de las 10:30 p.m. (ver MissionClock).

const CLOCK_NORMAL := UiStyle.WHITE
const CLOCK_WARNING := UiStyle.RED
## Márgenes y anchos (unidades del proyecto, 1280×720) tomados de la hoja.
const MARGIN := 54.0
const THERMO_WIDTH := 227.0

@onready var _objective: Label = %ObjectiveLabel
@onready var _prompt: Label = %PromptLabel
@onready var _thermo: ProgressBar = %ThermoBar
@onready var _memory: Label = %MemoryLabel

var _memory_tween: Tween
var _memory_row: HBoxContainer
var _clock_box: HBoxContainer
var _clock_label: Label
var _clock_caption: Label
var _clock_icon: UiIcon
var _thermo_state: Label
var _clock_shown := ""


func _ready() -> void:
	_prompt.hide()
	_style_objective()
	_style_memory()
	_style_thermometer()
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
	MissionClock.clock_changed.connect(func(_m: float) -> void: _refresh_clock())
	_refresh_clock()


## Objetivo: barra naranja a la izquierda y texto en Barlow Condensed SemiBold (la etiqueta "OBJETIVO" de la hoja es una anotación).
func _style_objective() -> void:
	var top_left: Control = _objective.get_parent()
	top_left.offset_left = MARGIN
	top_left.offset_top = 68.0
	top_left.get_node("ObjectiveCaption").hide()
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
	UiStyle.style(_objective, UiStyle.cond_semi(), UiStyle.px(24), UiStyle.WHITE, 0)
	_objective.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_objective.add_theme_constant_override("shadow_offset_y", 1)


## Aviso de memoria: icono de cerebro ámbar + frase en Barlow Italic.
func _style_memory() -> void:
	_memory_row = HBoxContainer.new()
	_memory_row.name = "MemoryRow"
	_memory_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_memory_row.add_theme_constant_override("separation", 10)
	_memory_row.position = Vector2(MARGIN, 116.0)
	_memory.get_parent().add_child(_memory_row)
	_memory_row.add_child(UiIcon.new("brain", UiStyle.AMBER, 20.0))
	_memory.reparent(_memory_row)
	UiStyle.style(_memory, UiStyle.italic(), UiStyle.px(24), UiStyle.WHITE, 0)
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
	_prompt.text = text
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


## El reloj se arma aquí (no en la escena) para que HUD.tscn no cambie. Arriba a la derecha: la hora en Barlow Condensed Bold
## (blanca; roja con triángulo de advertencia y resplandor desde las 10:20 p.m.) y, solo si ya pasó el límite, "TARDE".
func _build_clock() -> void:
	_clock_box = HBoxContainer.new()
	_clock_box.name = "ClockBox"
	_clock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_box.anchor_left = 1.0
	_clock_box.anchor_right = 1.0
	_clock_box.offset_left = -(MARGIN + 300.0)
	_clock_box.offset_right = -MARGIN
	_clock_box.offset_top = 74.0
	_clock_box.alignment = BoxContainer.ALIGNMENT_END
	_clock_box.add_theme_constant_override("separation", 8)
	_clock_icon = UiIcon.new("warning", UiStyle.RED, 22.0)
	_clock_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clock_icon.hide()
	_clock_box.add_child(_clock_icon)
	_clock_label = Label.new()
	_clock_label.name = "ClockLabel"
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_clock_label(_clock_label, UiStyle.px(40))
	_clock_box.add_child(_clock_label)
	_clock_caption = Label.new()
	_clock_caption.name = "ClockCaption"
	_clock_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(_clock_caption, UiStyle.cond_semi(2.0), UiStyle.px(20), UiStyle.RED, 0)
	_clock_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_caption.hide()
	_clock_box.add_child(_clock_caption)
	add_child(_clock_box)


func _style_clock_label(label: Label, size: int) -> void:
	UiStyle.style(label, UiStyle.cond_bold(), size, CLOCK_NORMAL, 0)
	label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _refresh_clock() -> void:
	var text := MissionClock.clock_text()
	var look := "%s|%s|%s" % [text, MissionClock.is_warning(), MissionClock.is_late()]
	if look == _clock_shown:
		return  # solo cambia al pasar el minuto
	_clock_shown = look
	_clock_label.text = text
	var warning := MissionClock.is_warning()
	_clock_label.add_theme_color_override("font_color", CLOCK_WARNING if warning else CLOCK_NORMAL)
	# resplandor rojo de la hoja: la sombra del texto pasa a un rojo difuso
	_clock_label.add_theme_color_override("font_shadow_color", Color(CLOCK_WARNING, 0.35) if warning else UiStyle.SHADOW)
	_clock_label.add_theme_constant_override("shadow_outline_size", 3 if warning else 0)
	_clock_label.add_theme_constant_override("shadow_offset_y", 0 if warning else 2)
	_clock_icon.visible = warning
	_clock_caption.visible = MissionClock.is_late()
	_clock_caption.text = "LÍMITE 10:30 p.m. · TARDE"


## ¿El reloj está en rojo? (lo comprueban las pruebas)
func clock_is_red() -> bool:
	return _clock_label.get_theme_color("font_color").is_equal_approx(CLOCK_WARNING)
