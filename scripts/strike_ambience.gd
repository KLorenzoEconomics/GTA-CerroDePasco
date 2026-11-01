extends Node3D
## Ambiente del paro en el epílogo "Ciudad apagada": la lluvia que dice el locutor y la luz de sodio de las calles sobre la plaza, para que la noche fría
## tenga calor detrás de los mineros (lo crea dawn.gd solo en END_APAGADA). Presupuesto de la Vega 11: luces sin sombra y sin fuente a la vista.

## Dónde cae cada luz de calle (x, z en la plaza): junto a Lucía, detrás del semicírculo de mineros y a los lados, en el fondo del plano.
const STREET_LIGHTS := [Vector2(-7.0, 26.5), Vector2(-15.0, 9.0), Vector2(-6.5, 2.5), Vector2(3.5, 5.5), Vector2(13.0, 1.0), Vector2(19.0, 12.0), Vector2(-23.0, 19.0)]
const LIGHT_HEIGHT := 6.5
const SODIUM := Color(1.0, 0.62, 0.3)
const LIGHT_ENERGY := 3.0
const LIGHT_RANGE := 17.0
const RAIN_CUT_DISTANCE := 15.0

var _rain_node: GPUParticles3D


func _ready() -> void:
	for spot: Vector2 in STREET_LIGHTS:
		var light := OmniLight3D.new()
		light.position = Vector3(spot.x, LIGHT_HEIGHT, spot.y)
		light.light_color = SODIUM
		light.light_energy = LIGHT_ENERGY
		light.omni_range = LIGHT_RANGE
		light.omni_attenuation = 1.2
		add_child(light)
	_rain()


## La lluvia cae donde mira la cámara: los planos del final van de la plaza al borde del tajo.
func follow(eye: Vector3) -> void:
	if _rain_node == null:
		return
	var target := eye + Vector3(0.0, 12.0, 0.0)
	var jumped := _rain_node.global_position.distance_to(target) > RAIN_CUT_DISTANCE
	_rain_node.global_position = target
	if jumped:
		_rain_node.restart()  # corte de plano: que ya esté lloviendo, sin esperar a que bajen las gotas


## La lluvia que dice el locutor (cinematic_grade.gd le pone el material de las hebras: grupo "rain").
func _rain() -> void:
	var rain := GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 900
	rain.lifetime = 1.0
	rain.preprocess = 1.0
	rain.local_coords = false
	rain.position = Vector3(2.0, 12.0, 24.0)
	rain.visibility_aabb = AABB(Vector3(-22, -30, -22), Vector3(44, 34, 44))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(18, 0.5, 18)
	process.direction = Vector3(0, -1, 0)
	process.spread = 2.0
	process.initial_velocity_min = 16.0
	process.initial_velocity_max = 20.0
	process.gravity = Vector3(0, -6, 0)
	rain.process_material = process
	var streak := BoxMesh.new()
	streak.size = Vector3(0.015, 0.5, 0.015)
	rain.draw_pass_1 = streak
	rain.add_to_group("rain", true)
	add_child(rain)
	_rain_node = rain
