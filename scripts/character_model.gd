class_name CharacterModel
extends Node3D
## Modelo de un personaje (Meshy + Mixamo, armado por dev/build_models.gd): esqueleto, malla reducida y un
## AnimationPlayer con todas sus animaciones. Mira a -Z como el resto del juego. Nombres canónicos: idle, walk, run,
## talk y las especiales de cada uno (argue, phone, point, handshake, drive, sit, laugh...), además del nombre de cada
## archivo (talking_on_phone, ...).
##
## Qué animación suena, de mayor a menor prioridad:
##   1. moviéndose (`locomote`): walk / run (solo el jugador);
##   2. una línea que dice ahora (`line_anim`: talk o la que pida el JSON);
##   3. una pose del nodo de diálogo (`pose_anim`: handshake...);
##   4. el reposo (`rest_anim`: idle, o drive para Wilmer al volante).

@export var character_id := ""
@export var rest_anim: StringName = &"idle"
@export var talk_anim: StringName = &"talk"
## Velocidad de la caminata/carrera respecto de la animación original (los pasos de Mixamo son más cortos que los del juego).
@export var walk_speed_scale := 1.5
@export var run_speed_scale := 1.5
## Cuánto (m) baja el modelo mientras camina: una caminata prestada de otro personaje deja las caderas a otra altura y los pies en el aire.
@export var walk_drop := 0.0

## false = el personaje no hace la animación de su línea (hablar, `anim` del JSON): se queda en reposo mientras habla.
## Nash (el jugador) la desactiva: solo anda, corre y respira; al interactuar no activa ninguna otra animación.
var line_gestures := true
var line_anim: StringName = &""
var pose_anim: StringName = &""
## Velocidad con la que suena la animación de la pose (caminatas de las cinemáticas: 1 = el paso de Mixamo, ~1.5 m/s).
var pose_speed := 1.0

## Un pie tocó el suelo mientras anda o corre (0 = izquierdo, 1 = derecho). Solo si `track_feet` está activo (lo pide Nash).
signal footstep(side: int)
var track_feet := false
## Corrige la postura de reposo: la animación idle de Mixamo deja los pies muy abiertos hacia afuera (como pato) y Nash parado se ve extraño.
## Con esto activo, mientras está quieto los pies giran hacia adelante (FEET_TOE_IN rad por pie); al moverse la corrección se desvanece sola.
var straighten_feet := false
const FEET_TOE_IN := [0.5, 0.38]  # [izquierdo, derecho] (rad): lo medido en el reposo de Nash (48° y 34° hacia afuera)
var _stance := 0.0
var _foot_bones: Array[int] = [-1, -1]

var _moving := false
var _base_y := 0.0
## Celular en la mano (`attach_phone`): solo se ve mientras suena la animación de hablar por teléfono.
var _phone: Node3D
var _phone_anims: Array[StringName] = [&"phone", &"talking_on_phone"]
var _running := false
## Saltando: la animación `jump` / `running_jump` manda sobre walk, run y el reposo hasta `end_jump()`.
var _jump_anim: StringName = &""

@onready var player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	add_to_group("character_models")  # player.gd los busca cuando Nash intenta golpear a alguien
	_setup_speech()
	_apply_foot_lift()
	_base_y = position.y
	if has_animation(rest_anim):
		play(rest_anim, 0.0)
		# varios NPC con el mismo modelo no respiran al unísono
		player.seek(randf() * maxf(player.current_animation_length, 0.01), true)


## Algunas escenas tienen el piso visible unos centímetros por encima de la colisión (el patio del terminal, la avenida):
## el nivel lo declara con la meta `foot_lift` (metros) y el modelo sube esa altura para que las suelas queden sobre el suelo.
func _apply_foot_lift() -> void:
	var node := get_parent()
	while node != null:
		if node.has_meta(&"foot_lift"):
			position.y += float(node.get_meta(&"foot_lift"))
			return
		node = node.get_parent()


func has_animation(anim: StringName) -> bool:
	return player != null and player.has_animation(anim)


## Reproduce `anim` con fundido; si no existe, no hace nada y devuelve false.
func play(anim: StringName, blend := 0.25, speed := 1.0) -> bool:
	if not has_animation(anim):
		return false
	if player.current_animation != anim or not player.is_playing():
		player.play(anim, blend, speed)
	player.speed_scale = speed
	if _phone != null:  # los peatones llaman a play() directo: el celular se muestra según la animación que suena
		_phone.visible = _phone_anims.has(anim)
	return true


func current() -> StringName:
	return player.current_animation if player != null else &""


## El jugador se mueve (o no): walk / run, y al parar vuelve a lo que corresponda.
func locomote(moving: bool, running: bool) -> void:
	if moving == _moving and running == _running:
		return
	_moving = moving
	_running = running
	_refresh()


## Nash salta: `running_jump` si corre (y existe), si no `jump`. `air_time` (s) es lo que dura el salto físico: la animación se acelera o
## frena para que termine al caer. Sin animación de salto no hace nada.
func start_jump(running: bool, air_time: float) -> void:
	var anim: StringName = &"running_jump" if running and has_animation(&"running_jump") else &"jump"
	if not has_animation(anim):
		return
	_jump_anim = anim
	var length := maxf(player.get_animation(anim).length, 0.1)
	player.play(anim, 0.1, length / (maxf(air_time, 0.1) + 0.22))  # el clip entero: despegue, aire y los últimos fotogramas al aterrizar
	player.seek(0.0, true)


## Tocó el suelo: vuelve a walk / run / reposo.
func end_jump() -> void:
	if _jump_anim == &"":
		return
	_jump_anim = &""
	_refresh()


func is_jumping() -> bool:
	return _jump_anim != &""


## Lo que dice ahora (`anim` vacío = la de hablar); `stop_line()` al terminar.
func start_line(anim: StringName = &"") -> void:
	_talking = true
	if not line_gestures:
		line_anim = &""
		_refresh()
		if not _moving and pose_anim == &"":
			play(rest_anim, 0.25)  # idle explícito mientras habla
		return
	line_anim = anim if anim != &"" and has_animation(anim) else talk_anim
	_refresh()


func stop_line() -> void:
	_talking = false
	line_anim = &""
	_refresh()


# ---------- Habla sin rig facial ----------
# Los modelos no tienen huesos de la cara: mientras suena una línea la cabeza y el cuello se mueven un poco según el volumen
# de la voz (asentimientos y pequeños giros) encima de la animación que suene (talk). Se aplica después de que el
# AnimationPlayer escribe la pose (`mixer_applied`), como una rotación sobre lo animado.

## Cuánto (rad) se inclina la cabeza al asentir, gira de lado y se ladea en lo más fuerte de la voz.
const NOD_RAD := 0.13
const TURN_RAD := 0.16
const TILT_RAD := 0.05
## Parte del movimiento que hace el cuello (el resto, la cabeza).
const NECK_SHARE := 0.4

## Cuánto movimiento de habla hay ahora (0-1): sube con la voz mientras el personaje habla y baja sola al callar.
var talk_motion := 0.0
## Giro (rad, + = a la izquierda) que la cabeza añade mientras habla: el chofer se vuelve hacia su pasajero, el pasajero hacia el chofer.
@export var talk_turn_bias := 0.0
var _glance := 0.0
var _talking := false
var _voice_smooth := 0.0
var _talk_clock := randf() * 10.0
var _skeleton: Skeleton3D
## Fracción del ciclo de walk / run en la que cada pie (izquierdo, derecho) toca el suelo.
const FOOT_PHASES := [0.33, 0.83]
var _prev_phase := -1.0
var _prev_anim: StringName = &""
var _neck_bone := -1
var _head_bone := -1
## Lo último que se escribió en cada hueso y la pose animada sobre la que se escribió (para no acumular si el hueso no tiene pista).
var _written := {}
var _animated := {}
## Celular en la oreja (`hold_phone_at_ear`): huesos del brazo, dónde va la muñeca, hacia dónde sale el codo y cuánto manda sobre la animación (0-1).
const EAR_BLEND_SECONDS := 0.3
const EAR_HEAD_LEVEL := 0.8
var _ear_arm: Array = []
var _ear_hand := Transform3D.IDENTITY
var _ear_elbow := Vector3.ZERO
var _ear_blend := 0.0


func _setup_speech() -> void:
	_skeleton = find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	for i in _skeleton.get_bone_count():
		var bone_name := _skeleton.get_bone_name(i).to_lower()
		if _head_bone < 0 and bone_name.ends_with("head"):
			_head_bone = i
		elif _neck_bone < 0 and bone_name.ends_with("neck"):
			_neck_bone = i
	for i in _skeleton.get_bone_count():
		var foot_name := _skeleton.get_bone_name(i).to_lower()
		if foot_name.ends_with("leftfoot"):
			_foot_bones[0] = i
		elif foot_name.ends_with("rightfoot"):
			_foot_bones[1] = i
	if _head_bone >= 0 and player != null:
		player.mixer_applied.connect(_on_mixer_applied)
	if player != null:
		player.mixer_applied.connect(_detect_footfalls)
		player.mixer_applied.connect(_straighten_feet)


## Lleva el celular a la oreja: va pegado a la cabeza (`phone_grip`, en el espacio del hueso de la cabeza y en metros) y el brazo de `side` deja de seguir a la
## animación mientras se ve: la muñeca va a `hand_grip` (mismo espacio) con el codo hacia `elbow_hint` (ejes del personaje: X de lado, Y arriba, Z atrás).
## La animación de Mixamo sirve para el cuerpo, pero deja la mano donde le toca a su maniquí: en un modelo más ancho, detrás de la cabeza.
func hold_phone_at_ear(phone_grip: Transform3D, hand_grip: Transform3D, elbow_hint: Vector3, side := "Left") -> void:
	attach_phone(_skeleton.get_bone_name(_head_bone), phone_grip)
	if _phone != null:  # en una llamada la pantalla se apaga y lo que se ve es la carcasa: gris, para que se distinga del terno
		(_phone.get_node("Screen") as Node3D).visible = false
		((_phone.get_node("Body") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(0.3, 0.31, 0.34)
	var arm := ["Arm", "ForeArm", "Hand"].map(func(part: String) -> int: return _skeleton.find_bone("mixamorig_%s%s" % [side, part]))
	if arm.has(-1):
		return
	_ear_arm = arm
	_ear_hand = hand_grip
	_ear_elbow = elbow_hint
	player.mixer_applied.connect(_reach_ear)


## Dos huesos: el codo sale del triángulo hombro-codo-muñeca hacia `_ear_elbow` y la mano copia la orientación pedida respecto de la cabeza.
func _reach_ear() -> void:
	var holding := _phone != null and _phone.visible
	_ear_blend = move_toward(_ear_blend, 1.0 if holding else 0.0, get_process_delta_time() / EAR_BLEND_SECONDS)
	if _ear_blend <= 0.0:
		return
	var upper: int = _ear_arm[0]
	var fore: int = _ear_arm[1]
	var hand: int = _ear_arm[2]
	var unit := 1.0 / maxf(_skeleton.global_transform.basis.get_scale().x, 0.0001)  # metros a unidades del esqueleto
	var to_skeleton := _skeleton.global_basis.orthonormalized().inverse() * global_basis.orthonormalized()
	var head := _skeleton.get_bone_global_pose(_head_bone)
	var head_rotation := head.basis.orthonormalized().get_rotation_quaternion()
	# la animación habla al teléfono con la barbilla arriba: la cabeza vuelve casi a nivel
	var level := Quaternion.IDENTITY.slerp(Quaternion(head_rotation * Vector3.UP, to_skeleton * Vector3.UP), EAR_HEAD_LEVEL * _ear_blend)
	head_rotation = (level * head_rotation).normalized()
	var head_parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(_head_bone)).basis.orthonormalized().get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(_head_bone, (head_parent.inverse() * head_rotation).normalized())
	var upper_pose := _skeleton.get_bone_global_pose(upper)
	var fore_pose := _skeleton.get_bone_global_pose(fore)
	var hand_pose := _skeleton.get_bone_global_pose(hand)
	var shoulder := upper_pose.origin
	var upper_length := shoulder.distance_to(fore_pose.origin)
	var fore_length := fore_pose.origin.distance_to(hand_pose.origin)
	var wrist := hand_pose.origin.lerp(head.origin + head_rotation * (_ear_hand.origin * unit), _ear_blend)
	var reach := clampf(shoulder.distance_to(wrist), absf(upper_length - fore_length) + 0.001 * unit, (upper_length + fore_length) * 0.999)
	var aim := shoulder.direction_to(wrist)
	var hint := to_skeleton * _ear_elbow
	var bend := (hint - aim * hint.dot(aim)).normalized()
	var cos_shoulder := (upper_length * upper_length + reach * reach - fore_length * fore_length) / (2.0 * upper_length * reach)
	var elbow := shoulder + aim * upper_length * cos_shoulder + bend * upper_length * sqrt(maxf(1.0 - cos_shoulder * cos_shoulder, 0.0))
	var swing := Quaternion(shoulder.direction_to(fore_pose.origin), shoulder.direction_to(elbow))
	var upper_rotation := (swing * upper_pose.basis.orthonormalized().get_rotation_quaternion()).normalized()
	var forearm := swing * fore_pose.origin.direction_to(hand_pose.origin)
	var turn := Quaternion(forearm, elbow.direction_to(shoulder + aim * reach)) * swing
	var fore_rotation := (turn * fore_pose.basis.orthonormalized().get_rotation_quaternion()).normalized()
	var animated_hand := (turn * hand_pose.basis.orthonormalized().get_rotation_quaternion()).normalized()
	var hand_rotation := animated_hand.slerp((head_rotation * _ear_hand.basis.get_rotation_quaternion()).normalized(), _ear_blend)
	var parent := _skeleton.get_bone_parent(upper)
	var parent_rotation := _skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	_skeleton.set_bone_pose_rotation(upper, (parent_rotation.inverse() * upper_rotation).normalized())
	_skeleton.set_bone_pose_rotation(fore, (upper_rotation.inverse() * fore_rotation).normalized())
	_skeleton.set_bone_pose_rotation(hand, (fore_rotation.inverse() * hand_rotation).normalized())


## Reposo con los pies derechos (ver `straighten_feet`): gira cada pie hacia adentro sobre su pose animada mientras Nash está parado.
func _straighten_feet() -> void:
	if not straighten_feet or _foot_bones[0] < 0 or _foot_bones[1] < 0:
		return
	var idle := not _moving and _jump_anim == &"" and pose_anim == &"" and line_anim == &""
	_stance = move_toward(_stance, 1.0 if idle else 0.0, get_process_delta_time() * 5.0)
	if _stance < 0.001:
		for bone in _foot_bones:
			if _written.has(bone):
				_rotate_bone(bone, Quaternion.IDENTITY)
				_written.erase(bone)
		return
	var to_skeleton := _skeleton.global_basis.orthonormalized().inverse() * global_basis.orthonormalized()
	var up := to_skeleton * Vector3.UP
	_rotate_bone(_foot_bones[0], Quaternion(up, -float(FEET_TOE_IN[0]) * _stance))  # el izquierdo apunta hacia -X: se gira hacia +X
	_rotate_bone(_foot_bones[1], Quaternion(up, float(FEET_TOE_IN[1]) * _stance))


## ¿Se pueden detectar las pisadas? (hacen falta las animaciones walk y run)
func can_track_feet() -> bool:
	return has_animation(&"walk") and has_animation(&"run")


## Pisadas: las animaciones de Mixamo de Nash apoyan el pie izquierdo hacia 1/3 del ciclo y el derecho hacia 5/6 (medido en la altura de los
## tobillos, FOOT_PHASES). Se avisa cada vez que la animación de walk o run pasa por una de esas fases, así el paso suena exactamente con
## el pie y a la velocidad de la animación, sea cual sea su `speed_scale`.
func _detect_footfalls() -> void:
	var anim := player.current_animation if player != null else &""
	var length := player.current_animation_length if player != null else 0.0
	if not track_feet or not _moving or _jump_anim != &"" or (anim != &"walk" and anim != &"run") or length <= 0.0:
		_prev_phase = -1.0
		return
	var phase := player.current_animation_position / length
	if anim != _prev_anim:
		_prev_anim = anim
		_prev_phase = -1.0
	if _prev_phase >= 0.0:
		for k in 2:
			var mark: float = FOOT_PHASES[k]
			var crossed := (_prev_phase < mark and phase >= mark) 					or (phase < _prev_phase and (mark > _prev_phase or mark <= phase))  # dio la vuelta al ciclo
			if crossed:
				footstep.emit(k)
	_prev_phase = phase


## Volumen de la voz que suena (el autoload se busca por nombre: el constructor de modelos carga este script sin autoloads).
func _voice_level() -> float:
	var dm := get_tree().root.get_node_or_null("DialogueManager")
	return float(dm.voice_level()) if dm != null else 0.0


func _on_mixer_applied() -> void:
	var delta := get_process_delta_time()
	var level := _voice_level() if _talking else 0.0
	_voice_smooth = lerpf(_voice_smooth, level, clampf(delta * 14.0, 0.0, 1.0))
	talk_motion = move_toward(talk_motion, _voice_smooth if _talking else 0.0, delta * 4.0)
	_glance = move_toward(_glance, 1.0 if _talking else 0.0, delta * 2.2)  # la mirada hacia el oyente entra y sale con calma
	_talk_clock += delta
	if talk_motion < 0.002 and _glance < 0.002 and not _written.has(_head_bone):
		return
	var t := _talk_clock
	# asiente con el ritmo de la voz, gira despacio de un lado a otro y ladea un poco
	var nod := -(0.55 + 0.45 * sin(t * 5.1)) * talk_motion * NOD_RAD
	var turn := sin(t * 1.7 + 0.6) * (0.35 + 0.65 * talk_motion) * talk_motion * TURN_RAD
	turn += talk_turn_bias * smoothstep(0.0, 1.0, _glance)
	var tilt := sin(t * 1.1 + 2.0) * talk_motion * TILT_RAD
	# los ejes del personaje (X de lado, Y arriba, Z atrás) llevados al espacio del esqueleto
	var to_skeleton := _skeleton.global_basis.orthonormalized().inverse() * global_basis.orthonormalized()
	var sway := Quaternion(to_skeleton * Vector3.RIGHT, nod) * Quaternion(to_skeleton * Vector3.UP, turn) \
			* Quaternion(to_skeleton * Vector3.BACK, tilt)
	_rotate_bone(_neck_bone, Quaternion.IDENTITY.slerp(sway, NECK_SHARE))
	_rotate_bone(_head_bone, Quaternion.IDENTITY.slerp(sway, 1.0 - NECK_SHARE))
	if talk_motion < 0.002 and _glance < 0.002:
		_written.erase(_head_bone)
		_written.erase(_neck_bone)


## Gira un hueso `sway` (en el espacio del esqueleto) encima de su pose animada.
func _rotate_bone(bone: int, sway: Quaternion) -> void:
	if bone < 0:
		return
	var current := _skeleton.get_bone_pose_rotation(bone)
	var base := current
	if _written.has(bone) and current.is_equal_approx(_written[bone]):
		base = _animated[bone]  # la animación no tocó este hueso (sin pista): se parte de la pose de antes
	var parent := _skeleton.get_bone_parent(bone)
	var parent_rotation := Quaternion.IDENTITY
	if parent >= 0:
		parent_rotation = _skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	var result := (parent_rotation.inverse() * sway * parent_rotation * base).normalized()
	_skeleton.set_bone_pose_rotation(bone, result)
	_written[bone] = result
	_animated[bone] = base


func set_pose(anim: StringName, speed := 1.0) -> void:
	pose_anim = anim if has_animation(anim) else &""
	pose_speed = speed
	_refresh()


## Le pone un celular en la mano (hueso `bone`) que solo se ve durante la animación de hablar por teléfono.
## `grip` es su posición/rotación respecto de la mano, en metros reales (se compensa la escala del esqueleto).
func attach_phone(bone := "mixamorig_LeftHand", grip := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-20.0), 0.0, deg_to_rad(-90.0))), Vector3(-0.03, 0.09, 0.03)),
		anims: Array[StringName] = []) -> void:
	if _phone != null:
		return
	if not anims.is_empty():  # en qué animaciones se ve (por defecto, las de hablar por teléfono)
		_phone_anims = anims
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "PhoneAttach"
	attach.bone_name = bone
	skeleton.add_child(attach)
	var holder := Node3D.new()
	holder.name = "Phone"
	attach.add_child(holder)
	holder.visible = false
	var body := BoxMesh.new()
	body.size = Vector3(0.072, 0.15, 0.011)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.03, 0.03, 0.035)
	body_mat.metallic = 0.7
	body_mat.roughness = 0.25
	var shell := MeshInstance3D.new()
	shell.name = "Body"
	shell.mesh = body
	shell.material_override = body_mat
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(shell)
	var screen := QuadMesh.new()
	screen.size = Vector2(0.064, 0.138)
	var screen_mat := StandardMaterial3D.new()
	screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_mat.albedo_color = Color(0.45, 0.7, 1.0)
	screen_mat.emission_enabled = true
	screen_mat.emission = Color(0.35, 0.6, 1.0)
	screen_mat.emission_energy_multiplier = 1.4
	var face := MeshInstance3D.new()
	face.name = "Screen"
	face.mesh = screen
	face.material_override = screen_mat
	face.position = Vector3(0.0, 0.0, 0.0062)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(face)
	# El esqueleto de Mixamo viene a otra escala (cm -> m): se compensa para que el celular mida lo que debe.
	var scale_factor := maxf(skeleton.global_transform.basis.get_scale().x, 0.0001)
	holder.transform = Transform3D(grip.basis.scaled(Vector3.ONE / scale_factor), grip.origin / scale_factor)
	_phone = holder
	_refresh()


func _refresh() -> void:
	if player == null or _jump_anim != &"":
		return
	if walk_drop != 0.0:
		position.y = _base_y - (walk_drop if _wanted_anim() == &"walk" else 0.0)
	if _phone != null:
		_phone.visible = _phone_anims.has(_wanted_anim())
	if _moving:
		play(&"run" if _running else &"walk", 0.2, run_speed_scale if _running else walk_speed_scale)
	elif line_anim != &"":
		play(line_anim, 0.25)
	elif pose_anim != &"":
		play(pose_anim, 0.3, pose_speed)
	else:
		play(rest_anim, 0.3)


## La animación que corresponde ahora (la misma prioridad que `_refresh`).
func _wanted_anim() -> StringName:
	if _moving:
		return &"run" if _running else &"walk"
	if line_anim != &"":
		return line_anim
	if pose_anim != &"":
		return pose_anim
	return rest_anim
