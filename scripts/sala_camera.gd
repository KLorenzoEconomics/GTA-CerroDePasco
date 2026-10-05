extends Camera3D
## Cámara de la sala de negociación. Dos planos:
##  * abierto (diálogos, Visión, matriz): cámara alta en la esquina sureste que ve la mesa larga con Valdivia en la cabecera
##    norte (frente al ventanal), Lourdes sentada al este, Nash de pie al oeste y Lucía al otro extremo, con el ventanal, la
##    banderola "8 % O PARAMOS" y los mineros de fondo;
##  * ventanal (decisiones): se acerca al cristal y mira casi de frente, de modo que los mineros con sus linternas y la
##    banderola quedan en la franja media de la pantalla, entre el panel de apuestas (arriba) y las opciones (abajo).
## Todo está en variables exportadas para ajustar el encuadre en el Inspector.

@export_group("Plano abierto")
@export var wide_position := Vector3(6.8, 7.5, -28.2)
@export var wide_pitch_degrees := -12.0
@export var wide_yaw_degrees := 50.0
@export var wide_fov := 60.0
@export_group("Plano del ventanal (decisiones)")
@export var window_position := Vector3(4.8, 7.0, -32.4)
@export var window_pitch_degrees := -12.0
@export var window_yaw_degrees := 11.0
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
