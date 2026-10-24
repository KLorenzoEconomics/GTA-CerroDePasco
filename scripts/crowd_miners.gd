extends RefCounted
## Mineros animados de las multitudes (el minero de Meshy con esqueleto de Mixamo: scenes/models/npc_minero.scn, ver
## dev/build_models.gd): los usan el laberinto de la entrada (crowd_fill.gd), la protesta bajo el ventanal (protest_crowd.gd)
## y el epílogo (dawn.gd). Animaciones: idle, shout, fist, cheer y walk.
## Cada uno empieza su animación en un punto al azar y a su propio compás, y deja de animarse mientras no se ve en pantalla
## (decenas de esqueletos en la Vega 11: solo cuestan los que están a la vista).

const MODEL := "res://scenes/models/npc_minero.scn"


## Crea un minero animado como hijo de `parent`, ya sonando `anim`. Devuelve null si falta el modelo.
static func spawn(parent: Node, anim: StringName, rng: RandomNumberGenerator) -> CharacterModel:
	var scene := load(MODEL) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate()
	var model := node as CharacterModel
	if model == null:  # la escena salió sin CharacterModel (pasó al armarla sin autoloads): no romper la multitud
		node.free()
		return null
	parent.add_child(model)
	if model.play(anim, 0.0, rng.randf_range(0.88, 1.12)):
		model.player.seek(rng.randf() * model.player.current_animation_length, true)
	var notifier := VisibleOnScreenNotifier3D.new()
	notifier.name = "OnScreen"
	notifier.aabb = AABB(Vector3(-0.8, 0.0, -0.8), Vector3(1.6, 2.4, 1.6))
	model.add_child(notifier)
	notifier.screen_entered.connect(_set_awake.bind(model, true))
	notifier.screen_exited.connect(_set_awake.bind(model, false))
	_set_awake(model, false)  # hasta que el render diga que se ve
	return model


static func _set_awake(model: CharacterModel, awake: bool) -> void:
	if is_instance_valid(model) and model.player != null:
		model.player.active = awake
