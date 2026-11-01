class_name TaxiRadio
extends CanvasLayer
## La radio del taxi: la rueda del ratón cambia de estación (como en GTA). Cada estación es assets/audio/music/radio_<id>.ogg
## (Tools/generate_radio.py: música instrumental sin derechos y el locutor). Las estaciones van "en vivo": al volver a una
## suena por donde iría si nunca se hubiera cambiado. Al cambiar sale arriba al centro el nombre y la frecuencia unos segundos.

const STATIONS := [
	{"id": "cumbia", "name": "PASCO CHICHA", "freq": "98.5 FM"},
	{"id": "huayno", "name": "RADIO HUAYNITO", "freq": "101.3 FM"},
	{"id": "rock", "name": "ROCK ANDINO", "freq": "104.7 FM"},
	{"id": "salsa", "name": "SALSA BRAVA", "freq": "93.1 FM"},
	{"id": "noticias", "name": "PASCO NOTICIAS", "freq": "89.9 FM"},
	{"id": "", "name": "RADIO APAGADA", "freq": ""},
]
## Segundos que se ve el nombre de la estación.
const CARD_SECONDS := 2.6

## Estación actual (índice de STATIONS); -1 = todavía no se prendió.
var station := -1
## El jugador ya cambió de estación (Wilmer no le vuelve a poner la cumbia).
var touched := false
var _default_pending := false  # Wilmer la prendió con la radio apagada en OPCIONES

var _card: PanelContainer
var _name: Label
var _freq: Label
var _card_time := 0.0
var _born_msec := 0


func _ready() -> void:
	layer = 6
	_born_msec = Time.get_ticks_msec()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_card = PanelContainer.new()
	_card.name = "RadioCard"
	_card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_BG, UiStyle.ACCENT, 4, Vector4(18, 8, 22, 10)))
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.offset_top = UiStyle.px(150)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_card.add_child(column)
	var caption := Label.new()
	caption.text = "RADIO"
	UiStyle.style(caption, UiStyle.cond_semi(3.0), UiStyle.px(18), UiStyle.CAPTION)
	column.add_child(caption)
	_name = Label.new()
	UiStyle.style(_name, UiStyle.title(), UiStyle.title_px(UiStyle.px(46)), UiStyle.WHITE, 3)
	column.add_child(_name)
	_freq = Label.new()
	UiStyle.style(_freq, UiStyle.cond_semi(2.0), UiStyle.px(22), UiStyle.AMBER)
	column.add_child(_freq)
	_card.modulate.a = 0.0


func _process(delta: float) -> void:
	_card_time = maxf(_card_time - delta, 0.0)
	_card.modulate.a = clampf(_card_time / 0.4, 0.0, 1.0)
	if _default_pending and GameSettings.radio_enabled():  # se reactivó en OPCIONES: suena lo que Wilmer había prendido
		_default_pending = false
		turn_on_default()


## Wilmer prende la radio: la cumbia, salvo que el jugador ya haya elegido otra.
func turn_on_default() -> void:
	_default_pending = not GameSettings.radio_enabled()
	if not touched and not _default_pending:
		tune(0, false)


## Rueda arriba: estación siguiente; abajo: anterior.
func step(direction: int) -> void:
	if not GameSettings.radio_enabled():
		return  # la radio del juego está desactivada en OPCIONES: el jugador pone su música
	touched = true
	var from := station if station >= 0 else 0
	tune(posmod(from + direction, STATIONS.size()), true)


func station_id() -> String:
	return "" if station < 0 else str(STATIONS[station]["id"])


func tune(index: int, show_card: bool) -> void:
	station = index
	var info: Dictionary = STATIONS[index]
	Sfx.play("radio_tune", -10.0)
	if show_card:
		_name.text = info["name"]
		_freq.text = info["freq"]
		_freq.visible = info["freq"] != ""
		_card_time = CARD_SECONDS
	if DisplayServer.get_name() == "headless":
		return
	if info["id"] == "":
		MusicManager.fade_out(0.4)
	else:
		MusicManager.play_for("radio_" + str(info["id"]), (Time.get_ticks_msec() - _born_msec) / 1000.0)
