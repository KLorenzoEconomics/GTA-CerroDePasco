extends CanvasLayer
## HUD: objetivo actual, prompt de interacción, Termómetro Social y avisos de memoria.

@onready var _objective: Label = %ObjectiveLabel
@onready var _prompt: Label = %PromptLabel
@onready var _thermo: ProgressBar = %ThermoBar
@onready var _memory: Label = %MemoryLabel

var _memory_tween: Tween


func _ready() -> void:
	_prompt.hide()
	_memory.modulate.a = 0.0
	_objective.text = GameFlow.objective
	_thermo.value = ConsequenceManager.thermometer
	GameFlow.objective_changed.connect(func(text: String) -> void: _objective.text = text)
	GameFlow.prompt_changed.connect(_on_prompt_changed)
	ConsequenceManager.thermometer_changed.connect(_on_thermometer_changed)
	ConsequenceManager.memory_notice.connect(_on_memory_notice)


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
