extends RefCounted
## Carteles hechos a mano de la protesta: cartón con letra irregular sostenido en alto con un palo, unos secos y otros
## mojados por la lluvia. Los textos salen de "protestSigns" en Dialogues.json y las texturas de assets/signs/
## (SIGN_<ID>.png y SIGN_<ID>_WET.png, que genera Tools/make_signs.py). Si falta una textura el cartón sale liso con el
## texto en un Label3D, así que nunca queda un cartel en blanco.
## Lo usan ProtestCrowd (bajo el ventanal, se mueven) y CrowdFill (en la garita, quietos). El origen del nodo del
## cartel es la MANO de quien lo sostiene: el cartón queda `BOARD_ABOVE_HAND` m más arriba, de frente a +Z (hacia quien
## llega por el sur y hacia la sala).

const AssetFolder := preload("res://scripts/asset_folder.gd")
const TEXTURE_DIR := "res://assets/signs"
## Tamaño del cartón (m) y altura de su centro sobre la mano.
const BOARD := Vector2(1.5, 1.12)
const BOARD_ABOVE_HAND := 1.05
const STICK_LENGTH := 1.6
## Cuánto más arriba puede ir el cartón de uno que de otro (m): unos carteles asoman por encima de los demás.
const MAX_LIFT := 0.6



## Diseños de cartel: [{"id", "text"}] en el orden del JSON.
static func designs() -> Array:
	var out: Array = []
	for entry in DialogueManager.protest_signs:
		out.append({"id": str(entry.get("id", "")), "text": str(entry.get("text", ""))})
	return out


## Reparte los carteles entre `count` personas: quiénes los llevan (cada una con uno), cuál y si está mojado. Unos pocos
## (`share` de la gente, "uno que otro"); todos los diseños salen al menos una vez y hay secos y mojados.
static func assign(count: int, share: float, wet_share: float, rng: RandomNumberGenerator, max_lift := MAX_LIFT) -> Array[Dictionary]:
	var all := designs()
	var out: Array[Dictionary] = []
	if all.is_empty() or count <= 0:
		return out
	var wanted := clampi(int(round(count * share)), mini(all.size(), count), count)
	var order: Array = range(count)
	for i in range(order.size() - 1, 0, -1):  # barajar con la semilla dada
		var j := rng.randi_range(0, i)
		var swap: Variant = order[i]
		order[i] = order[j]
		order[j] = swap
	for k in wanted:
		var design: Dictionary = all[k % all.size()]  # todos los diseños, luego se repiten
		out.append({"holder": int(order[k]), "id": design["id"], "text": design["text"], "wet": rng.randf() < wet_share,
			"lift": rng.randf_range(0.0, max_lift)})
	if out.size() >= 2:  # que se vean de las dos clases
		var wet_count := 0
		for entry in out:
			wet_count += 1 if entry["wet"] else 0
		if wet_count == 0:
			out[1]["wet"] = true
		elif wet_count == out.size():
			out[0]["wet"] = false
	return out


static func texture_path(sign_id: String, wet: bool) -> String:
	return "%s/SIGN_%s%s.png" % [TEXTURE_DIR, sign_id, "_WET" if wet else ""]


## El cartel armado: nodo con el cartón (de frente y de espaldas) y el palo. Su origen es la mano.
## `cache` (un Dictionary que guarda quien llama, p. ej. una multitud) comparte mallas y materiales entre los carteles:
## no se guardan en variables estáticas para que no queden recursos vivos al cerrar el juego.
static func make_sign(design: Dictionary, wet: bool, cache: Dictionary = {}) -> Node3D:
	if not cache.has("board"):
		var board_mesh := QuadMesh.new()
		board_mesh.size = BOARD
		cache["board"] = board_mesh
		var stick_mesh := BoxMesh.new()
		stick_mesh.size = Vector3(0.045, STICK_LENGTH, 0.045)
		cache["stick"] = stick_mesh
	var lift := float(design.get("lift", 0.0))
	var root := Node3D.new()
	root.name = "Sign_%s%s" % [design["id"], "_wet" if wet else ""]
	root.set_meta("sign_id", design["id"])
	root.set_meta("wet", wet)
	var front := MeshInstance3D.new()
	front.name = "Front"
	front.mesh = cache["board"]
	front.position = Vector3(0.0, BOARD_ABOVE_HAND + lift, 0.0)
	var front_material := _front_material(str(design["id"]), wet, cache)
	front.material_override = front_material
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(front)
	if front_material.albedo_texture == null:  # sin textura: cartón liso con el texto escrito encima
		var label := Label3D.new()
		label.name = "Text"
		label.text = str(design["text"])
		label.font_size = 56
		label.pixel_size = 0.0055
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = 230.0  # píxeles de la fuente (~1.2 m): el texto largo baja de renglón
		label.modulate = Color(0.1, 0.08, 0.08)
		label.outline_size = 0
		label.position = Vector3(0.0, 0.0, 0.01)
		front.add_child(label)
	var back := MeshInstance3D.new()
	back.name = "Back"
	back.mesh = cache["board"]
	back.position = Vector3(0.0, BOARD_ABOVE_HAND + lift, -0.012)
	back.rotation.y = PI
	# el cartón va escrito por los dos lados: se lee de frente al edificio y, desde atrás, por quien llega (el reverso, un poco más apagado)
	back.material_override = _back_material(str(design["id"]), wet, cache)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(back)
	var stick := MeshInstance3D.new()
	stick.name = "Stick"
	stick.mesh = cache["stick"]
	stick.scale.y = (STICK_LENGTH + lift) / STICK_LENGTH  # el palo se alarga con el cartel
	stick.position = Vector3(0.0, (STICK_LENGTH + lift) * 0.5 - 0.3, -0.035)
	stick.material_override = _wood_material(cache)
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stick)
	return root


static func _front_material(sign_id: String, wet: bool, cache: Dictionary) -> StandardMaterial3D:
	var key := "front|%s|%s" % [sign_id, wet]
	if cache.has(key):
		return cache[key]
	var m := StandardMaterial3D.new()
	var tex := AssetFolder.load_texture(texture_path(sign_id, wet))
	if tex != null:
		m.albedo_texture = tex
		m.emission_enabled = true  # se lee de noche: la luz de los cascos y de las farolas no alcanza para todo
		m.emission_texture = tex
		m.emission_energy_multiplier = 0.2 if wet else 0.4
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # el borde roto del cartón
		m.alpha_scissor_threshold = 0.5
	else:
		m.albedo_color = Color(0.42, 0.3, 0.19) if wet else Color(0.7, 0.52, 0.33)
	m.roughness = 0.32 if wet else 0.95  # mojado brilla
	m.metallic_specular = 0.8 if wet else 0.2
	cache[key] = m
	return m


static func _back_material(sign_id: String, wet: bool, cache: Dictionary) -> StandardMaterial3D:
	var key := "back|%s|%s" % [sign_id, wet]
	if cache.has(key):
		return cache[key]
	var m := StandardMaterial3D.new()
	var tex := AssetFolder.load_texture(texture_path(sign_id, wet))
	if tex != null:
		m.albedo_texture = tex
		m.albedo_color = Color(0.82, 0.8, 0.78)
		m.emission_enabled = true
		m.emission_texture = tex
		m.emission_energy_multiplier = 0.15 if wet else 0.3
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
	else:
		m.albedo_color = Color(0.36, 0.26, 0.17) if wet else Color(0.55, 0.4, 0.26)
	m.roughness = 0.4 if wet else 0.95
	cache[key] = m
	return m


static func _wood_material(cache: Dictionary) -> StandardMaterial3D:
	if cache.has("wood"):
		return cache["wood"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.38, 0.27, 0.17)
	m.roughness = 0.9
	cache["wood"] = m
	return m
