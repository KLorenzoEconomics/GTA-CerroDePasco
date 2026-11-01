extends SceneTree
## Marca en magenta, sobre la textura de Lucía, los triángulos del cuello que cumplen y0 <= y < y1 y radio (del eje x,z del cuello) < r.
## Godot --headless --path . --script res://dev/_lucia_neck_probe.gd -- <png de salida> y0 y1 r [mask]
## (el modelo está en unidades de 1 cm: 1.40 m = 0.0140)
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var y0 := float(args[1]); var y1 := float(args[2]); var rmax := float(args[3])
	var mesh := load("res://assets/characters/lucia_hd/lucia_hd_mesh.res") as ArrayMesh
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/characters/lucia_hd/lucia_hd_albedo.png"))
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width(); var h := img.get_height()
	var a := mesh.surface_get_arrays(0)
	var verts := a[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var uvs := a[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var idx := a[Mesh.ARRAY_INDEX] as PackedInt32Array
	var mask_only := args.size() > 4 and args[4] == "mask"  # en vez de pintar magenta, una máscara blanca sobre negro (para Tools/fix_lucia_neck.py)
	if mask_only:
		img.fill(Color(0, 0, 0))
	var count := 0
	var ymin := 9.0; var ymax := -9.0
	for t in range(0, idx.size(), 3):
		var c := (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
		if c.y < y0 or c.y >= y1 or Vector2(c.x, c.z).length() > rmax:
			continue
		count += 1
		var p: Array[Vector2] = []
		for k in 3: p.append(Vector2(uvs[idx[t + k]].x * w, uvs[idx[t + k]].y * h))
		var lo := Vector2i(floori(minf(p[0].x, minf(p[1].x, p[2].x))), floori(minf(p[0].y, minf(p[1].y, p[2].y))))
		var hi := Vector2i(ceili(maxf(p[0].x, maxf(p[1].x, p[2].x))), ceili(maxf(p[0].y, maxf(p[1].y, p[2].y))))
		for y in range(maxi(lo.y, 0), mini(hi.y + 1, h)):
			for x in range(maxi(lo.x, 0), mini(hi.x + 1, w)):
				if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), p[0], p[1], p[2]):
					img.set_pixel(x, y, Color(1, 1, 1) if mask_only else Color(1, 0, 1))
	var allmin := 9.0; var allmax := -9.0
	for v in verts:
		allmin = minf(allmin, v.y); allmax = maxf(allmax, v.y)
	print("triángulos marcados ", count, " · alto del modelo ", allmin, " a ", allmax)
	img.save_png(args[0])
	quit()
