extends RefCounted
## "Jugador" automático del taxi para las pruebas y las capturas: acelera, frena antes de las curvas cerradas y gira
## para seguir la calle, igual que lo haría una persona. Maneja con las acciones de entrada (move_*), no toca el auto.
## Uso: crear uno y llamar a step(car) en cada fotograma de física mientras el auto es controlable.

## Fracción de la capacidad de giro que se aprovecha en las curvas (menos = más prudente).
var cornering := 0.8
## Velocidad máxima que se permite (m/s).
var cruise_speed := 26.0
## Pasada de seguridad antes de las curvas (m).
var lookahead_margin := 8.0
## Carril por el que se maneja (desplazamiento lateral d objetivo).
var lane_d := 0.0


func step(car: Node3D) -> void:
	var road: RefCounted = car.road
	var v: float = maxf(car.speed, 0.0)
	var s: float = car.s

	# Curvatura más cerrada en lo que viene (hasta donde alcanzaría a frenar)
	var horizon: float = v * v / 16.0 + lookahead_margin
	var kmax := 0.0
	var k := 0.0
	while k <= horizon:
		kmax = maxf(kmax, absf(road.kappa_at(minf(s + k, road.length))))
		k += 3.0
	# v * kappa <= cornering * velocidad de giro máxima(v)  ->  v <= c * 1.9 / (kappa + c * 1.045 / vmax)
	var rate0: float = car.max_steer_rate
	var rate_drop: float = car.max_steer_rate * 0.55 / car.top_speed()
	var v_corner: float = cornering * rate0 / (kmax + cornering * rate_drop)
	var v_target: float = minf(cruise_speed, v_corner)
	if car.has_meta("park_s"):  # zona de la garita: frena como una persona para detenerse en la línea de parada
		var remaining: float = float(car.get_meta("park_s")) - s
		v_target = minf(v_target, sqrt(2.0 * 3.5 * maxf(remaining - 0.5, 0.0)))

	# Giro: mantener el rumbo de la calle (psi = psi_objetivo) y centrar el auto en el carril elegido
	var kappa_here: float = road.kappa_at(minf(s + 4.0 + v * 0.25, road.length))
	var target_psi := clampf((car.d - lane_d) * 0.15, -0.3, 0.3)
	var omega: float = kappa_here * v + 3.0 * (target_psi - car.psi)
	var max_rate: float = maxf(car.steer_rate(), 0.2)
	var steer := clampf(omega / max_rate, -1.0, 1.0)

	_set_axis("move_left", "move_right", steer)
	var throttle := 0.0
	if v_target < 0.3:
		throttle = -1.0 if v > 0.05 else 0.0  # a parar
	elif v < v_target - 0.5:
		throttle = 1.0
	elif v > v_target + 1.0:
		throttle = -clampf((v - v_target) / 8.0, 0.2, 1.0)
	else:
		throttle = 0.25
	_set_axis("move_forward", "move_back", throttle)


func release() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(action)


## Mantiene una acción por cada signo del valor (positivo -> `plus`, negativo -> `minus`).
func _set_axis(plus: String, minus: String, value: float) -> void:
	if value > 0.0:
		Input.action_press(plus, value)
		Input.action_release(minus)
	elif value < 0.0:
		Input.action_press(minus, -value)
		Input.action_release(plus)
	else:
		Input.action_release(plus)
		Input.action_release(minus)
