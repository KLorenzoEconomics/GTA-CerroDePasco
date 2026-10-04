extends CanvasLayer
## Gotas de lluvia sobre el cristal del bus: puntos de luz fría que se deslizan hacia abajo a tirones
## y reaparecen arriba. Se crean al arrancar (sin texturas externas).

@export var drop_count := 48
@export var tint := Color(0.75, 0.85, 1.0)

var _drops: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2338
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var screen := get_viewport().get_visible_rect().size
	for i in drop_count:
		var width := _rng.randf_range(6.0, 22.0)
		var streak := _rng.randf() < 0.45  # gotas alargadas que ya van bajando
		var rect := TextureRect.new()
		rect.texture = texture
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.size = Vector2(width, width * (_rng.randf_range(2.0, 4.0) if streak else 1.0))
		rect.position = Vector2(_rng.randf_range(0.0, screen.x), _rng.randf_range(-40.0, screen.y))
		rect.modulate = Color(tint.r, tint.g, tint.b, _rng.randf_range(0.12, 0.34))
		add_child(rect)
		_drops.append({"node": rect, "speed": _rng.randf_range(10.0, 60.0), "phase": _rng.randf() * TAU})


func _process(delta: float) -> void:
	var screen := get_viewport().get_visible_rect().size
	var time := Time.get_ticks_msec() / 1000.0
	for drop in _drops:
		var rect: TextureRect = drop["node"]
		# se detienen y arrancan, como las gotas de verdad
		var tug := maxf(sin(time * 1.4 + float(drop["phase"])), 0.0)
		rect.position.y += float(drop["speed"]) * (0.15 + tug) * delta
		rect.position.x += sin(time * 2.0 + float(drop["phase"])) * 3.0 * delta
		if rect.position.y > screen.y:
			rect.position.y = -rect.size.y
			rect.position.x = _rng.randf_range(0.0, screen.x)
