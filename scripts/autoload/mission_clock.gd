extends Node
## Reloj de la misión: empieza a las 9:20 p.m. y la negociación debe empezar antes de las 10:30 p.m. (hora de juego).
## Corre mientras el jugador tiene control (terminal, taxi y empresa, hasta que se sienta a negociar); el reloj del HUD
## lo dibuja hud.gd. NO reinicia la misión: si llega tarde cambia el recibimiento de Lourdes y el termómetro social
## empieza más alto (nodo PAR_LOURDES_TARDE). Cerca del límite el reloj se pone rojo y Wilmer apura (TAXI_APURA).
##
## Escala de tiempo: `time_scale` segundos de juego por segundo real. Con 12, un minuto de juego son 5 s: una partida normal
## (~4 min reales) llega a Lourdes hacia las 10:10 p.m.; quien se demora ~1 min de más ve el reloj en rojo (10:20) y ~105 s
## de más pasa de las 10:30. (Con 24 llegaba a las 10:58.) Para probar:
##   Godot --path . -- --clock=22:25        (arranca a esa hora)

signal clock_changed(minutes: float)
## El reloj entró en la zona roja (faltan `WARNING_MINUTES` minutos o menos para el límite).
signal warning_started
signal deadline_passed

const START_MINUTES := 21 * 60 + 20
const DEADLINE_MINUTES := 22 * 60 + 30
## Desde que faltan tantos minutos para el límite, el reloj va en rojo.
const WARNING_MINUTES := 10.0
const DEFAULT_TIME_SCALE := 12.0
var time_scale := DEFAULT_TIME_SCALE
## Minutos de juego desde la medianoche (21:20 = 1280).
var minutes := float(START_MINUTES)
## Detiene el reloj sin importar el estado (la llegada cinematográfica al terminal).
var hold := false
var running := false

var _start_minutes := float(START_MINUTES)
var _warned := false
var _passed := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clock="):
			var parts := arg.get_slice("=", 1).split(":")
			if parts.size() == 2:
				_start_minutes = float(int(parts[0]) * 60 + int(parts[1]))
		elif arg.begins_with("--clock-scale="):
			time_scale = float(arg.get_slice("=", 1))
	minutes = _start_minutes
	GameFlow.state_changed.connect(_on_state_changed)


func _process(delta: float) -> void:
	if running and not hold:
		advance(delta * time_scale / 60.0)


## Avanza el reloj `delta_minutes` minutos de juego (también lo usan las pruebas).
func advance(delta_minutes: float) -> void:
	set_minutes(minutes + delta_minutes)


func set_minutes(value: float) -> void:
	minutes = value
	if not _warned and is_warning():
		_warned = true
		warning_started.emit()
	if not _passed and is_late():
		_passed = true
		deadline_passed.emit()
	clock_changed.emit(minutes)


## Vuelve a las 9:20 p.m. (juego nuevo).
func reset() -> void:
	_warned = false
	_passed = false
	hold = false
	running = false
	minutes = _start_minutes
	clock_changed.emit(minutes)


func is_warning() -> bool:
	return minutes >= float(DEADLINE_MINUTES) - WARNING_MINUTES


## ¿Pasó el límite de las 10:30 p.m.?
func is_late() -> bool:
	return minutes >= float(DEADLINE_MINUTES)


func minutes_left() -> float:
	return float(DEADLINE_MINUTES) - minutes


## "9:20 p.m." (formato de 12 horas, como lo lee la gente).
func clock_text() -> String:
	return format_minutes(minutes)


static func format_minutes(total_minutes: float) -> String:
	var whole := int(floor(total_minutes)) % (24 * 60)
	var hour24 := whole / 60
	var minute := whole % 60
	var hour12 := hour24 % 12
	if hour12 == 0:
		hour12 = 12
	return "%d:%02d %s" % [hour12, minute, "p.m." if hour24 >= 12 else "a.m."]


func _on_state_changed(new_state: int, _old_state: int) -> void:
	# Corre mientras el jugador tiene control, hasta que se sienta a negociar.
	running = new_state == GameFlow.State.TERMINAL or new_state == GameFlow.State.TAXI or new_state == GameFlow.State.PARAGSHA
