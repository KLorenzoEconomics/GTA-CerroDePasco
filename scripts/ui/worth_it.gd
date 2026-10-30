extends CanvasLayer
## Pantalla "¿VALIÓ LA PENA?": compara el resultado del jugador con las otras tres alternativas.
## Los números salen de "endings" en Dialogues.json. Cada fila de las alternativas muestra
## el valor y, entre paréntesis, la diferencia respecto a tu final.

const StakeBar := preload("res://scripts/ui/stake_bar.gd")
const POSITIVE := UiStyle.GREEN
const NEGATIVE := Color("ff6b5e")
const NEUTRAL := Color("c4c4ca")
const MINE := UiStyle.AMBER
## El Equilibrio de Nash (4 %, Negocia): en la tarjeta, Pasco muestra su valor social y la diferencia contra ese punto de partida ("195 (+5)").
const BASELINE_ENDING := "END_PAZFRIA"
const CARD_WIDTH := 330.0

@onready var _root: Control = %WorthRoot
@onready var _yours: Label = %WorthYours
@onready var _grid: GridContainer = %WorthGrid
@onready var _verdict: Label = %WorthVerdict

var _node_id := ""
var _tween: Tween
var _card_rows: VBoxContainer


func _ready() -> void:
	_build_card()
	hide()
	DialogueManager.worth_it_requested.connect(_on_worth_it_requested)
	DialogueManager.node_started.connect(func(id: String) -> void: if id != _node_id: _hide())
	DialogueManager.node_finished.connect(func(id: String) -> void: if id == _node_id: _hide())
	DialogueManager.dialogue_stopped.connect(_hide)


## Tarjeta de la hoja (reference/ui/ "11 · Resultado"): título y tres barras con su cifra. El título es el Label de la escena.
func _build_card() -> void:
	var center: VBoxContainer = _yours.get_parent()
	var title: Label = center.get_node("WorthTitle")
	var card := PanelContainer.new()
	card.name = "ResultCard"
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", UiStyle.box(Color(0.02, 0.016, 0.03, 0.92), Color(0, 0, 0, 0), 0, Vector4(22, 18, 22, 20)))
	center.add_child(card)
	center.move_child(card, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	title.reparent(column)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UiStyle.style(title, UiStyle.cond_bold(1.5), UiStyle.px(36), UiStyle.WHITE, 0)
	_card_rows = VBoxContainer.new()
	_card_rows.name = "CardRows"
	_card_rows.add_theme_constant_override("separation", 8)
	column.add_child(_card_rows)
	UiStyle.style(_yours, UiStyle.semi(), UiStyle.px(26), UiStyle.WHITE, 0)
	UiStyle.style(_verdict, UiStyle.italic(), UiStyle.px(28), UiStyle.TEXT_DIM, 0)
	center.add_theme_constant_override("separation", 12)


func _fill_card(mine: Dictionary) -> void:
	for child in _card_rows.get_children():
		child.queue_free()
	var baseline := DialogueManager.ending_pasco(DialogueManager.get_ending(BASELINE_ENDING))
	var pasco_gain := DialogueManager.ending_pasco(mine) - baseline
	var rows := [
		["EMPRESA", "%d" % _metric(mine, "company"), UiStyle.ORANGE, float(_metric(mine, "company")) / float(DialogueManager.payoff_scale.get("company", 100))],
		["TRABAJADORES", "%d" % _metric(mine, "workers"), UiStyle.AMBER, float(_metric(mine, "workers")) / float(DialogueManager.payoff_scale.get("workers", 100))],
		# el valor social de verdad (Empresa + Trabajadores) y, si cambia, la diferencia contra el equilibrio de Nash
		["PASCO", ("%d  (%+d)" % [DialogueManager.ending_pasco(mine), pasco_gain]) if pasco_gain != 0 else "%d" % DialogueManager.ending_pasco(mine),
				UiStyle.WHITE if pasco_gain >= 0 else NEGATIVE,
				float(DialogueManager.ending_pasco(mine)) / float(DialogueManager.payoff_scale.get("pasco", 200))],
	]
	for row: Array in rows:
		var head := HBoxContainer.new()
		var label := Label.new()
		label.text = row[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style(label, UiStyle.cond_semi(2.0), UiStyle.px(24), UiStyle.WHITE, 0)
		var value := Label.new()
		value.text = row[1]
		UiStyle.style(value, UiStyle.cond_bold(), UiStyle.px(28), row[2], 0)
		head.add_child(label)
		head.add_child(value)
		var bar := StakeBar.new()
		bar.max_value = 1.0
		bar.value = clampf(row[3], 0.0, 1.0)
		bar.fill_color = row[2] if row[0] != "PASCO" else UiStyle.WHITE
		bar.custom_minimum_size = Vector2(0, 8)
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 1)
		group.add_child(head)
		group.add_child(bar)
		_card_rows.add_child(group)


func _on_worth_it_requested(node_id: String) -> void:
	_node_id = node_id
	var mine_id := ConsequenceManager.get_ending_or_default()
	var mine := DialogueManager.get_ending(mine_id)
	_yours.text = "Tu final: %s  ·  %s" % [mine.get("title", ""), mine.get("offer", "")]
	# a medianoche sin negociar no hubo ninguna frase de más: el final sin acuerdo trae su propio veredicto
	_verdict.text = str(mine.get("timeUpVerdict" if GameFlow.time_up and mine.has("timeUpVerdict") else "verdict", ""))
	_fill_card(mine)

	for child in _grid.get_children():
		child.queue_free()
	for header in ["", "EMPRESA", "TRABAJADORES", "PASCO (VALOR SOCIAL)"]:
		_add_cell(header, UiStyle.CAPTION, UiStyle.px(24), HORIZONTAL_ALIGNMENT_CENTER, UiStyle.cond_semi(2.0))

	# De mayor a menor valor social
	var ids: Array = DialogueManager.endings.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return DialogueManager.ending_pasco(DialogueManager.get_ending(a)) > DialogueManager.ending_pasco(DialogueManager.get_ending(b)))
	for id: String in ids:
		var ending := DialogueManager.get_ending(id)
		var is_mine := id == mine_id
		var title := "%s%s\n%s" % ["▶ " if is_mine else "", ending.get("title", ""), ending.get("offer", "")]
		_add_cell(title, MINE if is_mine else NEUTRAL, UiStyle.px(26), HORIZONTAL_ALIGNMENT_LEFT)
		for key in ["company", "workers", "pasco"]:
			var value := _metric(ending, key)
			var mine_value := _metric(mine, key)
			if is_mine:
				_add_cell("%d" % value, MINE, UiStyle.px(40), HORIZONTAL_ALIGNMENT_CENTER, UiStyle.cond_bold())
			else:
				var delta := value - mine_value
				var color := POSITIVE if delta > 0 else (NEGATIVE if delta < 0 else NEUTRAL)
				_add_cell("%d  (%+d)" % [value, delta], color, UiStyle.px(36), HORIZONTAL_ALIGNMENT_CENTER, UiStyle.cond_bold())

	show()
	_root.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, 0.6)


func _add_cell(text: String, color: Color, font_size: int, align: HorizontalAlignment, font: Font = null) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(270 if align == HORIZONTAL_ALIGNMENT_LEFT else 170, 44)
	UiStyle.style(label, font if font != null else UiStyle.cond_semi(), font_size, color, 0)
	_grid.add_child(label)


func _metric(ending: Dictionary, key: String) -> int:
	if key == "pasco":
		return DialogueManager.ending_pasco(ending)
	return int(ending.get(key, 0))


func _hide() -> void:
	_node_id = ""
	hide()
