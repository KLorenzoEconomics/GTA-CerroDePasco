extends CanvasLayer
## Panel "LO QUE ESTÁ EN JUEGO": barras Empresa / Trabajadores / Pasco antes de cada decisión.
## Los números salen de "endings" en Dialogues.json (una sola fuente de verdad):
##   stakes {"value": "END_PAZFRIA", "marker": "END_APAGADA", "seconds": 3.0, "subtitle": "..."}
## La barra muestra el final "value"; la marca roja, el final "marker".

const StakeBar := preload("res://scripts/ui/stake_bar.gd")
## [clave de pago, nombre, color]. "pasco" = valor social = Empresa + Trabajadores.
const ROWS := [
	["company", "Empresa", Color(0.35, 0.6, 1.0)],
	["workers", "Trabajadores", Color(1.0, 0.65, 0.2)],
	["pasco", "Pasco", Color(0.4, 0.85, 0.5)],
]

@onready var _panel: Control = %StakesPanel
@onready var _subtitle: Label = %StakesSubtitle
@onready var _rows: VBoxContainer = %StakesRows

var _node_id := ""
var _tween: Tween


func _ready() -> void:
	_panel.hide()
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.choice_made.connect(func(_c: Dictionary, _n: String) -> void: _hide())
	DialogueManager.node_started.connect(func(id: String) -> void: if id != _node_id: _hide())
	DialogueManager.dialogue_stopped.connect(_hide)


func _on_stakes_presented(stakes: Dictionary, node_id: String) -> void:
	_node_id = node_id
	var value_ending := DialogueManager.get_ending(str(stakes.get("value", "")))
	var marker_ending := DialogueManager.get_ending(str(stakes.get("marker", "")))
	_subtitle.text = str(stakes.get("subtitle", ""))

	for child in _rows.get_children():
		child.queue_free()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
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
		_tween.tween_property(bar, "value", target, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_panel.show()


func _metric(ending: Dictionary, key: String) -> float:
	if key == "pasco":
		return float(DialogueManager.ending_pasco(ending))
	return float(ending.get(key, 0))


func _hide() -> void:
	_node_id = ""
	_panel.hide()
