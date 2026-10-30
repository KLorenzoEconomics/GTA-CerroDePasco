extends Control
## Tarjetas de los finales (menú principal; scripts/race/ y FEATURE_RACE):
##   * UNLOCKED: "FINAL 1/4 DESBLOQUEADO". Sale al volver al menú tras terminar una partida con un final nuevo: el logro, las cuatro portadas con
##     la nueva destacada y el TRUCO que ese final revela (el primero siempre es CARRONEGRO; con el cuarto se activa VUELTA AL TAJO).
##   * GATE: "FINALES COMPLETADOS 1/4". Sale al pulsar JUGAR mientras falten finales por ver: las portadas, los trucos ya revelados y los que
##     faltan (???), y el aviso de que con los 4 finales se activa VUELTA AL TAJO. JUGAR sigue con la partida; VOLVER regresa al menú.
## La primera vez que se pulsa JUGAR (ningún final visto) no sale nada: la partida empieza con normalidad.

signal finished(play: bool)

enum Mode { UNLOCKED, GATE }

const RaceSave := preload("res://scripts/race/race_save.gd")
## Tamaño de las portadas: en la tarjeta de logro (con más texto) son un poco más chicas para que todo quepa en 720 de alto.
const COVER_SIZE := Vector2(150.0, 200.0)
const COVER_SIZE_SMALL := Vector2(124.0, 165.0)

var mode := Mode.GATE
var ending := ""  # UNLOCKED: el final nuevo

var _primary: Button
var _panel: PanelContainer
var _cells: Array[Control] = []
var _pulse: Tween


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
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)

	var seen := RaceSave.seen_endings()
	var total := RaceSave.ENDINGS.size()
	var unlocked := mode == Mode.UNLOCKED
	var header := _label(column, "LOGRO DESBLOQUEADO" if unlocked else "TU PROGRESO", UiStyle.cond_semi(5.0), 22, UiStyle.AMBER)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title_text := "FINAL %d/%d DESBLOQUEADO" % [seen.size(), total] if unlocked else "FINALES COMPLETADOS %d/%d" % [seen.size(), total]
	var title := _label(column, title_text, UiStyle.title(), UiStyle.title_px(UiStyle.px(84)), UiStyle.WHITE, 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if unlocked and RaceSave.ACHIEVEMENTS.has(ending):
		var achievement: Array = RaceSave.ACHIEVEMENTS[ending]
		var name_label := _label(column, "★  " + str(achievement[0]), UiStyle.cond_bold(3.0), 34, UiStyle.WHITE)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var text := _label(column, str(achievement[1]), UiStyle.body(), 20, UiStyle.TEXT_DIM, 0)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(760, 0)

	_build_covers(column, seen)
	if unlocked:
		_build_reward_box(column)
	else:
		_build_reward_chips(column, seen)

	var note_text := ""
	if seen.size() >= total:
		note_text = "¡VUELTA AL TAJO DESBLOQUEADA!  La encuentras en el menú principal."
	else:
		note_text = "Termina los %d finales y se activará VUELTA AL TAJO  ·  te faltan %d" % [total, total - seen.size()]
	var note := _label(column, note_text, UiStyle.cond_semi(1.5), 24, UiStyle.GREEN if seen.size() >= total else UiStyle.AMBER)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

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
		var frame := ColorRect.new()
		frame.name = "Frame"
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


## Los cuatro trucos de los finales: el que ya se reveló con su código, y ??? para los que faltan (para volver a jugar).
func _build_reward_chips(parent: Control, seen: Array[String]) -> void:
	var title := _label(parent, "TRUCOS DE LOS FINALES", UiStyle.cond_semi(4.0), 20, UiStyle.CAPTION, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	for i in RaceSave.REWARDS.size():
		var reward: Array = RaceSave.REWARDS[i]
		var revealed := i < seen.size()
		var chip := PanelContainer.new()
		chip.name = "Reward%d" % i
		chip.custom_minimum_size = Vector2(190, 0)
		chip.add_theme_stylebox_override("panel", UiStyle.box(Color(0.1, 0.1, 0.14, 0.95), UiStyle.AMBER if revealed else Color(1, 1, 1, 0.18), 4, Vector4(12, 6, 10, 8)))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chip)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 0)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(inner)
		_label(inner, "FINAL %d" % (i + 1), UiStyle.cond_semi(3.0), 16, UiStyle.CAPTION, 0)
		var code_text := str(reward[0]) if revealed else "?  ?  ?"
		var code := _label(inner, code_text, UiStyle.cond_bold(2.0), 26 if revealed else 30, UiStyle.AMBER if revealed else UiStyle.TEXT_DIM, 0)
		code.name = "Code"
		var sub := _label(inner, str(reward[1]) if revealed else ("+ VUELTA AL TAJO" if i == RaceSave.REWARDS.size() - 1 else "se revela al terminar"),
				UiStyle.cond_semi(1.0), 15, UiStyle.WHITE if revealed else UiStyle.TEXT_DIM, 0)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size = Vector2(166, 0)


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
