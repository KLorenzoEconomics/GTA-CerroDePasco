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
## "Factos" de Nash ya pensados con Q (NASH_FACTO_01..): preparan la negociación; el mapa (M) los lista como apuntes.
const FACT_PREFIX := "NASH_FACTO_"
var facts_heard: Array[String] = []


func _ready() -> void:
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.node_started.connect(_on_node_started)
	# Para probar un epílogo suelto:  Godot --path . res://scenes/Dawn.tscn -- --ending=END_APAGADA
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ending="):
			ending = arg.get_slice("=", 1)


func reset() -> void:
	flags.clear()
	facts_heard.clear()
	ending = ""
	_set_thermometer(START_THERMOMETER)


## Final alcanzado; si todavía no hay ninguno (escena ejecutada sola), el final verdadero.
func get_ending_or_default() -> String:
	return ending if DialogueManager.endings.has(ending) else "END_VERDADERO"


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
	# Efectos propios del nodo (p. ej. llegar tarde: el termómetro social empieza 15 puntos más alto)
	var effects: Variant = DialogueManager.nodes.get(node_id, {}).get("effects", null)
	if effects is Dictionary:
		apply_effects(effects)
	if DialogueManager.endings.has(node_id):  # solo el final en sí (END_VERDADERO...); sus escenas (END_VERDADERO_ADIOS, _PORTADA, _FIN...) no lo pisan
		ending = node_id
	if ENDING_THERMOMETER.has(node_id):
		_set_thermometer(ENDING_THERMOMETER[node_id])


## Todos los factos del guion, en orden.
func all_facts() -> Array[String]:
	var ids: Array[String] = []
	var i := 1
	while DialogueManager.has_node_id(FACT_PREFIX + "%02d" % i):
		ids.append(FACT_PREFIX + "%02d" % i)
		i += 1
	return ids


## El próximo facto por pensar: el primero que no se oyó (si ya se oyeron todos, vuelven a empezar).
func next_fact() -> String:
	var ids := all_facts()
	for id in ids:
		if not facts_heard.has(id):
			return id
	return "" if ids.is_empty() else ids[(facts_heard.size()) % ids.size()]


func mark_fact(id: String) -> void:
	if not facts_heard.has(id):
		facts_heard.append(id)
