extends SceneTree
## Arma los modelos del juego a partir de los archivos pesados de Meshy/Mixamo (sin Blender, solo Godot):
##  * Personajes (assets/characters/<n>/): reduce la malla de base.fbx a <= CHAR_MAX_TRIS triángulos (simplificación de
##    meshoptimizer vía ImporterMesh.generate_lods), le pone la textura reducida (Tools/make_model_textures.py), junta
##    todas las animaciones de anims/*.fbx en una sola biblioteca (cada una con el nombre de su archivo en minúsculas:
##    "Talking On Phone.fbx" -> talking_on_phone, más alias: idle, walk, run, talk...) y guarda scenes/models/<n>.scn.
##  * Vehículos (assets/vehicles/<v>.glb): reduce la malla, la orienta con el frente hacia -Z, la escala a su largo real
##    y deja el origen al ras del suelo en el centro; guarda scenes/models/<v>.scn.
##  * Mineros y vigilante (assets/characters/npc/mineros/, un OBJ de Meshy SIN esqueleto): malla reducida a <= NPC_MAX_TRIS,
##    textura a 512 px, con los brazos bajados / un puño en alto / los dos brazos en alto (se deforman los vértices del
##    brazo alrededor del hombro) y, en otra superficie, el casco y el chaleco naranja (o la gorra y el chaleco del
##    vigilante) generados aquí. Guarda minero_<pose>_mesh.res y vigilante_mesh.res: ProtestCrowd los reparte en MultiMesh.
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
## Huesos de cuya animación se prescinde por personaje: el modelo conserva ahí la pose del esqueleto (la cara de Lourdes
## se deformaba al animarla). Se quitan todas las pistas (rotación, posición y escala) de esos huesos.
const LOCKED_BONES := {
	"lourdes": ["mixamorig_Neck", "mixamorig_Head", "mixamorig_HeadTop_End", "mixamorig_LeftEye", "mixamorig_RightEye"],
	# los cobradores también deformaban la cara al gritar
	"cobrador_1": ["mixamorig_Neck", "mixamorig_Head", "mixamorig_HeadTop_End", "mixamorig_LeftEye", "mixamorig_RightEye"],
	"cobrador_2": ["mixamorig_Neck", "mixamorig_Head", "mixamorig_HeadTop_End", "mixamorig_LeftEye", "mixamorig_RightEye"],
	"cobrador_3": ["mixamorig_Neck", "mixamorig_Head", "mixamorig_HeadTop_End", "mixamorig_LeftEye", "mixamorig_RightEye"],
}
## Animaciones de otro personaje que se suman a las suyas (mismo esqueleto de Mixamo): { personaje: { nombre: ruta } }.
## Lourdes no tiene "sentada": se toma la de Nash (la sala la sienta junto a la mesa).
const BORROWED_ANIMS := {
	"lourdes": {"sitting_idle": "res://assets/characters/nash/anims/Sitting Idle.fbx"},
}

## NPC con esqueleto (assets/characters/npc/<carpeta>/: un OBJ de Meshy y anims/*.fbx de Mixamo). Si algún FBX trae la malla con
## skin se usa esa; si todos son solo esqueleto (cobrador_2, cobrador_3, joven) la malla del OBJ se skinea sola al esqueleto
## (_auto_skin); "auto_skin": true la fuerza (la malla con skin de la señorita no se deja reducir: caras sueltas). `borrow`: carpeta de la que se toman animaciones (mismo esqueleto de Mixamo; ver NPC_LOANS).
const NPC_CHAR_MAX_TRIS := 12000
const NPC_ROOT := "res://assets/characters/npc/"
const NPC_CHARACTERS := {
	"cobrador_1": {"title": "Cobrador1", "dir": "cobrador_1", "talk": "yell", "borrow": "cobrador_3"},
	"cobrador_2": {"title": "Cobrador2", "dir": "cobrador_2", "talk": "yell", "borrow": "cobrador_3"},
	"cobrador_3": {"title": "Cobrador3", "dir": "cobrador_3", "talk": "yell", "borrow": ""},
	"joven": {"title": "Joven", "dir": "joven", "talk": "talk", "borrow": "mineros"},
	"senorita": {"title": "Senorita", "dir": "señorita", "talk": "talk", "borrow": "mineros", "auto_skin": true,
		"bake": true, "variants": [[0.6, 0.5], [0.97, 0.55]]},
}
## Qué se toma prestado y con qué nombre: { carpeta de origen: { nombre: archivo } }.
const NPC_LOANS := {
	"cobrador_3": {"breathing_idle": "Breathing Idle.fbx", "walking": "Walking.fbx"},
	"mineros": {"breathing_idle": "Breathing Idle.fbx"},
}

## NPC de un solo OBJ (sin esqueleto): ver arriba.
const NPC_DIR := "res://assets/characters/npc/mineros/"
const NPC_SOURCE := "Meshy_AI_Rugged_Winter_Nomad_1005165548_texture"
const NPC_MAX_TRIS := 2400
const NPC_TEXTURE_SIZE := 512
## Hombro (en el espacio del OBJ, pies en y = 0) y el brazo (A-pose: 43° bajo la horizontal).
const SHOULDER := Vector2(0.19, 1.42)
const ARM_ANGLE := -43.0
## Cuánto se gira el brazo (grados, antihorario del lado +X): bajado, y en alto.
const ARM_DOWN := -34.0
const ARM_UP := 123.0

## Alias canónicos -> nombre de la animación del archivo (el primero que exista). El controlador usa estos nombres.
const ALIASES := {
	"idle": ["breathing_idle", "idle"],
	"walk": ["walking", "walking_left_turn"],
	"run": ["running"],
	"talk": ["talking", "telling_a_secret"],
	"laugh": ["laughing"],
	"argue": ["standing_arguing"],
	"phone": ["talking_on_phone", "texting_while_standing"],
	"point": ["pointing"],
	"handshake": ["shaking_hands_2"],
	"drive": ["driving"],
	"sit": ["sitting_idle"],
	"yell": ["yelling", "yelling_out"],
	"wave": ["waving"],
	"look": ["nervously_look_around"],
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
	for id: String in NPC_CHARACTERS:
		if _only.is_empty() or _only.has(id):
			_build_npc_character(id, NPC_CHARACTERS[id])
	for id: String in VEHICLES:
		if _only.is_empty() or _only.has(id):
			_build_vehicle(id, VEHICLES[id])
	if _only.is_empty() or _only.has("mineros"):
		_build_miners()
	print("build_models: listo")
	quit()


# ----------------------------------------------------------------------
# Mallas
# ----------------------------------------------------------------------

## Reduce `source` (una superficie) al LOD más grande con <= max_tris triángulos y compacta los vértices que quedan.
func _simplify(source: ArrayMesh, max_tris: int, merge_angle := 25.0, split_angle := 60.0) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var original := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	print("    original: %d triángulos, %d vértices" % [original.size() / 3, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()])
	var indices := original
	# generate_lods da pocos niveles: si el último aún pasa del techo, se vuelve a simplificar lo que quedó
	for pass_number in 6:
		if indices.size() / 3 <= max_tris:
			break
		var current := arrays.duplicate()
		current[Mesh.ARRAY_INDEX] = indices
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, current, [], {}, null)
		im.generate_lods(merge_angle, split_angle, [])
		var best := im.get_surface_lod_count(0) - 1
		for lod in im.get_surface_lod_count(0):
			if im.get_surface_lod_indices(0, lod).size() / 3 <= max_tris:
				best = lod
				break
		if best < 0:
			break
		var next := im.get_surface_lod_indices(0, best)
		if next.size() >= indices.size():
			break
		indices = next
	return _compact(arrays, indices)


## Como _simplify, pero antes suelda los vértices que están en el mismo punto (las costuras de UV y de normales de Meshy
## impiden colapsar triángulos: el LOD más bajo se queda en la mitad). Cada vértice soldado conserva la normal y el UV
## del primero: en las costuras la textura se desliza un poco, algo invisible en una multitud lejana.
func _simplify_welded(source: ArrayMesh, max_tris: int, keep_uv := false) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var uvs := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var old_indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var lookup := {}
	var remap := PackedInt32Array()
	remap.resize(verts.size())
	var w_verts := PackedVector3Array()
	var w_normals := PackedVector3Array()
	var w_uvs := PackedVector2Array()
	for i in verts.size():
		var key := Vector3i((verts[i] * 10000.0).round())
		if keep_uv:  # solo se sueldan los vértices del mismo punto Y del mismo lugar de la textura (la textura no se desliza)
			key = Vector3i(key.x * 73856093 ^ key.y * 19349663 ^ key.z * 83492791, int(uvs[i].x * 8192.0), int(uvs[i].y * 8192.0))
		if not lookup.has(key):
			lookup[key] = w_verts.size()
			w_verts.append(verts[i])
			w_normals.append(normals[i])
			w_uvs.append(uvs[i])
		remap[i] = lookup[key]
	var w_indices := PackedInt32Array()
	for t in range(0, old_indices.size(), 3):
		var a := remap[old_indices[t]]
		var b := remap[old_indices[t + 1]]
		var c := remap[old_indices[t + 2]]
		if a != b and b != c and a != c:
			w_indices.append_array([a, b, c])
	var welded := []
	welded.resize(Mesh.ARRAY_MAX)
	welded[Mesh.ARRAY_VERTEX] = w_verts
	welded[Mesh.ARRAY_NORMAL] = w_normals
	welded[Mesh.ARRAY_TEX_UV] = w_uvs
	welded[Mesh.ARRAY_INDEX] = w_indices
	print("    soldado: %d vértices (de %d), %d triángulos" % [w_verts.size(), verts.size(), w_indices.size() / 3])
	var shell := ArrayMesh.new()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, welded)
	return _simplify(shell, max_tris, 90.0, 180.0)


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
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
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
	player.add_animation_library("", _animation_library(folder, cfg["idle_from"], id))
	_save_scene(root, OUT_DIR + id + ".scn")


## Todas las animaciones de la carpeta anims/ con el nombre de su archivo, los alias y, si falta, un "idle" parado.
func _animation_library(folder: String, idle_from: String, id := "", dst_rig := {}, loans := {}) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	var sources := {}  # nombre -> ruta del .fbx
	for file in DirAccess.get_files_at(folder + "anims"):
		if file.ends_with(".fbx"):
			sources[file.get_basename().to_lower().replace(" ", "_")] = folder + "anims/" + file
	var borrowed: Dictionary = BORROWED_ANIMS.get(id, {}).duplicate()
	borrowed.merge(loans)
	for key: String in borrowed:
		if loans.has(key) and sources.has(key):
			continue  # lo propio manda sobre lo prestado
		sources[key] = borrowed[key]
	for key: String in sources:
		var scene: Node = (load(sources[key]) as PackedScene).instantiate()
		var ap := scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap == null or ap.get_animation_list().is_empty():
			scene.free()
			continue
		var anim := ap.get_animation(ap.get_animation_list()[0]).duplicate() as Animation
		anim.loop_mode = Animation.LOOP_LINEAR
		if not dst_rig.is_empty() and loans.has(key) and loans[key] == sources[key]:
			_retarget_hips(anim, _rig_info(scene), dst_rig)
		var removed := _lock_bones(anim, LOCKED_BONES.get(id, []))
		library.add_animation(key, anim)
		print("    animación %s (%.1f s, %d pistas%s)" % [key, anim.length, anim.get_track_count(),
			", %d de cabeza/cuello bloqueadas" % removed if removed > 0 else ""])
		scene.free()
	for alias: String in ALIASES:
		for candidate: String in ALIASES[alias]:
			if library.has_animation(candidate) and not library.has_animation(alias):
				library.add_animation(alias, library.get_animation(candidate))
	if not library.has_animation("idle") and library.has_animation(idle_from):
		library.add_animation("idle", _make_idle(library.get_animation(idle_from)))
		print("    idle generado desde ", idle_from)
	return library


## Quita de `anim` todas las pistas de los huesos `bones`: ahí el modelo conserva la pose del esqueleto. Devuelve cuántas quitó.
func _lock_bones(anim: Animation, bones: Array) -> int:
	var removed := 0
	for t in range(anim.get_track_count() - 1, -1, -1):
		var bone := str(anim.track_get_path(t)).get_slice(":", 1)
		if bone in bones:
			anim.remove_track(t)
			removed += 1
	return removed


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
# NPC con esqueleto (cobradores, joven, señorita)
# ----------------------------------------------------------------------

## Cadera de reposo y altura de la cadera sobre el punto más bajo del esqueleto (para reubicar animaciones prestadas).
func _rig_info(scene: Node) -> Dictionary:
	var sk: Skeleton3D = null
	for n in _all(scene):
		if n is Skeleton3D:
			sk = n
			break
	var hips := sk.find_bone("mixamorig_Hips")
	var hips_y := sk.get_bone_global_rest(hips).origin.y
	var low := hips_y
	for b in sk.get_bone_count():
		low = minf(low, sk.get_bone_global_rest(b).origin.y)
	return {"hips": sk.get_bone_rest(hips).origin, "height": maxf(hips_y - low, 0.1)}


## La pista de posición de la cadera de una animación de otro esqueleto. Las animaciones de Mixamo miden la cadera desde los
## pies (y = 0) aunque el esqueleto esté desplazado (el de cobrador_3 está centrado en el OBJ): basta escalar por la altura de la cadera.
func _retarget_hips(anim: Animation, src: Dictionary, dst: Dictionary) -> void:
	var k: float = dst["height"] / src["height"]
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D or not str(anim.track_get_path(t)).ends_with("mixamorig_Hips"):
			continue
		for key in anim.track_get_key_count(t):
			anim.track_set_key_value(t, key, (anim.track_get_key_value(t, key) as Vector3) * k)


func _build_npc_character(id: String, cfg: Dictionary) -> void:
	print("== NPC ", id)
	var dir_name: String = cfg["dir"]
	var folder: String = NPC_ROOT + dir_name + "/"
	# 1. escena base: el FBX de anims/ que trae la malla con skin o, si ninguno la trae, uno cualquiera (solo esqueleto)
	var base: Node = null
	var body: MeshInstance3D = null
	var fallback: Node = null
	for file in DirAccess.get_files_at(folder + "anims"):
		if not file.ends_with(".fbx"):
			continue
		var candidate: Node = (load(folder + "anims/" + file) as PackedScene).instantiate()
		var mesh_node := _find_mesh(candidate)
		if mesh_node != null and base == null and not cfg.get("auto_skin", false):
			base = candidate
			body = mesh_node
			print("  skin del FBX: ", file)
		elif fallback == null:
			fallback = candidate
		else:
			candidate.free()
	var mesh: ArrayMesh
	var mesh_path := folder + id + "_mesh.res"
	if base != null:
		if fallback != null:
			fallback.free()
		mesh = _save_mesh(_simplify(body.mesh as ArrayMesh, NPC_CHAR_MAX_TRIS), mesh_path)
	else:
		base = fallback
		for leftover in _all(base):  # un FBX con la malla original (señorita): se descarta, la malla va reducida y skineada aparte
			if leftover is MeshInstance3D:
				leftover.get_parent().remove_child(leftover)
				leftover.free()
		var skeleton := base.get_node("Skeleton3D") as Skeleton3D
		var obj_file := ""
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".obj"):
				obj_file = file
		print("  sin skin en los FBX: skinning automático de ", obj_file)
		var obj_mesh := load(folder + obj_file) as ArrayMesh
		var simple: ArrayMesh
		if cfg.get("bake", false):
			var image := Image.load_from_file(ProjectSettings.globalize_path(folder + obj_file.get_basename() + ".png"))
			simple = _bake_vertex_colors(obj_mesh, image, NPC_CHAR_MAX_TRIS)
		else:
			simple = _simplify(obj_mesh, NPC_CHAR_MAX_TRIS)
		mesh = _save_mesh(_auto_skin(simple, skeleton), mesh_path)
		body = MeshInstance3D.new()
		skeleton.add_child(body)
		var skin := Skin.new()
		for b in skeleton.get_bone_count():
			skin.add_bind(b, skeleton.get_bone_global_rest(b).affine_inverse())
		body.skin = skin
		body.skeleton = NodePath("..")
	var mat := StandardMaterial3D.new()
	mat.resource_name = id
	if cfg.get("bake", false):
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		var variants: Array = cfg["variants"]
		for i in variants.size():  # mallas con la ropa de otro color: el nivel las cambia sobre la misma piel y el mismo esqueleto
			_save_mesh(_recolor_mesh(mesh, variants[i][0], variants[i][1]), folder + id + "_mesh_%d.res" % (i + 1))
	else:
		mat.albedo_texture = load(folder + dir_name + "_albedo.png")
	mat.roughness = 0.9
	body.mesh = mesh
	body.material_override = mat
	body.name = "Body"
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rig := _rig_info(base)
	var root := Node3D.new()
	root.name = cfg["title"]
	root.set_script(load(CHAR_SCRIPT))
	root.set("character_id", id)
	root.set("talk_anim", StringName(cfg["talk"]))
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
	var loans := {}
	var lender: String = cfg["borrow"]
	if lender != "":
		for key: String in NPC_LOANS[lender]:
			loans[key] = NPC_ROOT + lender + "/anims/" + NPC_LOANS[lender][key]
	player.add_animation_library("", _animation_library(folder, "yelling", id, rig, loans))
	_save_scene(root, OUT_DIR + "npc_" + id + ".scn")


## Una malla soldada por posición con el color de la textura en cada vértice (promedio de los vértices soldados), reducida a
## `max_tris`. Para mallas cuyo atlas de UV no admite soldar ni reducir (cada cara con su propio pedazo de textura).
func _bake_vertex_colors(source: ArrayMesh, image: Image, max_tris: int) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var uvs := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var old_indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var lookup := {}
	var remap := PackedInt32Array()
	remap.resize(verts.size())
	var w_verts := PackedVector3Array()
	var w_normals := PackedVector3Array()
	var sums: Array[Color] = []
	var counts := PackedInt32Array()
	for i in verts.size():
		var key := Vector3i((verts[i] * 10000.0).round())
		var px := clampi(int(uvs[i].x * image.get_width()), 0, image.get_width() - 1)
		var py := clampi(int(uvs[i].y * image.get_height()), 0, image.get_height() - 1)
		var col := image.get_pixel(px, py)
		if not lookup.has(key):
			lookup[key] = w_verts.size()
			w_verts.append(verts[i])
			w_normals.append(normals[i])
			sums.append(Color(0, 0, 0, 0))
			counts.append(0)
		var w: int = lookup[key]
		remap[i] = w
		sums[w] += col
		counts[w] += 1
	var colors := PackedColorArray()
	for w in w_verts.size():
		var c := sums[w] / float(counts[w])
		colors.append(Color(c.r, c.g, c.b, 1.0))
	var w_indices := PackedInt32Array()
	for t in range(0, old_indices.size(), 3):
		var a := remap[old_indices[t]]
		var b := remap[old_indices[t + 1]]
		var c := remap[old_indices[t + 2]]
		if a != b and b != c and a != c:
			w_indices.append_array([a, b, c])
	var welded := []
	welded.resize(Mesh.ARRAY_MAX)
	welded[Mesh.ARRAY_VERTEX] = w_verts
	welded[Mesh.ARRAY_NORMAL] = w_normals
	welded[Mesh.ARRAY_COLOR] = colors
	welded[Mesh.ARRAY_INDEX] = w_indices
	print("    horneado: %d vértices soldados (de %d)" % [w_verts.size(), verts.size()])
	var shell := ArrayMesh.new()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, welded)
	return _simplify(shell, max_tris, 90.0, 180.0)


## Copia de `source` con la ropa de otro color: la piel (tonos salmón) y lo muy oscuro (pelo, pantalón, zapatos) no cambian;
## la tela clara/gris toma el tono `hue` con la saturación `sat`, y el resto gira su tono `hue` grados (0-1).
func _recolor_mesh(source: ArrayMesh, hue: float, sat: float) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var colors := (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	for i in colors.size():
		var c := colors[i]
		var skin := (c.h < 0.12 or c.h > 0.96) and c.s > 0.2 and c.s < 0.7 and c.v > 0.5
		if skin or c.v < 0.3:
			continue
		if c.s < 0.2:
			colors[i] = Color.from_hsv(hue, sat, c.v * 0.9)
		else:
			colors[i] = Color.from_hsv(fposmod(c.h + hue, 1.0), c.s, c.v)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Skinea `source` (en el espacio del esqueleto) al esqueleto de Mixamo sin pintar pesos: cada vértice se pega a los huesos
## más cercanos (distancia al segmento hueso→hijo, peso 1/d^4, hasta 4 huesos). Los huesos de un lado (Left/Right) no
## influyen en los vértices del otro (si no, la cara interna de un muslo seguiría a la otra pierna).
func _auto_skin(source: ArrayMesh, skeleton: Skeleton3D) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var count := skeleton.get_bone_count()
	var seg_a: Array[Vector3] = []
	var seg_b: Array[Vector3] = []
	var side := PackedInt32Array()
	var usable: Array[int] = []
	for b in count:
		var bone_name := skeleton.get_bone_name(b)
		var a := skeleton.get_bone_global_rest(b).origin
		var kids := skeleton.get_bone_children(b)
		var end := a
		if not kids.is_empty():
			end = skeleton.get_bone_global_rest(kids[0]).origin
		elif not bone_name.ends_with("_End"):  # sin hijos (mano sin dedos): prolonga la dirección del padre
			var parent := skeleton.get_bone_parent(b)
			end = a + (a - skeleton.get_bone_global_rest(parent).origin).normalized() * 0.09
		seg_a.append(a)
		seg_b.append(end)
		side.append(1 if "Left" in bone_name else (-1 if "Right" in bone_name else 0))
		if not bone_name.ends_with("_End"):
			usable.append(b)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(verts.size() * 4)
	weights.resize(verts.size() * 4)
	for vi in verts.size():
		var v := verts[vi]
		var best_d: Array[float] = [INF, INF, INF, INF]
		var best_b: Array[int] = [0, 0, 0, 0]
		for bone in usable:
			if side[bone] != 0 and absf(v.x) > 0.03 and (v.x > 0.0) != (side[bone] > 0):
				continue
			var ab := seg_b[bone] - seg_a[bone]
			var len2 := ab.length_squared()
			var t := clampf((v - seg_a[bone]).dot(ab) / len2, 0.0, 1.0) if len2 > 1e-9 else 0.0
			var cand_d := v.distance_to(seg_a[bone] + ab * t)
			var cand_b: int = bone
			for slot in 4:  # inserta entre los 4 más cercanos
				if cand_d < best_d[slot]:
					var swap_d := best_d[slot]
					var swap_b := best_b[slot]
					best_d[slot] = cand_d
					best_b[slot] = cand_b
					cand_d = swap_d
					cand_b = swap_b
		var w: Array[float] = []
		for slot in 4:
			w.append(0.0 if best_d[slot] == INF else 1.0 / pow(best_d[slot] * best_d[slot] + 0.0004, 2.0))
		var total := 0.0
		for slot in 4:
			if w[slot] < w[0] * 0.03:
				w[slot] = 0.0
			total += w[slot]
		for slot in 4:
			bones[vi * 4 + slot] = best_b[slot]
			weights[vi * 4 + slot] = w[slot] / total
	var out := arrays.duplicate()
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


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


# ----------------------------------------------------------------------
# Mineros y vigilante (un OBJ sin esqueleto)
# ----------------------------------------------------------------------

func _build_miners() -> void:
	print("== mineros")
	var source := load(NPC_DIR + NPC_SOURCE + ".obj") as ArrayMesh
	var base := _simplify_welded(source, NPC_MAX_TRIS)
	var arrays := base.surface_get_arrays(0)
	var image := Image.load_from_file(ProjectSettings.globalize_path(NPC_DIR + NPC_SOURCE + ".png"))
	image.resize(NPC_TEXTURE_SIZE, NPC_TEXTURE_SIZE, Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	var body_mat := StandardMaterial3D.new()
	body_mat.resource_name = "minero"
	body_mat.albedo_texture = ImageTexture.create_from_image(image)
	body_mat.roughness = 0.9
	var gear_mat := StandardMaterial3D.new()
	gear_mat.resource_name = "equipo"
	gear_mat.vertex_color_use_as_albedo = true
	gear_mat.roughness = 0.55
	gear_mat.emission_enabled = true  # el casco y el chaleco se leen de noche aunque la luz sea poca
	gear_mat.emission = Color(0.55, 0.4, 0.2)
	gear_mat.emission_energy_multiplier = 0.5
	# pose: ángulo del brazo +X y del -X (el del -X es el espejo: gira al revés)
	var poses := {"relaxed": [ARM_DOWN, ARM_DOWN], "fist": [ARM_UP, ARM_DOWN], "cheer": [ARM_UP, ARM_UP]}
	for pose: String in poses:
		_save_npc_mesh("minero_%s_mesh.res" % pose, _pose_arms(arrays, poses[pose][0], poses[pose][1]), _miner_gear(), body_mat, gear_mat)
	# el vigilante es uno solo y se ve de cerca: malla detallada (con sus costuras)
	var detail := _simplify(source, 20000).surface_get_arrays(0)
	_save_npc_mesh("vigilante_mesh.res", _pose_arms(detail, ARM_DOWN, ARM_DOWN), _guard_gear(), body_mat, gear_mat)
	print("build_miners: listo")


func _save_npc_mesh(file: String, body: Array, gear: Array, body_mat: Material, gear_mat: Material) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body)
	mesh.surface_set_material(0, body_mat)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gear)
	mesh.surface_set_material(1, gear_mat)
	_save_mesh(mesh, NPC_DIR + file)
	print("    %s: %d triángulos" % [file, (body[Mesh.ARRAY_INDEX].size() + gear[Mesh.ARRAY_INDEX].size()) / 3])


## Copia de `arrays` con el brazo +X girado `angle_pos` grados y el -X (espejo) `angle_neg`, alrededor del hombro.
## Pesa por la distancia al eje del brazo para no arrastrar el torso (los vértices del costado se mueven poco).
func _pose_arms(arrays: Array, angle_pos: float, angle_neg: float) -> Array:
	var verts := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals := (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var axis := Vector2(cos(deg_to_rad(ARM_ANGLE)), sin(deg_to_rad(ARM_ANGLE)))
	for i in verts.size():
		var v := verts[i]
		var side := 1.0 if v.x >= 0.0 else -1.0
		var local := Vector2(absf(v.x), v.y) - SHOULDER  # el lado -X se espeja sobre el +X
		var along := local.dot(axis)
		var perp := absf(local.x * axis.y - local.y * axis.x)
		var w := smoothstep(0.0, 0.14, along) * (1.0 - smoothstep(0.11, 0.17, perp))
		if w <= 0.0:
			continue
		var angle := deg_to_rad(angle_pos if side > 0.0 else angle_neg) * w
		var rotated := SHOULDER + local.rotated(angle)
		verts[i] = Vector3(side * rotated.x, rotated.y, v.z)
		var n := Vector2(normals[i].x * side, normals[i].y).rotated(angle)
		normals[i] = Vector3(side * n.x, n.y, normals[i].z)
	var out := arrays.duplicate()
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	return out


# --- equipo (casco, chaleco, gorra) como geometría con color por vértice ---

func _gear_new() -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	out[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	out[Mesh.ARRAY_COLOR] = PackedColorArray()
	out[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return out


## Suma a `gear` los triángulos de `prim` (un primitivo de Godot) con la transformación y el color dados; con
## `keep_above` solo deja los triángulos cuyo centro está sobre esa altura local (media esfera).
func _gear_add(gear: Array, prim: PrimitiveMesh, xf: Transform3D, color: Color, keep_above := -INF) -> void:
	var src := prim.get_mesh_arrays()
	var sv := src[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var sn := src[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var si := src[Mesh.ARRAY_INDEX] as PackedInt32Array
	var v := gear[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var n := gear[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var c := gear[Mesh.ARRAY_COLOR] as PackedColorArray
	var idx := gear[Mesh.ARRAY_INDEX] as PackedInt32Array
	var base := v.size()
	for k in sv.size():
		v.append(xf * sv[k])
		n.append((xf.basis * sn[k]).normalized())
		c.append(color)
	for t in range(0, si.size(), 3):
		var center := (sv[si[t]] + sv[si[t + 1]] + sv[si[t + 2]]) / 3.0
		if center.y < keep_above:
			continue
		idx.append(base + si[t])
		idx.append(base + si[t + 1])
		idx.append(base + si[t + 2])
	gear[Mesh.ARRAY_VERTEX] = v
	gear[Mesh.ARRAY_NORMAL] = n
	gear[Mesh.ARRAY_COLOR] = c
	gear[Mesh.ARRAY_INDEX] = idx


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _dome(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m


## Casco amarillo con ala, chaleco naranja con dos bandas reflectivas y la linterna del casco.
func _miner_gear() -> Array:
	var gear := _gear_new()
	var yellow := Color(0.98, 0.78, 0.08)
	var head := Vector3(0.0, 1.575, 0.0)
	_gear_add(gear, _dome(1.0), Transform3D(Basis().scaled(Vector3(0.125, 0.14, 0.145)), head), yellow, 0.0)
	var brim := CylinderMesh.new()
	brim.top_radius = 0.15
	brim.bottom_radius = 0.15
	brim.height = 0.012
	brim.radial_segments = 14
	_gear_add(gear, brim, Transform3D(Basis().scaled(Vector3(0.95, 1.0, 1.12)), head + Vector3(0.0, 0.0, 0.015)), yellow)
	_gear_add(gear, _box(Vector3(0.05, 0.05, 0.05)), Transform3D(Basis(), head + Vector3(0.0, 0.07, 0.14)), Color(0.9, 0.9, 0.85))
	var orange := Color(1.0, 0.4, 0.03)
	var silver := Color(0.88, 0.9, 0.92)
	_gear_add(gear, _box(Vector3(0.43, 0.43, 0.29)), Transform3D(Basis(), Vector3(0.0, 1.2, 0.0)), orange)
	for y in [1.12, 1.27]:
		_gear_add(gear, _box(Vector3(0.44, 0.04, 0.30)), Transform3D(Basis(), Vector3(0.0, y, 0.0)), silver)
	return gear


## Vigilante: gorra azul marino y chaleco oscuro con una placa dorada.
func _guard_gear() -> Array:
	var gear := _gear_new()
	var navy := Color(0.05, 0.07, 0.14)
	var head := Vector3(0.0, 1.585, 0.0)
	_gear_add(gear, _dome(1.0), Transform3D(Basis().scaled(Vector3(0.12, 0.1, 0.14)), head), navy, 0.0)
	_gear_add(gear, _box(Vector3(0.2, 0.012, 0.09)), Transform3D(Basis(), head + Vector3(0.0, 0.0, 0.14)), navy)
	_gear_add(gear, _box(Vector3(0.42, 0.42, 0.28)), Transform3D(Basis(), Vector3(0.0, 1.2, 0.0)), Color(0.07, 0.09, 0.15))
	_gear_add(gear, _box(Vector3(0.07, 0.08, 0.02)), Transform3D(Basis(), Vector3(0.11, 1.3, 0.145)), Color(0.9, 0.72, 0.2))
	return gear
