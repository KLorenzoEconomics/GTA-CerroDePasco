extends CanvasLayer
## Imagen ampliada con fondo atenuado: titulares del quiosco, portada del periódico del epílogo.
## Se activa con  "zoom": {"texture": "res://...", "caption": "...", "at": "start"|"end"}  en un nodo.

@onready var _frame: Control = %ZoomFrame
@onready var _texture: TextureRect = %ZoomTexture
@onready var _caption: Label = %ZoomCaption

var _node_id := ""
var _tween: Tween


func _ready() -> void:
	hide()
	_caption.add_theme_font_override("font", UiStyle.semi())
	DialogueManager.zoom_requested.connect(_on_zoom_requested)
	DialogueManager.node_started.connect(func(id: String) -> void: if id != _node_id: _hide())
	DialogueManager.node_finished.connect(func(id: String) -> void: if id == _node_id: _hide())
	DialogueManager.dialogue_stopped.connect(_hide)


func _on_zoom_requested(texture_path: String, caption: String, node_id: String) -> void:
	if not ResourceLoader.exists(texture_path):
		push_warning("ZoomView: no existe la textura %s" % texture_path)
		return
	_node_id = node_id
	_texture.texture = load(texture_path) as Texture2D
	_caption.text = caption
	show()
	_frame.pivot_offset = _frame.custom_minimum_size / 2.0
	_frame.scale = Vector2(0.88, 0.88)
	_frame.rotation_degrees = -3.0
	_frame.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_frame, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_frame, "rotation_degrees", 0.0, 0.35)
	_tween.tween_property(_frame, "modulate:a", 1.0, 0.25)


func _hide() -> void:
	_node_id = ""
	hide()
