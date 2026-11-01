extends CanvasLayer
## Interfaz de "VUELTA AL TAJO" (se arma por código; estilo común de la interfaz: UiStyle). Tres pantallas sobre la escena de la carrera:
##   * selección de vehículo (flechas o A/D para cambiar, Enter o EMPEZAR para correr, el auto gira detrás en vivo),
##   * HUD de carrera (vuelta, punto de control, cronómetro, tiempos por vuelta, rival, velocidad, aviso de R),
##   * resultado (tiempos, récord, medalla y REINICIAR / CAMBIAR VEHÍCULO / MENÚ).
## La lógica vive en race_level.gd; aquí solo se dibuja y se avisa al nivel de lo que pulsa el jugador.

const RaceSave := preload("res://scripts/race/race_save.gd")
const RaceTrack := preload("res://scripts/race/race_track.gd")

const MEDAL_COLORS := {
	"gold": Color(0.96, 0.78, 0.22),
	"silver": Color(0.8, 0.82, 0.88),
	"bronze": Color(0.8, 0.5, 0.26),
}
const MEDAL_NAMES := {"gold": "ORO", "silver": "PLATA", "bronze": "BRONCE", "": "SIN MEDALLA"}

var level: Node
var _root: Control
var _select: Control
var _hud: Control
var _result: Control

# selección
var _vehicle_title: Label
var _vehicle_desc: Label
var _unlock_label: Label
var _driver_title: Label
var _driver_role: Label
var _speed_bar: ProgressBar
var _accel_bar: ProgressBar
var _best_label_select: Label
var _medal_select: Control
var _radio_toggle: Button
var _chatter_toggle: Button
var _start_button: Button

# HUD
var _lap_label: Label
var _cp_label: Label
var _time_label: Label
var _best_label: Label
var _laps_box: VBoxContainer
var _speed_label: Label
var _rival_label: Label
var _hint_label: Label
var _banner: Label
var _countdown: Label
var _banner_time := 0.0
var _laps_shown := -1

# resultado
var _result_title: Label
var _result_record: Label
var _result_medal: Control
var _result_medal_name: Label
var _result_rows: VBoxContainer
var _result_rival: Label
var _restart_button: Button


func setup(race_level: Node) -> void:
	level = race_level
	layer = 20
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_hud()
	_build_select()
	_build_result()
	show_none()


# ---------------------------------------------------------------- piezas comunes

func _label(parent: Control, text: String, font: Font, size: int, color := UiStyle.WHITE, outline := 3) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(label, font, size, color, outline)
	parent.add_child(label)
	return label


func _place(control: Control, preset: int, left: float, top: float, right: float, bottom: float) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func _button(parent: Control, text: String, size_px: int, callback: Callable, focusable := true) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL if focusable else Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", UiStyle.cond_semi(2.0))
	button.add_theme_font_size_override("font_size", size_px)
	button.add_theme_color_override("font_color", UiStyle.WHITE)
	button.add_theme_color_override("font_hover_color", UiStyle.WHITE)
	button.add_theme_color_override("font_focus_color", UiStyle.WHITE)
	button.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL_BG, Color(1, 1, 1, 0.25), 3, Vector4(22, 8, 22, 10)))
	button.add_theme_stylebox_override("hover", UiStyle.box(Color(0.5, 0.07, 0.12, 0.92), UiStyle.ACCENT, 4, Vector4(22, 8, 22, 10)))
	button.add_theme_stylebox_override("focus", UiStyle.box(Color(0.5, 0.07, 0.12, 0.92), UiStyle.ACCENT, 4, Vector4(22, 8, 22, 10)))
	button.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.ACCENT, UiStyle.WHITE, 4, Vector4(22, 8, 22, 10)))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _panel(parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_BG, UiStyle.ACCENT, 4, Vector4(26, 16, 26, 18)))
	parent.add_child(panel)
	return panel


func _medal_node(parent: Control, diameter: float) -> Control:
	var medal := Control.new()
	medal.custom_minimum_size = Vector2(diameter, diameter)
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.draw.connect(func() -> void:
		var tint: Color = medal.get_meta("tint", Color(1, 1, 1, 0.0))
		if tint.a <= 0.0:
			medal.draw_arc(medal.size / 2.0, medal.size.x * 0.4, 0.0, TAU, 40, Color(1, 1, 1, 0.25), 3.0)
			return
		medal.draw_circle(medal.size / 2.0, medal.size.x * 0.46, tint.darkened(0.45))
		medal.draw_circle(medal.size / 2.0, medal.size.x * 0.40, tint)
		medal.draw_arc(medal.size / 2.0, medal.size.x * 0.30, 0.0, TAU, 40, tint.lightened(0.5), 3.0))
	parent.add_child(medal)
	return medal


func _set_medal(medal: Control, kind: String) -> void:
	medal.set_meta("tint", MEDAL_COLORS.get(kind, Color(1, 1, 1, 0.0)))
	medal.queue_redraw()


# ---------------------------------------------------------------- selección de vehículo

func _build_select() -> void:
	_select = Control.new()
	_select.name = "Select"
	_select.set_anchors_preset(Control.PRESET_FULL_RECT)
	_select.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_select)
	var title := _label(_select, "VUELTA AL TAJO", UiStyle.title(), UiStyle.title_px(UiStyle.px(96)), UiStyle.WHITE, 8)
	_place(title, Control.PRESET_TOP_LEFT, 48, 30, 700, 130)
	var sub := _label(_select, "3 VUELTAS · 8 PUNTOS DE CONTROL · CONTRARRELOJ", UiStyle.cond_semi(3.0), UiStyle.px(30), UiStyle.AMBER, 3)
	_place(sub, Control.PRESET_TOP_LEFT, 52, 118, 900, 160)

	var panel := _panel(_select)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 48
	panel.offset_right = 520
	panel.offset_top = -500
	panel.offset_bottom = -40
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var caption := _label(column, "ELIGE TU VEHÍCULO", UiStyle.cond_semi(3.0), UiStyle.px(22), UiStyle.CAPTION, 0)
	caption.name = "Caption"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	_button(row, "◄", 30, func() -> void: level.cycle_vehicle(-1), false)
	_vehicle_title = _label(row, "TAXI", UiStyle.cond_bold(1.0), UiStyle.px(46), UiStyle.WHITE, 2)
	_vehicle_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vehicle_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(row, "►", 30, func() -> void: level.cycle_vehicle(1), false)
	var driver_caption := _label(column, "PILOTO  (W / S)", UiStyle.cond_semi(3.0), UiStyle.px(18), UiStyle.CAPTION, 0)
	driver_caption.name = "DriverCaption"
	var driver_row := HBoxContainer.new()
	driver_row.add_theme_constant_override("separation", 10)
	column.add_child(driver_row)
	_button(driver_row, "▲", 24, func() -> void: level.cycle_driver(-1), false)
	_driver_title = _label(driver_row, "LUCÍA QUISPE", UiStyle.cond_bold(1.0), UiStyle.px(34), UiStyle.AMBER, 2)
	_driver_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_driver_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(driver_row, "▼", 24, func() -> void: level.cycle_driver(1), false)
	_driver_role = _label(column, "", UiStyle.body(), UiStyle.px(18), UiStyle.TEXT_DIM, 0)
	_driver_role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vehicle_desc = _label(column, "", UiStyle.body(), UiStyle.px(22), UiStyle.TEXT_DIM, 0)
	_vehicle_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vehicle_desc.custom_minimum_size = Vector2(420, 0)
	_speed_bar = _stat_row(column, "VELOCIDAD")
	_accel_bar = _stat_row(column, "ACELERACIÓN")
	var best_row := HBoxContainer.new()
	best_row.add_theme_constant_override("separation", 12)
	column.add_child(best_row)
	_medal_select = _medal_node(best_row, 38.0)
	_best_label_select = _label(best_row, "", UiStyle.cond_semi(1.0), UiStyle.px(26), UiStyle.WHITE, 0)
	_unlock_label = _label(column, "", UiStyle.cond_semi(1.0), UiStyle.px(20), UiStyle.AMBER, 0)
	_unlock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unlock_label.custom_minimum_size = Vector2(420, 0)
	# lo mismo que OPCIONES > AUDIO, a mano en la selección: la radio y la música del juego (para poner la propia) y los comentarios de los pilotos
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 12)
	column.add_child(toggles)
	_radio_toggle = _toggle(toggles, "RADIO Y MÚSICA", GameSettings.radio_enabled, GameSettings.set_radio_enabled)
	_chatter_toggle = _toggle(toggles, "COMENTARIOS", GameSettings.chatter_enabled, GameSettings.set_chatter_enabled)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	_start_button = _button(buttons, "EMPEZAR", 30, func() -> void: level.begin_countdown())
	_button(buttons, "MENÚ", 30, func() -> void: level.quit_to_menu())
	var tips := _label(_select, "A / D  vehículo   ·   W / S  piloto      ENTER  empezar      ESC  pausa", UiStyle.cond_semi(1.0), UiStyle.px(22), UiStyle.CAPTION, 2)
	_place(tips, Control.PRESET_BOTTOM_LEFT, 52, -34, 1000, -8)


## Interruptor de la selección: "TEXTO: SÍ" (encendido, relleno rojo) o "TEXTO: NO". Guarda al instante (`setter`).
func _toggle(parent: Control, text: String, getter: Callable, setter: Callable) -> Button:
	var button := _button(parent, text, 20, func() -> void: pass, false)
	button.toggle_mode = true
	button.button_pressed = getter.call()
	var refresh := func() -> void:
		button.text = "%s: %s" % [text, "SÍ" if button.button_pressed else "NO"]
	refresh.call()
	button.toggled.connect(func(on: bool) -> void:
		setter.call(on)
		refresh.call()
		Sfx.play("ui_tick", -8.0))
	return button


## Los interruptores siguen a OPCIONES: se pueden cambiar en la pausa con esta pantalla detrás.
func sync_toggles() -> void:
	_radio_toggle.set_pressed_no_signal(GameSettings.radio_enabled())
	_chatter_toggle.set_pressed_no_signal(GameSettings.chatter_enabled())
	_radio_toggle.text = "RADIO Y MÚSICA: %s" % ("SÍ" if _radio_toggle.button_pressed else "NO")
	_chatter_toggle.text = "COMENTARIOS: %s" % ("SÍ" if _chatter_toggle.button_pressed else "NO")


func _stat_row(parent: Control, text: String) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var label := _label(row, text, UiStyle.cond_semi(2.0), UiStyle.px(20), UiStyle.TEXT_DIM, 0)
	label.custom_minimum_size = Vector2(130, 0)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.custom_minimum_size = Vector2(250, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", UiStyle.box(UiStyle.TRACK))
	bar.add_theme_stylebox_override("fill", UiStyle.box(UiStyle.ACCENT))
	row.add_child(bar)
	return bar


func show_select() -> void:
	_select.visible = true
	_hud.visible = false
	_result.visible = false
	refresh_select()
	_start_button.grab_focus()


func refresh_select() -> void:
	var spec: Dictionary = level.VEHICLES[level.vehicle]
	_vehicle_title.text = str(spec["label"])
	var who: Dictionary = level.DRIVERS[level.driver]
	_driver_title.text = str(who["label"])
	_driver_role.text = str(who["role"])
	_vehicle_desc.text = str(spec["desc"])
	_speed_bar.value = clampf((float(spec["max"]) - 20.0) / 10.0, 0.05, 1.0)
	_accel_bar.value = clampf((float(spec["accel"]) - 8.0) / 10.0, 0.05, 1.0)
	var best := RaceSave.best_total(level.vehicle)
	_best_label_select.text = "MEJOR: " + RaceSave.format_time(best) if best > 0.0 else "SIN RÉCORD TODAVÍA"
	_set_medal(_medal_select, RaceSave.medal_for(level.vehicle, best))
	sync_toggles()
	var next_id := RaceSave.next_vehicle_to_unlock()  # los finales desbloquean los vehículos de a uno
	_unlock_label.text = "VEHÍCULOS %d/%d" % [RaceSave.unlocked_vehicle_count(), RaceSave.vehicle_total()]
	if next_id != "":
		_unlock_label.text += "  ·  termina un final nuevo para desbloquear: %s" % RaceSave.VEHICLE_NAMES[next_id]


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "Hud"
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	_lap_label = _label(_hud, "VUELTA 1/3", UiStyle.cond_bold(1.0), UiStyle.px(64), UiStyle.WHITE, 4)
	_place(_lap_label, Control.PRESET_TOP_LEFT, 32, 20, 420, 80)
	_cp_label = _label(_hud, "PUNTO 0/8", UiStyle.cond_semi(2.0), UiStyle.px(34), UiStyle.AMBER, 3)
	_place(_cp_label, Control.PRESET_TOP_LEFT, 36, 70, 420, 110)
	_time_label = _label(_hud, "0:00.000", UiStyle.cond_bold(1.0), UiStyle.px(92), UiStyle.WHITE, 5)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_time_label, Control.PRESET_CENTER_TOP, -220, 12, 220, 90)
	_best_label = _label(_hud, "", UiStyle.cond_semi(2.0), UiStyle.px(30), UiStyle.TEXT_DIM, 3)
	_best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_best_label, Control.PRESET_CENTER_TOP, -220, 82, 220, 112)
	var laps_panel := PanelContainer.new()
	laps_panel.add_theme_stylebox_override("panel", UiStyle.box(Color(0.06, 0.06, 0.09, 0.7), UiStyle.ACCENT, 3, Vector4(14, 8, 16, 10)))
	laps_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(laps_panel)
	_place(laps_panel, Control.PRESET_TOP_RIGHT, -250, 20, -30, 21)
	laps_panel.grow_vertical = Control.GROW_DIRECTION_END
	_laps_box = VBoxContainer.new()
	_laps_box.add_theme_constant_override("separation", 0)
	laps_panel.add_child(_laps_box)
	_speed_label = _label(_hud, "0", UiStyle.cond_bold(1.0), 72, UiStyle.WHITE, 0)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_speed_label.add_theme_constant_override("shadow_offset_y", 2)
	_place(_speed_label, Control.PRESET_BOTTOM_RIGHT, -340, -112, -100, -32)
	var unit := _label(_hud, "km/h", UiStyle.cond_semi(1.0), 24, Color("b8bac4"), 0)
	_place(unit, Control.PRESET_BOTTOM_RIGHT, -92, -62, -30, -30)
	_rival_label = _label(_hud, "", UiStyle.cond_semi(2.0), UiStyle.px(28), UiStyle.WHITE, 3)
	_place(_rival_label, Control.PRESET_BOTTOM_LEFT, 36, -80, 520, -40)
	_hint_label = _label(_hud, "", UiStyle.cond_semi(2.0), UiStyle.px(34), UiStyle.AMBER, 4)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_hint_label, Control.PRESET_CENTER_BOTTOM, -400, -120, 400, -70)
	_banner = _label(_hud, "", UiStyle.title(), UiStyle.title_px(UiStyle.px(54)), UiStyle.WHITE, 6)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_banner, Control.PRESET_CENTER_TOP, -400, 150, 400, 220)
	_countdown = _label(_hud, "", UiStyle.title(), UiStyle.title_px(UiStyle.px(260)), UiStyle.WHITE, 12)
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_countdown, Control.PRESET_CENTER, -300, -200, 300, 40)


func show_hud() -> void:
	_select.visible = false
	_hud.visible = true
	_result.visible = false
	_hint_label.text = ""
	_banner.text = ""
	_countdown.text = ""
	_laps_shown = -1
	_best_label.text = ("MEJOR  " + RaceSave.format_time(RaceSave.best_total(level.vehicle))) if RaceSave.best_total(level.vehicle) > 0.0 else ""
	update_hud()


func show_none() -> void:
	_select.visible = false
	_hud.visible = false
	_result.visible = false


## Cuenta regresiva: "3", "2", "1" y "¡YA!" (texto vacío la oculta).
func set_countdown(text: String, alpha := 1.0) -> void:
	_countdown.text = text
	_countdown.modulate.a = alpha
	_countdown.modulate = Color(1.0, 0.85, 0.3, alpha) if text == "¡YA!" else Color(1, 1, 1, alpha)


func flash(text: String, color := UiStyle.WHITE, seconds := 1.4) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_time = seconds


func set_hint(text: String) -> void:
	_hint_label.text = text


func update_hud() -> void:
	if level == null:
		return
	_lap_label.text = "VUELTA %d/%d" % [mini(level.lap + 1, RaceTrack.LAPS), RaceTrack.LAPS]
	_cp_label.text = "PUNTO %d/%d" % [level.next_cp, RaceTrack.CHECKPOINTS]
	_time_label.text = RaceSave.format_time(level.race_time).replace("--:--.---", "0:00.000")
	_speed_label.text = "%d" % int(absf(level.car.speed) * 3.6)
	_rebuild_laps()
	_rival_label.text = level.rival_gap_text()


func _rebuild_laps() -> void:
	var times: Array = level.lap_times
	var count := times.size()
	if count == _laps_shown:
		return
	_laps_shown = count
	for child in _laps_box.get_children():
		child.queue_free()
		_laps_box.remove_child(child)
	_label(_laps_box, "VUELTAS", UiStyle.cond_semi(3.0), UiStyle.px(20), UiStyle.CAPTION, 0)
	var fastest := INF
	for lap_time: Variant in times:
		fastest = minf(fastest, float(lap_time))
	for i in count:
		var color := UiStyle.GREEN if is_equal_approx(float(times[i]), fastest) and count > 1 else UiStyle.WHITE
		_label(_laps_box, "V%d   %s" % [i + 1, RaceSave.format_time(float(times[i]))], UiStyle.cond_semi(1.0), UiStyle.px(30), color, 0)
	if count == 0:
		_label(_laps_box, "—", UiStyle.cond_semi(1.0), UiStyle.px(30), UiStyle.TEXT_DIM, 0)


func _process(delta: float) -> void:
	if _banner_time > 0.0:
		_banner_time -= delta
		_banner.modulate.a = clampf(_banner_time / 0.4, 0.0, 1.0)
		if _banner_time <= 0.0:
			_banner.text = ""
	if _hud != null and _hud.visible:
		update_hud()


# ---------------------------------------------------------------- resultado

func _build_result() -> void:
	_result = Control.new()
	_result.name = "Result"
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_result)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.55)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.add_child(veil)
	var panel := _panel(_result)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -290
	panel.offset_right = 290
	panel.offset_top = -10
	panel.offset_bottom = 10
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	_result_title = _label(column, "CARRERA TERMINADA", UiStyle.title(), UiStyle.title_px(UiStyle.px(66)), UiStyle.WHITE, 5)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_record = _label(column, "", UiStyle.cond_bold(2.0), UiStyle.px(40), UiStyle.AMBER, 3)
	_result_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var medal_row := HBoxContainer.new()
	medal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	medal_row.add_theme_constant_override("separation", 14)
	column.add_child(medal_row)
	_result_medal = _medal_node(medal_row, 72.0)
	_result_medal_name = _label(medal_row, "", UiStyle.cond_bold(3.0), UiStyle.px(46), UiStyle.WHITE, 3)
	_result_rows = VBoxContainer.new()
	_result_rows.add_theme_constant_override("separation", 0)
	column.add_child(_result_rows)
	_result_rival = _label(column, "", UiStyle.cond_semi(1.0), UiStyle.px(28), UiStyle.WHITE, 0)
	_result_rival.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	_restart_button = _button(buttons, "REINICIAR", 26, func() -> void: level.restart())
	_button(buttons, "CAMBIAR VEHÍCULO", 26, func() -> void: level.back_to_select())
	_button(buttons, "MENÚ", 26, func() -> void: level.quit_to_menu())


func show_result(result: Dictionary) -> void:
	_select.visible = false
	_result.visible = true
	_hud.visible = false
	var medal := str(result.get("medal", ""))
	_result_record.text = "¡NUEVO RÉCORD!" if bool(result.get("record", false)) else ""
	if bool(result.get("lap_record", false)) and not bool(result.get("record", false)):
		_result_record.text = "¡MEJOR VUELTA!"
	_set_medal(_result_medal, medal)
	_result_medal_name.text = MEDAL_NAMES.get(medal, "SIN MEDALLA")
	_result_medal_name.add_theme_color_override("font_color", MEDAL_COLORS.get(medal, UiStyle.TEXT_DIM))
	for child in _result_rows.get_children():
		_result_rows.remove_child(child)
		child.queue_free()
	var laps: Array = result.get("laps", [])
	for i in laps.size():
		_row(_result_rows, "VUELTA %d" % [i + 1], RaceSave.format_time(float(laps[i])), UiStyle.WHITE)
	_row(_result_rows, "TIEMPO TOTAL", RaceSave.format_time(float(result.get("total", 0.0))), UiStyle.AMBER)
	_row(_result_rows, "MEJOR TIEMPO", RaceSave.format_time(float(result.get("best", 0.0))), UiStyle.TEXT_DIM)
	var rival_total := float(result.get("rival_total", 0.0))
	if rival_total > 0.0:
		var beat := bool(result.get("beat_rival", false))
		_result_rival.text = ("¡LE GANASTE A %s!" % level.rival_name() if beat else "%s LLEGÓ PRIMERO (%s)" % [level.rival_name(), RaceSave.format_time(rival_total)])
		_result_rival.add_theme_color_override("font_color", UiStyle.GREEN if beat else UiStyle.NAME_RED)
	else:
		_result_rival.text = ""
	_restart_button.grab_focus()


func _row(parent: Control, left: String, right: String, color: Color) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var a := _label(row, left, UiStyle.cond_semi(2.0), UiStyle.px(30), color, 0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := _label(row, right, UiStyle.cond_bold(1.0), UiStyle.px(34), color, 0)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


# ---------------------------------------------------------------- teclado de la selección

func _input(event: InputEvent) -> void:
	if level == null or not _select.visible:
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		level.cycle_vehicle(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		level.cycle_vehicle(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
		level.cycle_driver(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
		level.cycle_driver(1)
		get_viewport().set_input_as_handled()
