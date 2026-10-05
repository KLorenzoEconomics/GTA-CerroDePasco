extends SceneTree
## Informe de los modelos: triángulos, huesos, animaciones, materiales y caja. Uso:
## Godot --headless --path . --script res://dev/analyze_models.gd

func _init() -> void:
	var paths: Array[String] = []
	for c in ["lucia", "nash", "valdivia", "lourdes", "wilmer"]:
		paths.append("res://assets/characters/%s/base.fbx" % c)
		for f in DirAccess.get_files_at("res://assets/characters/%s/anims" % c):
			if f.ends_with(".fbx"):
				paths.append("res://assets/characters/%s/anims/%s" % [c, f])
	for v in ["taxi", "auto_negro", "bus", "combi", "auto_trafico"]:
		paths.append("res://assets/vehicles/%s.glb" % v)
	for p in paths:
		var ps := load(p) as PackedScene
		if ps == null:
			print("FALTA ", p); continue
		var n := ps.instantiate()
		var tris := 0
		var meshes := 0
		var mats := []
		var aabb := AABB()
		var first := true
		var skel: Skeleton3D = null
		var anims := []
		for x in _all(n):
			if x is MeshInstance3D and x.mesh:
				meshes += 1
				for s in x.mesh.get_surface_count():
					var arr = x.mesh.surface_get_arrays(s)
					var idx = arr[Mesh.ARRAY_INDEX]
					tris += (idx.size() if idx else arr[Mesh.ARRAY_VERTEX].size()) / 3
					var m = x.mesh.surface_get_material(s)
					mats.append(m.resource_name if m else "null")
				var b: AABB = x.mesh.get_aabb()
				aabb = b if first else aabb.merge(b); first = false
			if x is Skeleton3D: skel = x
			if x is AnimationPlayer:
				for a in x.get_animation_list(): anims.append("%s(%.1fs)" % [a, x.get_animation(a).length])
		print("%s | tris=%d meshes=%d aabb=%s bones=%d mats=%s anims=%s" % [p.get_file(), tris, meshes, aabb.size, skel.get_bone_count() if skel else 0, mats, anims])
		if skel and p.ends_with("base.fbx"):
			print("   bones: ", [skel.get_bone_name(0), skel.get_bone_name(1), skel.get_bone_name(skel.get_bone_count()-1)])
		n.free()
	quit()

func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children(): out.append_array(_all(c))
	return out
