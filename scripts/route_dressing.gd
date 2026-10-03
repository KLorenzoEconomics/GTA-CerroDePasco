extends Node3D
## Rellena en tiempo de ejecución los MultiMesh de la carretera (calzada, rieles y rayas centrales)
## a lo largo del Path3D del taxi.
## Se hace aquí y no al construir la escena porque un MultiMesh guardado desde Godot en modo headless
## pierde sus instancias (el servidor de render "dummy" no las conserva).
## Hijos esperados (MultiMeshInstance3D con la malla ya asignada): Road, Rails, CenterDashes.

@export var path: Path3D
@export var road_step := 6.0
@export var dash_step := 9.0
## Semiancho de la calzada: a esa distancia del centro van los rieles.
@export var rail_offset := 4.2


func _ready() -> void:
	if path == null:
		push_error("RouteDressing: falta el Path3D")
		return
	var curve := path.curve
	_apply($Road.multimesh, road_transforms(curve, road_step))
	_apply($Rails.multimesh, rail_transforms(curve, road_step, rail_offset))
	_apply($CenterDashes.multimesh, dash_transforms(curve, dash_step))


func _apply(multimesh: MultiMesh, transforms: Array[Transform3D]) -> void:
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])


## Una losa cada `step` metros, orientada según el spline.
static func road_transforms(curve: Curve3D, step: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in int(curve.get_baked_length() / step):
		var pose := _pose_at(curve, i * step)
		out.append(Transform3D(pose.basis, pose.origin - Vector3(0, 0.15, 0)))
	return out


## Dos rieles por tramo (izquierdo y derecho).
static func rail_transforms(curve: Curve3D, step: float, offset: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in int(curve.get_baked_length() / step):
		var pose := _pose_at(curve, i * step)
		out.append(Transform3D(pose.basis, pose.origin + pose.basis.x * offset + Vector3(0, 0.45, 0)))
		out.append(Transform3D(pose.basis, pose.origin - pose.basis.x * offset + Vector3(0, 0.45, 0)))
	return out


static func dash_transforms(curve: Curve3D, step: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in int(curve.get_baked_length() / step):
		var pose := _pose_at(curve, i * step)
		out.append(Transform3D(pose.basis, pose.origin + Vector3(0, 0.03, 0)))
	return out


static func _pose_at(curve: Curve3D, offset: float) -> Transform3D:
	var p0 := curve.sample_baked(offset)
	var p1 := curve.sample_baked(offset + 3.0)
	return Transform3D(Basis.looking_at((p1 - p0).normalized(), Vector3.UP), p0)
