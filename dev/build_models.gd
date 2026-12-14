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
	# La Lucía nueva (de la segunda partida en adelante y de la carrera) es la de alta resolución (assets/characters/lucia_hd/): la malla de
	# 40 000 triángulos ya viene con skin de Mixamo y no se reduce; textura de 2048 px con mapa de normales y de rugosidad.
	# Sale como scenes/models/lucia.scn (`scene`) con character_id "lucia": nada del juego tuvo que cambiar de nombre.
	# Su reposo sale de la pose "Female Standing Pose" de Mixamo (la mano en la cadera) con una respiración suave: el "Breathing Idle"
	# de Mixamo la hacía ver masculina. "Female Standing Pose 2" es la variante con los brazos caídos (idle_from: female_standing_pose_2).
	"lucia_hd": {"title": "Lucia", "scene": "lucia", "character_id": "lucia", "idle_from": "female_standing_pose", "max_tris": 40000,
		"normal": true, "roughness": true},
	# La Lucía del inicio (assets/characters/lucia/, chaleco naranja) sale como scenes/models/lucia_vieja.scn: es la de la primera partida
	# (scripts/lucia_look.gd); desde la segunda el juego usa la nueva. También lleva character_id "lucia": el juego las trata igual.
	"lucia": {"title": "LuciaVieja", "scene": "lucia_vieja", "character_id": "lucia", "idle_from": "talking"},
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
## Huesos cuya rotación se amortigua por personaje y animación: { personaje: { animación: [fracción de la rotación que se conserva, huesos...] } }. La llamada de
## Valdivia ("Talking On Phone") echa la cabeza hacia atrás y la deforma sobre el cuello ancho: se le deja la mitad del movimiento.
const DAMPED_BONES := {
	"valdivia": {"talking_on_phone": [0.45, "mixamorig_Neck", "mixamorig_Head"]},
}
## Animaciones de otro personaje que se suman a las suyas (mismo esqueleto de Mixamo): { personaje: { nombre: ruta } }.
## Lourdes no tiene "sentada": se toma la de Nash (la sala la sienta junto a la mesa). Valdivia no tiene caminata: la de Nash
## (se aparta del ventanal cuando Nash escribe la matriz y sale a darle la mano a Lucía en la firma).
## Personajes que reposan con el "Breathing Idle" de otro (se pasa a su esqueleto como una caminata prestada de un NPC).
const BREATHING_LOAN := {
	# (Nash ya no usa el Breathing Idle: se veía raro; su reposo es el generado de "talking")
}
## Animaciones en las que un brazo se queda en la pose de reposo: { personaje: { animación: "Left" | "Right" } }. En la llamada de Valdivia el brazo derecho
## gesticulaba sobre la cabeza mientras el izquierdo sostiene el celular: ahora el derecho queda quieto, junto al cuerpo.
const ARM_AT_REST := {
	"valdivia": {"talking_on_phone": "Right"},
}
const BORROWED_ANIMS := {
	"lourdes": {"sitting_idle": "res://assets/characters/nash/anims/Sitting Idle.fbx"},
	"valdivia": {"walking": "res://assets/characters/nash/anims/Walking.fbx"},
	"nash": {"driving": "res://assets/characters/lucia_hd/anims/Driving.fbx"},  # Nash maneja en VUELTA AL TAJO: la de Lucía (mismo esqueleto de Mixamo)
	"lucia_hd": {"walking": "res://assets/characters/lucia/anims/Walking.fbx"},  # de Mixamo bajó "Female Start Walking", que no es un ciclo
}

## NPC con esqueleto (assets/characters/npc/<carpeta>/: un OBJ de Meshy y anims/*.fbx de Mixamo). Si algún FBX trae la malla con
## skin se usa esa; si todos son solo esqueleto (cobrador_2, cobrador_3, joven) la malla del OBJ se skinea sola al esqueleto
## (_auto_skin); "auto_skin": true la fuerza (la malla con skin de la señorita no se deja reducir: caras sueltas). `borrow`: carpeta de la que se toman animaciones (mismo esqueleto de Mixamo; ver NPC_LOANS).
const NPC_CHAR_MAX_TRIS := 12000
const NPC_ROOT := "res://assets/characters/npc/"
const NPC_CHARACTERS := {
	"cobrador_1": {"title": "Cobrador1", "dir": "cobrador_1", "talk": "yell", "borrow": "", "idle_from": "waving",  # el reposo prestado de cobrador_3 le dejaba los brazos a la espalda y las manos delante
		 "max_tris": 10000, "head_texture": true, "fist_hands": true, "hand_fat": 1.22, "hand_size": 0.95, "hand_to_cuff": true},  # manos más llenas: de lejos y de canto no quedan como una astilla
	"cobrador_2": {"title": "Cobrador2", "dir": "cobrador_2", "talk": "yell", "borrow": "cobrador_3",
		"bake": true, "max_tris": 9000, "head_texture": true, "fist_hands": true, "hand_fat": 1.22, "hand_size": 0.95, "hand_to_cuff": true, "variants": []},
	# (sin "hand_droop" / "hand_sweep" propios: el -34 / 46 de antes, pensado para compensar su reposo, dejaba la mano de lado y
	# horizontal como una aleta al colgar el brazo, y cruzada sobre la cara al gritar; siguiendo el antebrazo queda vertical en los dos.
	# "hand_twist": la palma mira al muslo con el pulgar adelante, no hacia atrás)
	"cobrador_3": {"title": "Cobrador3", "dir": "cobrador_3", "talk": "yell", "borrow": "", "arm_calm": {"yelling_out": 0.6},  # el grito echaba los brazos hacia atrás: la mano quedaba detrás de la cadera
		"bake": true, "max_tris": 9000, "head_texture": true, "fist_hands": true, "hand_twist": -70.0, "hand_fat": 1.22, "hand_size": 0.95, "hand_to_cuff": true, "variants": []},
	"joven": {"title": "Joven", "dir": "joven", "talk": "talk", "borrow": "mineros",
		"bake": true, "max_tris": 9000, "head_texture": true, "fist_hands": true, "variants": [[0.5, 0.8], [0.15, 0.8]],  # el pasajero que corre: manos nuevas (las de Meshy eran palas planas)
		"hand_twist": -70.0, "hand_size": 0.92, "hand_fat": 1.3, "hand_to_cuff": true, "hand_hires": true},  # la palma hacia el muslo, mano a su medida, gruesa, centrada en el puño y suave
	# Minero animado (el mismo OBJ de Meshy de las mallas estaticas, con casco y chaleco): Breathing Idle, Cheering, Fist Pump y Shouting propios; camina con la caminata prestada.
	"minero": {"title": "Minero", "dir": "mineros", "talk": "shout", "borrow": "cobrador_3", "auto_skin": true, "bake": true, "max_tris": 7000, "gear": "miner", "head_texture": true, "fist_hands": true, "closed_fist": true, "hand_fat": 1.22, "hand_size": 0.95, "hand_to_cuff": true, "a_pose": true, "variants": []},
	# El vigilante del lobby: el mismo OBJ y el mismo arreglo, con gorra y chaleco azul marino (respira detrás del mostrador).
	"guardia": {"title": "Guardia", "dir": "mineros", "talk": "idle", "borrow": "", "auto_skin": true, "bake": true, "max_tris": 7000, "gear": "guard", "head_texture": true, "fist_hands": true, "hand_fat": 1.22, "hand_size": 0.95, "hand_to_cuff": true, "a_pose": true, "variants": []},
	"anticuchera": {"title": "Anticuchera", "dir": "anticuchera", "talk": "idle", "borrow": "", "auto_skin": true, "bake": true, "max_tris": 9000, "head_texture": true, "head_y": 0.77, "variants": []},
	"senorita": {"title": "Senorita", "dir": "señorita", "talk": "talk", "borrow": "mineros", "auto_skin": true, "keep_rotations": true,
		"bake": true, "max_tris": 9000, "head_texture": true, "variants": [[0.6, 0.5], [0.97, 0.55]]},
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
## Altura de la línea de los brazos del esqueleto de Mixamo del minero en pose T (hombro, codo y muñeca).
const T_POSE_ARM_Y := 1.346
## Distancia al eje del brazo (m) que se sube entera / hasta donde se sube algo: la manga ancha de la chamarra cuelga bajo el brazo.
const T_POSE_REACH := Vector2(0.17, 0.25)

## Alias canónicos -> nombre de la animación del archivo (el primero que exista). El controlador usa estos nombres.
const ALIASES := {
	"idle": ["breathing_idle", "idle"],
	"walk": ["walking", "walking_left_turn"],
	"run": ["running"],
	"talk": ["talking", "talking_(1)", "telling_a_secret"],
	"laugh": ["laughing"],
	"argue": ["standing_arguing"],
	"phone": ["talking_on_phone", "texting_while_standing"],
	"point": ["pointing"],
	"handshake": ["shaking_hands_2"],
	"drive": ["driving"],
	"sit": ["sitting_idle"],
	"yell": ["yelling", "yelling_out"],
	"wave": ["waving"],
	"cheer": ["cheering"],
	"fist": ["fist_pump"],
	"shout": ["shouting"],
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
	var reduced := _simplify(body.mesh as ArrayMesh, int(cfg.get("max_tris", CHAR_MAX_TRIS)))
	var albedo: Texture2D = load(folder + id + "_albedo.png")
	if ResourceLoader.exists(folder + id + "_albedo_fixed.png") and id == "lucia_hd":  # cuello limpio (Tools/fix_lucia_neck.py)
		albedo = load(folder + id + "_albedo_fixed.png")
	if id == "nash":
		albedo = _paint_nape(reduced, folder + id + "_albedo.png", folder + id + "_albedo_fixed.png")
	var mesh := _save_mesh(reduced, folder + id + "_mesh.res")
	var mat := StandardMaterial3D.new()
	mat.resource_name = id
	mat.albedo_texture = albedo
	mat.roughness = 0.85
	if cfg.get("normal", false):
		mat.normal_enabled = true
		mat.normal_texture = load(folder + id + "_normal.png")
	if cfg.get("roughness", false):
		mat.roughness_texture = load(folder + id + "_roughness.png")
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	body.mesh = mesh
	body.material_override = mat
	body.name = "Body"
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Mixamo mira a +Z; el juego mira a -Z: el esqueleto cuelga de un pivote girado 180° y el AnimationPlayer parte de él.
	var root := Node3D.new()
	root.name = cfg["title"]
	root.set_script(load(CHAR_SCRIPT))
	root.set("character_id", cfg.get("character_id", id))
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
	var dst_rig := {}
	if BREATHING_LOAN.has(id):  # su reposo es el "Breathing Idle" de Mixamo (respira, cambia el peso, mueve la cabeza), no un cuadro congelado
		loans["breathing_idle"] = BREATHING_LOAN[id]
		dst_rig = _rig_info(base)
	_foot_fix = _make_foot_fix(skeleton) if id == "nash" else {}
	var own_bones: Dictionary = (_rig_info(base)["rests"] as Dictionary) if BORROWED_ANIMS.has(id) else {}  # para quitar de lo prestado los huesos que no tiene (dedos)
	var char_library := _animation_library(folder, cfg["idle_from"], id, dst_rig, loans, own_bones)
	for key: String in (ARM_AT_REST.get(id, {}) as Dictionary):  # el brazo libre queda quieto en vez de gesticular
		_calm_arms(char_library, key, "idle", 1.0, str(ARM_AT_REST[id][key]))
	player.add_animation_library("", char_library)
	_foot_fix = {}
	_save_scene(root, OUT_DIR + str(cfg.get("scene", id)) + ".scn")


## Cuello de las prendas de Nash (espacio de Mixamo, mira a +Z): alrededor del cuello, por detrás y a los costados, a la altura del
## cuello del abrigo, y más lejos del eje del cuello que la piel (de ahí para adentro es cuello de verdad y conserva su piel).
const COLLAR_Y := Vector2(1.53, 1.645)
const COLLAR_MIN_RADIUS := 0.084
const COLLAR_MAX_Z := 0.03  # adelante (z mayor) van la camisa y la corbata: no se tocan
## Color del abrigo si en las islas no hubiera paño oscuro para medirlo.
const SUIT_CLOTH := Color(0.105, 0.1, 0.115)


## Los costados del cuello del saco (hasta casi la altura de la mandíbula): ahí la piel y el paño comparten el mismo anillo de triángulos, así que
## no basta la posición; `_paint_nape` solo retoca ahí los píxeles claros rodeados de paño oscuro (`SIDE_DARK_SHARE`).
const SIDE_COLLAR_Y := Vector2(1.50, 1.62)  # por encima ya son la nuca con su pelo, las orejas y la mejilla
const SIDE_COLLAR_MAX_X := 0.26
const SIDE_COLLAR_MAX_Z := 0.12
const SIDE_COLLAR_MIN_RADIUS := 0.10  # el cuello de piel queda adentro (radio ~0.085 en la nuca)
const SIDE_DARK_RADIUS := 6  # px: ventana de (2R+1)² alrededor del píxel claro
const SIDE_DARK_SHARE := 0.4  # fracción mínima de paño oscuro en esa ventana
## Las motitas blancas o rosadas sobre el borde del saco (en toda la zona, nuca y costados) se distinguen del cuello de la camisa porque
## son finas: una ventana chica a su alrededor es casi toda paño oscuro, mientras que el borde del cuello blanco queda a medias.
const SPECK_DARK_RADIUS := 3
const SPECK_DARK_SHARE := 0.55


func _is_side_collar(c: Vector3) -> bool:
	var r := Vector2(c.x, c.z + 0.01).length()
	return c.y >= SIDE_COLLAR_Y.x and c.y < SIDE_COLLAR_Y.y and c.z < SIDE_COLLAR_MAX_Z and absf(c.x) < SIDE_COLLAR_MAX_X 			and r >= SIDE_COLLAR_MIN_RADIUS


func _is_back_collar(c: Vector3) -> bool:
	var r := Vector2(c.x, c.z + 0.01).length()
	return c.y >= COLLAR_Y.x and c.y < COLLAR_Y.y and c.z < COLLAR_MAX_Z and absf(c.x) < 0.14 and r >= COLLAR_MIN_RADIUS


## La textura de Meshy deja manchas claras (color piel y gris) en el cuello del saco, por detrás: se ven sentado en el auto de la
## intro. Se corrige la textura, no la malla: en las islas de UV de los triángulos del cuello de las prendas (`_is_back_collar`) cada píxel claro
## pasa al color del paño conservando su luz relativa (la trama y los pliegues siguen ahí); lo oscuro no se toca y el borde se funde.
## Guarda `dst` (PNG; después `Godot --headless --path . --import` y volver a correr) y devuelve la textura corregida.
func _paint_nape(mesh: ArrayMesh, src: String, dst: String) -> Texture2D:
	var image := Image.load_from_file(ProjectSettings.globalize_path(src))
	image.convert(Image.FORMAT_RGB8)
	var w := image.get_width()
	var h := image.get_height()
	var arrays := mesh.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var uvs := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var mask := PackedByteArray()
	mask.resize(w * h)
	var triangles := 0
	for t in range(0, indices.size(), 3):
		var c := (verts[indices[t]] + verts[indices[t + 1]] + verts[indices[t + 2]]) / 3.0
		var back := _is_back_collar(c)
		if not back and not _is_side_collar(c):
			continue
		triangles += 1
		var p: Array[Vector2] = []
		for k in 3:
			p.append(Vector2(uvs[indices[t + k]].x * w, uvs[indices[t + k]].y * h))
		var center := (p[0] + p[1] + p[2]) / 3.0
		for k in 3:  # 1.5 px más grande: cubre el borde que el filtrado bilineal mezcla
			p[k] += (p[k] - center).normalized() * 1.5
		var lo := Vector2i(floori(minf(p[0].x, minf(p[1].x, p[2].x))), floori(minf(p[0].y, minf(p[1].y, p[2].y))))
		var hi := Vector2i(ceili(maxf(p[0].x, maxf(p[1].x, p[2].x))), ceili(maxf(p[0].y, maxf(p[1].y, p[2].y))))
		for y in range(maxi(lo.y, 0), mini(hi.y + 1, h)):
			for x in range(maxi(lo.x, 0), mini(hi.x + 1, w)):
				if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), p[0], p[1], p[2]):
					mask[y * w + x] = maxi(mask[y * w + x], 2 if back else 1)  # 2 = nuca (todo lo claro), 1 = costado (solo manchas en el paño)
	# el color del abrigo: el promedio del paño oscuro de esas mismas islas (así el retoque no queda más negro que la tela de al lado)
	var cloth := Color(0, 0, 0)
	var cloth_n := 0
	for y in h:
		for x in w:
			if mask[y * w + x] == 2:
				var dark := image.get_pixel(x, y)
				if dark.v < 0.2:
					cloth += dark
					cloth_n += 1
	cloth = cloth / float(cloth_n) if cloth_n > 0 else SUIT_CLOTH
	var changed := 0
	var source := image.duplicate() as Image  # las ventanas se miden sobre el original, no sobre lo ya retocado
	for y in h:
		for x in w:
			if mask[y * w + x] == 0:
				continue
			var col := source.get_pixel(x, y)
			if col.v < 0.2:
				continue  # ya es paño del abrigo
			if col.s < 0.12 and col.v > 0.5:
				if not _dark_share(source, x, y, SPECK_DARK_RADIUS, SPECK_DARK_SHARE):
					continue  # blanco: el cuello de la camisa se queda (solo se limpian las motitas finas sobre el paño)
			elif mask[y * w + x] == 1 and not _dark_share(source, x, y, SIDE_DARK_RADIUS, SIDE_DARK_SHARE):
				continue  # piel del cuello de verdad (o tweed): no está rodeada de paño
			# el beige del cuello del saco de tweed que asoma: al color del abrigo, con su misma luz relativa; el borde se funde
			var amount := smoothstep(0.2, 0.3, col.v)
			var shade := clampf(1.0 + (col.get_luminance() - 0.5) * 0.5, 0.8, 1.2)
			image.set_pixel(x, y, col.lerp(Color(cloth.r * shade, cloth.g * shade, cloth.b * shade), amount))
			changed += 1
	var shirt := _paint_shirt_collar(image, source, verts, uvs, indices, cloth)
	image.save_png(ProjectSettings.globalize_path(dst))
	print("    cuello de las prendas: %d píxeles al color del abrigo %s (%d triángulos), %d de cuello de camisa" % [changed, cloth.to_html(false), triangles, shirt])
	if ResourceLoader.exists(dst):
		return load(dst)
	return ImageTexture.create_from_image(image)  # primera corrida: aún no está importada


## El cuello de la camisa por detrás: Meshy lo pintó solo adelante y en la nuca dejó una línea blanca rota con motitas entre el saco y
## la piel. La malla es un cono (el cuello del saco, que sube angostándose hasta radio ~0.09) del que sale el cilindro del cuello (radio
## ~0.075): la camisa es una franja vertical sobre el cilindro, del cono hasta `_shirt_top` (≈1.6 cm), pareja de la nuca hasta la camisa
## de adelante (|ángulo| < SHIRT_MAX_ANGLE); en el cono lo claro pasa al paño y arriba de la franja la piel no se toca. La posición 3D de
## cada píxel sale de sus coordenadas baricéntricas en el triángulo UV.
const SHIRT_MAX_ANGLE := 125.0  # 0 = nuca, ±180 = garganta; más adelante ya es la camisa con su corbata
const NECK_RADIUS := 0.089  # del eje (x, z + 0.01): adentro es el cilindro del cuello, afuera el cono del saco
## Borde de arriba de la camisa (y) según el ángulo: el cono termina en la nuca a y≈1.61 y a los costados más abajo; adelante empalma
## con el blanco que ya trae la textura (hasta y≈1.56).
const SHIRT_TOP := [[0.0, 1.634], [45.0, 1.628], [75.0, 1.616], [100.0, 1.598], [125.0, 1.565]]
## Sobre la camisa, esta franja de piel se limpia: lo que no es piel (motitas grises y oscuras del borde roto) pasa al tono del cuello.
const SKIN_CLEAN := 0.016


func _shirt_top(angle: float) -> float:
	var a := absf(angle)
	for i in range(1, SHIRT_TOP.size()):
		if a <= SHIRT_TOP[i][0]:
			return lerpf(SHIRT_TOP[i - 1][1], SHIRT_TOP[i][1], inverse_lerp(SHIRT_TOP[i - 1][0], SHIRT_TOP[i][0], a))
	return SHIRT_TOP[-1][1]


func _paint_shirt_collar(image: Image, source: Image, verts: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, cloth: Color) -> int:
	var w := image.get_width()
	var h := image.get_height()
	# el blanco de la camisa de adelante (para que la franja de atrás sea la misma tela)
	var white := Color(0, 0, 0)
	var white_n := 0
	var done := PackedByteArray()
	done.resize(w * h)
	var jobs: Array = []  # [x, y, ángulo, alto sobre el borde del saco]
	for t in range(0, indices.size(), 3):
		var a3 := verts[indices[t]]
		var b3 := verts[indices[t + 1]]
		var c3 := verts[indices[t + 2]]
		var c := (a3 + b3 + c3) / 3.0
		if c.y < 1.53 or c.y > 1.66 or Vector2(c.x, c.z + 0.01).length() > 0.16:
			continue
		var p := [Vector2(uvs[indices[t]].x * w, uvs[indices[t]].y * h), Vector2(uvs[indices[t + 1]].x * w, uvs[indices[t + 1]].y * h),
			Vector2(uvs[indices[t + 2]].x * w, uvs[indices[t + 2]].y * h)]
		var center: Vector2 = (p[0] + p[1] + p[2]) / 3.0
		var grown := [p[0] + (p[0] - center).normalized() * 1.5, p[1] + (p[1] - center).normalized() * 1.5, p[2] + (p[2] - center).normalized() * 1.5]
		var lo := Vector2i(floori(minf(grown[0].x, minf(grown[1].x, grown[2].x))), floori(minf(grown[0].y, minf(grown[1].y, grown[2].y))))
		var hi := Vector2i(ceili(maxf(grown[0].x, maxf(grown[1].x, grown[2].x))), ceili(maxf(grown[0].y, maxf(grown[1].y, grown[2].y))))
		for y in range(maxi(lo.y, 0), mini(hi.y + 1, h)):
			for x in range(maxi(lo.x, 0), mini(hi.x + 1, w)):
				var q := Vector2(x + 0.5, y + 0.5)
				if done[y * w + x] == 1 or not Geometry2D.point_is_inside_triangle(q, grown[0], grown[1], grown[2]):
					continue
				done[y * w + x] = 1
				var bary := _barycentric(q, p[0], p[1], p[2])
				var pos := a3 * bary.x + b3 * bary.y + c3 * bary.z
				var angle := rad_to_deg(atan2(pos.x, -(pos.z + 0.01)))
				var col := source.get_pixel(x, y)
				if absf(angle) > SHIRT_MAX_ANGLE + 15.0 and col.s < 0.15 and col.v > 0.55 and pos.y < 1.565:
					white += col
					white_n += 1
				if absf(angle) <= SHIRT_MAX_ANGLE:
					jobs.append([x, y, angle, pos.y, Vector2(pos.x, pos.z + 0.01).length()])
	white = white / float(white_n) if white_n > 0 else Color(0.86, 0.87, 0.88)
	# el tono de la piel del cuello, justo arriba de la franja limpia (para tapar las motitas sin dejar un parche de otro color)
	var skin := Color(0, 0, 0)
	var skin_n := 0
	for job: Array in jobs:
		var col := source.get_pixel(job[0], job[1])
		var above: float = job[3] - _shirt_top(job[2])
		if above > SKIN_CLEAN and above < SKIN_CLEAN + 0.02 and job[4] < NECK_RADIUS and _is_skin(col):
			skin += col
			skin_n += 1
	skin = skin / float(skin_n) if skin_n > 0 else Color(0.85, 0.66, 0.56)
	var painted := 0
	for job: Array in jobs:
		var x: int = job[0]
		var y: int = job[1]
		var angle: float = job[2]
		var height: float = job[3]
		var radius: float = job[4]
		var top := _shirt_top(angle)
		if height >= top:
			var here := image.get_pixel(x, y)
			if height < top + SKIN_CLEAN and radius < NECK_RADIUS + 0.01 and here.v > 0.2 and not _is_skin(here):  # el pelo (oscuro) se queda
				image.set_pixel(x, y, skin)  # piel del cuello: sin las motitas del borde roto
				painted += 1
			continue  # piel del cuello (y nuca con su pelo)
		var fade := smoothstep(SHIRT_MAX_ANGLE, SHIRT_MAX_ANGLE - 12.0, absf(angle))  # se funde con la camisa de adelante
		var col := image.get_pixel(x, y)
		var on_neck := 1.0 - smoothstep(NECK_RADIUS - 0.003, NECK_RADIUS + 0.003, radius)
		# la camisa: algo en sombra abajo (el saco la tapa) y limpia arriba; su borde superior se funde 2 mm con la piel
		var shade := lerpf(0.8, 1.0, smoothstep(top - 0.02, top - 0.008, height))
		var shirt := Color(white.r * shade, white.g * shade, white.b * shade)
		var top_blend := 1.0 - smoothstep(top - 0.002, top, height)
		# en el cono lo claro pasa al paño (lo oscuro se queda); en el cuello, lo que no es camisa (el fundido de arriba) sigue siendo piel
		var base := col.lerp(cloth if col.v > 0.2 else col, 1.0 - on_neck)
		image.set_pixel(x, y, col.lerp(base.lerp(shirt, on_neck * top_blend), fade))
		painted += 1
	return painted


func _is_skin(col: Color) -> bool:
	return col.s >= 0.16 and col.v > 0.4 and (col.h < 0.12 or col.h > 0.95)


## Coordenadas baricéntricas de `q` en el triángulo (a, b, c), también fuera de él (el borde de 1.5 px).
func _barycentric(q: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := q - a
	var den := v0.x * v1.y - v1.x * v0.y
	if absf(den) < 1e-9:
		return Vector3(1.0, 0.0, 0.0)
	var v := (v2.x * v1.y - v1.x * v2.y) / den
	var u := (v0.x * v2.y - v2.x * v0.y) / den
	return Vector3(1.0 - v - u, v, u)


## ¿Al menos `share` de la ventana de radio `radius` alrededor de (x, y) es paño oscuro?
func _dark_share(image: Image, x: int, y: int, radius: int, share: float) -> bool:
	var dark := 0
	var total := 0
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var px := clampi(x + dx, 0, image.get_width() - 1)
			var py := clampi(y + dy, 0, image.get_height() - 1)
			total += 1
			if image.get_pixel(px, py).v < 0.2:
				dark += 1
	return float(dark) / float(total) >= share


## Todas las animaciones de la carpeta anims/ con el nombre de su archivo, los alias y, si falta, un "idle" parado.
func _animation_library(folder: String, idle_from: String, id := "", dst_rig := {}, loans := {}, own_bones := {}) -> AnimationLibrary:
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
		anim.loop_mode = Animation.LOOP_NONE if "jump" in key else Animation.LOOP_LINEAR  # el salto suena una vez
		if not dst_rig.is_empty() and loans.has(key) and loans[key] == sources[key]:
			var src_rig := _rig_info(scene)
			for t in range(anim.get_track_count() - 1, -1, -1):  # huesos que este esqueleto no tiene (dedos): fuera esas pistas
				if not (dst_rig["rests"] as Dictionary).has(str(anim.track_get_path(t)).get_slice(":", 1)):
					anim.remove_track(t)
			_retarget_hips(anim, src_rig, dst_rig)
			if not dst_rig.get("skip_rot", false):
				print("    %s: %d pistas de rotación pasadas al reposo de este esqueleto" % [key, _retarget_rotations(anim, src_rig, dst_rig)])
		if not own_bones.is_empty() and BORROWED_ANIMS.get(id, {}).has(key):  # prestada de otro esqueleto de Mixamo (el de Lucía trae dedos; el de Nash no)
			for t in range(anim.get_track_count() - 1, -1, -1):
				if not own_bones.has(str(anim.track_get_path(t)).get_slice(":", 1)):
					anim.remove_track(t)
		if "jump" in key:
			_raise_hips(anim, JUMP_HIPS_Y)  # el FBX del salto trae la cadera en el suelo (y = 0.008): el cuerpo se hundía
		_straighten_feet(anim)
		var damp: Array = (DAMPED_BONES.get(id, {}) as Dictionary).get(key, [])
		if not damp.is_empty():
			_damp_bones(anim, damp.slice(1), float(damp[0]), _rig_info(scene)["rests"])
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


## Acerca los brazos de una animación a la pose de reposo de otra (`idle_key`, su primer fotograma): `amount` 0 = como vino, 1 = brazos como en el reposo.
## El "Yelling Out" de Mixamo echa los brazos hacia atrás y deja las manos detrás de la cadera; así el cobrador grita con los brazos más cerca del cuerpo.
func _calm_arms(library: AnimationLibrary, key: String, idle_key: String, amount: float, side := "") -> void:
	if not library.has_animation(key) or not library.has_animation(idle_key):
		print("    (arm_calm: falta %s o %s)" % [key, idle_key])
		return
	var anim := library.get_animation(key)
	var idle := library.get_animation(idle_key)
	var calmed := 0
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var path := anim.track_get_path(t)
		var bone := str(path).get_slice(":", 1)
		var is_arm := bone.ends_with("Arm") or bone.ends_with("ForeArm") or bone.ends_with("Hand") or bone.ends_with("Shoulder")
		if side != "":  # solo un lado ("Left" / "Right"), con los dedos de su mano
			is_arm = bone.begins_with("mixamorig_" + side) and (is_arm or bone.begins_with("mixamorig_" + side + "Hand"))
		if not is_arm:
			continue
		var it := idle.find_track(path, Animation.TYPE_ROTATION_3D)
		if it < 0:
			continue
		var target: Quaternion = idle.track_get_key_value(it, 0)
		for k in anim.track_get_key_count(t):
			var value: Quaternion = anim.track_get_key_value(t, k)
			anim.track_set_key_value(t, k, value.slerp(target, amount).normalized())
		calmed += 1
	print("    %s: %d pistas de brazo%s acercadas al reposo (%.0f %%)" % [key, calmed, " " + side if side != "" else "", amount * 100.0])


## Altura de la cadera de pie (m), la de las caminatas de Mixamo de este esqueleto.
const JUMP_HIPS_Y := 0.95
## Giro (grados, sobre la vertical) con el que se endereza cada pie de Nash: sus pies miran ~17° hacia afuera en reposo.
const FOOT_STRAIGHTEN_DEG := 14.0
## Pistas de rotación de los pies -> corrección local (la llena `_build_character` con la pose de reposo; vacío = sin corrección).
var _foot_fix: Dictionary = {}


## Sube toda la pista de posición de la cadera para que su primer fotograma quede a `height`.
func _raise_hips(anim: Animation, height: float) -> void:
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D or not str(anim.track_get_path(t)).ends_with("mixamorig_Hips"):
			continue
		var delta: float = height - (anim.track_get_key_value(t, 0) as Vector3).y
		for k in anim.track_get_key_count(t):
			anim.track_set_key_value(t, k, (anim.track_get_key_value(t, k) as Vector3) + Vector3(0.0, delta, 0.0))


## Gira cada pie un poco hacia adentro (rotación local = G⁻¹·R·G con G la pose global de reposo del pie y R el giro vertical).
func _straighten_feet(anim: Animation) -> void:
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := str(anim.track_get_path(t)).get_slice(":", 1)
		if not _foot_fix.has(bone):
			continue
		var corr: Quaternion = _foot_fix[bone]
		for k in anim.track_get_key_count(t):
			anim.track_set_key_value(t, k, (anim.track_get_key_value(t, k) as Quaternion) * corr)


func _make_foot_fix(skeleton: Skeleton3D) -> Dictionary:
	var fix := {}
	for entry in [["mixamorig_LeftFoot", -1.0], ["mixamorig_RightFoot", 1.0]]:
		var bone := skeleton.find_bone(entry[0])
		if bone < 0:
			continue
		var g := skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
		var r := Quaternion(Vector3.UP, deg_to_rad(FOOT_STRAIGHTEN_DEG) * float(entry[1]))
		fix[entry[0]] = g.inverse() * r * g
	return fix


## Quita de `anim` todas las pistas de los huesos `bones`: ahí el modelo conserva la pose del esqueleto. Devuelve cuántas quitó.
func _damp_bones(anim: Animation, bones: Array, keep: float, rests: Dictionary) -> void:
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := str(anim.track_get_path(t)).get_slice(":", 1)
		if not bones.has(bone) or not rests.has(bone):
			continue
		var rest: Quaternion = rests[bone]
		for k in anim.track_get_key_count(t):
			anim.track_set_key_value(t, k, rest.slerp(anim.track_get_key_value(t, k) as Quaternion, keep).normalized())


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
	var rests := {}  # hueso -> rotación local de su pose de reposo
	for b in sk.get_bone_count():
		rests[sk.get_bone_name(b)] = sk.get_bone_rest(b).basis.get_rotation_quaternion()
	return {"hips": sk.get_bone_rest(hips).origin, "height": maxf(hips_y - low, 0.1), "rests": rests}


## La pista de posición de la cadera de una animación de otro esqueleto. Las animaciones de Mixamo miden la cadera desde los
## pies (y = 0) aunque el esqueleto esté desplazado (el de cobrador_3 está centrado en el OBJ): basta escalar por la altura de la cadera.
func _retarget_hips(anim: Animation, src: Dictionary, dst: Dictionary) -> void:
	var k: float = dst["height"] / src["height"]
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D or not str(anim.track_get_path(t)).ends_with("mixamorig_Hips"):
			continue
		for key in anim.track_get_key_count(t):
			anim.track_set_key_value(t, key, (anim.track_get_key_value(t, key) as Vector3) * k)


## Las rotaciones de una animación de Mixamo son absolutas (locales a cada hueso), así que solo sirven tal cual en un esqueleto con la
## misma pose de reposo. Si el del personaje que las recibe tiene otra (brazos en T o en A, muñecas giradas), los brazos y las manos
## salen torcidos al caminar. Se pasa cada rotación al reposo del destino: nueva = reposo_destino * reposo_origen^-1 * rotación.
func _retarget_rotations(anim: Animation, src: Dictionary, dst: Dictionary) -> int:
	var src_rests: Dictionary = src["rests"]
	var dst_rests: Dictionary = dst["rests"]
	var fixed := 0
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := str(anim.track_get_path(t)).get_slice(":", 1)
		if not src_rests.has(bone) or not dst_rests.has(bone):
			continue
		var from_rest: Quaternion = src_rests[bone]
		var to_rest: Quaternion = dst_rests[bone]
		var change := to_rest * from_rest.inverse()
		if change.angle_to(Quaternion.IDENTITY) < deg_to_rad(1.0):
			continue
		for key in anim.track_get_key_count(t):
			anim.track_set_key_value(t, key, (change * (anim.track_get_key_value(t, key) as Quaternion)).normalized())
		fixed += 1
	return fixed


func _build_npc_character(id: String, cfg: Dictionary) -> void:
	print("== NPC ", id)
	_hand_droop = float(cfg.get("hand_droop", HAND_DROOP_DEG))
	_hand_sweep = float(cfg.get("hand_sweep", 0.0))
	_hand_twist = float(cfg.get("hand_twist", 0.0))
	_hand_size = float(cfg.get("hand_size", HAND_SIZE))
	_closed_fist = bool(cfg.get("closed_fist", false))
	_hand_fat = float(cfg.get("hand_fat", 1.0))
	_hand_to_cuff = bool(cfg.get("hand_to_cuff", false))
	_hand_hires = bool(cfg.get("hand_hires", false))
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
	var hand_surface: ArrayMesh = null
	var head_surface: ArrayMesh = null  # cara y pelo con su textura original (cfg "head_texture"): el resto va en colores de vértice
	var mesh_path := folder + id + "_mesh.res"
	if base != null:
		if fallback != null:
			fallback.free()
		if cfg.get("head_texture", false):  # cabeza completa con su textura + cuerpo reducido, los dos con los pesos del FBX
			var fbx_parts := _split_head(body.mesh as ArrayMesh, cfg.get("head_y", 0.86))
			mesh = _simplify(fbx_parts["body"], cfg.get("max_tris", NPC_CHAR_MAX_TRIS))
			if cfg.get("fist_hands", false):  # manos nuevas como superficie aparte (la del cuerpo conserva su textura y sus pesos)
				var split := _split_fist_hands(mesh, base.get_node("Skeleton3D") as Skeleton3D, body.skin)
				mesh = split["body"]
				hand_surface = split["hands"]
			head_surface = fbx_parts["head"]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head_surface.surface_get_arrays(0))
			if hand_surface != null:
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, hand_surface.surface_get_arrays(0))
		else:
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
		if cfg.get("a_pose", false):  # el OBJ viene en pose A y el esqueleto de Mixamo en pose T: se suben los brazos antes de skinear
			var t_pose := ArrayMesh.new()
			t_pose.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pose_arms(obj_mesh.surface_get_arrays(0), -ARM_ANGLE, -ARM_ANGLE, T_POSE_ARM_Y - SHOULDER.y, T_POSE_REACH))
			obj_mesh = t_pose
		var simple: ArrayMesh
		if cfg.get("bake", false):
			var image := Image.load_from_file(ProjectSettings.globalize_path(folder + obj_file.get_basename() + ".png"))
			var body_source := obj_mesh
			if cfg.get("head_texture", false):  # la cabeza conserva todos sus triángulos y su textura: la cara se ve nítida
				var parts := _split_head(obj_mesh, cfg.get("head_y", 0.86))
				body_source = parts["body"]
				head_surface = parts["head"]
			simple = _bake_vertex_colors(body_source, image, cfg.get("max_tris", NPC_CHAR_MAX_TRIS))
		elif cfg.get("weld_uv", false):  # suelda solo lo que comparte punto y UV: la cara conserva su textura
			simple = _simplify_welded(obj_mesh, NPC_CHAR_MAX_TRIS, true)
		else:
			simple = _simplify(obj_mesh, NPC_CHAR_MAX_TRIS)
		if cfg.get("gear", "") != "":  # el chaleco sigue el cuerpo (colores de vértice), no una caja: naranja el minero, azul marino el vigilante
			simple = _tint_vest(simple, GUARD_NAVY if cfg["gear"] == "guard" else MINER_ORANGE)
		mesh = _auto_skin(simple, skeleton)
		if cfg.get("fist_hands", false):  # las manos de Meshy son palas planas: se cambian por manos simples (palma y pulgar)
			mesh = _fist_hands(mesh, skeleton)
		if head_surface != null:
			var head_skinned := _auto_skin(head_surface, skeleton)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head_skinned.surface_get_arrays(0))
		if cfg.get("gear", "") != "":  # casco o gorra (geometria con color por vertice) como ultima superficie, skineada igual
			var gear_mesh := ArrayMesh.new()
			var gear_arrays := _guard_gear(false, MINER_HELMET_LIFT) if cfg["gear"] == "guard" else _miner_gear(false, MINER_HELMET_LIFT)
			gear_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gear_arrays)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _auto_skin(gear_mesh, skeleton).surface_get_arrays(0))
		if head_surface == null:
			mesh = _save_mesh(mesh, mesh_path)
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
		if head_surface != null:  # materiales por superficie: colores de vértice en el cuerpo, la textura original en la cabeza
			var head_mat := StandardMaterial3D.new()
			head_mat.resource_name = id + "_head"
			head_mat.albedo_texture = load(folder + dir_name + "_head.jpg")
			head_mat.roughness = 0.9
			mesh.surface_set_material(0, mat)
			mesh.surface_set_material(1, head_mat)
			if cfg.get("gear", "") != "":  # el casco (media esfera) se ve por dentro y por fuera: su propio material sin descarte de caras
				_miner_material(mat)
				var gear_mat := StandardMaterial3D.new()
				gear_mat.resource_name = id + "_casco"
				gear_mat.vertex_color_use_as_albedo = true
				gear_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				gear_mat.roughness = 0.5
				if cfg["gear"] == "miner":  # como el casco de la multitud: se lee de noche (la gorra del vigilante, bajo techo, no brilla)
					gear_mat.emission_enabled = true
					gear_mat.emission = Color(0.55, 0.4, 0.2)
					gear_mat.emission_energy_multiplier = 0.5
				mesh.surface_set_material(2, gear_mat)
			_save_mesh(mesh, mesh_path)
		for i in variants.size():  # mallas con la ropa de otro color: el nivel las cambia sobre la misma piel y el mismo esqueleto
			var variant_mesh := _recolor_mesh(mesh, variants[i][0], variants[i][1])
			if head_surface != null:
				variant_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(1))
				variant_mesh.surface_set_material(0, mat)
				var variant_head := (mesh.surface_get_material(1) as StandardMaterial3D).duplicate() as StandardMaterial3D
				variant_head.albedo_texture = load(folder + dir_name + "_head_%d.jpg" % (i + 1))
				variant_mesh.surface_set_material(1, variant_head)
			_save_mesh(variant_mesh, folder + id + "_mesh_%d.res" % (i + 1))
	else:
		mat.albedo_texture = load(folder + dir_name + "_albedo.png")
		if head_surface != null:  # cuerpo con su textura de 512 px y cabeza con la original (FBX con skin)
			var head_mat2 := StandardMaterial3D.new()
			head_mat2.resource_name = id + "_head"
			head_mat2.albedo_texture = load(folder + dir_name + "_head.jpg")
			head_mat2.roughness = 0.9
			mat.roughness = 0.9
			mesh.surface_set_material(0, mat)
			mesh.surface_set_material(1, head_mat2)
			if hand_surface != null:
				var hand_mat := StandardMaterial3D.new()
				hand_mat.resource_name = id + "_hands"
				hand_mat.vertex_color_use_as_albedo = true
				hand_mat.vertex_color_is_srgb = true
				hand_mat.roughness = 0.9
				mesh.surface_set_material(2, hand_mat)
			_save_mesh(mesh, mesh_path)
	mat.roughness = 0.9
	body.mesh = mesh
	if head_surface == null:
		body.material_override = mat
	body.name = "Body"
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rig := _rig_info(base)
	rig["skip_rot"] = cfg.get("keep_rotations", false)  # las rotaciones prestadas ya sirven tal cual (ver NPC_CHARACTERS)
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
	var library := _animation_library(folder, cfg.get("idle_from", "yelling"), id, rig, loans)
	if cfg.has("arm_calm"):
		for key: String in cfg["arm_calm"]:
			_calm_arms(library, key, "breathing_idle", float(cfg["arm_calm"][key]))
	player.add_animation_library("", library)
	_save_scene(root, OUT_DIR + "npc_" + id + ".scn")


## Separa la cabeza (los triángulos cuyo centro queda por encima de `frac` de la altura: de la barbilla para arriba) del resto. Cada
## parte conserva sus vértices, normales y UV originales.
func _split_head(source: ArrayMesh, frac: float) -> Dictionary:
	var arrays := source.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var low := INF
	var high := -INF
	for v in verts:
		low = minf(low, v.y)
		high = maxf(high, v.y)
	var cut := low + (high - low) * frac
	var head_indices := PackedInt32Array()
	var body_indices := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var centroid_y := (verts[indices[t]].y + verts[indices[t + 1]].y + verts[indices[t + 2]].y) / 3.0
		var target := head_indices if centroid_y >= cut else body_indices
		target.append_array([indices[t], indices[t + 1], indices[t + 2]])
	print("    cabeza: %d triángulos sobre y = %.2f (cuerpo: %d)" % [head_indices.size() / 3, cut, body_indices.size() / 3])
	return {"head": _compact(arrays, head_indices), "body": _compact(arrays, body_indices)}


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


## Dónde está un hueso en el espacio de la malla: en la pose de enlace del Skin (FBX con skin: la malla puede estar en otra pose que el
## reposo del esqueleto) o, si no hay, en su reposo.
func _bone_origin(skeleton: Skeleton3D, binds: Dictionary, bone: int) -> Vector3:
	if binds.has(bone):
		return (binds[bone] as Transform3D).origin
	return skeleton.get_bone_global_rest(bone).origin


## Cambia las manos de una malla con textura por las manos simples de `_fist_hands`, pero como superficie aparte: el cuerpo conserva sus UV
## (sin las manos originales) y las manos nuevas van con colores de vértice. Devuelve {"body", "hands"}.
func _split_fist_hands(source: ArrayMesh, skeleton: Skeleton3D, skin: Skin) -> Dictionary:
	var arrays := source.surface_get_arrays(0)
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var tinted := arrays.duplicate()
	var per_vertex: int = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() / count
	if per_vertex != 4:  # el FBX trae 8 influencias por vértice: para armar las manos se usan las 4 mayores (el cuerpo conserva las suyas)
		var old_bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
		var old_weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
		var new_bones := PackedInt32Array()
		var new_weights := PackedFloat32Array()
		new_bones.resize(count * 4)
		new_weights.resize(count * 4)
		for v in count:
			var order: Array[int] = []
			for k in per_vertex:
				order.append(k)
			order.sort_custom(func(x: int, y: int) -> bool: return old_weights[v * per_vertex + x] > old_weights[v * per_vertex + y])
			var total := 0.0
			for k in 4:
				total += old_weights[v * per_vertex + order[k]]
			for k in 4:
				new_bones[v * 4 + k] = old_bones[v * per_vertex + order[k]]
				new_weights[v * 4 + k] = old_weights[v * per_vertex + order[k]] / maxf(total, 0.0001)
		tinted[Mesh.ARRAY_BONES] = new_bones
		tinted[Mesh.ARRAY_WEIGHTS] = new_weights
	var colors := PackedColorArray()
	colors.resize(count)
	colors.fill(Color(0.57, 0.42, 0.365))  # tono de piel de partida (_fist_hands lo apaga un poco)
	tinted[Mesh.ARRAY_COLOR] = colors
	var tinted_mesh := ArrayMesh.new()
	tinted_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tinted)
	var binds := {}
	var bind_of_bone := {}
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		if bone >= 0:
			binds[bone] = skin.get_bind_pose(i).affine_inverse()
			bind_of_bone[bone] = i
	var result := _fist_hands(tinted_mesh, skeleton, binds).surface_get_arrays(0)
	var result_bones := result[Mesh.ARRAY_BONES] as PackedInt32Array
	for v in range(count, result_bones.size() / 4):  # los huesos del Skin van por índice de enlace, no por índice del esqueleto
		for k in 2:  # mano y antebrazo
			result_bones[v * 4 + k] = bind_of_bone.get(result_bones[v * 4 + k], result_bones[v * 4 + k])
	result[Mesh.ARRAY_BONES] = result_bones
	var indices := result[Mesh.ARRAY_INDEX] as PackedInt32Array
	var body_indices := PackedInt32Array()
	var hand_indices := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var target := hand_indices if indices[t] >= count else body_indices
		target.append_array([indices[t], indices[t + 1], indices[t + 2]])
	return {"body": _compact(arrays, body_indices), "hands": _compact(result, hand_indices)}


## Cambia las manos de la malla por una mano simple por lado. Las manos de Meshy son palas planas con los dedos fundidos (y a veces el
## hueso de la muñeca queda lejos de donde la malla tiene la mano). Se quita todo lo que pasa del plano de la muñeca (en la T-pose los
## brazos van por X) y se arma ahí una palma, cuatro dedos y un pulgar achatados, pegados 100 % al hueso de la mano. Los puños de la
## chamarra (antes de la muñeca) no se tocan. El color es el de la piel de la mano original (o el de sus guantes si no hay piel).
## Caída de la mano hacia la palma (grados) y tamaño respecto de la mano de 1.78 m de estatura (las de Meshy salían grandes).
const HAND_DROOP_DEG := 16.0
const HAND_SIZE := 0.88
## La caída del personaje que se está armando (cfg "hand_droop" de NPC_CHARACTERS; si falta, HAND_DROOP_DEG).
var _hand_droop := HAND_DROOP_DEG
## Inclinación de la mano hacia la espalda (grados; cfg "hand_sweep").
var _hand_sweep := 0.0
## Giro de la mano sobre su largo (grados; cfg "hand_twist"): con el brazo colgando la palma tiene que mirar al muslo, no hacia atrás.
var _hand_twist := 0.0
## Mano cerrada en puño (cfg "closed_fist"): la malla no tiene huesos de los dedos, así que la mano es una sola forma para todas las animaciones. Quien levanta
## el puño (el Fist Pump de los mineros) con la mano abierta muestra una paleta plana; un puño se ve bien arriba y también colgando.
var _closed_fist := false
## Tamaño de la mano (cfg "hand_size"; si falta, HAND_SIZE).
var _hand_size := HAND_SIZE
## Grosor de palma y dedos (cfg "hand_fat"; 1 = como siempre), centrar la mano en el puño de la manga (cfg "hand_to_cuff": la malla del
## personaje puede tener la manga ancha y lejos del hueso de la muñeca: sin esto la mano asoma por un costado) y malla más fina (cfg "hand_hires").
var _hand_fat := 1.0
var _hand_to_cuff := false
var _hand_hires := false


func _fist_hands(skinned: ArrayMesh, skeleton: Skeleton3D, binds: Dictionary = {}) -> ArrayMesh:
	var arrays := skinned.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var colors := arrays[Mesh.ARRAY_COLOR] as PackedColorArray
	var bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
	var weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
	var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var hand_bones: Array[int] = []
	for b in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(b)
		if bone_name.ends_with("LeftHand") or bone_name.ends_with("RightHand"):
			hand_bones.append(b)
	# tamaño de la mano según la estatura (el hueso de la cabeza está a ~92 % de la altura); las medidas de abajo son de 1.78 m
	var hand_scale := _hand_size
	var head_bone := -1
	var toe_bone := -1
	for b in skeleton.get_bone_count():
		if skeleton.get_bone_name(b).ends_with("Head"):
			head_bone = b
		elif skeleton.get_bone_name(b).ends_with("ToeBase"):
			toe_bone = b
	if head_bone >= 0 and toe_bone >= 0:  # de la punta del pie a la cabeza (algunos esqueletos tienen el origen en la cadera)
		var height := (_bone_origin(skeleton, binds, head_bone).y - _bone_origin(skeleton, binds, toe_bone).y) / 0.89
		hand_scale = clampf(height / 1.78, 0.8, 1.05) * _hand_size
		print("    manos: estatura %.2f m, escala %.2f" % [height, hand_scale])
	var is_hand := PackedByteArray()
	is_hand.resize(verts.size())
	var owner_of := PackedInt32Array()  # a qué mano pertenece cada vértice quitado
	owner_of.resize(verts.size())
	var hand_dir := {}  # hueso de la mano -> hacia dónde van los dedos
	for hb in hand_bones:
		var wrist := _bone_origin(skeleton, binds, hb)
		var dir := Vector3(signf(wrist.x), 0, 0)
		for child in skeleton.get_bone_children(hb):
			if "Middle1" in skeleton.get_bone_name(child):
				dir = (_bone_origin(skeleton, binds, child) - wrist).normalized()
		var elbow := skeleton.get_bone_parent(hb)
		if elbow >= 0:  # la mano sigue el eje del antebrazo (con los brazos algo caídos el dedo medio se desvía hacia afuera)
			dir = (wrist - _bone_origin(skeleton, binds, elbow)).normalized()
		hand_dir[hb] = dir
		for v in verts.size():
			var d := verts[v] - wrist
			if signf(verts[v].x) == signf(wrist.x) and d.dot(dir) > 0.0 and absf(d.y) < 0.22 and absf(d.z) < 0.22 and absf(d.x) < 0.4:
				is_hand[v] = 1
				owner_of[v] = hb
	var kept := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		if is_hand[indices[t]] == 1 or is_hand[indices[t + 1]] == 1 or is_hand[indices[t + 2]] == 1:
			continue
		kept.append_array([indices[t], indices[t + 1], indices[t + 2]])
	var out_verts := verts.duplicate()
	var out_normals := normals.duplicate()
	var out_colors := colors.duplicate()
	var out_bones := bones.duplicate()
	var out_weights := weights.duplicate()
	for hb in hand_bones:
		var skin := Color(0, 0, 0, 0)
		var skin_n := 0
		var all := Color(0, 0, 0, 0)
		var all_n := 0
		for v in verts.size():
			if is_hand[v] == 1 and owner_of[v] == hb:
				all += colors[v]
				all_n += 1
				if colors[v].r > 0.25 and colors[v].r - colors[v].b > 0.07:
					skin += colors[v]
					skin_n += 1
		var tint := Color(0.62, 0.45, 0.35)
		if skin_n > all_n * 0.3 and skin_n > 0:
			tint = skin / float(skin_n)
		elif all_n > 0:
			tint = all / float(all_n)  # guantes u otra tela
		tint.a = 1.0
		tint = tint.lerp(Color(0.40, 0.27, 0.22), 0.3)  # un poco más apagada, cerca del tono de la cara
		var wrist := _bone_origin(skeleton, binds, hb)
		var forearm := skeleton.get_bone_parent(hb)
		var f: Vector3 = hand_dir[hb]  # hacia donde apuntan los dedos
		# un poco caída hacia la palma: con el brazo colgando la mano queda junto al muslo y no abierta hacia afuera
		var droop_axis := f.cross(Vector3.DOWN)
		if droop_axis.length() > 0.01:
			f = f.rotated(droop_axis.normalized(), deg_to_rad(_hand_droop))
		# y un poco hacia la espalda (Mixamo mira a +Z): al caminar la mano cuelga en diagonal hacia atrás, no hacia adelante
		var sweep_axis := f.cross(Vector3.FORWARD)
		if _hand_sweep != 0.0 and sweep_axis.length() > 0.01:
			f = f.rotated(sweep_axis.normalized(), deg_to_rad(_hand_sweep))
		var side := (Vector3.BACK - f * Vector3.BACK.dot(f)).normalized()  # hacia el pulgar (al frente en la T-pose, palmas abajo)
		var palm := (Vector3.DOWN - f * Vector3.DOWN.dot(f) - side * Vector3.DOWN.dot(side)).normalized()  # hacia la palma
		if _hand_twist != 0.0:  # (el mismo sentido en las dos manos: espejado según el lado)
			var twist := deg_to_rad(_hand_twist) * signf(wrist.x)
			side = side.rotated(f, twist)
			palm = palm.rotated(f, twist)
		# el puño de la manga puede terminar antes que el hueso de la muñeca (la malla de Meshy): la palma arranca ahí para no dejar hueco
		var cuff := -0.05
		for v in verts.size():
			if is_hand[v] == 1 or signf(verts[v].x) != signf(wrist.x):
				continue
			var d := verts[v] - wrist
			var along := d.dot(f)
			if along < -0.001 and along > cuff and (d - f * along).length() < 0.1:
				cuff = along
		print("    manga termina a %.3f m de la muñeca" % cuff)
		var cuff_shift := Vector3.ZERO  # de la muñeca al centro del puño de la manga (perpendicular al antebrazo)
		if _hand_to_cuff:
			var ring := Vector3.ZERO
			var ring_n := 0
			for v in verts.size():
				if is_hand[v] == 1 or signf(verts[v].x) != signf(wrist.x):
					continue
				var d := verts[v] - wrist
				var along := d.dot(f)
				var perp := d - f * along
				if along < 0.0 and along > cuff - 0.05 and perp.length() < 0.14:
					ring += perp
					ring_n += 1
			if ring_n > 0:
				cuff_shift = (ring / float(ring_n)).limit_length(0.06)
			print("    puño: centro a %.3f m del hueso (%d vértices)" % [cuff_shift.length(), ring_n])
		var base := wrist + f * (minf(cuff, -0.02) - 0.03)  # y se mete un poco en la manga
		var reach := (wrist + f * 0.085 - base).length()  # la palma llega hasta donde antes
		# cada pieza: [centro, eje largo, eje lateral, medio largo, medio ancho, medio grueso]; las piezas son elipsoides
		var parts: Array = [[base + f * reach * 0.5, f, side, reach * 0.5, 0.042, 0.027 if _closed_fist else 0.019]]  # palma
		# muñeca: un tapón que entra 7 cm en la manga; al doblar la muñeca no queda hueco entre la manga y la mano
		if _hand_to_cuff:  # con la mano centrada en el puño el tapón largo asomaba por el costado de la manga: uno corto, más al fondo
			parts.append([wrist + f * -0.02, f, side, 0.04, 0.026, 0.022])
		else:
			parts.append([wrist + f * -0.035, f, side, 0.06, 0.03, 0.024])
		if _closed_fist:
			_add_closed_fist(parts, wrist, f, side, palm)
		# dedos (índice a meñique): posición lateral, largo, apertura hacia afuera. Cada uno son dos falanges que se curvan hacia la palma
		for finger: Array in ([] if _closed_fist else [[0.032, 0.086, 0.03], [0.011, 0.096, 0.0], [-0.010, 0.088, -0.025], [-0.030, 0.070, -0.055]]):
			var origin: Vector3 = wrist + f * 0.062 + side * float(finger[0])  # nacen dentro de la palma (antes asomaban sueltos en su punta)
			var total: float = float(finger[1]) + 0.017
			var spread: float = finger[2]
			for phalanx in 2:
				var curl := deg_to_rad(10.0 if phalanx == 0 else 32.0)
				var run := total * (0.56 if phalanx == 0 else 0.44)
				var dir := ((f * cos(spread) + side * sin(spread)) * cos(curl) + palm * sin(curl)).normalized()
				var lateral := (side - dir * side.dot(dir)).normalized()
				parts.append([origin + dir * run * 0.5, dir, lateral, run * 0.5 + 0.016, 0.0122, 0.0114])  # las falanges se solapan: dedos continuos
				origin += dir * run
		# pulgar: sale del lado de la palma, abierto hacia el frente, con la punta doblada hacia los dedos
		var thumb_origin := wrist + f * 0.01 + side * 0.022 + palm * 0.004  # dentro del borde de la palma
		for segment in (0 if _closed_fist else 2):
			var run := 0.046 if segment == 0 else 0.038
			var dir := (f * 0.67 + side * 0.55 + palm * 0.1).normalized() if segment == 0 else (f * 0.9 + side * 0.35 + palm * 0.25).normalized()
			var lateral := (palm - dir * palm.dot(dir)).normalized()
			parts.append([thumb_origin + dir * run * 0.5, dir, lateral, run * 0.5 + 0.005, 0.0125, 0.0115])
			thumb_origin += dir * run
		for part: Array in parts:  # todo a la escala del personaje, desde la muñeca
			part[0] = wrist + ((part[0] as Vector3) - wrist) * hand_scale + cuff_shift
			part[3] = float(part[3]) * hand_scale
			part[4] = float(part[4]) * hand_scale * _hand_fat
			part[5] = float(part[5]) * hand_scale * _hand_fat
			var center: Vector3 = part[0]
			var ax: Vector3 = part[1]
			var ay: Vector3 = part[2]
			var az := ax.cross(ay).normalized()
			ay = az.cross(ax).normalized()
			var half_len: float = part[3]
			var half_wide: float = part[4]
			var half_thick: float = part[5]
			var base_index := out_verts.size()
			var lat := 9 if _hand_hires else 6
			var lon := 12 if _hand_hires else 8
			for i in lat + 1:
				var theta := PI * float(i) / lat
				for j in lon:
					var phi := TAU * float(j) / lon
					var unit := Vector3(cos(theta), sin(theta) * cos(phi), sin(theta) * sin(phi))  # x = largo, y = ancho, z = grueso
					# más cuadrada que un elipsoide (la palma no parece un plato)
					var boxy := Vector3(signf(unit.x) * pow(absf(unit.x), 0.8), signf(unit.y) * pow(absf(unit.y), 0.6), signf(unit.z) * pow(absf(unit.z), 0.6))
					out_verts.append(center + ax * boxy.x * half_len + ay * boxy.y * half_wide + az * boxy.z * half_thick)
					out_normals.append((ax * unit.x / half_len + ay * unit.y / half_wide + az * unit.z / half_thick).normalized())
					out_colors.append(tint)
					# lo que entra en la manga se reparte con el antebrazo (sigue a la manga); de la muñeca en adelante, solo la mano
					var hand_w := smoothstep(-0.07, 0.015, (out_verts[out_verts.size() - 1] - wrist).dot(f)) if forearm >= 0 else 1.0
					out_bones.append_array([hb, maxi(forearm, 0), 0, 0])
					out_weights.append_array([hand_w, 1.0 - hand_w, 0.0, 0.0])
			for i in lat:
				for j in lon:
					var va := base_index + i * lon + j
					var vb := base_index + i * lon + (j + 1) % lon
					var vc := base_index + (i + 1) * lon + j
					var vd := base_index + (i + 1) * lon + (j + 1) % lon
					kept.append_array([va, vb, vc, vb, vd, vc])  # sentido horario: cara exterior hacia afuera
	var result_arrays := arrays.duplicate()
	for stale in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:  # no se extienden con la mano nueva
		result_arrays[stale] = null
	result_arrays[Mesh.ARRAY_VERTEX] = out_verts
	result_arrays[Mesh.ARRAY_NORMAL] = out_normals
	result_arrays[Mesh.ARRAY_COLOR] = out_colors
	result_arrays[Mesh.ARRAY_BONES] = out_bones
	result_arrays[Mesh.ARRAY_WEIGHTS] = out_weights
	result_arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result_arrays)
	print("    manos simples: %d vértices de las manos originales reemplazados" % is_hand.count(1))
	return mesh


## Puño cerrado: cuatro dedos que salen de los nudillos, bajan hacia la palma y vuelven hacia la muñeca, y el pulgar cruzado por delante de ellos.
func _add_closed_fist(parts: Array, wrist: Vector3, f: Vector3, side: Vector3, palm: Vector3) -> void:
	for across: float in [0.031, 0.0105, -0.0105, -0.030]:  # índice a meñique
		var origin: Vector3 = wrist + f * 0.08 + side * across - palm * 0.016
		for segment: Array in [[f * 0.42 + palm * 0.9, 0.05], [palm * 0.42 - f * 0.9, 0.036]]:
			var dir := (segment[0] as Vector3).normalized()
			var run := float(segment[1])
			parts.append([origin + dir * run * 0.5, dir, (side - dir * side.dot(dir)).normalized(), run * 0.5 + 0.012, 0.0122, 0.0118])
			origin += dir * run
	var thumb := wrist + f * 0.03 + side * 0.034 + palm * 0.02
	for segment: Array in [[f * 0.7 + palm * 0.65 + side * 0.08, 0.042], [side * -0.9 + f * 0.32 + palm * 0.28, 0.04]]:
		var dir := (segment[0] as Vector3).normalized()
		var run := float(segment[1])
		parts.append([thumb + dir * run * 0.5, dir, (palm - dir * palm.dot(dir)).normalized(), run * 0.5 + 0.007, 0.0135, 0.0125])
		thumb += dir * run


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
	# hueso -> su mano (la propia mano o el hueso de un dedo cuelga de ella); -1 si no es de la mano
	var hand_bone := PackedInt32Array()
	hand_bone.resize(count)
	for b in count:
		hand_bone[b] = -1
		var cursor := b
		while cursor >= 0:
			var cursor_name := skeleton.get_bone_name(cursor)
			if cursor_name.ends_with("LeftHand") or cursor_name.ends_with("RightHand"):
				hand_bone[b] = cursor
				break
			cursor = skeleton.get_bone_parent(cursor)
	var hand_along := {}  # hueso de la mano -> hacia dónde van los dedos (hacia el nudillo del dedo medio)
	for b in count:
		if hand_bone[b] == b:
			var dir := Vector3.RIGHT
			for child in skeleton.get_bone_children(b):
				if "Middle1" in skeleton.get_bone_name(child):
					dir = (skeleton.get_bone_global_rest(child).origin - skeleton.get_bone_global_rest(b).origin).normalized()
			hand_along[b] = dir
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
		# Manos rígidas: lo que queda más cerca de la mano o de un dedo va 100 % a la mano. Con pesos repartidos entre los dedos de
		# Mixamo los dedos se retuercen en picos (la mano "se bugea"); así la mano se mueve entera, como un guante.
		# En la muñeca el paso del antebrazo a la mano es gradual (el puño de la chamarra se dobla con las dos, sin abrirse).
		var hand := hand_bone[best_b[0]]
		var hand_blend := 1.0
		if hand >= 0:
			var reach := (v - skeleton.get_bone_global_rest(hand).origin).dot(hand_along[hand])
			hand_blend = clampf((reach + 0.05) / 0.09, 0.0, 1.0)
			var forearm := skeleton.get_bone_parent(hand)
			best_b = [hand, forearm, hand, hand]
			best_d = [0.01, 0.01, INF, INF]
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
		if hand >= 0:
			weights[vi * 4] = hand_blend
			weights[vi * 4 + 1] = 1.0 - hand_blend
			weights[vi * 4 + 2] = 0.0
			weights[vi * 4 + 3] = 0.0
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
	if id == "taxi":
		_add_dusty_glass(root)
	_save_scene(root, OUT_DIR + id + ".scn")


## Vidrios del taxi: la malla de Meshy no los trae (las ventanas son huecos). Cinco paneles translúcidos, grisáceos y empolvados (polvo
## en manchas, chorreaduras de lluvia más limpias y grano), a ras de los marcos, en el marco de `root` (el largo real, frente a -Z).
func _add_dusty_glass(root: Node3D) -> void:
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 4338
	noise.frequency = 0.035
	var grain := FastNoiseLite.new()
	grain.seed = 77
	grain.frequency = 0.6
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var streaks: Array[Vector3] = []  # x, ancho, largo de cada chorreadura (más limpia)
	for i in 16:
		streaks.append(Vector3(rng.randf_range(0.0, 256.0), rng.randf_range(1.5, 4.5), rng.randf_range(60.0, 220.0)))
	for y in 256:
		for x in 256:
			var dust := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := 0.10 + dust * 0.12 + grain.get_noise_2d(x, y) * 0.03  # vidrio claro: se ve el interior
			for s in streaks:
				if absf(x - s.x - sin(y * 0.05 + s.x) * 1.5) < s.y and y < s.z:
					a *= 0.45
			a += clampf(float(y) / 256.0 - 0.8, 0.0, 0.2) * 0.35  # el polvo se junta abajo
			a += clampf(0.12 - float(y) / 256.0, 0.0, 0.12) * 1.6  # franja tintada arriba
			var tone := Color(0.20, 0.25, 0.28).lerp(Color(0.38, 0.35, 0.30), dust * 0.6)  # gris azulado con un velo pardo
			image.set_pixel(x, y, Color(tone.r, tone.g, tone.b, clampf(a, 0.06, 0.45)))
	var mat := StandardMaterial3D.new()
	mat.resource_name = "vidrio_empolvado"
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.12  # brillo de vidrio (reflejos de las luces) bajo un velo leve de polvo
	mat.metallic_specular = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [a, b, c, d]: esquinas de cada panel (a-b abajo, c-d arriba); x se espeja en los laterales
	var panels := [
		# laterales inclinados hacia adentro (el techo es más angosto que la cintura: x 0.77 abajo -> 0.62 arriba), uno por ventana:
		# el vidrio no cruza los pilares (medidas tomadas de la silueta del modelo: puerta delantera, puerta trasera y ventana de carga)
		[Vector3(-0.77, 0.99, -0.78), Vector3(-0.77, 0.99, 0.10), Vector3(-0.62, 1.45, 0.10), Vector3(-0.62, 1.45, -0.46)],  # puerta delantera izq.
		[Vector3(0.77, 0.99, -0.78), Vector3(0.77, 0.99, 0.10), Vector3(0.62, 1.45, 0.10), Vector3(0.62, 1.45, -0.46)],  # puerta delantera der.
		[Vector3(-0.77, 0.99, 0.17), Vector3(-0.77, 0.99, 0.98), Vector3(-0.62, 1.45, 0.98), Vector3(-0.62, 1.45, 0.17)],  # puerta trasera izq.
		[Vector3(0.77, 0.99, 0.17), Vector3(0.77, 0.99, 0.98), Vector3(0.62, 1.45, 0.98), Vector3(0.62, 1.45, 0.17)],  # puerta trasera der.
		[Vector3(-0.77, 1.00, 1.05), Vector3(-0.76, 1.00, 1.84), Vector3(-0.62, 1.42, 1.62), Vector3(-0.62, 1.42, 1.05)],  # ventana de carga izq.
		[Vector3(0.77, 1.00, 1.05), Vector3(0.76, 1.00, 1.84), Vector3(0.62, 1.42, 1.62), Vector3(0.62, 1.42, 1.05)],  # ventana de carga der.
		[Vector3(-0.66, 1.03, -0.93), Vector3(0.66, 1.03, -0.93), Vector3(0.58, 1.50, -0.36), Vector3(-0.58, 1.50, -0.36)],  # parabrisas
		[Vector3(-0.68, 1.12, 1.90), Vector3(0.68, 1.12, 1.90), Vector3(0.58, 1.45, 1.58), Vector3(-0.58, 1.45, 1.58)],  # luneta
	]
	for p: Array in panels:
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for i in tri:
				st.set_uv(uvs[i])
				st.add_vertex(p[i])
	st.generate_normals()
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	glass.mesh = st.commit()
	glass.material_override = mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)


# ----------------------------------------------------------------------
# Mineros y vigilante (un OBJ sin esqueleto)
# ----------------------------------------------------------------------

func _build_miners() -> void:
	print("== mineros")
	var source := load(NPC_DIR + NPC_SOURCE + ".obj") as ArrayMesh
	# los de la multitud: colores de vértice horneados de la textura y el chaleco pintado sobre el torso (como el minero animado, que
	# se mezcla con ellos), solo el casco como geometría aparte
	var full := Image.load_from_file(ProjectSettings.globalize_path(NPC_DIR + NPC_SOURCE + ".png"))
	var arrays := _tint_vest(_bake_vertex_colors(source, full, NPC_MAX_TRIS), MINER_ORANGE).surface_get_arrays(0)
	var head := _crowd_head(source, full)
	arrays = _without_head(arrays, float(head["cut"]))
	var crowd_mat := StandardMaterial3D.new()
	crowd_mat.resource_name = "minero"
	_miner_material(crowd_mat)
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
	gear_mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # el casco es media esfera: sin caras perdidas
	gear_mat.emission_enabled = true  # el casco y el chaleco se leen de noche aunque la luz sea poca
	gear_mat.emission = Color(0.55, 0.4, 0.2)
	gear_mat.emission_energy_multiplier = 0.5
	# pose: ángulo del brazo +X y del -X (el del -X es el espejo: gira al revés)
	var poses := {"relaxed": [ARM_DOWN, ARM_DOWN], "fist": [ARM_UP, ARM_DOWN], "cheer": [ARM_UP, ARM_UP]}
	var head_texture := ImageTexture.create_from_image(head["image"])
	for pose: String in poses:
		var head_mat := StandardMaterial3D.new()  # cada pose con su tono de piel: la multitud no parece hecha de un solo hombre
		head_mat.resource_name = "minero_cabeza"
		head_mat.albedo_texture = head_texture
		head_mat.albedo_color = CROWD_SKIN[pose]
		head_mat.roughness = 0.8
		head_mat.emission_enabled = true
		head_mat.emission_texture = head_texture
		head_mat.emission_energy_multiplier = 0.32  # que la cara se lea de noche, como el casco
		_save_npc_mesh("minero_%s_mesh.res" % pose, _pose_arms(arrays, poses[pose][0], poses[pose][1]), _miner_gear(false, MINER_HELMET_LIFT), crowd_mat, gear_mat, head["arrays"], head_mat)
	# el vigilante es uno solo y se ve de cerca: malla detallada (con sus costuras)
	var detail := _simplify(source, 20000).surface_get_arrays(0)
	_save_npc_mesh("vigilante_mesh.res", _pose_arms(detail, ARM_DOWN, ARM_DOWN), _guard_gear(), body_mat, gear_mat)
	print("build_miners: listo")


func _save_npc_mesh(file: String, body: Array, gear: Array, body_mat: Material, gear_mat: Material, head: Array = [], head_mat: Material = null) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body)
	mesh.surface_set_material(0, body_mat)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gear)
	mesh.surface_set_material(1, gear_mat)
	var tris: int = (body[Mesh.ARRAY_INDEX].size() + gear[Mesh.ARRAY_INDEX].size()) / 3
	if not head.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head)
		mesh.surface_set_material(2, head_mat)
		tris += head[Mesh.ARRAY_INDEX].size() / 3
	_save_mesh(mesh, NPC_DIR + file)
	print("    %s: %d triángulos" % [file, tris])


## La cara de la multitud. La cabeza de Meshy (con su textura) pesa ~3 500 triángulos y son cientos de mineros, y su atlas de islas sueltas no se deja
## reducir. Así que se hornea: la cabeza detallada se envuelve en un cilindro alrededor de su eje y se pinta en una textura (el punto más externo gana),
## y esa textura va sobre una cabeza de ~700 triángulos. La cara sigue siendo la original, con una fracción del peso.
const CROWD_HEAD_FRAC := 0.83  # de la base del cuello para arriba
const CROWD_HEAD_TRIS := 700
const CROWD_HEAD_TEXTURE := Vector2i(1024, 512)
const CROWD_SKIN := {"relaxed": Color(1.0, 1.0, 1.0), "fist": Color(0.84, 0.78, 0.74), "cheer": Color(0.93, 0.88, 0.82)}
func _crowd_head(source: ArrayMesh, full: Image) -> Dictionary:
	var detailed: ArrayMesh = _split_head(source, CROWD_HEAD_FRAC)["head"]
	var arrays := detailed.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	var axis := Vector2(box.get_center().x, box.get_center().z)
	var span := Vector2(box.position.y, box.end.y)
	var image := _bake_cylinder(arrays, full, axis, span)
	var low := _simplify_welded(detailed, CROWD_HEAD_TRIS).surface_get_arrays(0)
	return {"arrays": _cylinder_uv(low, axis, span), "image": image, "cut": span.x}


## Dónde cae un punto en el cilindro: x = vuelta (0-1, la cara al centro y la costura en la nuca), y = altura (0 arriba, 1 abajo), z = distancia al eje.
func _cylinder_point(v: Vector3, axis: Vector2, span: Vector2) -> Vector3:
	var dx := v.x - axis.x
	var dz := v.z - axis.y
	return Vector3(atan2(dx, dz) / TAU + 0.5, (span.y - v.y) / (span.y - span.x), sqrt(dx * dx + dz * dz))


## Un triángulo que cruza la costura de la nuca: los puntos del otro lado siguen de largo más allá de 1 (la textura se repite).
func _unwrap(a: Vector3, b: Vector3, c: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = [a, b, c]
	if maxf(a.x, maxf(b.x, c.x)) - minf(a.x, minf(b.x, c.x)) > 0.5:
		for k in 3:
			if out[k].x < 0.5:
				out[k].x += 1.0
	return out


func _bake_cylinder(arrays: Array, full: Image, axis: Vector2, span: Vector2) -> Image:
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var uvs := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var size := CROWD_HEAD_TEXTURE
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var depth := PackedFloat32Array()
	depth.resize(size.x * size.y)
	depth.fill(-1.0)
	for t in range(0, indices.size(), 3):
		var ia := indices[t]
		var ib := indices[t + 1]
		var ic := indices[t + 2]
		var p := _unwrap(_cylinder_point(verts[ia], axis, span), _cylinder_point(verts[ib], axis, span), _cylinder_point(verts[ic], axis, span))
		var a := Vector2(p[0].x * size.x, p[0].y * size.y)
		var b := Vector2(p[1].x * size.x, p[1].y * size.y)
		var c := Vector2(p[2].x * size.x, p[2].y * size.y)
		var area := (b - a).cross(c - a)
		if absf(area) < 0.0001:
			continue
		for py in range(maxi(int(floor(minf(a.y, minf(b.y, c.y)))), 0), mini(int(ceil(maxf(a.y, maxf(b.y, c.y)))) + 1, size.y)):
			for px in range(int(floor(minf(a.x, minf(b.x, c.x)))), int(ceil(maxf(a.x, maxf(b.x, c.x)))) + 1):
				var here := Vector2(px + 0.5, py + 0.5)
				var w1 := (c - b).cross(here - b) / area
				var w2 := (a - c).cross(here - c) / area
				var w3 := 1.0 - w1 - w2
				if w1 < -0.02 or w2 < -0.02 or w3 < -0.02:
					continue
				var wrapped := posmod(px, size.x) + py * size.x
				var radius := p[0].z * w1 + p[1].z * w2 + p[2].z * w3
				if radius <= depth[wrapped]:
					continue
				depth[wrapped] = radius
				var uv := uvs[ia] * w1 + uvs[ib] * w2 + uvs[ic] * w3
				out.set_pixel(posmod(px, size.x), py, full.get_pixel(clampi(int(uv.x * full.get_width()), 0, full.get_width() - 1), clampi(int(uv.y * full.get_height()), 0, full.get_height() - 1)))
	_fill_gaps(out, depth)
	out.generate_mipmaps()
	return out


## Los píxeles que ningún triángulo pintó toman el color de un vecino pintado (sin esto, las uniones de la malla liviana mostrarían negro).
func _fill_gaps(image: Image, depth: PackedFloat32Array) -> void:
	var w := image.get_width()
	var h := image.get_height()
	for pass_index in 10:
		var filled: Array[int] = []
		for y in h:
			for x in w:
				if depth[x + y * w] >= 0.0:
					continue
				for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx := posmod(x + step.x, w)
					var ny := y + step.y
					if ny >= 0 and ny < h and depth[nx + ny * w] >= 0.0:
						image.set_pixel(x, y, image.get_pixel(nx, ny))
						filled.append(x + y * w)
						break
		for index in filled:
			depth[index] = 0.0
		if filled.is_empty():
			break


## La cabeza liviana con las UV del cilindro: vértices sueltos por triángulo, para que los que cruzan la costura sigan de largo sin arrastrar a sus vecinos.
func _cylinder_uv(arrays: Array, axis: Vector2, span: Vector2) -> Array:
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var out_verts := PackedVector3Array()
	var out_normals := PackedVector3Array()
	var out_uvs := PackedVector2Array()
	var out_indices := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var ids := [indices[t], indices[t + 1], indices[t + 2]]
		var p := _unwrap(_cylinder_point(verts[ids[0]], axis, span), _cylinder_point(verts[ids[1]], axis, span), _cylinder_point(verts[ids[2]], axis, span))
		for k in 3:
			out_indices.append(out_verts.size())
			out_verts.append(verts[ids[k]])
			out_normals.append(normals[ids[k]])
			out_uvs.append(Vector2(p[k].x, p[k].y))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_verts
	out[Mesh.ARRAY_NORMAL] = out_normals
	out[Mesh.ARRAY_TEX_UV] = out_uvs
	out[Mesh.ARRAY_INDEX] = out_indices
	return out


## El cuerpo de la multitud sin su cabeza de vértices de colores (la reemplaza la horneada; un poco de solape para que no quede una rendija en el cuello).
func _without_head(arrays: Array, cut: float) -> Array:
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var kept := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var center := (verts[indices[t]] + verts[indices[t + 1]] + verts[indices[t + 2]]) / 3.0
		if center.y > cut + 0.035 and absf(center.x) < 0.2:
			continue
		kept.append_array([indices[t], indices[t + 1], indices[t + 2]])
	var out := arrays.duplicate()
	out[Mesh.ARRAY_INDEX] = kept
	return out


## Copia de `arrays` con el brazo +X girado `angle_pos` grados y el -X (espejo) `angle_neg`, alrededor del hombro.
## Pesa por la distancia al eje del brazo para no arrastrar el torso (los vértices del costado se mueven poco).
func _pose_arms(arrays: Array, angle_pos: float, angle_neg: float, y_shift := 0.0, reach := Vector2(0.11, 0.17)) -> Array:
	var verts := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals := (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var axis := Vector2(cos(deg_to_rad(ARM_ANGLE)), sin(deg_to_rad(ARM_ANGLE)))
	for i in verts.size():
		var v := verts[i]
		var side := 1.0 if v.x >= 0.0 else -1.0
		var local := Vector2(absf(v.x), v.y) - SHOULDER  # el lado -X se espeja sobre el +X
		var along := local.dot(axis)
		var perp := absf(local.x * axis.y - local.y * axis.x)
		var w := smoothstep(0.0, 0.14, along) * (1.0 - smoothstep(reach.x, reach.y, perp))
		if w <= 0.0:
			continue
		var angle := deg_to_rad(angle_pos if side > 0.0 else angle_neg) * w
		var rotated := SHOULDER + local.rotated(angle)
		verts[i] = Vector3(side * rotated.x, rotated.y + y_shift * w, v.z)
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
	m.radial_segments = 16
	m.rings = 7  # impar: el ecuador cae en un borde de anillo y la media esfera sale con el borde parejo (sin dientes)
	return m


## Casco amarillo con ala, chaleco naranja con dos bandas reflectivas y la linterna del casco.
## Material de los mineros con colores de vértice (la multitud y el animado): un poco de brillo propio para que la ropa oscura no se pierda
## de noche (un material de colores de vértice no puede emitir su propia textura, así que es un tono apagado parejo).
const MINER_HELMET_LIFT := 0.04
func _miner_material(mat: StandardMaterial3D) -> void:
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.08, 0.065)
	mat.emission_energy_multiplier = 1.0


## Pinta de naranja el torso de una malla con colores de vértice (chaleco); conserva algo del sombreado original. Sin bandas reflectivas:
## con tan pocos vértices una franja fina sale como manchones blancos.
const MINER_ORANGE := Color(0.95, 0.42, 0.06)
const GUARD_NAVY := Color(0.09, 0.12, 0.22)
func _tint_vest(source: ArrayMesh, vest := MINER_ORANGE) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var colors := (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	for i in verts.size():
		var v := verts[i]
		if v.y < 1.0 or v.y > 1.38 or absf(v.x) > 0.205:
			continue
		var shade := clampf(colors[i].get_luminance() * 2.2 + 0.55, 0.55, 1.0)
		var c := vest * shade
		c.a = 1.0
		colors[i] = c
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _miner_gear(with_vest := true, lift := 0.0) -> Array:
	var gear := _gear_new()
	var yellow := Color(0.98, 0.78, 0.08)
	var head := Vector3(0.0, 1.575 + lift, 0.0)
	_gear_add(gear, _dome(1.0), Transform3D(Basis().scaled(Vector3(0.125, 0.14, 0.145)), head), yellow, 0.0)
	var brim := CylinderMesh.new()
	brim.top_radius = 0.15
	brim.bottom_radius = 0.15
	brim.height = 0.012
	brim.radial_segments = 14
	_gear_add(gear, brim, Transform3D(Basis().scaled(Vector3(0.95, 1.0, 1.12)), head + Vector3(0.0, 0.0, 0.015)), yellow)
	_gear_add(gear, _box(Vector3(0.05, 0.05, 0.05)), Transform3D(Basis(), head + Vector3(0.0, 0.07, 0.14)), Color(0.9, 0.9, 0.85))
	if not with_vest:
		return gear
	var orange := Color(1.0, 0.4, 0.03)
	var silver := Color(0.88, 0.9, 0.92)
	_gear_add(gear, _box(Vector3(0.43, 0.43, 0.29)), Transform3D(Basis(), Vector3(0.0, 1.2, 0.0)), orange)
	for y in [1.12, 1.27]:
		_gear_add(gear, _box(Vector3(0.44, 0.04, 0.30)), Transform3D(Basis(), Vector3(0.0, y, 0.0)), silver)
	return gear


## Vigilante: gorra azul marino y chaleco oscuro con una placa dorada.
func _guard_gear(with_vest := true, lift := 0.0) -> Array:
	var gear := _gear_new()
	var navy := Color(0.05, 0.07, 0.14)
	var head := Vector3(0.0, 1.585 + lift, 0.0)
	_gear_add(gear, _dome(1.0), Transform3D(Basis().scaled(Vector3(0.12, 0.1, 0.14)), head), navy, 0.0)
	_gear_add(gear, _box(Vector3(0.2, 0.012, 0.09)), Transform3D(Basis(), head + Vector3(0.0, 0.0, 0.14)), navy)
	if not with_vest:
		return gear
	_gear_add(gear, _box(Vector3(0.42, 0.42, 0.28)), Transform3D(Basis(), Vector3(0.0, 1.2, 0.0)), Color(0.07, 0.09, 0.15))
	_gear_add(gear, _box(Vector3(0.07, 0.08, 0.02)), Transform3D(Basis(), Vector3(0.11, 1.3, 0.145)), Color(0.9, 0.72, 0.2))
	return gear
