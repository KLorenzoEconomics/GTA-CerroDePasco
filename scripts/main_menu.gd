extends Control
## Menú principal: fondo en video (assets/ui/menu/menu_bg.ogv, en bucle) o imagen fija, y las opciones reales
## JUGAR / CRÉDITOS / SALIR a la izquierda. Se arma todo por código (la escena solo trae el script).
##
## El video y las imágenes de la carpeta traen dibujado el menú del mockup (JUGAR, OPCIONES, CRÉDITOS, SALIR; el
## "MODO EXPOSICIÓN" ya no existe): un velo oscuro con borde suave tapa esa zona (COVER) para que no se vea duplicado.
## Si el video falta, falla o va a menos de MIN_FPS en esta PC, se usa menu_bg.png (o, en su defecto, nash.png).
## Teclado (flechas + Enter), ratón y sonido de selección (tonos generados aquí, sin archivos).

const MENU_DIR := "res://assets/ui/menu/"
const VIDEO_PATH := MENU_DIR + "menu_bg.ogv"
const STILL_CANDIDATES := ["menu_bg.png", "menu_bg.jpg", "nash.png"]
const MIN_FPS := 25.0
const FPS_PROBE_SECONDS := 4.0
## Zona del mockup que se tapa, como fracción del cuadro (x, y, ancho, alto) y suavidad del borde.
const COVER := Rect2(-0.12, 0.42, 0.41, 0.45)
const COVER_FEATHER := 0.05
const ITEMS := [["JUGAR", "play"], ["CRÉDITOS", "credits"], ["SALIR", "quit"]]
const FEATHER_SHADER := """
shader_type canvas_item;
uniform vec4 rect = vec4(0.0, 0.0, 1.0, 1.0); // x, y, w, h en UV
uniform float feather = 0.03;
uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.05, 1.0);
void fragment() {
	vec2 lo = (UV - rect.xy) / feather;
	vec2 hi = (rect.xy + rect.zw - UV) / feather;
	float a = clamp(min(min(lo.x, hi.x), min(lo.y, hi.y)), 0.0, 1.0);
	COLOR = vec4(tint.rgb, tint.a * smoothstep(0.0, 1.0, a));
}
"""

var using_video := false

var _stage: Control
var _video: VideoStreamPlayer
var _still: TextureRect
var _rows: Array[Control] = []
var _buttons: Array[Button] = []
var _bars: Array[ColorRect] = []
var _sfx_move: AudioStreamPlayer
var _sfx_accept: AudioStreamPlayer
var _probe_time := 0.0
var _probe_frames := 0
var _busy := false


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
	_build_cover()
	_build_menu()
	_build_sounds()
	resized.connect(_fit_stage)
	_fit_stage()
	_buttons[0].grab_focus()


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
		_video.play()
	else:
		_use_still()


## Imagen fija: menu_bg.png / .jpg, o nash.png (también trae el mockup, que COVER tapa).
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


## El cuadro del fondo cubre la ventana con proporción 16:9 (recorta lo que sobre en lugar de deformar).
func _fit_stage() -> void:
	var view := size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var scale_factor := maxf(view.x / 16.0, view.y / 9.0)
	var stage_size := Vector2(16.0, 9.0) * scale_factor
	_stage.size = stage_size
	_stage.position = (view - stage_size) / 2.0


func _build_cover() -> void:
	var cover := ColorRect.new()
	cover.name = "Cover"
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = FEATHER_SHADER
	material.shader = shader
	material.set_shader_parameter("rect", Vector4(COVER.position.x, COVER.position.y, COVER.size.x, COVER.size.y))
	material.set_shader_parameter("feather", COVER_FEATHER)
	cover.material = material
	_stage.add_child(cover)


# ---------- Opciones ----------

func _build_menu() -> void:
	var column := VBoxContainer.new()
	column.name = "Options"
	column.add_theme_constant_override("separation", UiStyle.px(10))
	column.anchor_left = 0.0
	column.anchor_top = 0.5
	column.anchor_right = 0.0
	column.anchor_bottom = 0.5
	column.offset_left = UiStyle.px(60)
	column.offset_top = UiStyle.px(30)
	column.offset_right = UiStyle.px(520)
	column.offset_bottom = UiStyle.px(280)
	add_child(column)
	for i in ITEMS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiStyle.px(14))
		var bar := ColorRect.new()
		bar.color = UiStyle.ORANGE
		bar.custom_minimum_size = Vector2(UiStyle.px(7), UiStyle.px(44))
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var button := Button.new()
		button.text = ITEMS[i][0]
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", UiStyle.cond_bold(1.5))
		button.add_theme_font_size_override("font_size", UiStyle.px(66))
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.add_theme_constant_override("outline_size", UiStyle.px(8))
		button.add_theme_color_override("font_outline_color", UiStyle.SHADOW)
		button.focus_entered.connect(_on_focus.bind(i, true))
		button.focus_exited.connect(_on_focus.bind(i, false))
		button.mouse_entered.connect(button.grab_focus)
		button.pressed.connect(_on_pressed.bind(ITEMS[i][1]))
		row.add_child(button)
		column.add_child(row)
		_rows.append(row)
		_buttons.append(button)
		_bars.append(bar)
		_paint(i, false)
	# Neighbor wrap: arriba desde JUGAR va a SALIR y al revés.
	_buttons[0].focus_neighbor_top = _buttons[ITEMS.size() - 1].get_path()
	_buttons[ITEMS.size() - 1].focus_neighbor_bottom = _buttons[0].get_path()


func _paint(index: int, selected: bool) -> void:
	_bars[index].modulate.a = 1.0 if selected else 0.0
	var color := UiStyle.WHITE if selected else Color(0.8, 0.8, 0.85, 0.82)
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
			GameFlow.start_new_game()  # fundido a negro y la intro arranca sobre negro
		"credits":
			_open_credits()
		"quit":
			get_tree().quit()


## Créditos desde el menú: es el mismo nodo CREDITS del final del juego; al terminar o saltarlos vuelve aquí.
func _open_credits() -> void:
	await get_tree().create_timer(0.15).timeout
	DialogueManager.play_node("CREDITS")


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
