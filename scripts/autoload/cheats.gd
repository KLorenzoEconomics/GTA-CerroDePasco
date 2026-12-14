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
	# VUELTA AL TAJO (minijuego, scripts/race/): desbloquea la carrera de una y queda guardado (vale con RaceSave.FEATURE_RACE)
	"VUELTAALTAJO": ["race", "VUELTA AL TAJO ESTÁ EN EL MENÚ"],
	"TAJOLIBRE": ["race", "VUELTA AL TAJO ESTÁ EN EL MENÚ"],
}
const CALL_NODE := "CHEAT_LLAMADA_LUCIA"
const RaceSave := preload("res://scripts/race/race_save.gd")
## Modelo (scenes/models/<x>.scn) de cada vehículo.
const VEHICLE_MODEL := {"bus": "bus", "toyota": "auto_trafico", "negro": "auto_negro", "wilmer": "taxi", "combi": "combi"}
const MAX_BUFFER := 16

## Vehículo elegido con un código ("" = el viaje normal, maneja Wilmer). Dura hasta un juego nuevo.
var vehicle := ""
## CAFECONLUCIA se desbloquea al terminar el juego una vez con el mejor final (se guarda en user://progress.cfg) y vale en las
## partidas siguientes: se puede escribir en cualquier momento y la llamada de Lucía llega al salir de la reunión con el mejor acuerdo.
const PROGRESS_PATH := "user://progress.cfg"
var cafe_unlocked := false
var cafe_armed := false
## La lluvia está escampando antes de la llamada de Lucía (la escena la lleva: `clear_rain`); el paseo no corre mientras tanto.
var clearing := false
## La llamada de Lucía está en curso (ring, voces): la multitud y la canción bajan (paragsha_level.gd y `_ring_lucia`).
var calling := false
## Música bajo el aviso de que escampa y bajo la llamada (dB respecto de su volumen normal), y cuánto tarda en bajar mientras escampa.
const CLEAR_MUSIC_DB := -5.0
const CLEAR_SECONDS_HUSH := 6.0
const CALL_MUSIC_DB := -11.0
var _buffer := ""
var _layer: CanvasLayer
var _toast: PanelContainer
var _title: Label
var _detail: Label
var _toast_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_toast()
	var config := ConfigFile.new()
	if config.load(PROGRESS_PATH) == OK:
		cafe_unlocked = bool(config.get_value("unlocks", "cafe", false))
	if not DisplayServer.get_name() == "headless":  # las pruebas no escriben el progreso del jugador
		DialogueManager.node_started.connect(_on_node_started)


## Terminar el juego con el mejor final (la cartela final, justo antes de los créditos) desbloquea CAFECONLUCIA para las siguientes partidas.
func _on_node_started(node_id: String) -> void:
	if node_id == "END_VERDADERO_FIN":
		unlock_cafe()


func unlock_cafe() -> void:
	if cafe_unlocked:
		return
	cafe_unlocked = true
	var config := ConfigFile.new()
	config.load(PROGRESS_PATH)
	config.set_value("unlocks", "cafe", true)
	config.save(PROGRESS_PATH)


func reset() -> void:
	vehicle = ""
	cafe_armed = false
	clearing = false
	calling = false
	_buffer = ""


## ¿Maneja Nash? (algún vehículo de código elegido)
func nash_drives() -> bool:
	return vehicle != ""


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.unicode == 0:
		return
	if not _codes_enabled():
		_buffer = ""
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


## Los códigos solo valen jugando: no en el menú ni en la intro, y en el terminal solo cuando Nash ya bajó del auto negro.
func _codes_enabled() -> bool:
	if get_tree().paused:  # con el menú de pausa abierto las letras son del menú
		return false
	var state := GameFlow.state
	if state == GameFlow.State.INTRO or state == GameFlow.State.EPILOGUE or state == GameFlow.State.CREDITS or state == GameFlow.State.RACE:
		return false
	var scene := get_tree().current_scene
	if state == GameFlow.State.TERMINAL and scene != null and "arrival_running" in scene and scene.arrival_running:
		return false
	return true


func _activate(code: String) -> void:
	var entry: Array = CODES[code]
	if str(entry[0]) == "race":
		if not RaceSave.FEATURE_RACE:
			return  # con el minijuego apagado el código no existe
		var was_unlocked := RaceSave.is_unlocked()
		RaceSave.unlock_by_cheat()
		Sfx.play("chime_pareto", -6.0)
		_show_toast("VUELTA AL TAJO YA ESTABA DESBLOQUEADA" if was_unlocked else str(entry[1]))
		activated.emit(code, "race")
		return
	if str(entry[0]) == "call_lucia":
		if not cafe_unlocked:  # primero hay que terminar el juego con el mejor final; vale desde la partida siguiente
			Sfx.play("ui_tick", -8.0)
			_show_toast("SE DESBLOQUEA AL TERMINAR EL JUEGO CON EL MEJOR FINAL", "TODAVÍA NO")
			return
		if call_available():
			_ring_lucia()
			activated.emit(code, "call_lucia")
			return
		if ConsequenceManager.has_flag("LlamadaLucia") or cafe_armed or clearing:
			return
		cafe_armed = true  # la llamada llegará al salir de la reunión con el mejor acuerdo
		Sfx.play("chime_pareto", -6.0)
		_show_toast("LUCÍA TE LLAMARÁ SI LOGRAS EL MEJOR ACUERDO", str(entry[1]))
		activated.emit(code, "call_lucia_armed")
		return
	vehicle = str(entry[0])
	Sfx.play("chime_pareto", -6.0)
	_show_toast(str(entry[1]))
	activated.emit(code, vehicle)
	if GameFlow.state == GameFlow.State.TERMINAL and not DialogueManager.is_playing():  # aún a pie: Nash lo comenta
		DialogueManager.play_node("NASH_TRUCO_ON" if nash_drives() else "NASH_TRUCO_OFF")


## Lucía llama para decir "Nash… dejó de llover": primero escampa de verdad (la escena baja la lluvia, abre el cielo y deja el goteo)
## y recién entonces suena el teléfono. Sin una escena que sepa escampar (las pruebas) llama en el acto.
func _ring_lucia() -> void:
	Sfx.play("chime_pareto", -12.0, 1.1)  # un aviso suave: el celular todavía no suena
	_show_toast("UNA LLAMADA PENDIENTE")
	cafe_armed = false
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("clear_rain"):
		clearing = true
		MusicManager.duck(CLEAR_MUSIC_DB, CLEAR_SECONDS_HUSH)  # al escampar todo se aquieta: la canción baja de a poco junto con la lluvia y la multitud
		await scene.clear_rain()
		clearing = false
		if not is_instance_valid(scene) or not scene.is_inside_tree() or GameFlow.state != GameFlow.State.ENDING:
			MusicManager.unduck(1.0)
			return  # se cambió de escena mientras escampaba
	calling = true
	MusicManager.duck(CALL_MUSIC_DB, 1.0)  # suena el teléfono y la conversación: la canción queda de fondo
	DialogueManager.play_node(CALL_NODE)
	while DialogueManager.current_node_id == CALL_NODE and is_inside_tree():  # hasta que cuelgan
		await get_tree().create_timer(0.25).timeout
	calling = false
	MusicManager.unduck(3.0)  # y la canción vuelve despacio


## Al empezar el paseo libre afuera tras el mejor acuerdo (paragsha_level.gd): si el código estaba preparado, Lucía llama.
func on_ending_outside() -> void:
	if cafe_armed and cafe_unlocked and not clearing and not ConsequenceManager.has_flag("LlamadaLucia"):
		_ring_lucia()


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
	var scene := get_tree().current_scene
	if GameFlow.cinematic_lock or (scene != null and "ending_walk_done" in scene and scene.ending_walk_done):
		return false  # el paseo terminó: vienen las luces del tajo y la portada, que encadenan los créditos (una llamada los cortaría)
	if scene != null and "ending_outside" in scene and not scene.ending_outside:
		return false  # Lucía llama por teléfono: no antes de que Nash salga del edificio (adentro la tendría parada al lado)
	return not DialogueManager.is_playing() and not clearing and not ConsequenceManager.has_flag("LlamadaLucia")


## Aviso arriba al centro (lo usa también el menú al escribir un código de VUELTA AL TAJO).
func notify(text: String, title := "TRUCO ACTIVADO") -> void:
	_show_toast(text, title)


func _show_toast(text: String, title := "TRUCO ACTIVADO") -> void:
	_title.text = title
	_detail.text = text
	_toast_time = 3.0


func _process(delta: float) -> void:
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast.modulate.a = clampf(_toast_time / 0.5, 0.0, 1.0)
	# CAFECONLUCIA preparado (escrito antes, o afuera con una charla en curso): la llamada suena apenas Nash está afuera de las oficinas y no hay otra charla
	if cafe_armed and cafe_unlocked and call_available():
		_ring_lucia()
