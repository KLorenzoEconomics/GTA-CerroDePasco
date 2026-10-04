extends PathFollow3D
## El taxi automático sobre el Path3D: lo usa la cinemática que entra al terminar el tramo manejable (el volquete
## y la llegada a la garita). Dispara eventos por distancia (metros sobre el spline) y "arrived" al llegar.
## Durante el tramo manejable este nodo está en pausa; al reincorporarse el auto, taxi_level.gd fija `progress`
## donde quedó el jugador y llama a resume().

signal distance_event(event_name: String)

## x = avance (0-1), y = fracción de max_speed. Opcional.
@export var speed_curve: Curve
@export var max_speed := 14.0
## nombre del evento -> distancia en metros sobre el spline. "arrived" se dispara al llegar.
@export var events := {}

## Multiplicador temporal de la velocidad.
var speed_modifier := 1.0
## Si es > 0 manda sobre todo lo demás: la cinemática lo usa para llegar al volquete en pocos segundos
## aunque el tramo manejable haya terminado lejos.
var override_speed := 0.0
var running := false
var current_speed := 0.0

var _fired: Dictionary = {}


func _ready() -> void:
	loop = false
	rotation_mode = PathFollow3D.ROTATION_ORIENTED


func start() -> void:
	progress = 0.0
	_fired.clear()
	speed_modifier = 1.0
	override_speed = 0.0
	current_speed = 0.0
	running = true


func pause() -> void:
	running = false


## Reanuda desde la posición actual (`progress` ya fijado por quien llama) con una velocidad inicial.
## Los eventos pendientes que ya quedaron atrás se disparan en el primer fotograma.
func resume(from_speed: float) -> void:
	current_speed = from_speed
	running = true


func _process(delta: float) -> void:
	if not running:
		return
	var target: float
	if override_speed > 0.0:
		target = override_speed
	else:
		var factor := speed_curve.sample(progress_ratio) if speed_curve != null else 1.0
		target = max_speed * maxf(factor, 0.15) * speed_modifier
	current_speed = move_toward(current_speed, target, 30.0 * delta)
	progress += current_speed * delta

	for event_name: String in events:
		if not _fired.has(event_name) and progress >= float(events[event_name]):
			_fired[event_name] = true
			distance_event.emit(event_name)
	if progress_ratio >= 0.995:
		running = false
		distance_event.emit("arrived")
