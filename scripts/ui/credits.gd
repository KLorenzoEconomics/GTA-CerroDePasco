extends CanvasLayer
## Créditos: las imágenes de assets/ui/credits/ (en orden alfabético) con fundido y zoom lento y, al final,
## la tarjeta con los créditos de texto. Sin imágenes solo se ve la tarjeta.
## Es una cinemática: mantener ESPACIO 1 s la salta. Al terminar avisa a DialogueManager (external_done).
## Los textos y tiempos vienen del nodo CREDITS de Dialogues.json (credits: lines, secondsPerImage, fade, endCard).

const AssetFolder := preload("res://scripts/asset_folder.gd")

@export var images_dir := "res://assets/ui/credits"

@onready var _image: TextureRect = %CreditsImage
@onready var _card: VBoxContainer = %CreditsCard

var _token := 0
var _node_id := ""
var images_shown := 0  # cuántas imágenes se mostraron en la última reproducción (lo comprueban las pruebas)


func _ready() -> void:
	hide()
	DialogueManager.credits_requested.connect(_on_credits_requested)
	DialogueManager.dialogue_stopped.connect(_hide_now)


func _on_credits_requested(credits: Dictionary, node_id: String) -> void:
	_token += 1
	var mine := _token
	_node_id = node_id
	images_shown = 0
	show()
	_image.modulate.a = 0.0
	_card.modulate.a = 0.0
	_build_card(credits.get("lines", []))
	GameFlow.begin_cinematic(_skip)

	var per_image := float(credits.get("secondsPerImage", 4.0))
	var fade := float(credits.get("fade", 1.0))
	for file in AssetFolder.list_files(images_dir, AssetFolder.IMAGE_EXTS):
		var texture := AssetFolder.load_texture(images_dir.path_join(file))
		if texture == null:
			continue
		images_shown += 1
		_image.texture = texture
		await _show_image(per_image, fade, mine)
		if mine != _token:
			return
	await _fade_card(0.0, 1.0, fade, mine)
	await _wait(float(credits.get("endCard", 6.0)), mine)
	await _fade_card(1.0, 0.0, fade, mine)
	if mine == _token:
		_finish()


## Una imagen: entra con fundido, hace un zoom lento mientras dura y sale con fundido.
func _show_image(seconds: float, fade: float, mine: int) -> void:
	_image.pivot_offset = _image.size / 2.0
	var elapsed := 0.0
	var total := seconds + 2.0 * fade
	while elapsed < total and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var alpha := 1.0
		if fade > 0.0:
			alpha = minf(clampf(elapsed / fade, 0.0, 1.0), clampf((total - elapsed) / fade, 0.0, 1.0))
		_image.modulate.a = alpha
		_image.scale = Vector2.ONE * lerpf(1.0, 1.08, clampf(elapsed / total, 0.0, 1.0))
	_image.modulate.a = 0.0


func _fade_card(from: float, to: float, seconds: float, mine: int) -> void:
	var elapsed := 0.0
	while elapsed < seconds and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_card.modulate.a = lerpf(from, to, clampf(elapsed / seconds, 0.0, 1.0))
	if mine == _token:
		_card.modulate.a = to


func _wait(seconds: float, mine: int) -> void:
	var elapsed := 0.0
	while elapsed < seconds and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _build_card(lines: Array) -> void:
	for child in _card.get_children():
		child.queue_free()
	for i in lines.size():
		var label := Label.new()
		label.text = str(lines[i])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_override("font", UiStyle.title(4.0) if i == 0 else UiStyle.semi())
		label.add_theme_font_size_override("font_size", UiStyle.title_px(54) if i == 0 else 28)
		label.add_theme_color_override("font_color", UiStyle.AMBER if i == 0 else Color(0.9, 0.92, 0.95))
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 8)
		_card.add_child(label)


func _skip() -> void:
	_token += 1
	_finish()


func _finish() -> void:
	var id := _node_id
	_node_id = ""
	GameFlow.end_cinematic()
	hide()
	DialogueManager.external_done(id)


func _hide_now() -> void:
	_token += 1
	_node_id = ""
	hide()
