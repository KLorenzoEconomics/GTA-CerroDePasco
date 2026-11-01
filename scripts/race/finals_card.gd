extends Control
## Tarjetas de los finales (menú principal; scripts/race/ y FEATURE_RACE):
##   * UNLOCKED: "FINAL 1/4 DESBLOQUEADO". Sale al volver al menú tras terminar una partida con un final nuevo: el logro, las cuatro portadas con
##     la nueva destacada y el TRUCO que ese final revela (el primero siempre es CARRONEGRO; con el cuarto se activa VUELTA AL TAJO).
##   * GATE: "FINALES COMPLETADOS 1/4". Sale al pulsar JUGAR mientras falten finales por ver: las portadas (un clic en cada una muestra, si se
##     quiere, una pista de cómo llegar a ese final), los trucos ya revelados y los que faltan (???) y cuánto falta para tener todos los
##     vehículos de VUELTA AL TAJO. JUGAR sigue con la partida; VOLVER regresa al menú.
## Sale siempre al pulsar JUGAR (con 0, 1-3 o los 4 finales vistos); con el minijuego apagado no existe.

signal finished(play: bool)

enum Mode { UNLOCKED, GATE }

const RaceSave := preload("res://scripts/race/race_save.gd")
## Tamaño de las portadas: en la tarjeta de logro (con más texto) son un poco más chicas para que todo quepa en 720 de alto.
const COVER_SIZE := Vector2(124.0, 165.0)
const COVER_SIZE_SMALL := Vector2(124.0, 165.0)
## Pistas opcionales de cada final (se ven al hacer clic en su portada): [pista (sin verlo), cómo se llega (ya visto)].
const HINTS := {
	"END_VERDADERO": [
		"Hay un trato donde la empresa y el sindicato ganan más que con el 4 %. Búscalo en la sala y fírmalo a tiempo.",
		"Propón el 8 % con cláusula de productividad y paz laboral («un trato donde los dos ganan más») y, al final, firma.",
	],
	"END_PAZFRIA": [
		"Si no aprietas a nadie, la empresa ofrece lo de siempre y el sindicato lo acepta.",
		"En la primera decisión pídele al ingeniero que ofrezca el 4 %. Es el equilibrio de Nash: estable, pero se pierde valor.",
	],
	"END_APAGADA": [
		"A veces humillar al rival vuelve creíble una amenaza que no lo era.",
		"En la primera decisión dile a Lucía que su huelga es un farol: se ofende y la huelga estalla.",
	],
	"END_ORGULLO": [
		"Tener la solución sobre la mesa no sirve si nadie estira la mano a tiempo.",
		"Propón el trato del 8 % pero, en la última decisión, elige esperar (o deja que se acabe el tiempo): vence el plazo.",
	],
}

var mode := Mode.GATE
var ending := ""  # UNLOCKED: el final nuevo

var _primary: Button
var _panel: PanelContainer
var _cells: Array[Control] = []
var _pulse: Tween
var _hint: Label
var _hint_for := ""
var _frames := {}  # id de final -> marco de su portada


func _ready() -> void:
	name = "FinalsCard"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(0.0, 0.0, 0.02, 0.78)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiStyle.box(Color(0.05, 0.055, 0.08, 0.96), UiStyle.ACCENT, 6, Vector4(34, 16, 34, 18)))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()  # centra la tarjeta sin depender del tamaño del padre al armarla
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)

	var seen := RaceSave.seen_endings()
	var total := RaceSave.ENDINGS.size()
	var unlocked := mode == Mode.UNLOCKED
	var header := _label(column, "LOGRO DESBLOQUEADO" if unlocked else "TU PROGRESO", UiStyle.cond_semi(5.0), 22, UiStyle.AMBER)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title_text := "FINAL %d/%d DESBLOQUEADO" % [seen.size(), total] if unlocked else "FINALES COMPLETADOS %d/%d" % [seen.size(), total]
	var title := _label(column, title_text, UiStyle.title(), UiStyle.title_px(UiStyle.px(72)), UiStyle.WHITE, 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if unlocked and RaceSave.ACHIEVEMENTS.has(ending):
		var achievement: Array = RaceSave.ACHIEVEMENTS[ending]
		var name_label := _label(column, "★  " + str(achievement[0]), UiStyle.cond_bold(3.0), 34, UiStyle.WHITE)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var text := _label(column, str(achievement[1]), UiStyle.body(), 20, UiStyle.TEXT_DIM, 0)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(760, 0)

	if unlocked:
		_build_covers(column, seen)
		_build_reward_box(column)
		var note_text := "¡TODOS LOS VEHÍCULOS DE VUELTA AL TAJO DESBLOQUEADOS!  La encuentras en el menú principal." if seen.size() >= total \
				else "Cada final nuevo desbloquea un vehículo en VUELTA AL TAJO  ·  te faltan %d" % (total - seen.size())
		var note := _label(column, note_text, UiStyle.cond_semi(1.5), 24, UiStyle.GREEN if seen.size() >= total else UiStyle.AMBER)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_panel.custom_minimum_size = Vector2(1120, 0)
		var body := HBoxContainer.new()
		body.add_theme_constant_override("separation", 44)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(body)
		# izquierda: las cuatro portadas y la pista del final elegido; derecha: los trucos
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 10)
		left.custom_minimum_size = Vector2(580, 0)
		left.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(left)
		_section(left, "FINALES")
		_build_covers(left, seen)
		var hint_box := PanelContainer.new()
		hint_box.add_theme_stylebox_override("panel", UiStyle.box(Color(0.1, 0.1, 0.14, 0.95), Color(1, 1, 1, 0.12), 3, Vector4(16, 10, 16, 12)))
		hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left.add_child(hint_box)
		_hint = _label(hint_box, "", UiStyle.body(), 19, UiStyle.TEXT_DIM, 0)
		_hint.name = "Hint"
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint.custom_minimum_size = Vector2(530, 68)
		_select_hint("")
		var right := VBoxContainer.new()
		right.add_theme_constant_override("separation", 8)
		right.custom_minimum_size = Vector2(470, 0)
		right.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(right)
		_build_reward_chips(right, seen)
		_build_race_progress(column)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	if unlocked:
		_primary = _button(buttons, "CONTINUAR", func() -> void: finished.emit(true))
	else:
		_primary = _button(buttons, "JUGAR", func() -> void: finished.emit(true))
		_button(buttons, "VOLVER", func() -> void: finished.emit(false))
	_primary.grab_focus.call_deferred()
	_animate_in()


func _label(parent: Control, text: String, font: Font, size: int, color: Color, outline := 3) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(label, font, size, color, outline)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", UiStyle.cond_semi(2.0))
	button.add_theme_font_size_override("font_size", 30)
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, UiStyle.WHITE)
	button.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL_BG, Color(1, 1, 1, 0.25), 3, Vector4(26, 8, 26, 10)))
	button.add_theme_stylebox_override("hover", UiStyle.box(Color(0.5, 0.07, 0.12, 0.92), UiStyle.ACCENT, 4, Vector4(26, 8, 26, 10)))
	button.add_theme_stylebox_override("focus", UiStyle.box(Color(0.5, 0.07, 0.12, 0.92), UiStyle.ACCENT, 4, Vector4(26, 8, 26, 10)))
	button.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.ACCENT, UiStyle.WHITE, 4, Vector4(26, 8, 26, 10)))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


## Las cuatro portadas: vistas a color con marco ámbar (la nueva, con un destello y "NUEVO"), por ver a oscuras con "?".
func _build_covers(parent: Control, seen: Array[String]) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	for id: String in RaceSave.ENDINGS:
		var is_seen := seen.has(id)
		var is_new := mode == Mode.UNLOCKED and id == ending
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cell)
		_cells.append(cell)
		var holder := Control.new()
		holder.name = "Cover_" + id
		var cover_size := COVER_SIZE_SMALL if mode == Mode.UNLOCKED else COVER_SIZE
		holder.custom_minimum_size = cover_size + Vector2(8, 8)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(holder)
		if mode == Mode.GATE:  # un clic en la portada muestra su pista
			holder.mouse_filter = Control.MOUSE_FILTER_STOP
			holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			holder.gui_input.connect(_on_cover_input.bind(id))
		var frame := ColorRect.new()
		frame.name = "Frame"
		_frames[id] = frame
		frame.color = UiStyle.AMBER if is_seen else Color(1, 1, 1, 0.16)
		frame.size = holder.custom_minimum_size
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(frame)
		var cover := TextureRect.new()
		cover.position = Vector2(4, 4)
		cover.size = cover_size
		cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(RaceSave.COVERS[id]):
			cover.texture = load(RaceSave.COVERS[id]) as Texture2D
		cover.modulate = Color.WHITE if is_seen else Color(0.06, 0.06, 0.09)
		holder.add_child(cover)
		if not is_seen:
			var lock := _label(holder, "?", UiStyle.cond_bold(), 64, Color(1, 1, 1, 0.45), 0)
			lock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if is_new:
			var tag := _label(holder, " NUEVO ", UiStyle.cond_bold(2.0), 20, UiStyle.WHITE, 0)
			tag.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.ACCENT, Color(0, 0, 0, 0), 0, Vector4(6, 0, 6, 0)))
			tag.position = Vector2(8, 10)
			_pulse_frame(frame)
		var caption := _label(cell, str(RaceSave.ENDING_NAMES[id]).to_upper() if is_seen else "???", UiStyle.cond_semi(1.5), 20,
				UiStyle.WHITE if is_seen else UiStyle.TEXT_DIM, 2)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _on_cover_input(event: InputEvent, id: String) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_select_hint("" if _hint_for == id else id)
		Sfx.play("ui_select", -8.0)


## Muestra la pista (final por ver) o cómo se llegó (final visto) del final elegido; "" = el texto que invita a hacer clic.
func _select_hint(id: String) -> void:
	_hint_for = id
	for key: String in _frames:
		var frame: ColorRect = _frames[key]
		frame.color = UiStyle.WHITE if key == id else (UiStyle.AMBER if RaceSave.has_seen(key) else Color(1, 1, 1, 0.16))
	if _hint == null:
		return
	if id == "" or not HINTS.has(id):
		_hint.text = "Haz clic en una portada para ver una pista de cómo llegar a ese final."
		_hint.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		return
	var seen := RaceSave.has_seen(id)
	var entry: Array = HINTS[id]
	_hint.text = "%s  %s" % ["CÓMO LO CONSEGUISTE:" if seen else "PISTA:", entry[1] if seen else entry[0]]
	_hint.add_theme_color_override("font_color", UiStyle.AMBER if seen else UiStyle.WHITE)


func _pulse_frame(frame: ColorRect) -> void:
	_pulse = create_tween().set_loops()
	_pulse.tween_property(frame, "color", Color(1.0, 0.95, 0.75), 0.7).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(frame, "color", UiStyle.ACCENT, 0.7).set_trans(Tween.TRANS_SINE)


## El truco que acaba de revelar el final nuevo (y, en el mejor final, el de Lucía), con el código para escribir en la partida.
func _build_reward_box(parent: Control) -> void:
	var reward := RaceSave.reward_for(ending)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiStyle.box(Color(0.1, 0.1, 0.14, 0.95), UiStyle.ACCENT, 5, Vector4(18, 8, 18, 10)))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 0)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(inner)
	if reward.is_empty():
		_label(inner, "Este final no revela un truco nuevo.", UiStyle.body(), 20, UiStyle.TEXT_DIM, 0)
		return
	_label(inner, "NUEVO TRUCO  ·  %s" % reward["name"], UiStyle.cond_semi(3.0), 20, UiStyle.NAME_RED, 0)
	var code := _label(inner, str(reward["code"]), UiStyle.cond_bold(6.0), 46, UiStyle.AMBER, 3)
	code.name = "RewardCode"
	var text := _label(inner, str(reward["text"]) + "  Escribe el código durante la partida.", UiStyle.body(), 19, UiStyle.TEXT_DIM, 0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(740, 0)
	if ending == "END_VERDADERO":
		_label(inner, "Y además: CAFECONLUCIA (Lucía te llama al salir con el mejor acuerdo).", UiStyle.body(), 19, UiStyle.AMBER, 0)


## Rótulo de sección (ámbar, espaciado) de la ventana de progreso.
func _section(parent: Control, text: String, hint := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	_label(row, text, UiStyle.cond_semi(5.0), 18, UiStyle.AMBER, 0)
	if hint != "":
		var note := _label(row, hint, UiStyle.body(), 15, UiStyle.CAPTION, 0)
		note.size_flags_vertical = Control.SIZE_SHRINK_END


## Una fila de la lista de trucos: etiqueta ("FINAL 2"), código y qué da. Sin revelar: "?  ?  ?" y cuándo se revela.
func _reward_row(parent: Control, node_name: String, tag: String, code_text: String, sub_text: String, revealed: bool) -> void:
	var chip := PanelContainer.new()
	chip.name = node_name
	chip.add_theme_stylebox_override("panel", UiStyle.box(Color(0.1, 0.1, 0.14, 0.95), UiStyle.AMBER if revealed else Color(1, 1, 1, 0.18), 4, Vector4(14, 5, 12, 6)))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var tag_label := _label(row, tag, UiStyle.cond_semi(3.0), 15, UiStyle.CAPTION, 0)
	tag_label.custom_minimum_size = Vector2(64, 0)
	tag_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var code := _label(row, code_text, UiStyle.cond_bold(2.0), 26 if revealed else 28, UiStyle.AMBER if revealed else UiStyle.TEXT_DIM, 0)
	code.name = "Code"
	code.custom_minimum_size = Vector2(196, 0)
	code.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sub := _label(row, sub_text, UiStyle.cond_semi(1.0), 16, UiStyle.WHITE if revealed else UiStyle.TEXT_DIM, 0)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Los trucos de los finales: el que ya se reveló con su código, y ??? para los que faltan (para volver a jugar); al final el extra de Lucía.
func _build_reward_chips(parent: Control, seen: Array[String]) -> void:
	_section(parent, "TRUCOS", "se escriben con el teclado durante la partida")
	for i in RaceSave.REWARDS.size():
		var reward: Array = RaceSave.REWARDS[i]
		var revealed := i < seen.size()
		_reward_row(parent, "Reward%d" % i, "FINAL %d" % (i + 1), str(reward[0]) if revealed else "?  ?  ?",
				str(reward[1]) if revealed else "se revela al terminar", revealed)
	var bonus_seen := seen.has("END_VERDADERO")  # Extra: el truco de Lucía, que se revela con el mejor acuerdo
	_reward_row(parent, "RewardCafe", "EXTRA", "CAFECONLUCIA" if bonus_seen else "?  ?  ?",
			"Lucía te llama (mejor final)" if bonus_seen else "se revela con el mejor final", bonus_seen)


## Cuánto falta para tener todos los vehículos de VUELTA AL TAJO: una barra de cinco tramos (el taxi de Wilmer y uno por final).
func _build_race_progress(parent: Control) -> void:
	var count := RaceSave.unlocked_vehicle_count()
	var total := RaceSave.vehicle_total()
	var next_id := RaceSave.next_vehicle_to_unlock()
	var missing := total - count
	var tail := "¡Todos los vehículos desbloqueados!"
	if not RaceSave.is_unlocked():
		tail = "VUELTA AL TAJO se desbloquea al terminar tu primer final; después, un vehículo nuevo por cada final."
	elif next_id != "":
		tail = "Te %s %d %s: el próximo vehículo es %s." % ["falta" if missing == 1 else "faltan", missing, "final" if missing == 1 else "finales",
				str(RaceSave.VEHICLE_NAMES[next_id])]
	var title := _label(parent, "VUELTA AL TAJO  ·  VEHÍCULOS %d/%d" % [count, total], UiStyle.cond_semi(3.0), 22,
			UiStyle.GREEN if next_id == "" else UiStyle.AMBER, 2)
	title.name = "RaceProgress"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := HBoxContainer.new()
	bar.name = "RaceBar"
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bar)
	var ids: Array[String] = ["taxi"]
	ids.append_array(RaceSave.UNLOCK_ORDER)
	for id in ids:
		var got := RaceSave.vehicle_unlocked(id)
		var slot := VBoxContainer.new()
		slot.add_theme_constant_override("separation", 2)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(slot)
		var segment := ColorRect.new()
		segment.custom_minimum_size = Vector2(190, 8)
		segment.color = UiStyle.AMBER if got else Color(1, 1, 1, 0.16)
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(segment)
		var name_label := _label(slot, str(RaceSave.VEHICLE_NAMES[id]), UiStyle.cond_semi(1.0), 16, UiStyle.WHITE if got else UiStyle.TEXT_DIM, 0)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var note := _label(parent, tail, UiStyle.body(), 19, UiStyle.TEXT_DIM, 0)
	note.name = "RaceNote"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Entra con un fundido corto; las portadas aparecen una tras otra.
func _animate_in() -> void:
	_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.35)
	for i in _cells.size():
		_cells[i].modulate.a = 0.0
		tween.tween_property(_cells[i], "modulate:a", 1.0, 0.3).set_delay(0.25 + i * 0.12)
	Sfx.play("chime_pareto" if mode == Mode.UNLOCKED else "ui_select", -6.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finished.emit(mode == Mode.UNLOCKED)  # el logro se cierra; el progreso vuelve al menú sin jugar
