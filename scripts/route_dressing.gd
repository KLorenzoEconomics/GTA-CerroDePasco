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


func _ready() -> void:
	if path == null:
		push_error("RouteDressing: falta el Path3D")
		return
	var curve := path.curve
	_apply($Rails.multimesh, rail_transforms(curve, rail_step, rail_offset))
	_apply($CenterDashes.multimesh, dash_transforms(curve, dash_step))


func _apply(multimesh: MultiMesh, transforms: Array[Transform3D]) -> void:
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])


## Dos rieles por tramo (izquierdo y derecho), orientados según el spline.
static func rail_transforms(curve: Curve3D, step: float, offset: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in int(curve.get_baked_length() / step):
		var pose := _pose_at(curve, (i + 0.5) * step)
		out.append(Transform3D(pose.basis, pose.origin + pose.basis.x * offset + Vector3(0, 0.45, 0)))
		out.append(Transform3D(pose.basis, pose.origin - pose.basis.x * offset + Vector3(0, 0.45, 0)))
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
