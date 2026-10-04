extends Camera3D
## Cámara de la sala de negociación. Dos planos:
##  * abierto (diálogos, Visión, matriz): cámara alta que ve la mesa, a Nash junto al ventanal y, por encima de la cabeza
##    de Lourdes, la banderola "8 % O PARAMOS" con la luz de la protesta;
##  * ventanal (decisiones): se acerca al cristal y mira casi de frente, de modo que los mineros con sus linternas y la
##    banderola quedan en la franja media de la pantalla, entre el panel de apuestas (arriba) y las opciones (abajo).
## Todo está en variables exportadas para ajustar el encuadre en el Inspector.

@export_group("Plano abierto")
@export var wide_position := Vector3(0.0, 7.7, -26.8)
@export var wide_pitch_degrees := -14.0
@export var wide_yaw_degrees := 0.0
@export var wide_fov := 68.0
@export_group("Plano del ventanal (decisiones)")
@export var window_position := Vector3(1.9, 6.9, -33.3)
@export var window_pitch_degrees := -12.0
@export var window_yaw_degrees := 0.0
@export var window_fov := 62.0
@export var move_seconds := 1.0

## 0 = plano abierto, 1 = plano del ventanal.
var blend := 0.0:
	set(value):
		blend = value
		_apply()
var window_shot := false

var _tween: Tween


func _ready() -> void:
	_apply()


func set_window_shot(active: bool, animate := true) -> void:
	window_shot = active
	if _tween:
		_tween.kill()
	if not animate:
		blend = 1.0 if active else 0.0
		return
	_tween = create_tween()
	_tween.tween_property(self, "blend", 1.0 if active else 0.0, move_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _apply() -> void:
	var pitch := lerpf(wide_pitch_degrees, window_pitch_degrees, blend)
	var yaw := lerpf(wide_yaw_degrees, window_yaw_degrees, blend)
	position = wide_position.lerp(window_position, blend)
	basis = Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0))
	fov = lerpf(wide_fov, window_fov, blend)
