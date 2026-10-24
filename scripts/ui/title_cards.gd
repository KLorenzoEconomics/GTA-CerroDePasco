extends CanvasLayer
## Tarjetas de texto sobre negro (la intro) y la tarjeta del título del juego.
## play_card() es una corrutina: espera a que la tarjeta termine (o a que la cancelen con cancel()).
## Usa un bucle por fotogramas (no Tween) para que respete el avance rápido y las pruebas con --fixed-fps.

const AssetFolder := preload("res://scripts/asset_folder.gd")

## Estilos: tamaño de letra, color, separación entre letras y negrita (FontVariation).
const STYLES := {
	"title": {"font": "title", "size": 92, "color": Color(1, 1, 1), "spacing": 10, "bold": 0.0},
	"sub": {"font": "cond_semi", "size": 54, "color": Color(0.86, 0.89, 0.93), "spacing": 8, "bold": 0.0},
	"clock": {"font": "cond_bold", "size": 128, "color": Color(1, 1, 1), "spacing": 6, "bold": 0.0},
	"body": {"font": "semi", "size": 34, "color": Color(0.9, 0.92, 0.95), "spacing": 2, "bold": 0.0},
	"game_title": {"font": "title", "size": 80, "color": UiStyle.AMBER, "spacing": 6, "bold": 0.0},
}

@onready var _box: Control = %CardBox
@onready var _main: Label = %CardLabel
@onready var _sub: Label = %CardSubLabel

## Logo del título (assets/ui/title_logo.png). Si existe reemplaza al texto del estilo "game_title".
const LOGO_PATH := "res://assets/ui/title_logo.png"

var _token := 0
var _logo: TextureRect


func _ready() -> void:
	hide()
	_box.modulate.a = 0.0
	var tex := AssetFolder.load_texture(LOGO_PATH)
	if tex != null:
		_logo = TextureRect.new()
		_logo.texture = tex
		_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_logo.custom_minimum_size = Vector2(1100, 230)
		_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_logo.visible = false
		_box.add_child(_logo)


## Muestra `text` con fundido de entrada, pausa y fundido de salida. "game_title" separa en ":" (título / subtítulo).
func play_card(text: String, style := "title", fade_in := 1.0, hold := 2.0, fade_out := 1.0) -> void:
	_token += 1
	var mine := _token
	_apply(text, style)
	if style == "game_title":
		Sfx.play("title_hit", -3.0)
	else:
		Sfx.play("card_in", -14.0)
	show()
	_box.modulate.a = 0.0
	await _fade(0.0, 1.0, fade_in, mine)
	await _wait(hold, mine)
	await _fade(1.0, 0.0, fade_out, mine)
	if mine == _token:
		hide()


## Corta la tarjeta en curso (al saltar la cinemática).
func cancel() -> void:
	_token += 1
	_box.modulate.a = 0.0
	hide()


func _fade(from: float, to: float, seconds: float, mine: int) -> void:
	var elapsed := 0.0
	while elapsed < seconds and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_box.modulate.a = lerpf(from, to, clampf(elapsed / seconds, 0.0, 1.0))
	if mine == _token:
		_box.modulate.a = to


func _wait(seconds: float, mine: int) -> void:
	var elapsed := 0.0
	while elapsed < seconds and mine == _token:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _apply(text: String, style: String) -> void:
	var cfg: Dictionary = STYLES.get(style, STYLES["title"])
	var main_text := text
	var sub_text := ""
	if style == "game_title" and ":" in text:
		main_text = text.get_slice(":", 0).strip_edges()
		sub_text = text.substr(text.find(":") + 1).strip_edges()
	var use_logo := _logo != null and style == "game_title"
	if _logo != null:
		_logo.visible = use_logo
	_main.visible = not use_logo
	_style_label(_main, main_text, cfg)
	_sub.visible = sub_text != "" and not use_logo
	if sub_text != "":
		_style_label(_sub, sub_text, {"font": "cond_semi", "size": int(int(cfg["size"]) * 0.58), "color": Color(1, 1, 1), "spacing": 12, "bold": 0.0})


func _style_label(label: Label, text: String, cfg: Dictionary) -> void:
	label.text = text
	var font := FontVariation.new()
	font.base_font = UiStyle.named(str(cfg.get("font", "body"))) if cfg.has("font") else label.get_theme_default_font()
	font.spacing_glyph = int(cfg["spacing"])
	font.variation_embolden = float(cfg["bold"])
	label.add_theme_font_override("font", font)
	var size := int(cfg["size"])
	label.add_theme_font_size_override("font_size", UiStyle.title_px(size) if cfg.get("font", "") == "title" else size)
	label.add_theme_color_override("font_color", cfg["color"])
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 8)
