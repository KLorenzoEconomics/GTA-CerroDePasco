extends Control
## Pantalla de carga inicial (escena principal del proyecto): la ilustración de Lucía a pantalla completa y un indicador
## discreto abajo a la derecha mientras se precargan las escenas del juego en segundo plano. Al terminar, fundido a
## negro y menú principal.
##
## Imagen: el primer archivo de assets/ui/loading/ cuyo nombre empiece con "lucia" o "boot" (esos nombres no entran en las
## cargas de nivel); si no hay, el retrato de Lucía (assets/portraits/LUCIA.png) sobre fondo oscuro.
## Las escenas quedan referenciadas en GameFlow.preloaded para que los cambios de escena no lean del HDD.

const AssetFolder := preload("res://scripts/asset_folder.gd")
const Selfcheck := preload("res://scripts/selfcheck.gd")

const SCENES := [
	"res://scenes/MainMenu.tscn",
	"res://scenes/Intro.tscn",
	"res://scenes/Terminal.tscn",
	"res://scenes/Taxi.tscn",
	"res://scenes/Paragsha.tscn",
	"res://scenes/Dawn.tscn",
	"res://scenes/Player.tscn",
	"res://assets/ui/menu/menu1.ogv",
]
const FALLBACK_PORTRAIT := "res://assets/portraits/LUCIA.png"
const MIN_SECONDS := 2.2
const FADE_IN := 0.6

var progress := 0.0  # 0..1, lo comprueban las pruebas

var _paths: Array[String] = []
var _elapsed := 0.0
var _done := false
## En headless (las pruebas) las escenas se cargan de a una; en el juego, todas a la vez.
var _one_at_a_time := DisplayServer.get_name() == "headless"
var _requested := 0
var _spinner: Control
var _label: Label
var _image_rect: TextureRect
var _fade_rect: ColorRect


func _ready() -> void:
	if Selfcheck.requested():  # `--selfcheck`: comprueba el paquete exportado y sale (ver selfcheck.gd)
		set_process(false)
		Selfcheck.run(get_tree())
		return
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_build()
	for path in SCENES:
		if ResourceLoader.exists(path):
			_paths.append(path)
			if not _one_at_a_time:
				ResourceLoader.load_threaded_request(path)
	if _one_at_a_time and not _paths.is_empty():  # (el render "dummy" de las pruebas falla de vez en cuando si dos hilos arman mallas a la vez)
		ResourceLoader.load_threaded_request(_paths[0])
		_requested = 1


func _build() -> void:
	var black := ColorRect.new()
	black.color = Color(0.02, 0.02, 0.03)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)

	var texture := _pick_image()
	_image_rect = TextureRect.new()
	_image_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image_rect.texture = texture
	# Ilustración apaisada: a pantalla completa; una imagen casi cuadrada (el retrato) se ve entera, sin recortarle la cara.
	var wide := texture != null and float(texture.get_width()) / maxf(texture.get_height(), 1.0) > 1.4
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if wide else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_image_rect)

	var vignette := ColorRect.new()  # oscurece las esquinas y, abajo, deja leer el indicador
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5);
	float v = smoothstep(0.35, 0.95, length(p * vec2(1.0, 1.25)));
	float bottom = smoothstep(0.72, 1.0, UV.y) * 0.55;
	COLOR = vec4(0.0, 0.0, 0.0, clamp(v * 0.85 + bottom, 0.0, 0.92));
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	vignette.material = material
	add_child(vignette)

	var corner := HBoxContainer.new()  # abajo a la derecha
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_theme_constant_override("separation", UiStyle.px(14))
	corner.anchor_left = 1.0
	corner.anchor_right = 1.0
	corner.anchor_top = 1.0
	corner.anchor_bottom = 1.0
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -UiStyle.px(56)
	corner.offset_bottom = -UiStyle.px(44)
	add_child(corner)
	_label = Label.new()
	_label.text = "CARGANDO"
	UiStyle.style(_label, UiStyle.cond_semi(2.0), UiStyle.px(26), Color(0.85, 0.85, 0.9, 0.75), UiStyle.px(4))
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	corner.add_child(_label)
	_spinner = Control.new()
	_spinner.custom_minimum_size = Vector2.ONE * UiStyle.px(34)
	_spinner.draw.connect(_draw_spinner)
	corner.add_child(_spinner)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 1)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _pick_image() -> Texture2D:
	for prefix: String in GameFlow.BOOT_IMAGE_PREFIXES:
		var found := AssetFolder.find_prefixed(GameFlow.loading_dir, prefix, AssetFolder.IMAGE_EXTS)
		if not found.is_empty():
			var texture := AssetFolder.load_texture(found[0])
			if texture != null:
				return texture
	return AssetFolder.load_texture(FALLBACK_PORTRAIT)


func _draw_spinner() -> void:
	var center := _spinner.size / 2.0
	var radius := minf(center.x, center.y) - 2.0
	var smooth := DisplayServer.get_name() != "headless"  # el render "dummy" a veces falla al suavizar (error intermitente en las pruebas)
	_spinner.draw_arc(center, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.14), 3.0, smooth)
	var start := _elapsed * 5.0
	_spinner.draw_arc(center, radius, start, start + TAU * 0.28, 24, UiStyle.ORANGE, 3.0, smooth)


func _process(delta: float) -> void:
	_elapsed += delta
	_spinner.queue_redraw()
	if _done:
		return
	var total := 0.0
	var finished := 0
	if _one_at_a_time and _requested > 0 and _requested < _paths.size():
		var last := ResourceLoader.load_threaded_get_status(_paths[_requested - 1])
		if last != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_request(_paths[_requested])
			_requested += 1
	for i in _paths.size():
		var path := _paths[i]
		if _one_at_a_time and i >= _requested:
			continue  # todavía no se pidió
		var info: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, info)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and info.size() > 0:
			total += float(info[0])
		elif status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
			total += 1.0
			finished += 1
		elif status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			total += 1.0
			finished += 1
	progress = total / maxf(_paths.size(), 1.0)
	# La pantalla aparece desde negro (fundido de entrada)
	_fade_rect.color.a = clampf(1.0 - _elapsed / FADE_IN, 0.0, 1.0)
	if finished >= _paths.size() and _elapsed >= MIN_SECONDS:
		_finish()


func _finish() -> void:
	_done = true
	for path in _paths:
		var resource := ResourceLoader.load_threaded_get(path)
		if resource != null:
			GameFlow.preloaded.append(resource)
	_label.text = "LISTO"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameFlow.go_main_menu()  # fundido a negro y menú
