extends Node
## Termómetro Social (0-100), flags de consecuencias y avisos de memoria.

signal thermometer_changed(value: float)
signal memory_notice(text: String)
signal flag_set(flag: String)

const START_THERMOMETER := 78.0
## Termómetro fijo al llegar a ciertos finales.
const ENDING_THERMOMETER := {"END_VERDADERO": 12.0}

var thermometer := START_THERMOMETER
var flags: Dictionary = {}
var ending := ""


func _ready() -> void:
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.node_started.connect(_on_node_started)


func reset() -> void:
	flags.clear()
	ending = ""
	_set_thermometer(START_THERMOMETER)


func has_flag(flag: String) -> bool:
	return flags.has(flag)


func apply_effects(effects: Dictionary) -> void:
	if effects.has("thermometer"):
		_set_thermometer(thermometer + float(effects["thermometer"]))
	for flag in effects.get("flags", []):
		flags[str(flag)] = true
		flag_set.emit(str(flag))
	var memory := str(effects.get("memory", ""))
	if memory != "":
		memory_notice.emit(memory)


func _set_thermometer(value: float) -> void:
	thermometer = clampf(value, 0.0, 100.0)
	thermometer_changed.emit(thermometer)


func _on_choice_made(choice: Dictionary, _node_id: String) -> void:
	apply_effects(choice.get("effects", {}))


func _on_node_started(node_id: String) -> void:
	if node_id.begins_with("END_"):
		ending = node_id
	if ENDING_THERMOMETER.has(node_id):
		_set_thermometer(ENDING_THERMOMETER[node_id])
