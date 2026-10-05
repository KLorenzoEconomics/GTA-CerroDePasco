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
var _running := false

@onready var player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	if has_animation(rest_anim):
		play(rest_anim, 0.0)
		# varios NPC con el mismo modelo no respiran al unísono
		player.seek(randf() * maxf(player.current_animation_length, 0.01), true)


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


func _refresh() -> void:
	if player == null:
		return
	if _moving:
		play(&"run" if _running else &"walk", 0.2, run_speed_scale if _running else walk_speed_scale)
	elif line_anim != &"":
		play(line_anim, 0.25)
	elif pose_anim != &"":
		play(pose_anim, 0.3)
	else:
		play(rest_anim, 0.3)
