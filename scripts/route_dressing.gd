extends Node3D
## Rellena en tiempo de ejecución los MultiMesh de la calle (rieles y rayas centrales) a lo largo del Path3D del taxi.
## Se hace aquí y no al construir la escena porque un MultiMesh guardado desde Godot en modo headless
## pierde sus instancias (el servidor de render "dummy" no las conserva).
## La calzada, el terreno y las casas los genera route_scenery.gd.
## Hijos esperados (MultiMeshInstance3D con la malla ya asignada): Rails, CenterDashes.

@export var path: Path3D
## Separación (m) entre tramos de riel: corta para que en las curvas cerradas no queden huecos.
@export var rail_step := 3.0
@export var dash_step := 9.0
## Semiancho de la calzada: a esa distancia del centro van los rieles.
@export var rail_offset := 4.2
const RouteBuilder := preload("res://scripts/route_builder.gd")


func _ready() -> void:
	if path == null:
		push_error("RouteDressing: falta el Path3D")
		return
	var curve := path.curve
	# Veredas de concreto a los dos lados, pegadas a la calzada (como en las fotos de la Av. El Minero): un tono distinto por tramo
	_apply($Rails.multimesh, sidewalk_transforms(curve, rail_step, rail_offset))
	var rails: MultiMesh = $Rails.multimesh
	for i in rails.instance_count:
		var tone := 0.62 + 0.1 * float((i / 2) % 3)
		rails.set_instance_color(i, Color(tone, tone, tone * 0.97))
	if has_node("CenterDashes"):
		_apply($CenterDashes.multimesh, dash_transforms(curve, dash_step))
	# Muros de cerco del lado del cerro (todo el tramo fuera de la zona urbana), alternando dos revoques
	if has_node("HillWallA"):
		var hill := -RouteBuilder.PIT_SIDE
		var walls_a := panel_transforms(curve, 4.0, hill * (rail_offset + 2.3), RouteBuilder.URBAN_END, curve.get_baked_length() - 90.0, 1.6)
		var set_a: Array[Transform3D] = []
		var set_b: Array[Transform3D] = []
		for i in walls_a.size():
			(set_a if i % 3 != 1 else set_b).append(walls_a[i])
		_apply($HillWallA.multimesh, set_a)
		_apply($HillWallB.multimesh, set_b)
	# Cerco de alambre (postes de madera y malla) del lado del tajo y de la avenida; postes del lado del cerro
	var fence_from := 40.0
	var fence_to := curve.get_baked_length() - 85.0
	var side := RouteBuilder.PIT_SIDE
	if has_node("FencePosts"):
		_apply($FencePosts.multimesh, post_transforms(curve, 4.0, side * (rail_offset + 0.5), fence_from, fence_to, 1.7))
	if has_node("FenceMesh"):
		_apply($FenceMesh.multimesh, panel_transforms(curve, 4.0, side * (rail_offset + 0.5), fence_from, fence_to, 1.7))
	if has_node("HillPosts"):
		_apply($HillPosts.multimesh, post_transforms(curve, 6.0, -side * (rail_offset + 2.2), 70.0, 232.0, 1.2))


func _apply(multimesh: MultiMesh, transforms: Array[Transform3D]) -> void:
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])


## Dos rieles por tramo (izquierdo y derecho), orientados según el spline.
static func rail_transforms(curve: Curve3D, step: float, offset: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in int(curve.get_baked_length() / step):
		var pose := _pose_at(curve, (i + 0.5) * step)
		out.append(Transform3D(pose.basis, pose.origin + pose.basis.x * offset + Vector3(0, 0.3, 0)))
		out.append(Transform3D(pose.basis, pose.origin - pose.basis.x * offset + Vector3(0, 0.3, 0)))
	return out


## Postes a un lado de la calle (offset > 0 a la derecha): entre `s0` y `s1`, cada `step` m, con la base `drop` m bajo la calle.
static func post_transforms(curve: Curve3D, step: float, offset: float, s0: float, s1: float, height: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var s := s0
	while s < s1:
		var pose := _pose_at(curve, s)
		out.append(Transform3D(pose.basis, pose.origin + pose.basis.x * offset + Vector3(0, height * 0.5 - 0.1, 0)))
		s += step
	return out


## Paños de malla entre los postes: el plano del paño va a lo largo de la calle (su normal apunta a la calle).
static func panel_transforms(curve: Curve3D, step: float, offset: float, s0: float, s1: float, height: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var s := s0 + step * 0.5
	while s < s1:
		var pose := _pose_at(curve, s)
		var basis := pose.basis * Basis(Vector3.UP, PI / 2.0)
		out.append(Transform3D(basis, pose.origin + pose.basis.x * offset + Vector3(0, height * 0.5 - 0.1, 0)))
		s += step
	return out


## Veredas: losas de `offset` + 0.85 m (ancho 1.7 m) a cada lado de la calle, a ras de la calzada (0.2 m de alto con el bordillo).
static func sidewalk_transforms(curve: Curve3D, step: float, offset: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in int(curve.get_baked_length() / step):
		var pose := _pose_at(curve, (i + 0.5) * step)
		out.append(Transform3D(pose.basis, pose.origin + pose.basis.x * (offset + 0.85) + Vector3(0, 0.1, 0)))
		out.append(Transform3D(pose.basis, pose.origin - pose.basis.x * (offset + 0.85) + Vector3(0, 0.1, 0)))
	return out


static func dash_transforms(curve: Curve3D, step: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in int(curve.get_baked_length() / step):
		var pose := _pose_at(curve, i * step + 1.0)
		out.append(Transform3D(pose.basis, pose.origin + Vector3(0, 0.03, 0)))
	return out


static func _pose_at(curve: Curve3D, offset: float) -> Transform3D:
	var length := curve.get_baked_length()
	var p0 := curve.sample_baked(minf(offset, length))
	var p1 := curve.sample_baked(minf(offset + 1.5, length))
	if offset + 1.5 > length:  # al final de la ruta se mira hacia atrás para no quedar con dirección cero
		p0 = curve.sample_baked(maxf(length - 1.5, 0.0))
		p1 = curve.sample_baked(length)
	var basis := Basis.looking_at((p1 - p0).normalized(), Vector3.UP)
	return Transform3D(basis, curve.sample_baked(minf(offset, length)))
