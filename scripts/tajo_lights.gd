extends Node3D
## El tajo a lo lejos (loma con terrazas): filas de luces de trabajo que se encienden en cascada, de abajo hacia arriba
## (`ignite()`), o se apagan (`reset()`). Se arma en `_ready` (los MultiMesh no se guardan desde headless: CLAUDE.md §0.2).
## Una fila = un MultiMeshInstance3D con puntos emisivos y otro con su resplandor; cada fila se enciende con su retraso.

@export var rows := 7
@export var lights_per_row := 26
@export var width := 170.0
## Cada terraza sube `rise` m y se aleja `depth` m de la anterior.
@export var rise := 6.0
@export var depth := 5.0
## Cuánto baja la loma por debajo de la primera terraza (hasta el suelo, si el nodo está elevado).
@export var base_height := 0.0
@export var light_color := Color(1.0, 0.82, 0.5)

var _rows: Array[Node3D] = []
var ignited := false


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4338
	var terrace := StandardMaterial3D.new()
	terrace.albedo_color = Color(0.05, 0.045, 0.05)
	terrace.roughness = 1.0
	var dot_mesh := BoxMesh.new()
	dot_mesh.size = Vector3(0.9, 0.9, 0.3)
	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.albedo_color = light_color
	var glow_mesh := QuadMesh.new()
	glow_mesh.size = Vector2(7.0, 7.0)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow_mat.albedo_texture = _radial()
	glow_mat.albedo_color = Color(light_color.r, light_color.g, light_color.b, 0.55)
	for r in rows:
		var row := Node3D.new()
		row.name = "Row%d" % r
		row.visible = false
		add_child(row)
		_rows.append(row)
		var y := rise * r
		var z := -depth * r
		var step_width := width * (1.0 - 0.05 * r)
		# la terraza: un escalón oscuro que cierra la loma
		var slab := MeshInstance3D.new()
		slab.name = "Slab"
		var box := BoxMesh.new()
		box.size = Vector3(step_width, rise + (base_height if r == 0 else 0.0), depth + 3.0)
		slab.mesh = box
		slab.material_override = terrace
		slab.position = Vector3(0.0, y + rise * 0.5 - 0.2 - (base_height * 0.5 if r == 0 else 0.0), z)
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		row.add_child(slab)
		for kind in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = dot_mesh if kind == 0 else glow_mesh
			mm.instance_count = lights_per_row
			for i in lights_per_row:
				var x := (float(i) + rng.randf_range(-0.3, 0.3)) / lights_per_row * step_width - step_width * 0.5
				mm.set_instance_transform(i, Transform3D(Basis(), Vector3(x, y + rise + rng.randf_range(0.2, 1.2), z + depth * 0.5 + 1.6)))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Dots" if kind == 0 else "Glows"
			mmi.multimesh = mm
			mmi.material_override = dot_mat if kind == 0 else glow_mat
			mmi.custom_aabb = AABB(Vector3(-width, -5, -40), Vector3(width * 2.0, 80, 80))
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			row.add_child(mmi)
	# la loma apagada (las terrazas oscuras) se ve siempre
	for row in _rows:
		row.visible = true
		for child in row.get_children():
			if child is MultiMeshInstance3D:
				child.visible = false


## Las luces se encienden fila por fila, de abajo hacia arriba, en `seconds` en total.
func ignite(seconds := 3.0) -> void:
	ignited = true
	Sfx.play("lights_on", -6.0)
	var gap := seconds / maxf(float(_rows.size()), 1.0)
	for row in _rows:
		for child in row.get_children():
			if child is MultiMeshInstance3D:
				child.visible = true
		await get_tree().create_timer(gap).timeout
		if not is_inside_tree():
			return


func lit_rows() -> int:
	var count := 0
	for row in _rows:
		for child in row.get_children():
			if child is MultiMeshInstance3D and child.visible:
				count += 1
				break
	return count


func reset() -> void:
	ignited = false
	for row in _rows:
		for child in row.get_children():
			if child is MultiMeshInstance3D:
				child.visible = false


func _radial() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex
