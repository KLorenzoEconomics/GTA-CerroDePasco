extends Camera3D
## Cámara de la sala de negociación. Tres planos:
##  * abierto (diálogos, Visión): cámara alta en la esquina sureste que ve la mesa larga con Valdivia en la cabecera
##    norte (frente al ventanal), Lourdes sentada al este, Nash de pie al oeste y Lucía al otro extremo, con el ventanal, la
##    banderola "8 % O PARAMOS" y los mineros de fondo;
##  * ventanal (decisiones): se acerca al cristal y mira casi de frente, de modo que los mineros con sus linternas y la
##    banderola quedan en la franja media de la pantalla, entre el panel de apuestas (arriba) y las opciones (abajo);
##  * vidrio (cuando Nash escribe la matriz y justo antes de las decisiones): plano cercano del cristal con los números
##    brillando, el reflejo tenue de Nash, la lluvia corriendo y los mineros desenfocados abajo (el cristal, `GlassRain`, difumina
##    lo que hay detrás: la matriz, que va delante del vidrio, queda nítida).
##    La cámara se acerca despacio mientras dura (`glass_push_meters`).
## Todo está en variables exportadas para ajustar el encuadre en el Inspector.

enum Shot { WIDE, WINDOW, GLASS }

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
@export_group("Plano del vidrio (la matriz)")
## Desde el lado este y más alto, mirando hacia abajo en diagonal: arriba la matriz con sus números, en el medio la banderola y los
## mineros de la protesta (que Valdivia, apartado hacia el oeste, ya no tapa) y abajo la mesa.
@export var glass_position := Vector3(3.4, 8.6, -29.8)
@export var glass_target := Vector3(0.35, 6.45, -37.8)  # la matriz (centrada en el ventanal, matrix_board.gd) queda al centro del cuadro
@export var glass_fov := 48.0
@export var glass_move_seconds := 1.8
## Cuánto se acerca la cámara (m) en `glass_push_seconds` mientras dura el plano.
@export var glass_push_meters := 0.9
@export var glass_push_seconds := 9.0
## Cuánto desenfoca el cristal lo que hay detrás en este plano (0-1): con 1 los mineros y la banderola se volvían manchas.
@export_range(0.0, 1.0) var glass_blur := 0.45
## Compatibilidad: 0 = abierto, 1 = ventanal (lo que mide `set_window_shot`).
var blend := 0.0
var window_shot := false
var glass_shot := false
## Plano al que va la cámara (o en el que está).
var shot: int = Shot.WIDE

var _tween: Tween
var _from_blend := 0.0
var _from_pos := Vector3.ZERO
var _from_quat := Quaternion.IDENTITY
var _from_fov := 60.0
var _to_pos := Vector3.ZERO
var _to_quat := Quaternion.IDENTITY
var _to_fov := 60.0
## Avance (0-1) de la transición entre el plano anterior y el actual.
var _t := 1.0
var _glass_time := 0.0
## Cuánto desenfoca el cristal lo que hay detrás (0-1, sube en el plano del vidrio).
var _dof_weight := 0.0
var _glass_rain: Node


func _ready() -> void:
	_glass_rain = get_node_or_null("../GlassRain")
	_set_target(Shot.WIDE)
	_t = 1.0
	_from_pos = _to_pos
	_from_quat = _to_quat
	_from_fov = _to_fov
	_apply()


func _process(delta: float) -> void:
	if glass_shot:
		_glass_time += delta
	if glass_shot or _t < 1.0:
		_apply()


func set_window_shot(active: bool, animate := true) -> void:
	set_shot(Shot.WINDOW if active else Shot.WIDE, animate)


## Plano del vidrio (matriz, lluvia, reflejo de Nash) o de vuelta al abierto.
func set_glass_shot(active: bool, animate := true) -> void:
	set_shot(Shot.GLASS if active else Shot.WIDE, animate)


func set_shot(which: int, animate := true) -> void:
	if _tween:
		_tween.kill()
	# La cámara parte de donde está ahora (aunque la transición anterior no haya terminado).
	_from_pos = position
	_from_quat = basis.get_rotation_quaternion()
	_from_fov = fov
	_from_blend = blend
	shot = which
	window_shot = which == Shot.WINDOW
	glass_shot = which == Shot.GLASS
	_glass_time = 0.0
	_set_target(which)
	if not animate:
		_t = 1.0
		_dof_weight = glass_blur if which == Shot.GLASS else 0.0
		_apply()
		return
	_t = 0.0
	var seconds := glass_move_seconds if (which == Shot.GLASS) else move_seconds
	_tween = create_tween()
	_tween.tween_property(self, "_t", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(self, "_dof_weight", glass_blur if which == Shot.GLASS else 0.0, seconds)
	_tween.tween_callback(_apply)


func _set_target(which: int) -> void:
	match which:
		Shot.WIDE:
			_to_pos = wide_position
			_to_quat = Basis.from_euler(Vector3(deg_to_rad(wide_pitch_degrees), deg_to_rad(wide_yaw_degrees), 0.0)).get_rotation_quaternion()
			_to_fov = wide_fov
		Shot.WINDOW:
			_to_pos = window_position
			_to_quat = Basis.from_euler(Vector3(deg_to_rad(window_pitch_degrees), deg_to_rad(window_yaw_degrees), 0.0)).get_rotation_quaternion()
			_to_fov = window_fov
		Shot.GLASS:
			_to_pos = glass_position
			_to_quat = Basis.looking_at((glass_target - glass_position).normalized(), Vector3.UP).get_rotation_quaternion()
			_to_fov = glass_fov


func _apply() -> void:
	var eased := clampf(_t, 0.0, 1.0)
	var target_pos := _to_pos
	if glass_shot:  # empuje lento hacia la matriz mientras dura el plano
		var dir := (glass_target - glass_position).normalized()
		target_pos += dir * glass_push_meters * smoothstep(0.0, 1.0, _glass_time / maxf(glass_push_seconds, 0.1))
	position = _from_pos.lerp(target_pos, eased)
	basis = Basis(_from_quat.slerp(_to_quat, eased))
	fov = lerpf(_from_fov, _to_fov, eased)
	if _glass_rain != null:
		_glass_rain.set("blur", _dof_weight)
	blend = lerpf(_from_blend, 1.0 if shot == Shot.WINDOW else 0.0, eased)
