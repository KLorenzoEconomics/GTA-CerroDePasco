extends CanvasLayer
## Créditos (al terminar el juego y desde el menú: es el nodo CREDITS de Dialogues.json).
##  - Si hay un video .ogv en assets/ui/credits/, se reproduce a pantalla completa.
##  - Si no, se construyen aquí: la ciudad de noche desenfocada con lluvia (assets/ui/menu/credits_bg.jpg); a la izquierda,
##    las ilustraciones de los personajes del reparto alternándose con fundidos, cada una con su nombre y cargo; a la
##    derecha, el texto subiendo (título en Pricedown, o su reemplazo temporal, y las secciones del JSON).
##  - Al final, la cartela assets/ui/end_card.png o, si no existe, "EQUILIBRIO ALCANZADO" en Pricedown.
## Mantener ESPACIO 1 s los salta. Al terminar avisa a DialogueManager (external_done) y GameFlow vuelve al menú.
## Datos del nodo CREDITS: credits.sections [{title|heading, lines, cast, big}], castSeconds, scrollSpeed (px de diseño/s),
## fade, endCard (s), endTitle.

const AssetFolder := preload("res://scripts/asset_folder.gd")

@export var video_dir := "res://assets/ui/credits"
@export var backdrop_path := "res://assets/ui/menu/credits_bg.jpg"
@export var end_card_path := "res://assets/ui/end_card.png"
## El video de créditos trae al final la cartela "EQUILIBRIO ALCANZADO" (desde ~21 s): se corta justo antes, cuando su imagen ya
## se fue a negro, y se vuelve al menú con el fundido (0 = el video entero).
@export var video_cut_seconds := 20.8

## Lo que se vio en la última reproducción (lo comprueban las pruebas).
var mode := ""  # "video" | "built"
var cast_shown := 0
var end_card_kind := ""  # "image" | "title"

var _token := 0
var _node_id := ""
var _root: Control
var _backdrop: TextureRect
var _rain: CPUParticles2D
var _video: VideoStreamPlayer
var _left: Control
var _portraits: Array[TextureRect] = []
var _name_label: Label
var _role_label: Label
var _clip: Control
var _content: VBoxContainer
var _end_art: TextureRect
var _end_title: Label
var _fader: ColorRect
var _hide_ticket := 0
var _scrolling := false
var _edges: ColorRect


func _ready() -> void:
	hide()
	_build()
	DialogueManager.credits_requested.connect(_on_credits_requested)
	DialogueManager.dialogue_stopped.connect(_hide_now)


# ---------- Construcción de la escena ----------

func _build() -> void:
	_root = Control.new()
	_root.name = "CreditsRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(black)

	_video = VideoStreamPlayer.new()
	_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video.hide()
	_root.add_child(_video)

	_backdrop = TextureRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(backdrop_path) or FileAccess.file_exists(backdrop_path):
		_backdrop.texture = AssetFolder.load_texture(backdrop_path)
	_root.add_child(_backdrop)

	_rain = CPUParticles2D.new()
	_rain.amount = 260
	_rain.lifetime = 1.0
	_rain.preprocess = 1.0
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(720, 4)
	_rain.direction = Vector2(0.15, 1)
	_rain.spread = 2.0
	_rain.gravity = Vector2.ZERO
	_rain.initial_velocity_min = 750.0
	_rain.initial_velocity_max = 950.0
	_rain.particle_flag_align_y = true
	_rain.color = Color(0.6, 0.75, 0.95, 0.4)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE])
	var streak := GradientTexture2D.new()
	streak.gradient = gradient
	streak.width = 2
	streak.height = 26
	_rain.texture = streak
	_rain.emitting = false
	_root.add_child(_rain)

	_build_left()
	_build_right()

	_end_art = TextureRect.new()
	_end_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_end_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_end_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_art.modulate.a = 0.0
	_root.add_child(_end_art)
	_end_title = Label.new()
	_end_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(_end_title, UiStyle.title(3.0), UiStyle.title_px(120), UiStyle.AMBER, UiStyle.px(14), Color.BLACK)
	_end_title.modulate.a = 0.0
	_root.add_child(_end_title)

	_fader = ColorRect.new()  # fundido de entrada y de salida de todo el bloque
	_fader.color = Color.BLACK
	_fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fader)


func _build_left() -> void:
	_left = Control.new()
	_left.name = "CastPanel"
	_left.anchor_left = 0.06
	_left.anchor_right = 0.43
	_left.anchor_top = 0.0
	_left.anchor_bottom = 1.0
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_left)
	var side := UiStyle.px(560)
	var frame := Control.new()  # recuadro del retrato, centrado un poco por encima de la mitad
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.44
	frame.anchor_bottom = 0.44
	frame.offset_left = -side / 2.0
	frame.offset_right = side / 2.0
	frame.offset_top = -side / 2.0
	frame.offset_bottom = side / 2.0
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(frame)
	for i in 2:  # dos capas para el fundido cruzado
		var art := TextureRect.new()
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.modulate.a = 0.0
		frame.add_child(art)
		_portraits.append(art)
	var names := VBoxContainer.new()
	names.anchor_left = 0.0
	names.anchor_right = 1.0
	names.anchor_top = 0.44
	names.anchor_bottom = 0.44
	names.offset_top = side / 2.0 + UiStyle.px(24)
	names.offset_bottom = side / 2.0 + UiStyle.px(150)
	names.add_theme_constant_override("separation", UiStyle.px(4))
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(names)
	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(_name_label, UiStyle.cond_bold(2.0), UiStyle.px(54), Color.WHITE, UiStyle.px(6))
	names.add_child(_name_label)
	_role_label = Label.new()
	_role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(_role_label, UiStyle.cond_semi(2.0), UiStyle.px(30), UiStyle.ORANGE, UiStyle.px(4))
	names.add_child(_role_label)


func _build_right() -> void:
	_clip = Control.new()
	_clip.name = "ScrollClip"
	_clip.anchor_left = 0.5
	_clip.anchor_right = 0.96
	_clip.anchor_top = 0.0
	_clip.anchor_bottom = 1.0
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_clip)
	_content = VBoxContainer.new()
	_content.name = "Scroll"
	_content.add_theme_constant_override("separation", UiStyle.px(8))
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_content)
	# bordes que difuminan el texto al entrar y salir
	_edges = ColorRect.new()
	var edges := _edges
	edges.set_anchors_preset(Control.PRESET_FULL_RECT)
	edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float a = max(1.0 - smoothstep(0.0, 0.14, UV.y), smoothstep(0.86, 1.0, UV.y));
	COLOR = vec4(0.0, 0.0, 0.0, a * 0.92);
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	edges.material = material
	_root.add_child(edges)  # a todo el ancho: el texto se funde con el fondo sin dejar un recuadro


func _fill_content(sections: Array) -> Array[String]:
	for child in _content.get_children():
		child.queue_free()
		_content.remove_child(child)
	var cast_ids: Array[String] = []
	for section: Dictionary in sections:
		var gap := Control.new()
		gap.custom_minimum_size.y = UiStyle.px(70)
		_content.add_child(gap)
		if section.has("title"):  # "GRAND THEORY AUTO: CERRO DE PASCO" en dos renglones
			var parts := str(section["title"]).split(": ")
			for i in parts.size():
				var size := UiStyle.title_px(60 if section.get("big", false) else 46)
				_add_text(parts[i] + (":" if i < parts.size() - 1 else ""), UiStyle.title(2.0), size, UiStyle.AMBER, 8)
		if section.has("heading"):
			_add_text(str(section["heading"]).to_upper(), UiStyle.cond_semi(5.0), UiStyle.px(34), UiStyle.ORANGE, 4)
		for line in section.get("lines", []):
			var small: bool = section.has("title") or not section.has("heading")
			_add_text(str(line), UiStyle.semi(), UiStyle.px(36 if small else 44), Color(0.93, 0.94, 0.97), 5)
		for id in section.get("cast", []):
			cast_ids.append(str(id))
			_add_text(DialogueManager.get_speaker_name(str(id)), UiStyle.semi(), UiStyle.px(44), Color(0.93, 0.94, 0.97), 5)
			_add_text(DialogueManager.get_speaker_role(str(id)), UiStyle.italic(), UiStyle.px(30), UiStyle.CAPTION, 4)
			var space := Control.new()
			space.custom_minimum_size.y = UiStyle.px(14)
			_content.add_child(space)
	return cast_ids


func _add_text(text: String, font: Font, font_size: int, color: Color, outline: int) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(label, font, font_size, color, UiStyle.px(outline), Color.BLACK)
	_content.add_child(label)


# ---------- Reproducción ----------

func _on_credits_requested(credits: Dictionary, node_id: String) -> void:
	_hide_ticket += 1  # cancela un ocultamiento pendiente de unos créditos anteriores
	_token += 1
	var mine := _token
	_node_id = node_id
	cast_shown = 0
	end_card_kind = ""
	_reset_view()
	show()
	GameFlow.begin_cinematic(_skip)
	var fade := float(credits.get("fade", 1.0))
	await _fade_to(0.0, fade * 0.7, mine)
	if mine != _token:
		return

	var video := _find_video()
	if video != null:
		await _play_video(video, mine)  # el video de créditos va tal cual: sin tarjeta final después
	else:
		await _play_built(credits, fade, mine)
	if mine != _token:
		return
	if video == null:
		await _end_card(credits, fade, mine)
		if mine != _token:
			return
	await _fade_to(1.0, fade, mine)
	if mine == _token:
		_finish()


## Video de créditos .ogv en la carpeta (null = construir los créditos en Godot).
func _find_video() -> VideoStream:
	for file in AssetFolder.list_files(video_dir, ["ogv"]):
		var path := video_dir.path_join(file)
		if ResourceLoader.exists(path):
			var stream := load(path) as VideoStream
			if stream != null:
				return stream
		var theora := VideoStreamTheora.new()  # carpeta recién llenada, sin importar
		theora.file = path
		return theora
	return null


func _play_video(stream: VideoStream, mine: int) -> void:
	mode = "video"
	_backdrop.hide()
	_video.stream = stream
	_video.show()
	_video.loop = false
	_video.play()
	while _video.is_playing() and mine == _token:
		await get_tree().process_frame
		if video_cut_seconds > 0.0 and _video.stream_position >= video_cut_seconds:
			break
	_video.stop()


func _play_built(credits: Dictionary, fade: float, mine: int) -> void:
	mode = "built"
	_backdrop.show()
	_rain.emission_rect_extents.x = get_viewport().get_visible_rect().size.x * 0.6
	_rain.position = Vector2(get_viewport().get_visible_rect().size.x / 2.0, -20.0)
	_rain.emitting = true
	_rain.restart()
	var sections: Array = credits.get("sections", [])
	var cast := _fill_content(sections)
	_left.visible = not cast.is_empty()
	_scrolling = true
	_run_cast(cast, float(credits.get("castSeconds", 4.5)), mine)  # corre a la vez que el texto
	# Texto: sube desde debajo del borde hasta salir por arriba. Primero se le da el ancho de la columna (los renglones
	# largos se parten según él) y se espera un fotograma para medir el alto real.
	_content.custom_minimum_size.x = _clip.size.x
	_content.size = Vector2(_clip.size.x, 0.0)
	await get_tree().process_frame
	var height := _content.size.y
	var speed := UiStyle.px(int(float(credits.get("scrollSpeed", 58.0)))) * 1.0
	_content.position = Vector2(0.0, _clip.size.y * 0.9)
	var end_y := -height - UiStyle.px(40)
	while _content.position.y > end_y and mine == _token:
		await get_tree().process_frame
		_content.position.y -= speed * get_process_delta_time()
	_scrolling = false
	if mine == _token:
		await _fade_left(0.0, fade, mine)


## Retratos del reparto, uno tras otro con fundido cruzado, hasta que el texto termina.
func _run_cast(cast: Array[String], seconds_each: float, mine: int) -> void:
	if cast.is_empty():
		return
	var layer := 0
	var index := 0
	var fade := 0.9
	while mine == _token and _scrolling:
		var id := cast[index % cast.size()]
		index += 1
		var texture := DialogueManager.get_portrait(id)
		if texture == null:
			continue
		cast_shown += 1
		var incoming := _portraits[layer]
		var outgoing := _portraits[1 - layer]
		layer = 1 - layer
		incoming.texture = texture
		_name_label.text = DialogueManager.get_speaker_name(id)
		_role_label.text = DialogueManager.get_speaker_role(id)
		var elapsed := 0.0
		while elapsed < seconds_each and mine == _token:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			var t := clampf(elapsed / fade, 0.0, 1.0)
			incoming.modulate.a = t
			outgoing.modulate.a = 1.0 - t
			var settle := 1.0 - clampf((seconds_each - elapsed) / 0.5, 0.0, 1.0)  # el nombre baja un poco antes del cambio
			_name_label.modulate.a = 1.0 - settle * 0.6


func _fade_left(to: float, seconds: float, mine: int) -> void:
	var from := _left.modulate.a
	var elapsed := 0.0
	while elapsed < seconds and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var a := lerpf(from, to, clampf(elapsed / seconds, 0.0, 1.0))
		_left.modulate.a = a
		_clip.modulate.a = a


func _end_card(credits: Dictionary, fade: float, mine: int) -> void:
	_video.hide()
	_left.hide()
	_clip.hide()
	_edges.hide()
	_rain.emitting = false
	var texture: Texture2D = null
	if ResourceLoader.exists(end_card_path) or FileAccess.file_exists(end_card_path):
		texture = AssetFolder.load_texture(end_card_path)
	var target: CanvasItem
	if texture != null:
		_end_art.texture = texture
		target = _end_art
		end_card_kind = "image"
	else:
		_end_title.text = str(credits.get("endTitle", "EQUILIBRIO ALCANZADO"))
		target = _end_title
		end_card_kind = "title"
	_backdrop.show()
	await _fade_to(0.0, fade * 0.4, mine)
	var elapsed := 0.0
	var hold := float(credits.get("endCard", 6.0))
	var total := hold + fade
	while elapsed < total and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		target.modulate.a = clampf(elapsed / fade, 0.0, 1.0)


func _fade_to(alpha: float, seconds: float, mine: int) -> void:
	var from := _fader.color.a
	var elapsed := 0.0
	while elapsed < seconds and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_fader.color.a = lerpf(from, alpha, clampf(elapsed / seconds, 0.0, 1.0))
	if mine == _token:
		_fader.color.a = alpha


func _reset_view() -> void:
	mode = ""
	_scrolling = false
	_video.stop()
	_video.hide()
	_backdrop.hide()
	_rain.emitting = false
	_left.show()
	_left.modulate.a = 1.0
	_clip.show()
	_edges.show()
	_clip.modulate.a = 1.0
	_content.position = Vector2(0.0, 1.0e5)
	for art in _portraits:
		art.modulate.a = 0.0
	_name_label.text = ""
	_name_label.modulate.a = 1.0
	_role_label.text = ""
	_end_art.modulate.a = 0.0
	_end_title.modulate.a = 0.0
	_fader.color.a = 1.0


## ESPACIO (una pulsación) salta los créditos y vuelve al menú.
func _unhandled_input(event: InputEvent) -> void:
	if visible and _node_id != "" and event.is_action_pressed("advance") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_skip()


func _skip() -> void:
	_token += 1
	_finish()


func _finish() -> void:
	var id := _node_id
	_node_id = ""
	GameFlow.end_cinematic()
	_hide_covered()
	DialogueManager.external_done(id)


## Esconde los créditos sin dejar ver lo que hay debajo: la capa se queda negra hasta que el fundido de la transición (`GameFlow`) ya
## cubrió la pantalla. Si se ocultara de golpe (al saltar con ESPACIO), asomaba un frame de la escena final anterior.
func _hide_covered() -> void:
	_video.stop()
	if not visible:
		return
	_fader.color.a = 1.0
	_hide_ticket += 1
	var mine := _hide_ticket
	await get_tree().create_timer(GameFlow.fade_seconds + 0.15).timeout
	if mine == _hide_ticket and _node_id == "":
		hide()


func _hide_now() -> void:
	_token += 1
	_node_id = ""
	_hide_covered()
