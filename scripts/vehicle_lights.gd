class_name VehicleLights
extends Node3D
## Faros y luces traseras de los vehículos (los modelos de Meshy no emiten luz y la textura sola se apaga en la noche y la lluvia).
## `VehicleLights.dress_all(level)` los pone a todos los modelos de `scenes/models/` que haya en la escena (lo llama level.gd) y
## `VehicleLights.dress(model)` a uno suelto (el taxi del jugador cuando cambia de vehículo con un código).
##
## Cada vehículo recibe, colgando del modelo (que mira a -Z):
##  * dos lentes emisivos al frente y dos rojos atrás, con un halo aditivo que mira siempre a la cámara (el "resplandor" en la lluvia);
##  * un `SpotLight3D` de haz (sin sombras) y una luz roja chiquita atrás que tiñe el pavimento mojado; ambas se apagan con la
##    distancia a la cámara (`distance_fade`) para no pagar luces de autos lejanos en la GPU integrada;
##  * luces de freno: más fuertes cuando el tráfico frena (`TrafficCar.braking_for_obstacle`) o el jugador desacelera (`ArcadeCar`).
## Los vehículos estacionados (cuerpos estáticos) no llevan luces: se quedan con lo que trae su textura. Si el padre ya tiene su
## propio nodo "Headlights" (el taxi del jugador y el auto negro) no se duplica el haz.
## Cada lente se pega a la carrocería de verdad: un rayo contra la malla del cuerpo (`Body`) da el punto de la superficie y su normal,
## y el lente (un disco aplastado) queda echado sobre ella, así no flota ni se hunde aunque la punta del auto sea redondeada.

enum Mode { AUTO, ON }

## Por modelo: medio largo, posición de los faros (x a cada lado, y) y de las luces traseras, y cuánto se meten los faros
## desde la punta de la malla (el capó baja en pendiente: sin esto los lentes quedan flotando delante del auto). Opcionales: el tamaño
## (ancho, alto en m) del lente delantero y trasero ("head_lens", "tail_lens"), medidos sobre los faros pintados en la textura;
## "head_tilt" (grados, el lado de afuera más alto) inclina el lente como la carcasa del faro y "head_led" lo hace un LED blanco frío,
## menos encandilador y con un halo más chico (la Hilux: el óvalo amarillo de antes se veía como una mancha pegada a la esquina).
## "tail_painted" (z desde donde empieza la cola, franja de alto y): en vez de lentes postizos brillan las luces traseras pintadas en
## la textura (scripts/painted_lamp.gdshader). La Hilux (auto_trafico) tiene los faros finos arriba, junto a la parrilla (abajo van los
## neblineros), y las luces traseras grandes en las esquinas de la tolva, envolviendo la curva: un lente no calzaba nunca ahí.
const SPECS := {
	"bus": {"half_len": 5.2, "head": Vector2(0.98, 0.9), "tail": Vector2(1.08, 1.0), "size": 1.25, "inset": 0.06},
	"taxi": {"half_len": 2.2, "head": Vector2(0.7, 0.66), "tail": Vector2(0.66, 0.78), "size": 1.0, "inset": 0.14},
	"combi": {"half_len": 2.45, "head": Vector2(0.76, 0.76), "tail": Vector2(0.74, 0.9), "size": 1.05, "inset": 0.12},
	"auto_trafico": {"half_len": 2.3, "head": Vector2(0.6, 0.93), "tail": Vector2(0.72, 0.88), "size": 1.0, "inset": 0.15,
			"head_lens": Vector2(0.22, 0.04), "head_tilt": 14.0, "head_led": true, "tail_painted": [1.8, Vector2(0.55, 1.2)]},
	"auto_negro": {"half_len": 2.35, "head": Vector2(0.72, 0.68), "tail": Vector2(0.72, 0.78), "size": 1.0, "inset": 0.16},
}
const HEAD_COLOR := Color(1.0, 0.93, 0.75)
const TAIL_COLOR := Color(1.0, 0.07, 0.03)
const HEAD_EMISSION := 7.0
const TAIL_EMISSION := 2.6
const TAIL_BRAKE_EMISSION := 9.0
## Energía de la luz roja que cae sobre el pavimento mojado (en reposo y frenando).
const TAIL_GLOW := 0.4
const TAIL_GLOW_BRAKE := 1.05
## Metros a los que las luces de verdad (haz y luz trasera) se apagan; la emisión y el halo se ven siempre.
const BEAM_FADE_BEGIN := 38.0
const BEAM_FADE_LENGTH := 14.0
const TAIL_FADE_BEGIN := 22.0
const TAIL_FADE_LENGTH := 8.0
const PaintedLampShader := preload("res://scripts/painted_lamp.gdshader")

static var _lens_mesh: SphereMesh
static var _halo_mesh: QuadMesh
static var _head_lens_material: StandardMaterial3D
static var _head_halo_material: StandardMaterial3D
static var _triangles := {}
static var _halo_texture: GradientTexture2D
## Vehículos con luces en el árbol: al salir el último se sueltan los recursos compartidos (si no, Godot avisa al cerrar que
## quedaron recursos en uso).
static var _alive := 0

var _tail_material: StandardMaterial3D
var _tail_halo_material: StandardMaterial3D
var _tail_lights: Array[OmniLight3D] = []
var _painted: ShaderMaterial
var _source: Node
var _brake := 0.0


## Viste todos los vehículos que cuelguen de `root` (los que ya tienen luces se saltan).
static func dress_all(root: Node) -> void:
	for node in root.find_children("*", "Node3D", true, false):
		var path := (node as Node3D).scene_file_path
		if path.begins_with("res://scenes/models/") and SPECS.has(path.get_file().get_basename()):
			dress(node as Node3D)
			if path.get_file().get_basename() == "taxi":
				tint_glass(node as Node3D)


## Los taxis del montón (tráfico, estacionados, la fila del terminal) llevan lunas polarizadas: con el vidrio claro se veía el asiento
## vacío y no parecía que adentro hubiera un chofer tocando el claxon. El de Don Wilmer (TaxiBody en el terminal, TaxiModel en el
## viaje) y el del truco (se ponen después) siguen claros: ahí sí va gente que se ve.
const CLEAR_GLASS := ["TaxiModel", "TaxiBody", "CheatModel", "CheatCar"]
static var _tinted_glass: StandardMaterial3D


static func tint_glass(model: Node3D) -> void:
	if CLEAR_GLASS.has(model.name) or (model.get_parent() != null and CLEAR_GLASS.has(model.get_parent().name)):
		return
	var glass := model.get_node_or_null("Glass") as MeshInstance3D
	if glass == null:
		return
	if _tinted_glass == null:
		_tinted_glass = StandardMaterial3D.new()
		_tinted_glass.resource_name = "vidrio_polarizado"
		_tinted_glass.albedo_color = Color(0.025, 0.03, 0.035, 0.96)  # casi negro: brillan los reflejos, no el interior
		_tinted_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tinted_glass.roughness = 0.08
		_tinted_glass.metallic_specular = 1.0
		_tinted_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.material_override = _tinted_glass


## Le pone luces a un modelo de vehículo (mira a -Z). Devuelve el nodo de luces, o null si no es un vehículo conocido.
static func dress(model: Node3D, mode := Mode.AUTO) -> VehicleLights:
	var id := model.scene_file_path.get_file().get_basename()
	if not SPECS.has(id) or model.get_node_or_null("VehicleLights") != null:
		return null
	_soften_paint(model)  # (también los estacionados)
	var spec: Dictionary = SPECS[id]
	var lit := mode == Mode.ON
	if mode == Mode.AUTO:
		lit = not (model.get_parent() is StaticBody3D)
	if not lit:
		return null  # estacionado: sin luces
	var lights := VehicleLights.new()
	lights.name = "VehicleLights"
	model.add_child(lights)
	var own_beam := model.get_parent().get_node_or_null("Headlights") as SpotLight3D if model.get_parent() != null else null
	if own_beam != null:
		_soften_headlights(own_beam)
	lights._build(spec, own_beam == null)
	return lights


## La pintura de los modelos de Meshy es muy brillosa (rugosidad ~0.3 y reflejo del 4 %): con los faros y la luz trasera de otro auto a pocos metros
## quedaba plana y blanquecina (reflejos blancos en el techo y el parachoques). Con menos reflejo conserva su color y se ve el volumen de la carrocería.
const PAINT_SPECULAR := 0.3


static func _soften_paint(model: Node3D) -> void:
	for mi in model.find_children("Body", "MeshInstance3D", true, false):
		var mat := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if mat != null and mat.metallic_specular > PAINT_SPECULAR:
			mat.metallic_specular = PAINT_SPECULAR


## Los faros del auto del jugador: de cerca (siguiendo a otro auto) pasaban de 2 de energía sobre una pintura clara y la dejaban lavada; con una caída
## más pronta y menos reflejo siguen alumbrando la calle de adelante y los autos conservan su color.
static func _soften_headlights(beam: SpotLight3D) -> void:
	beam.light_energy = minf(beam.light_energy, 2.4)
	beam.spot_attenuation = maxf(beam.spot_attenuation, 1.5)
	beam.light_specular = minf(beam.light_specular, 0.5)


static func _shared() -> void:
	if _lens_mesh != null:
		return
	_lens_mesh = SphereMesh.new()
	_lens_mesh.radius = 1.0
	_lens_mesh.height = 2.0
	_lens_mesh.radial_segments = 12
	_lens_mesh.rings = 6
	_halo_texture = GradientTexture2D.new()
	_halo_texture.fill = GradientTexture2D.FILL_RADIAL
	_halo_texture.fill_from = Vector2(0.5, 0.5)
	_halo_texture.fill_to = Vector2(1.0, 0.5)
	_halo_texture.width = 64
	_halo_texture.height = 64
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	_halo_texture.gradient = gradient
	_halo_mesh = QuadMesh.new()
	_halo_mesh.size = Vector2.ONE
	_head_lens_material = _lens_material(HEAD_COLOR, HEAD_EMISSION)
	_head_halo_material = _halo_material(HEAD_COLOR, 0.45)


static func _lens_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.roughness = 0.2
	return material


## Faro LED (la Hilux): blanco frío, brillante pero sin quemarse en una mancha, con un halo tenue.
static var _led_lens: StandardMaterial3D
static var _led_halo: StandardMaterial3D
const LED_COLOR := Color(0.9, 0.95, 1.0)


static func _led_lens_material() -> StandardMaterial3D:
	if _led_lens == null:
		_led_lens = _lens_material(LED_COLOR, 4.2)
	return _led_lens


static func _led_halo_material() -> StandardMaterial3D:
	if _led_halo == null:
		_led_halo = _halo_material(LED_COLOR, 0.32)
	return _led_halo


## Halo: un quad con degradado radial, aditivo, sin luz, que mira siempre a la cámara y se desvanece de muy cerca (si no, un
## faro pegado a la cámara taparía la pantalla).
static func _halo_material(color: Color, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true  # sin esto el billboard ignora la escala del nodo y todos los halos miden 1 m
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = _halo_texture
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.disable_receive_shadows = true
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 0.6
	material.distance_fade_max_distance = 2.5
	return material


func _build(spec: Dictionary, with_beam: bool) -> void:
	_shared()
	var half_len: float = spec["half_len"]
	var head: Vector2 = spec["head"]
	var tail: Vector2 = spec["tail"]
	var size: float = spec["size"]
	var inset: float = spec["inset"]
	_tail_material = _lens_material(TAIL_COLOR, TAIL_EMISSION)
	_tail_halo_material = _halo_material(TAIL_COLOR, 0.5)
	var beam_z := -half_len + inset
	var painted := spec.has("tail_painted") and _paint_tail(spec["tail_painted"])
	for side in [-1.0, 1.0]:
		var front := _snap(Vector3(side * head.x, head.y, -half_len + inset), Vector3.BACK)
		var head_lens: Vector2 = spec.get("head_lens", Vector2(0.15, 0.1))
		var tail_lens: Vector2 = spec.get("tail_lens", Vector2(0.14, 0.07))
		var led: bool = spec.get("head_led", false)
		var tilt: float = deg_to_rad(float(spec.get("head_tilt", 0.0))) * -side  # el extremo de afuera sube
		var lens_place := front * Transform3D(Basis(Vector3.BACK, tilt), Vector3.ZERO)
		_lens(lens_place, Vector3(head_lens.x, head_lens.y, 0.02 if led else 0.05) * size, _led_lens_material() if led else _head_lens_material)
		_halo(front.origin + front.basis.z * 0.08, (0.3 if led else 0.46) * size, _led_halo_material() if led else _head_halo_material)
		beam_z = minf(beam_z, front.origin.z)
		var rear := _snap(Vector3(side * tail.x, tail.y, half_len - 0.03), Vector3.FORWARD)
		if painted:  # la luz pintada ya brilla: solo un resplandor chico, pegado a ella
			_halo(rear.origin + rear.basis.z * 0.05, 0.22 * size, _tail_halo_material)
			continue
		_lens(rear, Vector3(tail_lens.x, tail_lens.y, 0.05) * size, _tail_material)
		_halo(rear.origin + rear.basis.z * 0.1, 0.3 * size, _tail_halo_material)
	if with_beam:
		var beam := SpotLight3D.new()
		beam.name = "Beam"
		beam.position = Vector3(0.0, head.y + 0.05, beam_z - 0.1)
		beam.light_color = HEAD_COLOR
		beam.light_energy = 3.2 if size > 1.1 else 2.6
		beam.spot_range = 30.0
		beam.spot_angle = 30.0
		beam.spot_attenuation = 1.1
		beam.spot_angle_attenuation = 1.4
		beam.shadow_enabled = false
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = BEAM_FADE_BEGIN
		beam.distance_fade_length = BEAM_FADE_LENGTH
		add_child(beam)
	var glow := OmniLight3D.new()  # la luz roja trasera que tiñe el pavimento mojado
	glow.name = "TailGlow"
	glow.position = Vector3(0.0, tail.y, half_len + 1.0)  # un poco más atrás: tiñe el pavimento sin bañar la cola del propio auto
	glow.light_color = TAIL_COLOR
	glow.light_energy = TAIL_GLOW
	glow.omni_range = 3.4
	glow.light_specular = 0.3
	glow.shadow_enabled = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = TAIL_FADE_BEGIN
	glow.distance_fade_length = TAIL_FADE_LENGTH
	add_child(glow)
	_tail_lights.append(glow)
	var node: Node = get_parent()
	while node != null and _source == null:  # quién dice si el vehículo frena
		if "braking_for_obstacle" in node or "accel_long" in node:
			_source = node
		node = node.get_parent()
	set_process(_source != null)


## Enciende las luces traseras pintadas en la textura: una copia de la malla del cuerpo con scripts/painted_lamp.gdshader encima.
## `setup` = [z desde donde empieza la cola, Vector2(y mín, y máx)]. false si el modelo no tiene un cuerpo con textura.
func _paint_tail(setup: Array) -> bool:
	var body := _body()
	var material := body.get_active_material(0) as BaseMaterial3D if body != null and body.mesh != null else null
	if material == null or material.albedo_texture == null:
		return false
	_painted = ShaderMaterial.new()
	_painted.shader = PaintedLampShader
	_painted.set_shader_parameter("albedo_tex", material.albedo_texture)
	_painted.set_shader_parameter("to_model", Projection(_body_to_model(body)))
	_painted.set_shader_parameter("lamp_color", TAIL_COLOR)
	_painted.set_shader_parameter("energy", TAIL_EMISSION)
	_painted.set_shader_parameter("rear_z", float(setup[0]))
	_painted.set_shader_parameter("height", setup[1])
	var overlay := MeshInstance3D.new()
	overlay.name = "PaintedTail"
	overlay.mesh = body.mesh
	overlay.material_override = _painted
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(overlay)
	return true


func _body() -> MeshInstance3D:
	return get_parent().find_child("Body", true, false) as MeshInstance3D


## Del espacio de la malla `Body` al del modelo (el Body viene girado y escalado dentro del .scn).
func _body_to_model(body: Node3D) -> Transform3D:
	var model := get_parent()
	var to_model := Transform3D.IDENTITY
	var node: Node = body
	while node != model and node != null:
		to_model = (node as Node3D).transform * to_model
		node = node.get_parent()
	return to_model


## Punto de la carrocería donde cae el lente: el rayo sale de `guess` hacia el auto (`toward` = +Z desde delante, -Z desde atrás), pega
## en la superficie y devuelve un Transform3D con el origen ahí y el eje Z sobre la normal. Si el rayo no pega (malla sin `Body`), se usa
## la posición aproximada de `SPECS`.
func _snap(guess: Vector3, toward: Vector3) -> Transform3D:
	var body := _body()
	if body != null and body.mesh != null:
		var to_model := _body_to_model(body)
		var tris: TriangleMesh = _triangles.get(body.mesh)
		if tris == null:
			tris = body.mesh.generate_triangle_mesh()
			_triangles[body.mesh] = tris
		var inverse := to_model.affine_inverse()
		# a la altura pedida, o un poco más abajo/arriba si por ahí el rayo no da en la punta del auto (la Hilux: por encima del borde
		# de la tolva el rayo seguía de largo hasta la cabina). Solo vale un golpe cerca de la punta, no muy adentro del auto.
		for dy in [0.0, -0.08, -0.16, -0.24, 0.08]:
			var from := Vector3(guess.x, guess.y + dy, (-1.0 if toward.z > 0.0 else 1.0) * 6.0)  # desde bien afuera del auto
			var hit := tris.intersect_ray(inverse * from, (inverse.basis * toward).normalized())
			if hit.is_empty():
				continue
			var position := to_model * (hit["position"] as Vector3)
			if absf(position.z - guess.z) > 0.6:
				continue
			var normal := (to_model.basis * (hit["normal"] as Vector3)).normalized()
			if normal.dot(-toward) < 0.0:
				normal = -normal
			return Transform3D(Basis.looking_at(-normal, Vector3.UP if absf(normal.y) < 0.95 else Vector3.BACK), position + normal * 0.012)
	return Transform3D(Basis.looking_at(toward, Vector3.UP), guess)  # sin golpe: mirando hacia afuera del auto (+Z del lente = -toward)


func _lens(placement: Transform3D, scale_xyz: Vector3, material: StandardMaterial3D) -> void:
	var lens := MeshInstance3D.new()
	lens.mesh = _lens_mesh
	lens.material_override = material
	lens.transform = placement * Transform3D(Basis.from_scale(scale_xyz), Vector3.ZERO)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lens)


func _halo(pos: Vector3, diameter: float, material: StandardMaterial3D) -> void:
	var halo := MeshInstance3D.new()
	halo.mesh = _halo_mesh
	halo.material_override = material
	halo.position = pos
	halo.scale = Vector3(diameter, diameter, 1.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)


func _is_braking() -> bool:
	if "braking_for_obstacle" in _source:  # tráfico NPC
		return bool(_source.get("braking_for_obstacle"))
	var accel: float = _source.get("accel_long")  # auto del jugador: frena si desacelera yendo hacia delante
	var speed: float = _source.get("speed")
	return (accel < -3.0 and speed > 1.0) or (bool(_source.get("handbrake")) and absf(speed) > 1.0)


func _enter_tree() -> void:
	_alive += 1


func _exit_tree() -> void:
	_alive -= 1
	if _alive <= 0:
		_alive = 0
		_lens_mesh = null
		_halo_mesh = null
		_head_lens_material = null
		_head_halo_material = null
		_led_lens = null
		_led_halo = null
		_tinted_glass = null
		_halo_texture = null
		_triangles.clear()


func _process(delta: float) -> void:
	if _source == null or not is_instance_valid(_source):
		set_process(false)
		return
	_brake = move_toward(_brake, 1.0 if _is_braking() else 0.0, delta * 8.0)
	_tail_material.emission_energy_multiplier = lerpf(TAIL_EMISSION, TAIL_BRAKE_EMISSION, _brake)
	if _painted != null:
		_painted.set_shader_parameter("energy", lerpf(TAIL_EMISSION, TAIL_BRAKE_EMISSION, _brake))
	_tail_halo_material.albedo_color.a = lerpf(0.5, 0.9, _brake)
	for glow in _tail_lights:
		glow.light_energy = lerpf(TAIL_GLOW, TAIL_GLOW_BRAKE, _brake)
