extends PathFollow3D
## Mueve el taxi por el Path3D con una curva de velocidad y dispara eventos por distancia.
## Fuera del tramo manejable el taxi NO se maneja: más épico y sin bugs de física.
## En el tramo manejable se pausa (pause) y se reanuda desde donde lo dejó el jugador (resume).

signal distance_event(event_name: String)

## x = avance (0-1), y = fracción de max_speed.
@export var speed_curve: Curve
@export var max_speed := 20.0
## nombre del evento -> distancia en metros sobre el spline. "arrived" se dispara al llegar.
@export var events := {}

## Multiplicador temporal (el QTE fallido lo baja, el exitoso lo sube).
var speed_modifier := 1.0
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
	current_speed = 0.0
	running = true


func pause() -> void:
	running = false


## Reanuda desde la posición actual (`progress` ya fijado por quien llama) con una velocidad inicial.
func resume(from_speed: float) -> void:
	current_speed = from_speed
	running = true


func _process(delta: float) -> void:
	if not running:
		return
	var factor := speed_curve.sample(progress_ratio) if speed_curve != null else 1.0
	var target := max_speed * maxf(factor, 0.15) * speed_modifier
	current_speed = move_toward(current_speed, target, 10.0 * delta)
	progress += current_speed * delta

	for event_name: String in events:
		if not _fired.has(event_name) and progress >= float(events[event_name]):
			_fired[event_name] = true
			distance_event.emit(event_name)
	if progress_ratio >= 0.995:
		running = false
		distance_event.emit("arrived")
