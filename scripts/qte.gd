extends CanvasLayer
## QTE "¡MÁS RÁPIDO!": machacar ESPACIO durante 1.5 s (sin carteles de controles). Éxito o fallo continúan.
## Mientras está activo ESPACIO es solo del QTE (GameFlow.qte_active): no pasa de línea ni salta.

signal finished(success: bool)

@export var duration := 1.5
@export var presses_needed := 8

var _presses := 0
var _active := false
var _elapsed := 0.0

@onready var _bar: ProgressBar = %QteBar


func _ready() -> void:
	visible = false
	_bar.max_value = presses_needed


func start() -> void:
	_presses = 0
	_elapsed = 0.0
	_bar.value = 0
	_active = true
	visible = true
	GameFlow.qte_active = true


## Corta el QTE sin resultado (el tramo manejable terminó).
func cancel() -> void:
	if _active:
		_active = false
		visible = false
		GameFlow.qte_active = false


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed >= duration:
		_finish(_presses >= presses_needed)


func _unhandled_input(event: InputEvent) -> void:
	if _active and event.is_action_pressed("qte_press"):
		_presses += 1
		_bar.value = _presses
		if _presses >= presses_needed:
			_finish(true)


func _finish(success: bool) -> void:
	_active = false
	visible = false
	GameFlow.qte_active = false
	finished.emit(success)
