extends Control
## OPCIONES del menú principal (se arma por código; lo abre main_menu.gd sobre el video de fondo).
##   CONTROLES     los controles del juego a pie y manejando, con las teclas que el jugador tiene ahora;
##   SENSIBILIDAD  la del ratón a pie y la de la cámara al manejar (deslizadores, se aplican al instante);
##   PANTALLA      modo (pantalla completa o ventana), resolución y escala 3D (se aplican al instante);
##   AUDIO        volumen general, música, voces y efectos / ambiente (deslizadores, se aplican al instante);
##   BOTONES       cambiar la tecla de cada acción (clic y pulsar la nueva; Esc cancela; si la tecla ya la usaba otra acción, se intercambian).
## Se guardan en user://settings.cfg (GameSettings). Teclado: ↑ ↓ para elegir, ← → para ajustar o cambiar de pestaña, Enter confirma,
## Esc vuelve. El estilo es el del kit de la interfaz (reference/ui/): panel oscuro, filete rojo, rótulos en mayúsculas con espaciado.

signal closed

const AssetFolder := preload("res://scripts/asset_folder.gd")

const TABS := ["CONTROLES", "SENSIBILIDAD", "PANTALLA", "AUDIO", "BOTONES"]
const PANEL_SIZE := Vector2(860.0, 560.0)
const CHIP_BG := Color("1b1c26")
const CHIP_BORDER := Color("454858")

var tab := 0
## Acción esperando una tecla nueva ("" = ninguna); la comprueban las pruebas.
var capturing := ""

var _tab_buttons: Array[Button] = []
var _content: VBoxContainer
var _footer: Label
var _key_buttons := {}
var _mode_option: OptionButton
var _resolution_option: OptionButton
var _display_note: Label
## Muestras que suenan al mover un deslizador de AUDIO: capa ("voice", "music", "effects") -> reproductores. Sin ventana (pruebas) no suenan.
var samples_enabled := DisplayServer.get_name() != "headless"
var _samples := {}
var _sample_tweens := {}
var _sample_timer: Timer
var _hint_default := "↑ ↓ elegir  ·  ← → ajustar  ·  Enter confirmar  ·  Esc volver"


func _ready() -> void:
	name = "Options"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.03, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = PANEL_SIZE
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -PANEL_SIZE.x / 2.0
	panel.offset_right = PANEL_SIZE.x / 2.0
	panel.offset_top = -PANEL_SIZE.y / 2.0
	panel.offset_bottom = PANEL_SIZE.y / 2.0
	var style := UiStyle.box(Color(0.058, 0.063, 0.086, 0.96), Color(0, 0, 0, 0), 0, Vector4(34, 26, 34, 22))
	style.border_color = UiStyle.RED
	style.border_width_top = 3
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var kicker := Label.new()
	kicker.text = "MENÚ  ·  AJUSTES"
	UiStyle.style(kicker, UiStyle.cond_semi(3.0), 15, UiStyle.CAPTION, 0)
	column.add_child(kicker)
	var title := Label.new()
	title.text = "OPCIONES"
	UiStyle.style(title, UiStyle.title(2.0), UiStyle.title_px(46), UiStyle.WHITE, 0)
	column.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	column.add_child(tabs)
	for i in TABS.size():
		var button := Button.new()
		button.text = TABS[i]
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(0, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(show_tab.bind(i))
		tabs.add_child(button)
		_tab_buttons.append(button)
	var rule := ColorRect.new()
	rule.color = Color(1, 1, 1, 0.12)
	rule.custom_minimum_size = Vector2(0, 1)
	column.add_child(rule)

	_content = VBoxContainer.new()
	_content.name = "Content"
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.custom_minimum_size = Vector2(0, 392)  # las pestañas ocupan casi lo mismo: el panel apenas salta al cambiar
	_content.add_theme_constant_override("separation", 10)
	column.add_child(_content)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	column.add_child(bottom)
	_footer = Label.new()
	_footer.text = _hint_default
	_footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(_footer, UiStyle.body(), 15, UiStyle.CAPTION, 0)
	bottom.add_child(_footer)
	var back := _flat_button("VOLVER", 130)
	back.name = "Back"
	back.pressed.connect(close)
	bottom.add_child(back)

	get_window().size_changed.connect(_refresh_display, CONNECT_DEFERRED)  # F11 o la ventana arrastrada con esta pestaña abierta
	show_tab(0)


## Muestra la pestaña i y deja el foco en su primer control.
func show_tab(index: int) -> void:
	tab = clampi(index, 0, TABS.size() - 1)
	cancel_capture()
	_release_samples()
	for i in _tab_buttons.size():
		_style_tab(_tab_buttons[i], i == tab)
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_key_buttons.clear()
	_mode_option = null
	_resolution_option = null
	_display_note = null
	match TABS[tab]:
		"CONTROLES":
			_build_controls()
		"SENSIBILIDAD":
			_build_sensitivity()
		"PANTALLA":
			_build_display()
		"AUDIO":
			_build_audio()
		"BOTONES":
			_build_buttons()


func _style_tab(button: Button, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.9, 0.11, 0.2, 0.16) if active else Color(0, 0, 0, 0)
	sb.border_color = UiStyle.RED if active else Color(0, 0, 0, 0)
	sb.border_width_bottom = 3
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, sb)
	var focus := sb.duplicate() as StyleBoxFlat
	focus.border_color = UiStyle.RED
	focus.bg_color = Color(0.9, 0.11, 0.2, 0.28)
	button.add_theme_stylebox_override("focus", focus)
	UiStyle.style(button, UiStyle.cond_bold(3.0), 20, UiStyle.WHITE if active else Color(0.72, 0.74, 0.8), 0)
	for key in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, UiStyle.WHITE)


func _flat_button(text: String, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(width, 36)
	_style_flat(button)
	return button


func _style_flat(button: Button) -> void:
	var normal := UiStyle.box(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), 0, Vector4(14, 4, 14, 4))
	normal.border_color = Color(1, 1, 1, 0.2)
	normal.border_width_bottom = 1
	normal.border_width_top = 1
	normal.border_width_left = 1
	normal.border_width_right = 1
	var hot := UiStyle.box(Color(0.9, 0.11, 0.2, 0.32), Color(0, 0, 0, 0), 0, Vector4(14, 4, 14, 4))
	hot.border_color = UiStyle.RED
	hot.border_width_bottom = 1
	hot.border_width_top = 1
	hot.border_width_left = 1
	hot.border_width_right = 1
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hot)
	button.add_theme_stylebox_override("pressed", hot)
	button.add_theme_stylebox_override("focus", hot)
	UiStyle.style(button, UiStyle.cond_bold(2.0), 18, UiStyle.WHITE, 0)


func _section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	UiStyle.style(label, UiStyle.cond_semi(3.0), 15, UiStyle.RED.lightened(0.25), 0)
	return label


## Recuadro de una tecla.
func _chip(text: String) -> Control:
	var chip := PanelContainer.new()
	var sb := UiStyle.box(CHIP_BG, Color(0, 0, 0, 0), 0, Vector4(9, 2, 9, 3))
	sb.border_color = CHIP_BORDER
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	chip.add_theme_stylebox_override("panel", sb)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.text = text
	UiStyle.style(label, UiStyle.cond_bold(1.0), 18, UiStyle.WHITE, 0)
	chip.add_child(label)
	return chip


## Fila "teclas ........ descripción".
func _bind_row(keys: Array, description: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size = Vector2(0, 30)
	var holder := HBoxContainer.new()
	holder.add_theme_constant_override("separation", 5)
	holder.custom_minimum_size = Vector2(176, 0)
	for key: String in keys:
		holder.add_child(_chip(key))
	row.add_child(holder)
	var label := Label.new()
	label.text = description
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style(label, UiStyle.body(), 18, Color(0.9, 0.9, 0.94), 0)
	row.add_child(label)
	return row


# ---------- CONTROLES ----------

func _build_controls() -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 34)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 9)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 9)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)

	var k := GameSettings.key_label
	left.add_child(_section("A PIE"))
	left.add_child(_bind_row([k.call("move_forward"), k.call("move_left"), k.call("move_back"), k.call("move_right")], "Moverse"))
	left.add_child(_bind_row([k.call("run")], "Correr"))
	left.add_child(_bind_row([k.call("advance")], "Saltar"))
	left.add_child(_bind_row(["Clic"], "Pasar el diálogo"))
	left.add_child(_bind_row([k.call("interact")], "Interactuar"))
	left.add_child(_bind_row([k.call("vision")], "Visión de Equilibrio · pensar como Nash"))
	left.add_child(_bind_row([k.call("attack"), "Clic"], "Golpear"))
	left.add_child(_bind_row(["Ratón"], "Mirar alrededor"))
	left.add_child(_bind_row(["1", "2", "3"], "Elegir una opción (o clic)"))
	left.add_child(_bind_row([k.call("advance") + " / Clic (1 s)"], "Saltar la cinemática"))

	right.add_child(_section("MANEJANDO"))
	right.add_child(_bind_row([k.call("move_forward"), k.call("move_back")], "Acelerar y frenar"))
	right.add_child(_bind_row([k.call("move_left"), k.call("move_right")], "Girar"))
	right.add_child(_bind_row([k.call("advance")], "Freno de mano (derrape)"))
	right.add_child(_bind_row([k.call("advance") + " ×3"], "¡MÁS RÁPIDO! (pulsa tres veces)"))
	right.add_child(_bind_row(["Ratón"], "Mover la cámara"))
	right.add_child(_bind_row(["Rueda"], "Cambiar de estación de radio"))
	right.add_child(_section("EN LA NEGOCIACIÓN"))
	right.add_child(_bind_row(["1", "2", "3"], "Elegir con el tiempo corriendo"))
	right.add_child(_bind_row([k.call("vision")], "Ocultar o mostrar el panel de apuestas"))
	_tab_buttons[0].grab_focus()


# ---------- SENSIBILIDAD ----------

func _build_sensitivity() -> void:
	_content.add_child(_section("RATÓN"))
	_content.add_child(_slider_row("look", "Cámara a pie", GameSettings.look_scale(), GameSettings.set_look_scale))
	_content.add_child(_slider_row("drive", "Cámara al manejar", GameSettings.drive_scale(), GameSettings.set_drive_scale))
	var note := Label.new()
	note.text = "1.00× es la sensibilidad de fábrica. Se aplica al instante y se guarda sola."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style(note, UiStyle.body(), 16, UiStyle.CAPTION, 0)
	_content.add_child(note)
	var reset := _flat_button("RESTABLECER", 170)
	reset.name = "ResetSensitivity"
	reset.pressed.connect(func() -> void:
		GameSettings.set_look_scale(1.0)
		GameSettings.set_drive_scale(1.0)
		show_tab(tab))
	_content.add_child(reset)
	(_content.get_node("look") as Control).get_node("Slider").grab_focus()


# ---------- PANTALLA ----------

func _build_display() -> void:
	_content.add_child(_section("PANTALLA"))
	_mode_option = _choice_row("window_mode", "Modo", _on_mode_chosen)
	_resolution_option = _choice_row("resolution", "Resolución", _on_resolution_chosen)
	_content.add_child(_section("CALIDAD"))
	_content.add_child(_slider_row("render_scale", "Escala 3D", GameSettings.render_scale(), func(value: float) -> void:
		GameSettings.set_render_scale(value)
		_refresh_display(), GameSettings.RENDER_SCALE_MIN, GameSettings.RENDER_SCALE_MAX, 0.05, true))
	_display_note = Label.new()
	_display_note.name = "DisplayNote"
	_display_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style(_display_note, UiStyle.body(), 16, UiStyle.CAPTION, 0)
	_content.add_child(_display_note)
	var reset := _flat_button("RESTABLECER", 170)
	reset.name = "ResetDisplay"
	reset.pressed.connect(func() -> void:
		GameSettings.reset_display()
		show_tab(tab))
	_content.add_child(reset)
	_refresh_display()
	_mode_option.grab_focus()


## Pone en la pestaña lo que vale ahora: F11 o una ventana arrastrada también pasan por aquí.
func _refresh_display() -> void:
	if _mode_option == null:
		return
	var can_change := GameSettings.can_change_window()
	_mode_option.disabled = not can_change
	_mode_option.clear()
	for i in GameSettings.WINDOW_MODES.size():
		var entry: Dictionary = GameSettings.WINDOW_MODES[i]
		_mode_option.add_item(entry["label"], i)
		if entry["id"] == GameSettings.window_mode():
			_mode_option.select(i)
	_resolution_option.disabled = not can_change
	_resolution_option.clear()
	var options := GameSettings.resolutions()
	var native := GameSettings.display_area(true)
	for i in options.size():
		_resolution_option.add_item("%d × %d%s" % [options[i].x, options[i].y, "  (nativa)" if options[i] == native else ""], i)
		if options[i] == GameSettings.resolution():
			_resolution_option.select(i)
	var size_3d := GameSettings.render_size()
	var note := "El mundo 3D se dibuja a %d × %d. " % [size_3d.x, size_3d.y]
	if not can_change:
		note += "Dentro del editor de Godot la ventana no se puede cambiar: el modo y la resolución funcionan en el juego exportado."
	elif GameSettings.is_fullscreen():
		note += "La resolución no cambia la del monitor: la interfaz sigue nítida y bajarla hace el juego más fluido."
	else:
		note += "La resolución es el tamaño de la ventana."
	_display_note.text = note + " Con menos escala 3D corre mejor; con 100 % se ve más nítido."


func _on_mode_chosen(index: int) -> void:
	GameSettings.set_window_mode(GameSettings.WINDOW_MODES[index]["id"])
	_refresh_display()


func _on_resolution_chosen(index: int) -> void:
	GameSettings.set_resolution(GameSettings.resolutions()[index])
	_refresh_display()


## Fila "texto ........ [lista desplegable]": al elegir se aplica y se guarda.
func _choice_row(id: String, text: String, on_chosen: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	row.name = id
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size = Vector2(0, 48)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(220, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(label, UiStyle.semi(), 20, UiStyle.WHITE, 0)
	row.add_child(label)
	var option := OptionButton.new()
	option.name = "Choice"
	option.focus_mode = Control.FOCUS_ALL
	option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	option.custom_minimum_size = Vector2(340, 38)
	option.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	option.fit_to_longest_item = false
	_style_flat(option)
	option.add_theme_color_override("font_disabled_color", UiStyle.CAPTION)
	var popup := option.get_popup()
	popup.add_theme_stylebox_override("panel", UiStyle.box(Color(0.058, 0.063, 0.086, 0.98), Color(0, 0, 0, 0), 0, Vector4(6, 6, 6, 6)))
	popup.add_theme_stylebox_override("hover", UiStyle.box(Color(0.9, 0.11, 0.2, 0.32), Color(0, 0, 0, 0), 0, Vector4(8, 4, 8, 4)))
	popup.add_theme_font_override("font", UiStyle.semi())
	popup.add_theme_font_size_override("font_size", 18)
	popup.add_theme_color_override("font_color", Color(0.9, 0.9, 0.94))
	popup.add_theme_color_override("font_hover_color", UiStyle.WHITE)
	option.item_selected.connect(func(index: int) -> void:
		on_chosen.call(index)
		Sfx.play("ui_tick", -8.0))
	row.add_child(option)
	_content.add_child(row)
	return option


# ---------- AUDIO ----------

const AUDIO_ROWS := [["master", "Volumen general"], ["music", "Música"], ["voice", "Voces"], ["effects", "Efectos y ambiente"]]


func _build_audio() -> void:
	_content.add_child(_section("VOLUMEN"))
	for entry: Array in AUDIO_ROWS:
		var id: String = entry[0]
		var setter := func(value: float) -> void:
			GameSettings.set_audio_level(value, id)
			play_sample(id)
		_content.add_child(_slider_row("audio_" + id, str(entry[1]), GameSettings.audio_level(id), setter, 0.0, 1.0, 0.05, true))
	_content.add_child(_section("RADIO Y COMENTARIOS"))
	_content.add_child(_toggle_row("radio_toggle", "Radio y música", GameSettings.radio_enabled(), GameSettings.set_radio_enabled,
		"Apágala para poner tu propia música"))
	_content.add_child(_toggle_row("chatter_toggle", "Comentarios al manejar", GameSettings.chatter_enabled(), GameSettings.set_chatter_enabled,
		"Wilmer en el taxi y los pilotos en VUELTA AL TAJO"))
	var note := Label.new()
	note.text = "100 % es el volumen de fábrica. Al mover un deslizador suena una muestra para que oigas cuánto baja o sube. Se aplica al instante y se guarda solo."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style(note, UiStyle.body(), 16, UiStyle.CAPTION, 0)
	_content.add_child(note)
	var reset := _flat_button("RESTABLECER", 170)
	reset.name = "ResetAudio"
	reset.pressed.connect(func() -> void:
		GameSettings.reset_audio()
		show_tab(tab))
	_content.add_child(reset)
	(_content.get_node("audio_master") as Control).get_node("Slider").grab_focus()


## Muestras de AUDIO. Cada una suena por el mismo camino que en el juego (la voz con su desfase, la música por su bus, los efectos por los
## suyos), así lo que se oye al arrastrar es lo que se va a oír jugando. "Volumen general" las mezcla todas con el nivel de cada una.
const SAMPLE_HOLD := 1.4  ## segundos sin tocar el deslizador antes de que la muestra se apague
const SAMPLE_FADE := 0.25
const SAMPLE_VOICE_NODE := "TERM_TAXI"
const SAMPLE_VOICE_LINE := "TERM_TAXI_03"
const SAMPLE_MUSIC := "radio_cumbia"
const SAMPLE_MUSIC_FROM := 12.0
const SAMPLE_EFFECTS_DB := -10.0  ## los efectos bajo la voz cuando suenan juntos (volumen general)


## Hace sonar la muestra del deslizador `id` ("master", "music", "voice" o "effects") y apaga las demás.
func play_sample(id: String) -> void:
	if not samples_enabled:
		return
	var layers: Array = ["voice", "music", "effects"] if id == "master" else [id]
	for layer: String in _samples:
		if not layers.has(layer):
			_fade_layer(layer)
	for layer: String in layers:
		for player: AudioStreamPlayer in _layer_players(layer):
			_kill_sample_tween(player)
			player.volume_db = float(player.get_meta("base_db")) + (GameSettings.audio_db("voice") if layer == "voice" else 0.0)
			if not player.playing:
				player.play(float(player.get_meta("from")))
	if _sample_timer == null:
		_sample_timer = Timer.new()
		_sample_timer.one_shot = true
		_sample_timer.process_mode = Node.PROCESS_MODE_ALWAYS
		_sample_timer.ignore_time_scale = true
		_sample_timer.timeout.connect(func() -> void:
			for layer: String in _samples:
				_fade_layer(layer))
		add_child(_sample_timer)
	_sample_timer.start(SAMPLE_HOLD)


func _layer_players(layer: String) -> Array:
	if _samples.has(layer):
		return _samples[layer]
	var list: Array = []
	match layer:
		"voice":
			_add_sample(list, _voice_sample(), "Master", 0.0, 0.0)
		"music":
			var path: String = MusicManager.resolve(SAMPLE_MUSIC)
			_add_sample(list, AssetFolder.looped(AssetFolder.load_audio(path)), GameSettings.MUSIC_BUS, MusicManager.volume_db, SAMPLE_MUSIC_FROM)
		"effects":
			_add_sample(list, Sfx.get_looped("engine_taxi"), Sfx.BUS_SFX, SAMPLE_EFFECTS_DB, 0.0)
			_add_sample(list, Sfx.get_looped("city_night"), Sfx.BUS_AMBIENT, SAMPLE_EFFECTS_DB, 0.0)
	_samples[layer] = list
	return list


func _add_sample(list: Array, stream: AudioStream, bus: String, base_db: float, from: float) -> void:
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.process_mode = Node.PROCESS_MODE_ALWAYS  # también con el juego en pausa (menú de pausa)
	player.set_meta("base_db", base_db)
	player.set_meta("from", fmod(from, stream.get_length()) if stream.get_length() > 0.0 else 0.0)
	add_child(player)
	list.append(player)


## Una frase de Wilmer con su voz real; null si no hay (o es de otro texto).
func _voice_sample() -> AudioStream:
	var text := ""
	for line: Dictionary in DialogueManager.nodes.get(SAMPLE_VOICE_NODE, {}).get("lines", []):
		if str(line.get("id", "")) == SAMPLE_VOICE_LINE:
			text = str(line.get("text", ""))
	for dir: String in DialogueManager.voice_dirs:
		var path := dir.path_join(SAMPLE_VOICE_LINE + ".wav")
		if (ResourceLoader.exists(path) or FileAccess.file_exists(path)) and DialogueManager.voice_matches_text(dir, SAMPLE_VOICE_LINE, text):
			return AssetFolder.load_audio(path)
	return null


func _fade_layer(layer: String) -> void:
	for player: AudioStreamPlayer in _samples.get(layer, []):
		if not player.playing:
			continue
		_kill_sample_tween(player)
		var tween := create_tween().set_ignore_time_scale(true)
		_sample_tweens[player.get_instance_id()] = tween
		tween.tween_property(player, "volume_db", -80.0, SAMPLE_FADE)
		tween.tween_callback(player.stop)


func _kill_sample_tween(player: AudioStreamPlayer) -> void:
	var tween: Tween = _sample_tweens.get(player.get_instance_id())
	if tween != null:
		tween.kill()
	_sample_tweens.erase(player.get_instance_id())


## Corta y suelta todas las muestras (al cambiar de pestaña o cerrar): un stream vivo al salir lo avisa Godot como "en uso".
func _release_samples() -> void:
	if _sample_timer != null:
		_sample_timer.stop()
	for layer: String in _samples:
		for player: AudioStreamPlayer in _samples[layer]:
			player.stop()
			player.stream = null
			player.queue_free()
	_samples.clear()
	_sample_tweens.clear()


func _exit_tree() -> void:
	_release_samples()


## Fila "texto ........ [ACTIVADA]": un botón que se enciende y se apaga (y guarda al instante) con una línea de ayuda a la derecha.
func _toggle_row(id: String, text: String, value: bool, setter: Callable, help: String) -> Control:
	var row := HBoxContainer.new()
	row.name = id
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size = Vector2(0, 48)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(220, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(label, UiStyle.semi(), 20, UiStyle.WHITE, 0)
	row.add_child(label)
	var button := _flat_button("", 190)
	button.name = "Toggle"
	button.toggle_mode = true
	button.button_pressed = value
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var refresh := func(on: bool) -> void:
		button.text = "ACTIVADA" if on else "DESACTIVADA"
		button.add_theme_color_override("font_color", UiStyle.WHITE if on else Color(0.72, 0.74, 0.8))
	refresh.call(value)
	button.toggled.connect(func(on: bool) -> void:
		setter.call(on)
		refresh.call(on)
		Sfx.play("ui_tick", -8.0))
	row.add_child(button)
	var note := Label.new()
	note.text = help
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.style(note, UiStyle.body(), 16, UiStyle.CAPTION, 0)
	row.add_child(note)
	return row


func _slider_row(id: String, text: String, value: float, setter: Callable, min_value := GameSettings.LOOK_MIN, max_value := GameSettings.LOOK_MAX,
		step := 0.05, percent := false) -> Control:
	var row := HBoxContainer.new()
	row.name = id
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size = Vector2(0, 48)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(220, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(label, UiStyle.semi(), 20, UiStyle.WHITE, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(0, 28)
	slider.focus_mode = Control.FOCUS_ALL
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.14)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.RED
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	row.add_child(slider)
	var readout := Label.new()
	readout.name = "Readout"
	readout.custom_minimum_size = Vector2(82, 0)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	readout.text = "%d %%" % int(round(value * 100.0)) if percent else "%.2f×" % value
	UiStyle.style(readout, UiStyle.cond_bold(1.0), 24, UiStyle.WHITE, 0)
	row.add_child(readout)
	slider.value_changed.connect(func(v: float) -> void:
		readout.text = "%d %%" % int(round(v * 100.0)) if percent else "%.2f×" % v
		setter.call(v))
	return row


# ---------- BOTONES ----------

func _build_buttons() -> void:
	_content.add_child(_section("CAMBIO DE BOTONES"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 6)
	_content.add_child(grid)
	for entry: Dictionary in GameSettings.REBINDABLE:
		var id: String = entry["id"]
		var label := Label.new()
		label.text = entry["label"]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiStyle.style(label, UiStyle.semi(), 19, UiStyle.WHITE, 0)
		grid.add_child(label)
		var button := _flat_button(GameSettings.key_label(id), 170)
		button.name = "Key_" + id
		button.pressed.connect(begin_capture.bind(id))
		grid.add_child(button)
		_key_buttons[id] = button
	var reset := _flat_button("RESTABLECER TECLAS", 230)
	reset.name = "ResetKeys"
	reset.pressed.connect(func() -> void:
		GameSettings.reset_bindings()
		show_tab(tab))
	_content.add_child(reset)
	(_key_buttons[GameSettings.REBINDABLE[0]["id"]] as Button).grab_focus()


## Espera la próxima tecla para la acción `id` (Esc cancela).
func begin_capture(id: String) -> void:
	cancel_capture()
	capturing = id
	var button := _key_buttons.get(id) as Button
	if button != null:
		button.text = "Pulsa una tecla…"
	_footer.text = "Pulsa la tecla nueva  ·  Esc cancela"


func cancel_capture() -> void:
	if capturing == "":
		return
	var button := _key_buttons.get(capturing) as Button
	if button != null:
		button.text = GameSettings.key_label(capturing)
	capturing = ""
	_footer.text = _hint_default


func _input(event: InputEvent) -> void:
	if capturing == "" or not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var key := (event as InputEventKey).physical_keycode
	if key == KEY_ESCAPE:
		cancel_capture()
		return
	if not GameSettings.is_allowed(key):
		_footer.text = "Esa tecla está reservada para los menús: elige otra  ·  Esc cancela"
		return
	var id := capturing
	capturing = ""
	var swapped := GameSettings.rebind(id, key)
	for other: String in _key_buttons:
		(_key_buttons[other] as Button).text = GameSettings.key_label(other)
	_footer.text = _hint_default if swapped == "" else "Esa tecla la usaba otra acción: se intercambiaron"


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and event.pressed and not event.is_echo():
		# ← → sobre una pestaña con el foco cambia de pestaña
		var focus := get_viewport().gui_get_focus_owner()
		var index := _tab_buttons.find(focus)
		if index != -1:
			if (event as InputEventKey).keycode == KEY_RIGHT and index < TABS.size() - 1:
				get_viewport().set_input_as_handled()
				show_tab(index + 1)
				_tab_buttons[tab].grab_focus()
			elif (event as InputEventKey).keycode == KEY_LEFT and index > 0:
				get_viewport().set_input_as_handled()
				show_tab(index - 1)
				_tab_buttons[tab].grab_focus()


func close() -> void:
	if capturing != "":
		cancel_capture()
		return
	closed.emit()
