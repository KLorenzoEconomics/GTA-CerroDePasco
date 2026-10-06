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

var line_anim: StringName = &""
var pose_anim: StringName = &""

var _moving := false
## Celular en la mano (`attach_phone`): solo se ve mientras suena la animación de hablar por teléfono.
var _phone: Node3D
var _phone_anims: Array[StringName] = [&"phone", &"talking_on_phone"]
var _running := false

@onready var player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_apply_foot_lift()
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


## Lo que dice ahora (`anim` vacío = la de hablar); `stop_line()` al terminar.
func start_line(anim: StringName = &"") -> void:
	line_anim = anim if anim != &"" and has_animation(anim) else talk_anim
	_refresh()


func stop_line() -> void:
	line_anim = &""
	_refresh()


func set_pose(anim: StringName) -> void:
	pose_anim = anim if has_animation(anim) else &""
	_refresh()


## Le pone un celular en la mano (hueso `bone`) que solo se ve durante la animación de hablar por teléfono.
## `grip` es su posición/rotación respecto de la mano, en metros reales (se compensa la escala del esqueleto).
func attach_phone(bone := "mixamorig_LeftHand", grip := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-20.0), 0.0, deg_to_rad(-90.0))), Vector3(-0.03, 0.09, 0.03))) -> void:
	if _phone != null:
		return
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
	if player == null:
		return
	if _phone != null:
		_phone.visible = _phone_anims.has(_wanted_anim())
	if _moving:
		play(&"run" if _running else &"walk", 0.2, run_speed_scale if _running else walk_speed_scale)
	elif line_anim != &"":
		play(line_anim, 0.25)
	elif pose_anim != &"":
		play(pose_anim, 0.3)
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
