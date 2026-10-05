extends SceneTree
## Arma los modelos del juego a partir de los archivos pesados de Meshy/Mixamo (sin Blender, solo Godot):
##  * Personajes (assets/characters/<n>/): reduce la malla de base.fbx a <= CHAR_MAX_TRIS triángulos (simplificación de
##    meshoptimizer vía ImporterMesh.generate_lods), le pone la textura reducida (Tools/make_model_textures.py), junta
##    todas las animaciones de anims/*.fbx en una sola biblioteca (cada una con el nombre de su archivo en minúsculas:
##    "Talking On Phone.fbx" -> talking_on_phone, más alias: idle, walk, run, talk...) y guarda scenes/models/<n>.scn.
##  * Vehículos (assets/vehicles/<v>.glb): reduce la malla, la orienta con el frente hacia -Z, la escala a su largo real
##    y deja el origen al ras del suelo en el centro; guarda scenes/models/<v>.scn.
## Uso (después de Tools/make_model_textures.py y de importar):
##   Godot --headless --path . --script res://dev/build_models.gd -- --only=nash,taxi

const CHAR_SCRIPT := "res://scripts/character_model.gd"
const OUT_DIR := "res://scenes/models/"
## Techo de triángulos de un personaje (el presupuesto de la Vega 11 pide <= 50 000; ver CLAUDE.md §0.1).
const CHAR_MAX_TRIS := 35000

## Personajes: nombre del nodo raíz y animación de la que sale el "idle" parado si el personaje no trae uno.
const CHARACTERS := {
	"nash": {"title": "Nash", "idle_from": "talking"},
	"wilmer": {"title": "Wilmer", "idle_from": "telling_a_secret"},
	"lucia": {"title": "Lucia", "idle_from": "talking"},
	"valdivia": {"title": "Valdivia", "idle_from": "talking"},
	"lourdes": {"title": "Lourdes", "idle_from": "talking"},
}
## Alias canónicos -> nombre de la animación del archivo (el primero que exista). El controlador usa estos nombres.
const ALIASES := {
	"idle": ["breathing_idle", "idle"],
	"walk": ["walking"],
	"run": ["running"],
	"talk": ["talking", "telling_a_secret"],
	"laugh": ["laughing"],
	"argue": ["standing_arguing"],
	"phone": ["talking_on_phone"],
	"point": ["pointing"],
	"handshake": ["shaking_hands_2"],
	"drive": ["driving"],
	"sit": ["sitting_idle"],
}
## Vehículos: largo real (m), giro en Y para que el frente quede en -Z (según hacia dónde mira el .glb) y techo de triángulos.
const VEHICLES := {
	"taxi": {"title": "Taxi", "length": 4.4, "front_yaw": -90.0, "max_tris": 35000},
	"auto_negro": {"title": "AutoNegro", "length": 4.7, "front_yaw": -90.0, "max_tris": 45000},
	"bus": {"title": "Bus", "length": 10.4, "front_yaw": -90.0, "max_tris": 30000},
	"combi": {"title": "Combi", "length": 4.9, "front_yaw": -90.0, "max_tris": 35000},
	"auto_trafico": {"title": "AutoTrafico", "length": 4.6, "front_yaw": -90.0, "max_tris": 20000},
}

var _only: PackedStringArray = []


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.get_slice("=", 1).split(",", false)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for id: String in CHARACTERS:
		if _only.is_empty() or _only.has(id):
			_build_character(id, CHARACTERS[id])
	for id: String in VEHICLES:
		if _only.is_empty() or _only.has(id):
			_build_vehicle(id, VEHICLES[id])
	print("build_models: listo")
	quit()


# ----------------------------------------------------------------------
# Mallas
# ----------------------------------------------------------------------

## Reduce `source` (una superficie) al LOD más grande con <= max_tris triángulos y compacta los vértices que quedan.
func _simplify(source: ArrayMesh, max_tris: int) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var original := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	print("    original: %d triángulos, %d vértices" % [original.size() / 3, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()])
	var indices := original
	if original.size() / 3 > max_tris:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null)
		im.generate_lods(25.0, 60.0, [])
		var best := im.get_surface_lod_count(0) - 1
		for lod in im.get_surface_lod_count(0):
			if im.get_surface_lod_indices(0, lod).size() / 3 <= max_tris:
				best = lod
				break
		indices = im.get_surface_lod_indices(0, best)
	return _compact(arrays, indices)


## Una malla nueva con solo los vértices que usan `indices` (sin tangentes ni colores: no se usan).
func _compact(arrays: Array, indices: PackedInt32Array) -> ArrayMesh:
	var vertex_count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var remap := PackedInt32Array()
	remap.resize(vertex_count)
	remap.fill(-1)
	var kept := PackedInt32Array()
	var new_indices := PackedInt32Array()
	new_indices.resize(indices.size())
	for i in indices.size():
		var v := indices[i]
		if remap[v] < 0:
			remap[v] = kept.size()
			kept.append(v)
		new_indices[i] = remap[v]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var data = arrays[slot]
		if data == null or data.size() == 0:
			continue
		out[slot] = _gather(data, kept, vertex_count)
	out[Mesh.ARRAY_INDEX] = new_indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	print("    final: %d triángulos, %d vértices" % [new_indices.size() / 3, kept.size()])
	return mesh


func _gather(data: Variant, kept: PackedInt32Array, vertex_count: int) -> Variant:
	var stride: int = data.size() / vertex_count
	var result = data.duplicate()
	result.resize(kept.size() * stride)
	for n in kept.size():
		var base := kept[n] * stride
		for k in stride:
			result[n * stride + k] = data[base + k]
	return result


func _find_mesh(root: Node) -> MeshInstance3D:
	for n in _all(root):
		if n is MeshInstance3D:
			return n
	return null


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


func _save_mesh(mesh: ArrayMesh, path: String) -> ArrayMesh:
	var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("No se pudo guardar %s (%d)" % [path, err])
		quit(1)
	mesh.take_over_path(path)
	return mesh


func _own_all(node: Node, root: Node) -> void:
	for c in node.get_children():
		c.owner = root
		_own_all(c, root)


func _save_scene(root: Node, path: String) -> void:
	_own_all(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("No se pudo guardar %s (%d)" % [path, err])
		quit(1)
	print("  guardado ", path)
	root.free()


# ----------------------------------------------------------------------
# Personajes
# ----------------------------------------------------------------------

func _build_character(id: String, cfg: Dictionary) -> void:
	print("== personaje ", id)
	var folder := "res://assets/characters/%s/" % id
	var base: Node = (load(folder + "base.fbx") as PackedScene).instantiate()
	var body := _find_mesh(base)
	var skeleton := base.get_node("Skeleton3D") as Skeleton3D
	var mesh := _save_mesh(_simplify(body.mesh as ArrayMesh, CHAR_MAX_TRIS), folder + id + "_mesh.res")
	var mat := StandardMaterial3D.new()
	mat.resource_name = id
	mat.albedo_texture = load(folder + id + "_albedo.png")
	mat.roughness = 0.85
	body.mesh = mesh
	body.material_override = mat
	body.name = "Body"
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Mixamo mira a +Z; el juego mira a -Z: el esqueleto cuelga de un pivote girado 180° y el AnimationPlayer parte de él.
	var root := Node3D.new()
	root.name = cfg["title"]
	root.set_script(load(CHAR_SCRIPT))
	root.set("character_id", id)
	var old_player := base.get_node_or_null("AnimationPlayer")
	if old_player != null:
		base.remove_child(old_player)
		old_player.free()
	base.name = "Pivot"
	base.scene_file_path = ""
	base.rotation_degrees.y = 180.0
	root.add_child(base)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	root.add_child(player)
	player.root_node = NodePath("../Pivot")
	player.add_animation_library("", _animation_library(folder, cfg["idle_from"]))
	_save_scene(root, OUT_DIR + id + ".scn")


## Todas las animaciones de la carpeta anims/ con el nombre de su archivo, los alias y, si falta, un "idle" parado.
func _animation_library(folder: String, idle_from: String) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for file in DirAccess.get_files_at(folder + "anims"):
		if not file.ends_with(".fbx"):
			continue
		var scene: Node = (load(folder + "anims/" + file) as PackedScene).instantiate()
		var ap := scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap == null or ap.get_animation_list().is_empty():
			scene.free()
			continue
		var anim := ap.get_animation(ap.get_animation_list()[0]).duplicate() as Animation
		anim.loop_mode = Animation.LOOP_LINEAR
		var key := file.get_basename().to_lower().replace(" ", "_")
		library.add_animation(key, anim)
		print("    animación %s (%.1f s, %d pistas)" % [key, anim.length, anim.get_track_count()])
		scene.free()
	for alias: String in ALIASES:
		for candidate: String in ALIASES[alias]:
			if library.has_animation(candidate) and not library.has_animation(alias):
				library.add_animation(alias, library.get_animation(candidate))
	if not library.has_animation("idle") and library.has_animation(idle_from):
		library.add_animation("idle", _make_idle(library.get_animation(idle_from)))
		print("    idle generado desde ", idle_from)
	return library


## Un "idle" parado: la primera pose de `source` mantenida, con una respiración leve en el torso.
func _make_idle(source: Animation) -> Animation:
	var idle := Animation.new()
	idle.length = 4.0
	idle.loop_mode = Animation.LOOP_LINEAR
	for t in source.get_track_count():
		var type := source.track_get_type(t)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		var path := source.track_get_path(t)
		var bone := str(path).get_slice(":", 1)
		var first = source.track_get_key_value(t, 0)
		var track := idle.add_track(type)
		idle.track_set_path(track, path)
		idle.track_insert_key(track, 0.0, first)
		if type == Animation.TYPE_ROTATION_3D and bone in ["mixamorig_Spine1", "mixamorig_Spine2", "mixamorig_Head"]:
			var breath := Quaternion(Vector3.RIGHT, deg_to_rad(1.6 if bone != "mixamorig_Head" else -0.8))
			idle.track_insert_key(track, 2.0, (first as Quaternion) * breath)
		idle.track_insert_key(track, 4.0, first)
	return idle


# ----------------------------------------------------------------------
# Vehículos
# ----------------------------------------------------------------------

func _build_vehicle(id: String, cfg: Dictionary) -> void:
	print("== vehículo ", id)
	var source: Node = (load("res://assets/vehicles/%s.glb" % id) as PackedScene).instantiate()
	var body := _find_mesh(source)
	var mesh := _save_mesh(_simplify(body.mesh as ArrayMesh, cfg["max_tris"]), "res://assets/vehicles/%s_mesh.res" % id)
	var mat := StandardMaterial3D.new()
	mat.resource_name = id
	mat.albedo_texture = load("res://assets/vehicles/%s_albedo.jpg" % id)
	var orm := load("res://assets/vehicles/%s_orm.jpg" % id) as Texture2D
	if orm != null:
		mat.roughness_texture = orm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic_texture = orm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		mat.metallic = 1.0
		mat.roughness = 1.0
	source.free()
	# El frente hacia -Z, el largo real y el origen al ras del suelo, centrado
	var aabb := mesh.get_aabb()
	var rot := Basis(Vector3.UP, deg_to_rad(cfg["front_yaw"] as float))
	var s := (cfg["length"] as float) / maxf(aabb.size.x, aabb.size.z)
	var center := aabb.get_center()
	var offset := -(rot * Vector3(center.x, aabb.position.y, center.z)) * s
	var root := Node3D.new()
	root.name = cfg["title"]
	var model := Node3D.new()
	model.name = "Model"
	model.transform = Transform3D(rot.scaled(Vector3(s, s, s)), offset)
	root.add_child(model)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi)
	_save_scene(root, OUT_DIR + id + ".scn")
