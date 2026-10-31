extends CanvasLayer
## Subtítulos: retrato del hablante + nombre + texto (los pensamientos: cursiva, otro color y "piensa" junto al nombre), línea de traducción
## en lenguaje simple (solo mientras la Visión está activa) y texto de pantalla
## (títulos de intro, pantallas finales, créditos). Escucha a DialogueManager.

@onready var _box: Control = %SubtitleBox
@onready var _portrait_frame: Control = %PortraitFrame
@onready var _portrait: TextureRect = %Portrait
@onready var _speaker: Label = %SpeakerLabel
@onready var _line: Label = %LineLabel
@onready var _translation: Label = %TranslationLabel
@onready var _screen: Label = %ScreenTextLabel
var _screen_sub: Label
var _hud_hidden_by_screen := false

## Un pensamiento no se confunde con una frase dicha (hoja de estilo): cursiva gris azulado, nombre con "(piensa)" y el
## aro del retrato también gris azulado en vez de naranja.
const THOUGHT_COLOR := UiStyle.THOUGHT
const THOUGHT_NAME_COLOR := UiStyle.THOUGHT_NAME
const PORTRAIT_SIZE := 72.0
const RING_WIDTH := 3
## Fondo del bloque (UI Kit: franja oscura detrás del retrato y el texto) y su relleno alrededor del contenido.
const BAR_COLOR := Color(0.043, 0.047, 0.075, 0.86)
const BAR_PADDING := Vector2(26.0, 14.0)
## Con el taxi en marcha el subtítulo va abajo a la izquierda (HUD de conducción); en lo demás, abajo al centro.
const DRIVE_LEFT := 300.0  # a la derecha del radar
const SIMPLE_COLOR := Color("e3a857")

## Cartel final del final verdadero: si existe assets/ui/end_card.png se muestra esa imagen (diseñada aparte) en vez del texto.
const END_CARD_NODE := "END_VERDADERO_FIN"
const END_CARD_PATH := "res://assets/ui/end_card.png"
var _end_card: TextureRect
var _ring: Panel
var _tag: Label
var _bar: Panel
var _name_row: HBoxContainer
var _role: Label
var _think: Label
var _translation_row: HBoxContainer
var _hide_timer := Timer.new()
var _fade_tween: Tween
var _translation_text := ""
var _info_text := ""  # texto extra del nodo (campo "info"): se ve siempre, con su propio rótulo
var _info_tag := "MÁS INFO:"
var _speaker_color := Color.WHITE
var _line_color := Color.WHITE
## Cuánto (fracción) crece el retrato con la voz al máximo, y el valor suavizado de ahora.
const PULSE_SCALE := 0.14
var _pulse := 0.0
var _thought_line := false
## Una línea larga no se muestra entera: se parte por oraciones en "páginas" de hasta PAGE_CHARS letras (una oración más larga va sola)
## que pasan solas mientras habla la voz, cada una el tiempo que le toca según su largo.
const PAGE_CHARS := 95
var _pages: PackedStringArray = []
var _page_ends: PackedFloat32Array = []  # segundos (reales) en que termina cada página
var _page := 0
var _page_clock := 0.0
var _sentence_end := RegEx.create_from_string("(?<=[.!?…])[\"»”)]?\\s+(?=[¡¿\"«(A-ZÁÉÍÓÚÑ])")
var _pause_end := RegEx.create_from_string("(?<=[…;])\\s+")


func _ready() -> void:
	_apply_style()
	_box.hide()
	_screen.hide()
	_translation.hide()
	_translation_row.hide()
	_hide_timer.one_shot = true
	_hide_timer.timeout.connect(_box.hide)  # respaldo: si nadie avisa que la línea terminó
	add_child(_hide_timer)
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.line_ended.connect(_on_line_ended)
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.info_changed.connect(func(text: String, tag: String, _id: String) -> void: _set_info(text, tag))
	DialogueManager.dialogue_stopped.connect(_on_dialogue_stopped)
	DialogueManager.dialogue_fading.connect(_on_dialogue_fading)
	DialogueManager.screen_text.connect(_on_screen_text)
	DialogueManager.translation_changed.connect(func(text: String, _id: String) -> void: _set_translation(text))
	GameFlow.vision_changed.connect(func(_active: bool) -> void: _refresh_translation())
	DialogueManager.fast_forward_changed.connect(_on_fast_forward)


## Aspecto de la hoja: retrato circular con aro naranja, nombre en Barlow Condensed Bold con separación, texto en Barlow SemiBold
## y la línea "EN SIMPLE:" en ámbar. El bloque queda pegado abajo y crece hacia arriba con el texto.
func _apply_style() -> void:
	_place_box(false)
	_box.add_theme_constant_override("separation", 16)
	# franja oscura detrás de todo el bloque: se dibuja detrás de la caja y la sigue en cada fotograma (_process)
	_bar = Panel.new()
	_bar.name = "Bar"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = BAR_COLOR
	bar_style.set_corner_radius_all(2)
	_bar.add_theme_stylebox_override("panel", bar_style)
	_bar.hide()
	_box.get_parent().add_child(_bar)
	_box.get_parent().move_child(_bar, _box.get_index())

	var circle := StyleBoxFlat.new()
	circle.bg_color = Color(0.06, 0.05, 0.09)
	circle.set_corner_radius_all(int(PORTRAIT_SIZE / 2.0))
	_portrait_frame.add_theme_stylebox_override("panel", circle)
	_portrait_frame.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW  # el retrato se recorta al círculo
	_portrait.custom_minimum_size = Vector2.ZERO
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ring = Panel.new()
	_ring.name = "Ring"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(_ring)  # el aro va encima del retrato

	_speaker.get_parent().alignment = BoxContainer.ALIGNMENT_CENTER
	_speaker.get_parent().add_theme_constant_override("separation", 2)
	# fila del nombre: NOMBRE (rojo, condensada, espaciada) + cargo (gris) o "piensa" (cursiva)
	var text_box := _speaker.get_parent() as Container
	_name_row = HBoxContainer.new()
	_name_row.name = "NameRow"
	_name_row.add_theme_constant_override("separation", 12)
	_name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_name_row)
	text_box.move_child(_name_row, 0)
	_speaker.reparent(_name_row)
	_role = Label.new()
	_role.name = "RoleLabel"
	_role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(_role, UiStyle.body(), UiStyle.px(21), Color("b8bac4"), 0)
	_name_row.add_child(_role)
	_think = Label.new()
	_think.name = "ThinkLabel"
	_think.text = "piensa"
	_think.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(_think, UiStyle.italic(), UiStyle.px(21), THOUGHT_NAME_COLOR, 0)
	_think.hide()
	_name_row.add_child(_think)
	UiStyle.style(_speaker, UiStyle.cond_bold(3.0), UiStyle.px(30), UiStyle.NAME_RED, 0)
	UiStyle.style(_line, UiStyle.body(), UiStyle.px(32), UiStyle.WHITE, 0)
	_line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_line.add_theme_constant_override("shadow_offset_y", 1)
	# Texto de pantalla de los finales ("EQUILIBRIO ALCANZADO" + detalle): con la letra de las tarjetas de la intro (TitleCards: título
	# grande espaciado y debajo la línea condensada), centrado y solo (el HUD se oculta mientras se ve).
	var screen_box := VBoxContainer.new()
	screen_box.name = "ScreenCard"
	screen_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_box.alignment = BoxContainer.ALIGNMENT_CENTER
	screen_box.add_theme_constant_override("separation", 18)
	screen_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.get_parent().add_child(screen_box)
	_screen.reparent(screen_box)
	_screen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card_style(_screen, "title", 92, Color(1, 1, 1), 10)
	_screen_sub = Label.new()
	_screen_sub.name = "ScreenSubLabel"
	_screen_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_screen_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_style(_screen_sub, "cond_semi", 54, Color(0.86, 0.89, 0.93), 8)
	_screen_sub.hide()
	screen_box.add_child(_screen_sub)
	_screen.visibility_changed.connect(_on_screen_visibility)

	# línea "EN SIMPLE:" — rótulo ámbar condensado + texto ámbar normal (solo con la Visión activa)
	_translation_row = HBoxContainer.new()
	_translation_row.name = "TranslationRow"
	_translation_row.add_theme_constant_override("separation", 8)
	_translation_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_translation_row)
	_tag = Label.new()
	_tag.name = "TranslationTag"
	_tag.text = "EN SIMPLE:"
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(_tag, UiStyle.cond_bold(2.0), UiStyle.px(24), SIMPLE_COLOR, 0)
	_translation_row.add_child(_tag)
	_translation.reparent(_translation_row)
	_translation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style(_translation, UiStyle.body(), UiStyle.px(24), Color("e8d8b8"), 0)

	_speaker_color = UiStyle.NAME_RED
	_line_color = UiStyle.WHITE
	_set_ring(UiStyle.ACCENT, RING_WIDTH)


## La caja del subtítulo: abajo al centro, o abajo a la izquierda mientras se maneja (HUD de conducción). Crece hacia arriba con el texto.
func _place_box(drive: bool) -> void:
	_box.offset_bottom = -34.0
	_box.offset_top = -35.0
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if drive:
		_box.anchor_left = 0.0
		_box.anchor_right = 0.0
		_box.offset_left = DRIVE_LEFT + BAR_PADDING.x
		_box.offset_right = DRIVE_LEFT + BAR_PADDING.x + 780.0
	else:  # ancha y baja: dos renglones largos en vez de cuatro o cinco cortos
		_box.anchor_left = 0.5
		_box.anchor_right = 0.5
		_box.offset_left = -505.0
		_box.offset_right = 505.0


func _set_ring(color: Color, width: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_border_width_all(width)
	sb.border_color = color
	sb.set_corner_radius_all(int(PORTRAIT_SIZE / 2.0))
	_ring.add_theme_stylebox_override("panel", sb)


func _on_node_started(_node_id: String) -> void:
	_screen.hide()
	_hide_end_card()


## El diálogo se corta con un fundido (DialogueManager.fade_out_dialogue): el subtítulo se desvanece junto con la voz.
func _on_dialogue_fading(seconds: float) -> void:
	_kill_fade()
	if not _box.visible:
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(_box, "modulate:a", 0.0, seconds)


func _kill_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	_box.modulate.a = 1.0


func _on_dialogue_stopped() -> void:
	_screen.hide()
	_hide_end_card()
	_box.hide()
	_kill_fade()
	_set_translation("")
	_set_info("")


func _on_node_finished(_id: String) -> void:
	_set_translation("")
	if _info_text != "":  # el subtítulo se quedó para leer el texto extra: ahora sí se va
		_box.hide()
	_set_info("")


## El retrato late con la voz: crece un poco con el volumen y vuelve a su tamaño al callar (los pensamientos no laten).
func _process(delta: float) -> void:
	if _box.visible and _page < _pages.size() - 1 and not get_tree().paused:  # con el juego en pausa la voz también se detiene
		_page_clock += delta
		while _page < _pages.size() - 1 and _page_clock >= _page_ends[_page]:
			_page += 1
		_line.text = _pages[_page]
	if _bar != null:
		_bar.visible = _box.visible
		if _box.visible:
			var rect := _box.get_rect()
			_bar.position = rect.position - BAR_PADDING
			_bar.size = rect.size + BAR_PADDING * 2.0
	var level := DialogueManager.voice_level() if _box.visible and _portrait_frame.visible and not _thought_line else 0.0
	_pulse = lerpf(_pulse, level, clampf(delta * 16.0, 0.0, 1.0))
	_portrait_frame.pivot_offset = _portrait_frame.size * 0.5
	_portrait_frame.scale = Vector2.ONE * (1.0 + PULSE_SCALE * _pulse)
	_ring.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.4, 1.25, 1.0), _pulse)


func _on_fast_forward(active: bool) -> void:
	if active:  # saltando una cinemática: nada de subtítulos parpadeando
		_box.hide()
		_screen.hide()
		_hide_end_card()
		_set_translation("")
		_set_info("")


func _on_line_started(speaker: String, text: String, duration: float, thought: bool) -> void:
	if DialogueManager.fast_forward:
		return
	_speaker.text = DialogueManager.get_speaker_short(speaker).to_upper()
	_role.text = DialogueManager.get_speaker_role(speaker)
	_role.visible = not thought and _role.text != ""
	_think.visible = thought
	_kill_fade()  # un fundido a medias no deja el subtítulo nuevo transparente
	_place_box(GameFlow.state == GameFlow.State.TAXI or GameFlow.state == GameFlow.State.RACE)  # manejando: a un lado, sin tapar el velocímetro
	_paginate(text, duration / DialogueManager.speed_scale)
	apply_thought_style(thought)
	_thought_line = thought

	# Retrato junto al subtítulo. En una llamada, el retrato del que llama ya está en su propia interfaz.
	var portrait := DialogueManager.get_portrait(speaker)
	var on_call_ui := speaker != "" and speaker == DialogueManager.current_call_caller
	_portrait.texture = portrait
	_portrait_frame.visible = portrait != null and not on_call_ui

	_box.show()
	# El subtítulo dura exactamente lo que dura la línea (su audio): DialogueManager avisa con line_ended. El temporizador
	# es solo un respaldo, un poco más largo, por si la línea se corta sin aviso.
	if _info_text == "":
		_hide_timer.start(duration / DialogueManager.speed_scale + 0.5)


## Parte `text` en páginas por oración (juntando oraciones mientras quepan en PAGE_CHARS) y reparte `seconds` entre ellas según su
## largo, así cada página se lee mientras la voz la dice. Muestra la primera.
func _paginate(text: String, seconds: float) -> void:
	_pages = PackedStringArray()
	var current := ""
	var pieces := PackedStringArray()
	for sentence in _sentence_end.sub(text.strip_edges(), "\n", true).split("\n", false):
		# una oración muy larga se corta también en sus pausas ("…" o ";"), donde la voz respira
		pieces.append_array(_pause_end.sub(sentence, "\n", true).split("\n", false) if sentence.length() > PAGE_CHARS + 25 else PackedStringArray([sentence]))
	for sentence in pieces:
		var joined := sentence if current == "" else current + " " + sentence
		if current != "" and joined.length() > PAGE_CHARS:
			_pages.append(current)
			current = sentence
		else:
			current = joined
	if current != "" or _pages.is_empty():
		_pages.append(current)
	_page_ends = PackedFloat32Array()
	var total := 0.0
	for page in _pages:
		total += float(page.length())
	var done := 0.0
	for page in _pages:
		done += float(page.length())
		_page_ends.append(seconds * done / maxf(total, 1.0))
	_page = 0
	_page_clock = 0.0
	_line.text = _pages[0]


func _on_line_ended(_speaker_id: String) -> void:
	_hide_timer.stop()
	if _info_text != "":  # con texto extra el subtítulo se queda hasta que termina el nodo
		return
	_box.hide()


## Pensamiento = Barlow Italic gris azulado + nombre y aro del mismo tono; frase dicha = estilo normal.
func apply_thought_style(thought: bool) -> void:
	_line.add_theme_font_override("font", UiStyle.italic() if thought else UiStyle.semi())
	_line.add_theme_color_override("font_color", THOUGHT_COLOR if thought else _line_color)
	_speaker.add_theme_color_override("font_color", THOUGHT_NAME_COLOR if thought else _speaker_color)
	_set_ring(THOUGHT_NAME_COLOR if thought else UiStyle.ACCENT, 2 if thought else RING_WIDTH)


func _on_screen_text(lines: Array, node_id: String) -> void:
	if node_id == END_CARD_NODE and ResourceLoader.exists(END_CARD_PATH):
		var tex := load(END_CARD_PATH) as Texture2D
		if tex != null:
			_show_end_card(tex)
			return
	_screen.text = str(lines[0]) if lines.size() > 0 else ""
	_screen_sub.text = "\n".join(PackedStringArray(lines.slice(1)))
	_screen_sub.visible = _screen_sub.text != ""
	_screen.show()
	if not _hud_hidden_by_screen:
		_hud_hidden_by_screen = true
		GameFlow.set_hud_visible(false)


## Igual que TitleCards._style_label: misma fuente, tamaño y separación entre letras que las tarjetas de la intro.
func _card_style(label: Label, font_name: String, size: int, color: Color, spacing: int) -> void:
	var font := FontVariation.new()
	font.base_font = UiStyle.named(font_name)
	font.spacing_glyph = spacing
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", UiStyle.title_px(size) if font_name == "title" else size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 6)


func _on_screen_visibility() -> void:
	if _screen.visible:
		return
	_screen_sub.hide()
	if _hud_hidden_by_screen:
		_hud_hidden_by_screen = false
		if GameFlow.state != GameFlow.State.EPILOGUE and GameFlow.state != GameFlow.State.CREDITS:
			GameFlow.set_hud_visible(true)


func _show_end_card(tex: Texture2D) -> void:
	if _end_card == null:
		_end_card = TextureRect.new()
		_end_card.name = "EndCard"
		_end_card.set_anchors_preset(Control.PRESET_FULL_RECT)
		_end_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_end_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_end_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen.get_parent().add_child(_end_card)
	_end_card.texture = tex
	_end_card.modulate.a = 0.0
	_end_card.show()
	create_tween().tween_property(_end_card, "modulate:a", 1.0, 0.8)


func _hide_end_card() -> void:
	if _end_card != null:
		_end_card.hide()


func _set_translation(text: String) -> void:
	_translation_text = text
	_refresh_translation()


func _set_info(text: String, tag := "MÁS INFO:") -> void:
	_info_text = text
	_info_tag = tag
	_refresh_translation()


func _refresh_translation() -> void:
	# el rótulo ("EN SIMPLE:" o el del texto extra) lo pone la etiqueta aparte (la hoja lo estiliza distinto del texto)
	var shown := _translation_text
	if shown.to_lower().begins_with("en simple:"):
		shown = shown.substr("en simple:".length()).strip_edges()
	var has_info := _info_text != ""
	if has_info:
		shown = _info_text
	_tag.text = _info_tag if has_info else "EN SIMPLE:"
	_translation.text = shown
	_translation.visible = has_info or (GameFlow.vision_active and _translation_text != "")
	_translation_row.visible = _translation.visible
