extends Node3D
## Limpiaparabrisas: los brazos (hijos) barren el parabrisas de la posición de reposo hacia arriba y regresan.

@export var period := 1.7
## Ángulo (grados, giro sobre Z) en reposo, tumbado sobre el borde inferior, y en lo más alto del barrido.
@export var rest_degrees := -84.0
@export var top_degrees := 18.0
@export var active := true
## Suena un roce de goma en cada barrido (el interior del auto lo apaga con el bus "Interior").
@export var audible := true

var _last_phase := 0.0
var _rising := true

var _time := 0.0


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	var phase := (sin(_time * TAU / period - PI / 2.0) + 1.0) * 0.5  # 0 en reposo, 1 arriba
	if audible and absf(phase - _last_phase) > 0.0001:
		var now_rising := phase > _last_phase
		if now_rising != _rising:  # cambió el sentido del barrido: un roce nuevo
			_rising = now_rising
			Sfx.play("wiper", -17.0, randf_range(0.95, 1.05), 0.0, Sfx.BUS_INTERIOR)
		_last_phase = phase
	var angle := deg_to_rad(lerpf(rest_degrees, top_degrees, phase))
	for arm in get_children():
		(arm as Node3D).rotation.z = angle
