extends Node3D
## Alumbrado del circuito de "VUELTA AL TAJO": postes de alumbrado de sodio a 7.3 m del eje, del lado del cerro (a la izquierda; el tajo queda a la derecha), como los de
## la ruta del taxi, cada `spacing` m, con su cabeza emisiva y un halo suave que atraviesa la niebla (como los faroles del pueblo). El halo es falso (un par de MultiMesh) y
## solo uno de cada dos postes alumbra de verdad (OmniLight3D sin sombra, `real_every`): el presupuesto de la Vega 11 no da para más. Se arma en `_ready`
## (un MultiMesh guardado desde Godot en modo headless pierde sus instancias).

const RaceTrack := preload("res://scripts/race/race_track.gd")
const RouteBuilder := preload("res://scripts/route_builder.gd")
const SODIUM := Color(1.0, 0.7, 0.34)

@export var spacing := 34.0
@export var real_every := 2
## Cuántos postes se armaron (la prueba los cuenta: un MultiMesh no se puede leer en headless).
var lamps_built := 0


func _ready() -> void:
	var track := RaceTrack.new()
	var pole_t: Array[Transform3D] = []
	var arm_t: Array[Transform3D] = []
	var head_t: Array[Transform3D] = []
	var halo_t: Array[Transform3D] = []
	var d := spacing * 0.5
	while d < track.loop_length:
		var p: Vector3 = track.position_at_loop(d)
		var yaw: float = track.yaw_at_loop(d)
		var right := RouteBuilder.right_of(yaw)
		var base := p - right * 7.3 + Vector3(0.0, -0.4, 0.0)
		var basis := Basis(Vector3.UP, yaw)
		pole_t.append(Transform3D(basis.scaled(Vector3(0.16, 7.4, 0.16)), base + Vector3(0.0, 3.7, 0.0)))
		arm_t.append(Transform3D(basis.scaled(Vector3(1.0, 0.1, 0.1)), base + Vector3(0.0, 7.35, 0.0) + right * 0.45))
		var head := base + Vector3(0.0, 7.3, 0.0) + right * 0.95
		if lamps_built % real_every == 0:
			var light := OmniLight3D.new()
			light.name = "Lamp%d" % lamps_built
			light.position = head - Vector3(0.0, 0.4, 0.0)
			light.light_color = Color(1.0, 0.62, 0.25)
			light.light_energy = 2.5
			light.omni_range = 28.0
			light.shadow_enabled = false
			add_child(light)
		lamps_built += 1
		head_t.append(Transform3D(basis.scaled(Vector3(0.5, 0.14, 1.1)), head))
		halo_t.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 8.0), head + Vector3(0.0, -0.2, 0.0)))
		d += spacing
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.13, 0.13, 0.15)
	dark.roughness = 0.8
	var lit := StandardMaterial3D.new()
	lit.albedo_color = SODIUM
	lit.emission_enabled = true
	lit.emission = SODIUM
	lit.emission_energy_multiplier = 4.0
	lit.disable_fog = true
	_multimesh("Poles", box, dark, pole_t)
	_multimesh("Arms", box, dark, arm_t)
	_multimesh("Heads", box, lit, head_t)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.albedo_color = Color(SODIUM.r, SODIUM.g, SODIUM.b, 0.3)
	halo.albedo_texture = _soft_dot()
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.billboard_keep_scale = true
	halo.disable_fog = true
	halo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_multimesh("Halos", quad, halo, halo_t)


func _multimesh(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	mm.custom_aabb = AABB(Vector3(-140, -12, -140), Vector3(280, 40, 280))
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static func _soft_dot() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex
