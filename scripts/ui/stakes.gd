extends CanvasLayer
## Panel "LO QUE ESTÁ EN JUEGO" de la Visión de Equilibrio: barras Empresa / Trabajadores / Pasco antes de cada decisión.
## Los números salen de "endings" en Dialogues.json (una sola fuente de verdad):
##   stakes {"value": "END_PAZFRIA", "marker": "END_APAGADA", "seconds": 3.0, "minSeconds": 8.0, "subtitle": "..."}
## La barra muestra el final "value"; la marca roja, el final "marker".
##
## Cómo se comporta:
##  * Aparece con un fundido mientras las barras se llenan. Al terminar de aparecer avisa a DialogueManager
##    (stakes_appeared): solo entonces corre la pausa de lectura ("seconds") y, después, el tiempo de la decisión.
##  * Se queda en pantalla durante TODA la elección, hasta que el jugador decide, y al menos `minSeconds` (8 s por
##    defecto) desde que empezó a aparecer, aunque decida antes. Pasado eso se desvanece.
##  * Q lo oculta o lo muestra a voluntad mientras está vigente (el resto del tiempo Q es la Visión de siempre).

const StakeBar := preload("res://scripts/ui/stake_bar.gd")
## [clave de pago, nombre, color]. "pasco" = valor social = Empresa + Trabajadores.
const ROWS := [
	["company", "Empresa", Color(0.35, 0.6, 1.0)],
	["workers", "Trabajadores", Color(1.0, 0.65, 0.2)],
	["pasco", "Pasco", Color(0.4, 0.85, 0.5)],
]
## Segundos del fundido de entrada, de las barras al llenarse y del fundido de salida (se dividen por speed_scale).
## El panel "terminó de aparecer" cuando termina la última barra (BARS_FILL).
const FADE_IN := 0.45
const BARS_FILL := 0.7
const FADE_OUT := 0.4
## Tiempo mínimo en pantalla (s) si el nodo no dice "minSeconds".
const DEFAULT_MIN_SECONDS := 8.0

@onready var _panel: Control = %StakesPanel
@onready var _subtitle: Label = %StakesSubtitle
@onready var _rows: VBoxContainer = %StakesRows

## Hay un panel vigente: apareciendo, durante la elección o cumpliendo su tiempo mínimo.
var armed := false
## El jugador lo ocultó con Q.
var hidden_by_player := false
## Segundos reales que lleva vigente desde que empezó a aparecer (lo leen las pruebas).
var seconds_shown := 0.0

var _node_id := ""
var _choice_done := false
var _min_elapsed := false
var _tween: Tween
var _fade_tween: Tween
var _min_timer := Timer.new()


func _ready() -> void:
	_panel.hide()
	_min_timer.one_shot = true
	_min_timer.timeout.connect(_on_min_elapsed)
	add_child(_min_timer)
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.dialogue_stopped.connect(_reset)
	set_process(false)


func _process(delta: float) -> void:
	seconds_shown += delta


## Q oculta o muestra el panel mientras está vigente (se atiende antes que la Visión, que también escucha esa tecla).
func _input(event: InputEvent) -> void:
	if armed and event.is_action_pressed("vision"):
		hidden_by_player = not hidden_by_player
		_panel.visible = not hidden_by_player
		get_viewport().set_input_as_handled()


func _on_stakes_presented(stakes: Dictionary, node_id: String) -> void:
	_reset()
	_node_id = node_id
	armed = true
	set_process(true)
	var scale := maxf(DialogueManager.speed_scale, 0.01)
	var value_ending := DialogueManager.get_ending(str(stakes.get("value", "")))
	var marker_ending := DialogueManager.get_ending(str(stakes.get("marker", "")))
	_subtitle.text = str(stakes.get("subtitle", ""))

	for child in _rows.get_children():
		child.queue_free()
	var tween := create_tween().set_parallel(true)
	_tween = tween
	for row: Array in ROWS:
		var key: String = row[0]
		var bar := StakeBar.new()
		bar.fill_color = row[2]
		bar.max_value = float(DialogueManager.payoff_scale.get(key, 100))
		bar.marker = _metric(marker_ending, key) if not marker_ending.is_empty() else -1.0

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		var name_label := Label.new()
		name_label.text = row[1]
		name_label.custom_minimum_size = Vector2(160, 0)
		name_label.add_theme_font_size_override("font_size", 21)
		var value_label := Label.new()
		value_label.custom_minimum_size = Vector2(190, 0)
		value_label.add_theme_font_size_override("font_size", 21)
		var target := _metric(value_ending, key)
		value_label.text = "%d" % target
		if bar.marker >= 0.0:
			value_label.text += "   (marca: %d)" % bar.marker
		hbox.add_child(name_label)
		hbox.add_child(bar)
		hbox.add_child(value_label)
		_rows.add_child(hbox)
		tween.tween_property(bar, "value", target, BARS_FILL / scale).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_panel.modulate.a = 0.0
	_panel.show()
	tween.tween_property(_panel, "modulate:a", 1.0, FADE_IN / scale)
	_min_timer.start(float(stakes.get("minSeconds", DEFAULT_MIN_SECONDS)) / scale)

	await tween.finished  # (si llega otro panel, este tween se mata y la espera no vuelve)
	if armed and _node_id == node_id and _tween == tween:
		DialogueManager.stakes_appeared(node_id)


func _on_choice_made(_choice: Dictionary, _node: String) -> void:
	_choice_done = true
	_maybe_hide()


func _on_min_elapsed() -> void:
	_min_elapsed = true
	_maybe_hide()


## Se retira cuando ya se decidió y ya cumplió su tiempo mínimo.
func _maybe_hide() -> void:
	if not armed or not _choice_done or not _min_elapsed:
		return
	armed = false
	set_process(false)
	if hidden_by_player or not _panel.visible:
		_panel.hide()
		return
	var scale := maxf(DialogueManager.speed_scale, 0.01)
	_fade_tween = create_tween()
	_fade_tween.tween_property(_panel, "modulate:a", 0.0, FADE_OUT / scale)
	_fade_tween.tween_callback(_panel.hide)


func _metric(ending: Dictionary, key: String) -> float:
	if key == "pasco":
		return float(DialogueManager.ending_pasco(ending))
	return float(ending.get(key, 0))


## Quita el panel y deja todo listo para el siguiente.
func _reset() -> void:
	armed = false
	hidden_by_player = false
	_choice_done = false
	_min_elapsed = false
	seconds_shown = 0.0
	_node_id = ""
	set_process(false)
	_min_timer.stop()
	if _tween:
		_tween.kill()
	if _fade_tween:
		_fade_tween.kill()
	_panel.hide()
