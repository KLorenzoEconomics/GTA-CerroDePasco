extends Node
## Visión de Equilibrio (tecla Q): pantalla desaturada azul, lluvia en cámara lenta y
## pagos flotantes sobre los nodos del grupo "payoffs" (meta "payoff_text").
## Los nodos de diálogo con "vision": true la activan solos mientras duran; mientras está activa,
## los subtítulos muestran la línea de traducción en lenguaje simple (campo "translation").

const SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 tinted = vec3(g * 0.55, g * 0.82, g * 1.15);
	float vignette = smoothstep(0.9, 0.3, distance(SCREEN_UV, vec2(0.5)));
	COLOR = vec4(mix(c, tinted * (0.7 + 0.3 * vignette), amount), 1.0);
}
"""
const RAIN_SLOW := 0.3

var active := false
## Intensidad del efecto (0-1). Se anima con un Tween y se pasa al shader.
var amount := 0.0:
	set(v):
		amount = v
		_material.set_shader_parameter("amount", v)

var _layer := CanvasLayer.new()
var _rect := ColorRect.new()
var _material := ShaderMaterial.new()


func _ready() -> void:
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material.shader = shader
	_rect.material = _material
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.layer = 5
	_layer.add_child(_rect)
	add_child(_layer)
	_layer.visible = false
	DialogueManager.vision_requested.connect(func(active: bool, _node_id: String) -> void: set_active(active))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vision") and not GameFlow.is_player_locked():
		set_active(not active)


func set_active(value: bool) -> void:
	if value == active:
		return
	active = value
	GameFlow.set_vision_active(value)
	if value:
		_layer.visible = true
	var tween := create_tween()
	tween.tween_property(self, "amount", 1.0 if value else 0.0, 0.4)
	if not value:
		tween.tween_callback(func() -> void: _layer.visible = false)
	for rain: GPUParticles3D in get_tree().get_nodes_in_group("rain"):
		rain.speed_scale = RAIN_SLOW if value else 1.0
	for target: Node3D in get_tree().get_nodes_in_group("payoffs"):
		_payoff_label(target).visible = value


func _payoff_label(target: Node3D) -> Label3D:
	var label := target.get_node_or_null("PayoffLabel") as Label3D
	if label == null:
		label = Label3D.new()
		label.name = "PayoffLabel"
		label.text = str(target.get_meta("payoff_text", "")).replace(" · ", "\n")  # dos líneas cortas: no se corta en el borde
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font = UiStyle.cond_bold(1.0)
		label.font_size = 52
		label.pixel_size = 0.0042
		label.outline_size = 12
		label.line_spacing = -4.0
		label.modulate = UiStyle.WHITE
		label.position = Vector3(0, 2.5, 0)
		label.visible = false
		target.add_child(label)
	return label
