extends Control
## Menú principal: fondo en video (assets/ui/menu/menu1.ogv, en bucle: el cuadro SIN opciones; menu2.mp4 es la guía de cómo se ven
## con ellas) o la imagen fija menu1_still.jpg, y las opciones reales JUGAR / OPCIONES / CRÉDITOS / SALIR a la izquierda.
## Se arma todo por código (la escena solo trae el script). OPCIONES abre options_panel.gd (controles, sensibilidad, cambio de botones).
## Si el video falta, falla o va a menos de MIN_FPS en esta PC, se usa la imagen fija.
## Teclado (flechas + Enter), ratón y sonido de selección (tonos generados aquí, sin archivos).

const RaceSave := preload("res://scripts/race/race_save.gd")
const FinalsCard := preload("res://scripts/race/finals_card.gd")
const MENU_DIR := "res://assets/ui/menu/"
const VIDEO_PATH := MENU_DIR + "menu1.ogv"
const STILL_CANDIDATES := ["menu1_still.jpg", "menu_bg.png", "menu_bg.jpg", "nash.png"]
const MIN_FPS := 25.0
const FPS_PROBE_SECONDS := 4.0
const ITEMS := [["JUGAR", "play"], ["OPCIONES", "options"], ["CRÉDITOS", "credits"], ["SALIR", "quit"]]
## Opción extra del minijuego (scripts/race/): solo existe con RaceSave.FEATURE_RACE y los 4 finales vistos. Va justo debajo de JUGAR.
const RACE_ITEM := ["VUELTA AL TAJO", "race"]
## Diseño del bloque de opciones (lienzo 1280×720 del cuadro de fondo, medido en menu2.mp4): borde izquierdo de la barra, ancho,
## alto de la fila, centro vertical de la primera fila y separación entre filas.
const COLUMN_X := 53.0
const ROW_WIDTH := 335.0
const ROW_HEIGHT := 51.0
const FIRST_ROW_CENTER := 360.0
const ROW_STEP := 58.0

var using_video := false

var _stage: Control
var _ui: Control  # el lienzo de diseño 1280×720, escalado al cuadro de fondo
var _video: VideoStreamPlayer
var _still: TextureRect
var _rows: Array[Control] = []
var _buttons: Array[Button] = []
var _bars: Array[ColorRect] = []
var _glows: Array[TextureRect] = []
var _sfx_move: AudioStreamPlayer
var _sfx_accept: AudioStreamPlayer
var _probe_time := 0.0
var _probe_frames := 0
var _busy := false
var _options: Control = null
var _items: Array = []
var _finals: Control = null
var _code_buffer := ""
var _card: Control = null
var _announce_queue: Array[String] = []


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameFlow.set_hud_visible(false)
	MusicManager.play_for("menu")  # sin archivo en assets/audio/music/menu.*: silencio
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	_build_background()
	_build_menu()
	_build_finals()
	_build_version()
	_build_sounds()
	resized.connect(_fit_stage)
	_fit_stage()
	_buttons[0].grab_focus()
	_announce_new_finals()


# ---------- Fondo ----------

func _build_background() -> void:
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_still = TextureRect.new()
	_still.name = "Still"
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_SCALE
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_still)
	var stream: VideoStream = null
	if ResourceLoader.exists(VIDEO_PATH):
		stream = load(VIDEO_PATH) as VideoStream
	if stream != null:
		_video = VideoStreamPlayer.new()
		_video.name = "Video"
		_video.stream = stream
		_video.set_anchors_preset(Control.PRESET_FULL_RECT)
		_video.expand = true
		_video.loop = true
		_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_video.finished.connect(_on_video_finished)
		_stage.add_child(_video)
		using_video = true
		if DisplayServer.get_name() != "headless":  # el render vacío de las pruebas no muestra video (y a veces fallaba al crear el cuadro)
			_video.play()
	else:
		_use_still()
	# lienzo de diseño: las opciones se miden en px de 1280×720 sobre el cuadro de fondo, sea cual sea el tamaño de la ventana
	_ui = Control.new()
	_ui.name = "Design"
	_ui.size = Vector2(1280.0, 720.0)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_ui)


## Imagen fija: menu1_still.jpg (un cuadro del mismo video, sin opciones).
func _use_still() -> void:
	using_video = false
	if _video != null:
		_video.stop()
		_video.hide()
	for file: String in STILL_CANDIDATES:
		var path := MENU_DIR + file
		if ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			if texture != null:
				_still.texture = texture
				return
	# sin ninguna imagen: el negro de atrás con las opciones


func _on_video_finished() -> void:
	if using_video and _video != null:  # respaldo del bucle
		_video.play()


## El cuadro del fondo cubre la ventana con proporción 16:9 (recorta lo que sobre en lugar de deformar); las opciones van con él.
func _fit_stage() -> void:
	var view := size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var scale_factor := maxf(view.x / 16.0, view.y / 9.0)
	var stage_size := Vector2(16.0, 9.0) * scale_factor
	_stage.size = stage_size
	_stage.position = (view - stage_size) / 2.0
	if _ui != null:
		_ui.scale = Vector2.ONE * (stage_size.x / 1280.0)


# ---------- Opciones ----------

## Las opciones que se ven: la carrera aparece (y solo entonces) con el minijuego encendido y desbloqueado.
func _menu_items() -> Array:
	var items: Array = ITEMS.duplicate()
	if RaceSave.is_unlocked():
		items.insert(1, RACE_ITEM)
	return items


func _action_index(action: String) -> int:
	for i in _items.size():
		if _items[i][1] == action:
			return i
	return 0


func _build_menu() -> void:
	_items = _menu_items()
	var column := VBoxContainer.new()
	column.name = "Options"
	column.add_theme_constant_override("separation", int(ROW_STEP - ROW_HEIGHT))
	column.position = Vector2(COLUMN_X, FIRST_ROW_CENTER - ROW_HEIGHT / 2.0)
	column.size = Vector2(ROW_WIDTH, ROW_STEP * _items.size())
	_ui.add_child(column)
	var glow_texture := _glow_texture()
	for i in _items.size():
		var row := Control.new()
		row.custom_minimum_size = Vector2(ROW_WIDTH, ROW_HEIGHT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# fondo de la fila elegida: degradado rojo oscuro que se desvanece a la derecha (como en menu2.mp4)
		var glow := TextureRect.new()
		glow.texture = glow_texture
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.stretch_mode = TextureRect.STRETCH_SCALE
		glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(glow)
		var bar := ColorRect.new()
		bar.color = UiStyle.RED
		bar.size = Vector2(4.0, ROW_HEIGHT)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var button := Button.new()
		button.text = _items[i][0]
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.set_anchors_preset(Control.PRESET_FULL_RECT)
		button.offset_left = 20.0
		button.add_theme_font_override("font", UiStyle.cond_semi(4.0))
		button.add_theme_font_size_override("font_size", 38)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.focus_entered.connect(_on_focus.bind(i, true))
		button.focus_exited.connect(_on_focus.bind(i, false))
		button.mouse_entered.connect(button.grab_focus)
		button.pressed.connect(_on_pressed.bind(_items[i][1]))
		row.add_child(button)
		column.add_child(row)
		_rows.append(row)
		_buttons.append(button)
		_bars.append(bar)
		_glows.append(glow)
		_paint(i, false)
	# Neighbor wrap: arriba desde JUGAR va a SALIR y al revés.
	_buttons[0].focus_neighbor_top = _buttons[_items.size() - 1].get_path()
	_buttons[_items.size() - 1].focus_neighbor_bottom = _buttons[0].get_path()


## Degradado horizontal rojo oscuro → transparente (fondo de la fila elegida).
func _glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.62, 0.07, 0.13, 0.62), Color(0.35, 0.05, 0.1, 0.34), Color(0.2, 0.03, 0.06, 0.0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 8
	return texture


func _paint(index: int, selected: bool) -> void:
	_bars[index].modulate.a = 1.0 if selected else 0.0
	_glows[index].modulate.a = 1.0 if selected else 0.0
	var color := UiStyle.WHITE if selected else Color(0.72, 0.74, 0.8, 0.9)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_buttons[index].add_theme_color_override(key, color)


func _on_focus(index: int, selected: bool) -> void:
	_paint(index, selected)
	if selected and _sfx_move != null and not _busy:
		_sfx_move.play()


func _on_pressed(action: String) -> void:
	if _busy:
		return
	_busy = true
	if _sfx_accept != null:
		_sfx_accept.play()
	match action:
		"play":
			if _wants_progress_card():
				_busy = false
				_show_card(FinalsCard.Mode.GATE)
				return
			GameFlow.start_new_game()  # fundido a negro y la intro arranca sobre negro
		"race":
			GameFlow.start_race()
		"options":
			_open_options()
		"credits":
			_open_credits()
		"quit":
			get_tree().quit()


## OPCIONES: el panel va encima del video (el menú queda quieto detrás) y al cerrarlo el foco vuelve a OPCIONES.
func _open_options() -> void:
	_busy = false
	if _options != null:
		return
	_set_menu_focusable(false)
	_options = (load("res://scripts/ui/options_panel.gd") as GDScript).new() as Control
	_options.closed.connect(_close_options)
	add_child(_options)


func _close_options() -> void:
	if _options == null:
		return
	_options.queue_free()
	_options = null
	_set_menu_focusable(true)
	_buttons[_action_index("options")].grab_focus()


func _set_menu_focusable(on: bool) -> void:
	for button in _buttons:
		button.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


## Créditos desde el menú: es el mismo nodo CREDITS del final del juego; al terminar o saltarlos vuelve aquí.
func _open_credits() -> void:
	await get_tree().create_timer(0.15).timeout
	DialogueManager.play_node("CREDITS")


## Versión del juego (project.godot) en la esquina de arriba a la izquierda, discreta.
func _build_version() -> void:
	var label := Label.new()
	label.name = "Version"
	label.text = "v" + str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	label.position = Vector2(24.0, 12.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(label, UiStyle.cond_semi(2.0), 15, Color(1, 1, 1, 0.45), 2)
	_ui.add_child(label)


# ---------- Finales vistos y VUELTA AL TAJO (minijuego, scripts/race/) ----------

## "FINALES X/4" con las cuatro portadas (a oscuras mientras no se hayan visto) abajo a la derecha. No sale con el minijuego apagado ni
## mientras no se haya visto ningún final (el menú de la primera vez es el de siempre).
func _build_finals() -> void:
	if _finals != null:
		_finals.free()
		_finals = null
	if not RaceSave.FEATURE_RACE or RaceSave.seen_count() == 0:
		return
	_finals = Control.new()
	_finals.name = "Finals"
	_finals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finals.position = Vector2(838.0, 398.0)  # sobre la franja de noticias del video (abajo)
	_ui.add_child(_finals)
	var seen := RaceSave.seen_endings()
	var title := Label.new()
	title.text = "FINALES %d/%d" % [seen.size(), RaceSave.ENDINGS.size()]
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(title, UiStyle.cond_bold(2.0), 30, UiStyle.WHITE, 3)
	_finals.add_child(title)
	var cell := Vector2(88.0, 118.0)
	for i in RaceSave.ENDINGS.size():
		var ending: String = RaceSave.ENDINGS[i]
		var unlocked := seen.has(ending)
		var holder := Control.new()
		holder.name = "Cover_" + ending
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2(i * (cell.x + 12.0), 44.0)
		holder.size = cell
		_finals.add_child(holder)
		var frame := ColorRect.new()
		frame.color = UiStyle.AMBER if unlocked else Color(1, 1, 1, 0.18)
		frame.size = cell
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(frame)
		var cover := TextureRect.new()
		cover.position = Vector2(2, 2)
		cover.size = cell - Vector2(4, 4)
		cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(RaceSave.COVERS[ending]):
			cover.texture = load(RaceSave.COVERS[ending]) as Texture2D
		cover.modulate = Color.WHITE if unlocked else Color(0.07, 0.07, 0.1)
		holder.add_child(cover)
		if not unlocked:
			var lock := Label.new()
			lock.text = "?"
			lock.set_anchors_preset(Control.PRESET_FULL_RECT)
			lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UiStyle.style(lock, UiStyle.cond_bold(), 54, Color(1, 1, 1, 0.5), 0)
			holder.add_child(lock)
		var caption := Label.new()
		caption.text = str(RaceSave.ENDING_NAMES[ending]).to_upper() if unlocked else "???"
		caption.position = Vector2(0, cell.y + 4.0)
		caption.size = Vector2(cell.x, 22.0)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiStyle.style(caption, UiStyle.cond_semi(1.0), 17, UiStyle.WHITE if unlocked else UiStyle.TEXT_DIM, 2)
		holder.add_child(caption)
	var note := Label.new()
	note.text = "VUELTA AL TAJO DESBLOQUEADA" if RaceSave.is_unlocked() else "VE LOS 4 FINALES PARA DESBLOQUEAR UNA CARRERA"
	note.position = Vector2(0, 44.0 + cell.y + 30.0)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(note, UiStyle.cond_semi(1.0), 18, UiStyle.AMBER if RaceSave.is_unlocked() else UiStyle.TEXT_DIM, 2)
	_finals.add_child(note)


## Código VUELTAALTAJO (o TAJOLIBRE): escrito en el menú desbloquea VUELTA AL TAJO de una y queda guardado (también vale durante la partida:
## cheats.gd). Aparece el botón y un aviso "TRUCO ACTIVADO".
func _input(event: InputEvent) -> void:
	if not RaceSave.FEATURE_RACE or _options != null or _card != null:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.unicode == 0:
		return
	_code_buffer = (_code_buffer + char(key.unicode).to_upper()).right(16)
	for code: String in RaceSave.CHEAT_CODES:
		if _code_buffer.ends_with(code):
			_code_buffer = ""
			if not RaceSave.is_unlocked():
				RaceSave.unlock_by_cheat()
				Cheats.notify("VUELTA AL TAJO ESTÁ EN EL MENÚ")
				_rebuild_menu()
			return


# ---------- Tarjetas de los finales ----------

## JUGAR: la primera vez (ningún final visto) arranca sin más; mientras falten finales por ver y la carrera siga bloqueada, antes sale el progreso.
func _wants_progress_card() -> bool:
	return RaceSave.FEATURE_RACE and RaceSave.seen_count() > 0 and not RaceSave.is_unlocked()


## Al volver al menú tras terminar una partida con un final nuevo: "FINAL X/4 DESBLOQUEADO" con el logro y el truco que revela.
func _announce_new_finals() -> void:
	if not RaceSave.FEATURE_RACE:
		return
	var pending := RaceSave.pending_announcements()
	if pending.is_empty():
		return
	_announce_queue = pending
	RaceSave.clear_pending()
	await get_tree().create_timer(0.8).timeout
	if is_inside_tree():
		_show_next_announcement()


func _show_next_announcement() -> void:
	if _announce_queue.is_empty():
		return
	_show_card(FinalsCard.Mode.UNLOCKED, _announce_queue.pop_front())


func _show_card(mode: int, ending := "") -> void:
	if _card != null:
		return
	_set_menu_focusable(false)
	_card = FinalsCard.new()
	_card.mode = mode
	_card.ending = ending
	_card.finished.connect(_on_card_finished.bind(mode))
	add_child(_card)


func _on_card_finished(play: bool, mode: int) -> void:
	if _card == null:
		return
	_card.queue_free()
	_card = null
	_set_menu_focusable(true)
	if mode == FinalsCard.Mode.UNLOCKED:
		_rebuild_menu()  # ya hay finales vistos: sale el cuadro de finales y, con los 4, el botón de la carrera
		_show_next_announcement()
	elif play:
		_busy = true
		_sfx_accept.play()
		GameFlow.start_new_game()
	else:
		_buttons[_action_index("play")].grab_focus()


## Vuelve a armar las opciones y los finales (cuando cambia lo desbloqueado).
func _rebuild_menu() -> void:
	var focused := _action_index("play")
	var old := get_node_or_null("Design/Options")
	if old == null:
		old = _ui.get_node_or_null("Options")
	if old != null:
		old.free()
	_rows.clear()
	_buttons.clear()
	_bars.clear()
	_glows.clear()
	_build_menu()
	_build_finals()
	_buttons[focused].grab_focus()
	Sfx.play("chime_pareto", -6.0)


# ---------- Sonido ----------

func _build_sounds() -> void:
	_sfx_move = _make_player(_tone([1500.0], 0.045, 0.28))
	_sfx_accept = _make_player(_tone([880.0, 1320.0], 0.09, 0.32))


func _make_player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -9.0
	add_child(player)
	return player


## Una secuencia de tonos cortos (uno por frecuencia) con ataque y caída rápidos, como WAV de 16 bits en memoria.
func _tone(freqs: Array, seconds_each: float, level: float) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	for freq: float in freqs:
		var count := int(rate * seconds_each)
		for n in count:
			var t := float(n) / rate
			var envelope := minf(float(n) / (rate * 0.004), 1.0) * pow(1.0 - float(n) / count, 2.0)
			var sample := int(clampf(sin(TAU * freq * t) * envelope * level, -1.0, 1.0) * 32767.0)
			data.append(sample & 0xFF)
			data.append((sample >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


# ---------- Vigilar que el video corra a ritmo ----------

func _process(delta: float) -> void:
	if not using_video or _video == null or not _video.is_playing():
		return
	_probe_time += delta
	_probe_frames += 1
	if _probe_time < FPS_PROBE_SECONDS:
		return
	# Dos señales: los fotogramas que dibuja el juego por segundo y cuánto se atrasó el video respecto del reloj.
	var render_fps := _probe_frames / _probe_time
	var lag := _probe_time - _video.stream_position
	var video_len := _video.get_stream_length()
	if video_len > 0.0 and _probe_time < video_len:
		if render_fps < MIN_FPS or lag > 0.8:
			push_warning("Menú: el video va lento (%.0f fps, atraso %.1f s); uso la imagen fija." % [render_fps, lag])
			_use_still()
	set_process(false)
