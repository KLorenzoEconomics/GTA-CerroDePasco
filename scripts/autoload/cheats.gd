extends Node
## Códigos secretos, como en los GTA: se escriben con el teclado en cualquier momento del juego (sin cuadro de texto) y se
## activan al terminar de escribirlos. Sale un aviso "TRUCO ACTIVADO" arriba al centro y Nash lo comenta.
##
## Vehículos: con cualquiera de ellos, en el tramo del taxi maneja NASH (solo) en vez de Wilmer, y las frases de Wilmer se cambian
## por pensamientos de Nash (taxi_level.gd). Si se escribe en el terminal vale para el viaje; si se escribe manejando, el vehículo
## cambia en el acto. WILMERVUELVE lo deja todo como era.

signal activated(code: String, effect: String)

## código -> [efecto, texto del aviso]
const CODES := {
	"CAMIONAZO": ["bus", "BUS INTERPROVINCIAL"],
	"TOYOTITA": ["toyota", "CAMIONETA TOYOTA"],
	"CARRONEGRO": ["negro", "EL AUTO NEGRO"],
	"WILMERMOVIL": ["wilmer", "EL TAXI DE DON WILMER"],
	"COMBIASESINA": ["combi", "COMBI ASESINA"],
	"WILMERVUELVE": ["", "VUELVE DON WILMER"],
	# Solo tras el mejor acuerdo, al salir de la reunión (final verdadero): Lucía llama a Nash (CHEAT_LLAMADA_LUCIA)
	"CAFECONLUCIA": ["call_lucia", "UNA LLAMADA PENDIENTE"],
}
const CALL_NODE := "CHEAT_LLAMADA_LUCIA"
## Modelo (scenes/models/<x>.scn) de cada vehículo.
const VEHICLE_MODEL := {"bus": "bus", "toyota": "auto_trafico", "negro": "auto_negro", "wilmer": "taxi", "combi": "combi"}
const MAX_BUFFER := 16

## Vehículo elegido con un código ("" = el viaje normal, maneja Wilmer). Dura hasta un juego nuevo.
var vehicle := ""
var _buffer := ""
var _layer: CanvasLayer
var _toast: PanelContainer
var _title: Label
var _detail: Label
var _toast_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_toast()


func reset() -> void:
	vehicle = ""
	_buffer = ""


## ¿Maneja Nash? (algún vehículo de código elegido)
func nash_drives() -> bool:
	return vehicle != ""


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.unicode == 0:
		return
	var letter := char(key.unicode).to_upper()
	if letter < "A" or letter > "Z":
		return
	_buffer = (_buffer + letter).right(MAX_BUFFER)
	for code: String in CODES:
		if _buffer.ends_with(code):
			_buffer = ""
			_activate(code)
			return


func _activate(code: String) -> void:
	var entry: Array = CODES[code]
	if str(entry[0]) == "call_lucia":
		if not call_available():
			Sfx.play("ui_tick", -8.0)
			_show_toast("AHORA NO… PRIMERO, EL MEJOR ACUERDO", "TODAVÍA NO")
			return
		Sfx.play("chime_pareto", -6.0)
		_show_toast(str(entry[1]))
		DialogueManager.play_node(CALL_NODE)
		activated.emit(code, "call_lucia")
		return
	vehicle = str(entry[0])
	Sfx.play("chime_pareto", -6.0)
	_show_toast(str(entry[1]))
	activated.emit(code, vehicle)
	if GameFlow.state == GameFlow.State.TERMINAL and not DialogueManager.is_playing():  # aún a pie: Nash lo comenta
		DialogueManager.play_node("NASH_TRUCO_ON" if nash_drives() else "NASH_TRUCO_OFF")


func _build_toast() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 60
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_BG, UiStyle.ACCENT, 4, Vector4(20, 8, 24, 10)))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = UiStyle.px(260)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_toast.add_child(column)
	_title = Label.new()
	_title.text = "TRUCO ACTIVADO"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(_title, UiStyle.title(), UiStyle.title_px(UiStyle.px(44)), UiStyle.WHITE, 3)
	column.add_child(_title)
	_detail = Label.new()
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style(_detail, UiStyle.cond_semi(2.0), UiStyle.px(24), UiStyle.AMBER)
	column.add_child(_detail)
	_toast.modulate.a = 0.0


## La llamada de Lucía solo vale saliendo de la reunión con el mejor acuerdo (final verdadero), una vez y sin otro diálogo encima.
func call_available() -> bool:
	if GameFlow.state != GameFlow.State.ENDING or ConsequenceManager.ending != "END_VERDADERO":
		return false
	return not DialogueManager.is_playing() and not ConsequenceManager.has_flag("LlamadaLucia")


func _show_toast(text: String, title := "TRUCO ACTIVADO") -> void:
	_title.text = title
	_detail.text = text
	_toast_time = 3.0


func _process(delta: float) -> void:
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast.modulate.a = clampf(_toast_time / 0.5, 0.0, 1.0)
