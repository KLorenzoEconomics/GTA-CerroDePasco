class_name MarketPanel
extends Control
## Panel "MERCADO · HOY" del HUD de Nash (reference/ui/HUD NASH.html): seis cotizaciones con minigráfico que se mueven cada segundo.
## Se dibuja en el lienzo de diseño (380 de ancho) y se escala a las unidades del proyecto con `UiStyle.DESIGN_SCALE`.

const WIDTH := 380.0
const UP := Color("4fd1a5")
const DOWN := Color("ff6b6b")
const HISTORY := 24

var _stocks: Array = []
var _rng := RandomNumberGenerator.new()
var _timer := 0.0



var _fonts := {}


## Fuentes de la hoja en caché (crear una FontVariation por fotograma sería un desperdicio).
func _font(kind: String, spacing := 0.0) -> Font:
	var key := "%s|%s" % [kind, spacing]
	if not _fonts.has(key):
		match kind:
			"cond_bold":
				_fonts[key] = UiStyle.cond_bold(spacing)
			"body":
				_fonts[key] = UiStyle.body(spacing)
			_:
				_fonts[key] = UiStyle.cond_semi(spacing)
	return _fonts[key]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 7
	# [nombre, prefijo, valor, grupo, volatilidad]
	for d in [["CRÁTER S.A.A.", "S/ ", 18.40, "MINERÍA", 0.014], ["COBRE", "US$ ", 4.21, "MINERÍA", 0.010],
			["NASDAQ 100", "", 21300.0, "TECNOLOGÍA", 0.010], ["SEMICONDUCTORES", "", 5400.0, "TECNOLOGÍA", 0.016],
			["S&P 500", "", 6050.0, "ETFs", 0.005], ["MSCI MUNDO", "", 3850.0, "ETFs", 0.004]]:
		var price: float = d[2]
		var hist: Array = []
		for i in HISTORY:
			price *= 1.0 + (_rng.randf() - 0.5) * float(d[4])
			hist.append(price)
		_stocks.append({"name": d[0], "unit": d[1], "open": d[2], "group": d[3], "vol": d[4], "price": price, "hist": hist})
	custom_minimum_size = Vector2(WIDTH, _design_height()) * UiStyle.DESIGN_SCALE


func _design_height() -> float:
	var groups := 0
	var last := ""
	for s: Dictionary in _stocks:
		if s["group"] != last:
			groups += 1
			last = s["group"]
	return 38.0 + groups * 19.0 + _stocks.size() * 34.0 + 6.0


func _exit_tree() -> void:
	_fonts.clear()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	for s: Dictionary in _stocks:
		var drift := -0.0004 if s["name"] == "CRÁTER S.A.A." else 0.0
		var p: float = s["price"] * (1.0 + (_rng.randf() - 0.5) * float(s["vol"]) + drift)
		s["price"] = p
		var hist: Array = s["hist"]
		hist.remove_at(0)
		hist.append(p)
	queue_redraw()


func _draw() -> void:
	var k := UiStyle.DESIGN_SCALE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var h := _design_height()
	draw_rect(Rect2(0, 0, WIDTH, h), Color(0.031, 0.051, 0.09, 0.66))
	draw_rect(Rect2(0, 0, WIDTH, 2), UiStyle.ACCENT)
	var grey := Color("d5d7da")
	draw_string(_font("cond_semi", 4.0), Vector2(14, 28), "MERCADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(grey, 0.85))
	draw_string(_font("cond_semi", 4.0), Vector2(0, 28), "HOY", HORIZONTAL_ALIGNMENT_RIGHT, WIDTH - 14.0, 13, Color(grey, 0.85))
	var y := 38.0
	var last := ""
	for s: Dictionary in _stocks:
		if s["group"] != last:
			last = s["group"]
			draw_string(_font("cond_semi", 3.0), Vector2(14, y + 13), last, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiStyle.NAME_RED)
			y += 19.0
		var change: float = (s["price"] - s["open"]) / s["open"] * 100.0
		var color := UP if change >= 0.0 else DOWN
		draw_string(_font("cond_semi", 0.8), Vector2(14, y + 21), s["name"], HORIZONTAL_ALIGNMENT_LEFT, 128.0, 17, grey)
		_spark(s["hist"], Vector2(150, y + 4), color)
		var price: String = s["unit"] + _fmt(s["price"])
		draw_string(_font("cond_bold"), Vector2(0, y + 22), price, HORIZONTAL_ALIGNMENT_RIGHT, WIDTH - 14.0 - 74.0, 19, Color("f5f5f5"))
		var chg := ("▲ " if change >= 0.0 else "▼ ") + "%.1f %%" % absf(change)
		draw_string(_font("cond_semi"), Vector2(0, y + 21), chg, HORIZONTAL_ALIGNMENT_RIGHT, WIDTH - 14.0, 15, color)
		y += 34.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _spark(hist: Array, at: Vector2, color: Color) -> void:
	var lo: float = hist.min()
	var hi: float = hist.max()
	var span := maxf(hi - lo, 0.000001)
	var pts := PackedVector2Array()
	for i in hist.size():
		pts.append(at + Vector2(float(i) / (hist.size() - 1) * 56.0, 20.0 - (hist[i] - lo) / span * 18.0))
	draw_polyline(pts, color, 2.0, true)


static func _fmt(value: float) -> String:
	var text := "%.2f" % value
	var parts := text.split(".")
	var whole := parts[0]
	var out := ""
	for i in whole.length():
		if i > 0 and (whole.length() - i) % 3 == 0:
			out += ","
		out += whole[i]
	return out + "." + parts[1]
