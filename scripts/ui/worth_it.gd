extends CanvasLayer
## Pantalla "¿VALIÓ LA PENA?": compara el resultado del jugador con las otras tres alternativas.
## Los números salen de "endings" en Dialogues.json. Cada fila de las alternativas muestra
## el valor y, entre paréntesis, la diferencia respecto a tu final.

const POSITIVE := Color(0.45, 0.95, 0.55)
const NEGATIVE := Color(1.0, 0.45, 0.4)
const NEUTRAL := Color(0.8, 0.82, 0.86)
const MINE := Color(1.0, 0.85, 0.3)

@onready var _root: Control = %WorthRoot
@onready var _yours: Label = %WorthYours
@onready var _grid: GridContainer = %WorthGrid
@onready var _verdict: Label = %WorthVerdict

var _node_id := ""
var _tween: Tween


func _ready() -> void:
	hide()
	DialogueManager.worth_it_requested.connect(_on_worth_it_requested)
	DialogueManager.node_started.connect(func(id: String) -> void: if id != _node_id: _hide())
	DialogueManager.node_finished.connect(func(id: String) -> void: if id == _node_id: _hide())
	DialogueManager.dialogue_stopped.connect(_hide)


func _on_worth_it_requested(node_id: String) -> void:
	_node_id = node_id
	var mine_id := ConsequenceManager.get_ending_or_default()
	var mine := DialogueManager.get_ending(mine_id)
	_yours.text = "Tu final: %s  ·  %s" % [mine.get("title", ""), mine.get("offer", "")]
	_verdict.text = str(mine.get("verdict", ""))

	for child in _grid.get_children():
		child.queue_free()
	for header in ["", "Empresa", "Trabajadores", "Pasco (valor social)"]:
		_add_cell(header, Color(0.65, 0.7, 0.78), 20, HORIZONTAL_ALIGNMENT_CENTER)

	# De mayor a menor valor social
	var ids: Array = DialogueManager.endings.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return DialogueManager.ending_pasco(DialogueManager.get_ending(a)) > DialogueManager.ending_pasco(DialogueManager.get_ending(b)))
	for id: String in ids:
		var ending := DialogueManager.get_ending(id)
		var is_mine := id == mine_id
		var title := "%s%s\n%s" % ["▶ " if is_mine else "", ending.get("title", ""), ending.get("offer", "")]
		_add_cell(title, MINE if is_mine else NEUTRAL, 20, HORIZONTAL_ALIGNMENT_LEFT)
		for key in ["company", "workers", "pasco"]:
			var value := _metric(ending, key)
			var mine_value := _metric(mine, key)
			if is_mine:
				_add_cell("%d" % value, MINE, 28, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				var delta := value - mine_value
				var color := POSITIVE if delta > 0 else (NEGATIVE if delta < 0 else NEUTRAL)
				_add_cell("%d  (%+d)" % [value, delta], color, 24, HORIZONTAL_ALIGNMENT_CENTER)

	show()
	_root.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, 0.6)


func _add_cell(text: String, color: Color, font_size: int, align: HorizontalAlignment) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(300 if align == HORIZONTAL_ALIGNMENT_LEFT else 200, 56)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_grid.add_child(label)


func _metric(ending: Dictionary, key: String) -> int:
	if key == "pasco":
		return DialogueManager.ending_pasco(ending)
	return int(ending.get(key, 0))


func _hide() -> void:
	_node_id = ""
	hide()
