extends PathFollow3D
## Mueve el taxi por el Path3D con una curva de velocidad y dispara eventos por distancia.
## El taxi NO se maneja: más épico y sin bugs de física.

signal distance_event(event_name: String)

## x = avance (0-1), y = fracción de max_speed.
@export var speed_curve: Curve
@export var max_speed := 20.0
## nombre del evento -> avance (0-1) en el que se dispara. "arrived" se dispara al llegar.
@export var events := {"castillo": 0.22, "qte": 0.42, "volquete": 0.62}

## Multiplicador temporal (el QTE fallido lo baja, el exitoso lo sube).
var speed_modifier := 1.0
var running := false
var _fired: Dictionary = {}


func _ready() -> void:
	loop = false
	rotation_mode = PathFollow3D.ROTATION_ORIENTED


func start() -> void:
	progress_ratio = 0.0
	_fired.clear()
	speed_modifier = 1.0
	running = true


func _process(delta: float) -> void:
	if not running:
		return
	var ratio := progress_ratio
	var factor := speed_curve.sample(ratio) if speed_curve != null else 1.0
	progress += max_speed * maxf(factor, 0.15) * speed_modifier * delta

	ratio = progress_ratio
	for event_name: String in events:
		if not _fired.has(event_name) and ratio >= float(events[event_name]):
			_fired[event_name] = true
			distance_event.emit(event_name)
	if ratio >= 0.995:
		running = false
		distance_event.emit("arrived")
