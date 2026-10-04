extends CanvasLayer
## HUD: objetivo actual, prompt de interacción, Termómetro Social, avisos de memoria y el reloj de la misión
## (arriba al centro: avanza en tiempo de juego, se pone rojo cerca del límite de las 10:30 p.m.; ver MissionClock).

const CLOCK_NORMAL := Color(1.0, 0.9, 0.55)
const CLOCK_WARNING := Color(1.0, 0.22, 0.18)

@onready var _objective: Label = %ObjectiveLabel
@onready var _prompt: Label = %PromptLabel
@onready var _thermo: ProgressBar = %ThermoBar
@onready var _memory: Label = %MemoryLabel

var _memory_tween: Tween
var _clock_box: VBoxContainer
var _clock_label: Label
var _clock_caption: Label
var _clock_shown := ""


func _ready() -> void:
	_prompt.hide()
	_memory.modulate.a = 0.0
	_objective.text = GameFlow.objective
	_thermo.value = ConsequenceManager.thermometer
	GameFlow.objective_changed.connect(func(text: String) -> void: _objective.text = text)
	GameFlow.prompt_changed.connect(_on_prompt_changed)
	ConsequenceManager.thermometer_changed.connect(_on_thermometer_changed)
	ConsequenceManager.memory_notice.connect(_on_memory_notice)
	_build_clock()
	MissionClock.clock_changed.connect(func(_m: float) -> void: _refresh_clock())
	_refresh_clock()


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
	_memory_tween.tween_property(_memory, "modulate:a", 1.0, 0.3)
	_memory_tween.tween_interval(3.0)
	_memory_tween.tween_property(_memory, "modulate:a", 0.0, 0.6)


## El reloj se arma aquí (no en la escena) para que HUD.tscn no cambie. Arriba al centro: hora grande y el límite debajo.
func _build_clock() -> void:
	_clock_box = VBoxContainer.new()
	_clock_box.name = "ClockBox"
	_clock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_box.anchor_left = 0.5
	_clock_box.anchor_right = 0.5
	_clock_box.offset_left = -130.0
	_clock_box.offset_right = 130.0
	_clock_box.offset_top = 14.0
	_clock_box.add_theme_constant_override("separation", -2)
	_clock_label = Label.new()
	_clock_label.name = "ClockLabel"
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_clock_label(_clock_label, 40)
	_clock_box.add_child(_clock_label)
	_clock_caption = Label.new()
	_clock_caption.name = "ClockCaption"
	_clock_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_clock_label(_clock_caption, 14)
	_clock_box.add_child(_clock_caption)
	add_child(_clock_box)


func _style_clock_label(label: Label, size: int) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", maxi(size / 6, 4))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _refresh_clock() -> void:
	var text := MissionClock.clock_text()
	var look := "%s|%s|%s" % [text, MissionClock.is_warning(), MissionClock.is_late()]
	if look == _clock_shown:
		return  # solo cambia al pasar el minuto
	_clock_shown = look
	_clock_label.text = text
	var warning := MissionClock.is_warning()
	var color := CLOCK_WARNING if warning else CLOCK_NORMAL
	_clock_label.add_theme_color_override("font_color", color)
	_clock_caption.add_theme_color_override("font_color", color if warning else Color(0.7, 0.75, 0.8))
	_clock_caption.text = "LÍMITE 10:30 p.m. · TARDE" if MissionClock.is_late() else "LÍMITE 10:30 p.m."


## ¿El reloj está en rojo? (lo comprueban las pruebas)
func clock_is_red() -> bool:
	return _clock_label.get_theme_color("font_color").is_equal_approx(CLOCK_WARNING)
