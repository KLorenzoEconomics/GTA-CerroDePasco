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

## Un pensamiento no se confunde con una frase dicha (hoja de estilo): cursiva gris azulado, nombre con "(piensa)" y el
## aro del retrato también gris azulado en vez de naranja.
const THOUGHT_COLOR := UiStyle.THOUGHT
const THOUGHT_NAME_COLOR := UiStyle.THOUGHT_NAME
const PORTRAIT_SIZE := 64.0
const RING_WIDTH := 3

## Cartel final del final verdadero: si existe assets/ui/end_card.png se muestra esa imagen (diseñada aparte) en vez del texto.
const END_CARD_NODE := "END_VERDADERO_FIN"
const END_CARD_PATH := "res://assets/ui/end_card.png"
var _end_card: TextureRect
var _ring: Panel
var _tag: Label
var _translation_row: HBoxContainer
var _hide_timer := Timer.new()
var _translation_text := ""
var _speaker_color := Color.WHITE
var _line_color := Color.WHITE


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
	DialogueManager.node_finished.connect(func(_id: String) -> void: _set_translation(""))
	DialogueManager.dialogue_stopped.connect(_on_dialogue_stopped)
	DialogueManager.screen_text.connect(_on_screen_text)
	DialogueManager.translation_changed.connect(func(text: String, _id: String) -> void: _set_translation(text))
	GameFlow.vision_changed.connect(func(_active: bool) -> void: _refresh_translation())
	DialogueManager.fast_forward_changed.connect(_on_fast_forward)


## Aspecto de la hoja: retrato circular con aro naranja, nombre en Barlow Condensed Bold con separación, texto en Barlow SemiBold
## y la línea "EN SIMPLE:" en ámbar. El bloque queda pegado abajo y crece hacia arriba con el texto.
func _apply_style() -> void:
	_box.offset_left = -300.0
	_box.offset_right = 300.0
	_box.offset_bottom = -36.0
	_box.offset_top = -37.0
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.add_theme_constant_override("separation", 12)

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

	_speaker.get_parent().alignment = BoxContainer.ALIGNMENT_BEGIN
	_speaker.get_parent().add_theme_constant_override("separation", 2)
	UiStyle.style(_speaker, UiStyle.cond_bold(2.0), UiStyle.px(28), UiStyle.ORANGE, 0)
	UiStyle.style(_line, UiStyle.semi(), UiStyle.px(30), UiStyle.WHITE, 3, Color(0, 0, 0, 0.55))
	_line.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_line.add_theme_constant_override("shadow_offset_y", 2)
	UiStyle.style(_screen, UiStyle.title(), UiStyle.px(66), UiStyle.WHITE, 8)

	# línea "EN SIMPLE:" — rótulo ámbar condensado + texto ámbar normal (solo con la Visión activa)
	var text_box: Control = _translation.get_parent()
	_translation_row = HBoxContainer.new()
	_translation_row.name = "TranslationRow"
	_translation_row.add_theme_constant_override("separation", 8)
	_translation_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_translation_row)
	_tag = Label.new()
	_tag.name = "TranslationTag"
	_tag.text = "EN SIMPLE:"
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(_tag, UiStyle.cond_bold(2.0), UiStyle.px(22), UiStyle.AMBER, 0)
	_translation_row.add_child(_tag)
	_translation.reparent(_translation_row)
	_translation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style(_translation, UiStyle.body(), UiStyle.px(22), UiStyle.AMBER, 0)

	_speaker_color = UiStyle.ORANGE
	_line_color = UiStyle.WHITE
	_set_ring(UiStyle.ORANGE, RING_WIDTH)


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


func _on_dialogue_stopped() -> void:
	_screen.hide()
	_hide_end_card()
	_box.hide()
	_set_translation("")


func _on_fast_forward(active: bool) -> void:
	if active:  # saltando una cinemática: nada de subtítulos parpadeando
		_box.hide()
		_screen.hide()
		_hide_end_card()
		_set_translation("")


func _on_line_started(speaker: String, text: String, duration: float, thought: bool) -> void:
	if DialogueManager.fast_forward:
		return
	_speaker.text = DialogueManager.get_speaker_short(speaker).to_upper() + (" (piensa)" if thought else "")
	_line.text = text
	apply_thought_style(thought)

	# Retrato junto al subtítulo. En una llamada, el retrato del que llama ya está en su propia interfaz.
	var portrait := DialogueManager.get_portrait(speaker)
	var on_call_ui := speaker != "" and speaker == DialogueManager.current_call_caller
	_portrait.texture = portrait
	_portrait_frame.visible = portrait != null and not on_call_ui

	_box.show()
	# El subtítulo dura exactamente lo que dura la línea (su audio): DialogueManager avisa con line_ended. El temporizador
	# es solo un respaldo, un poco más largo, por si la línea se corta sin aviso.
	_hide_timer.start(duration / DialogueManager.speed_scale + 0.5)


func _on_line_ended(_speaker_id: String) -> void:
	_box.hide()
	_hide_timer.stop()


## Pensamiento = Barlow Italic gris azulado + nombre y aro del mismo tono; frase dicha = estilo normal.
func apply_thought_style(thought: bool) -> void:
	_line.add_theme_font_override("font", UiStyle.italic() if thought else UiStyle.semi())
	_line.add_theme_color_override("font_color", THOUGHT_COLOR if thought else _line_color)
	_speaker.add_theme_color_override("font_color", THOUGHT_NAME_COLOR if thought else _speaker_color)
	_set_ring(THOUGHT_NAME_COLOR if thought else UiStyle.ORANGE, 2 if thought else RING_WIDTH)


func _on_screen_text(lines: Array, node_id: String) -> void:
	if node_id == END_CARD_NODE and ResourceLoader.exists(END_CARD_PATH):
		var tex := load(END_CARD_PATH) as Texture2D
		if tex != null:
			_show_end_card(tex)
			return
	_screen.text = "\n".join(PackedStringArray(lines))
	_screen.show()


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


func _refresh_translation() -> void:
	# el rótulo "EN SIMPLE:" ya lo pone la etiqueta aparte (la hoja lo estiliza distinto del texto)
	var shown := _translation_text
	if shown.to_lower().begins_with("en simple:"):
		shown = shown.substr("en simple:".length()).strip_edges()
	_translation.text = shown
	_translation.visible = GameFlow.vision_active and _translation_text != ""
	_translation_row.visible = _translation.visible
