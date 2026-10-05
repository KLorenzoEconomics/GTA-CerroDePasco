extends "res://scripts/level.gd"
## Intro estilo "Arkham Knight": negro total -> textos sobre negro (4,338 m.s.n.m. / 9:20 p.m. / el aviso) -> fundido lento
## al interior de un auto negro viejo (cristal con lluvia, limpiaparabrisas, luces de la ciudad que pasan) -> la radio
## (INTRO_01) -> la llamada de Lucía (INTRO_LLAMADA_LUCIA) -> el auto frena -> fundido a negro. Después GameFlow carga el
## terminal, donde (estilo Resident Evil 4) el auto llega, deja a Nash y se va; entonces aparece el título (terminal_level.gd).
##
## * Todos los tiempos están en Content/Data/intro_timings.tres (Inspector de Godot).
## * Los textos (INTRO_00.cards) y los diálogos salen de Dialogues.json.
## * Audio: assets/audio/intro.ogg (o .wav/.mp3) si existe; si no, silencio. La radio lo corta con un fundido.
## * Mantener ESPACIO 1 s salta toda la intro (incluida la llegada al terminal).

## La cámara NO mira el parabrisas ni hacia abajo: enfoca a Nash sentado en el asiento de atrás, siempre a la altura de sus
## ojos (estilo Leon en Resident Evil 4), con cortes lentos entre su rostro, su perfil, un plano frontal entre los asientos
## y la ventana lluviosa (las luces de la ciudad le pasan por la cara). Cada plano: posición y punto de mira al
## empezar y al terminar (un empuje lento), campo de visión y duración (s). Se repiten en ciclo mientras dura la intro.
const SHOTS := [
	{"name": "rostro", "from": Vector3(0.58, 1.16, -0.12), "to": Vector3(0.5, 1.16, 0.0), "look_from": Vector3(-0.42, 1.16, 0.64),
		"look_to": Vector3(-0.42, 1.16, 0.64), "fov": 38.0, "seconds": 4.6},
	{"name": "frontal", "from": Vector3(0.04, 1.16, -0.34), "to": Vector3(0.0, 1.16, -0.26), "look_from": Vector3(-0.4, 1.16, 0.7),
		"look_to": Vector3(-0.42, 1.16, 0.7), "fov": 34.0, "seconds": 3.6},
	{"name": "ventana", "from": Vector3(-0.05, 1.16, 1.0), "to": Vector3(-0.22, 1.16, 0.86), "look_from": Vector3(-0.95, 1.16, 0.1),
		"look_to": Vector3(-0.95, 1.16, -0.15), "fov": 54.0, "seconds": 4.0},
	{"name": "perfil", "from": Vector3(0.15, 1.16, -0.1), "to": Vector3(0.1, 1.16, 0.05), "look_from": Vector3(-0.42, 1.16, 0.62),
		"look_to": Vector3(-0.43, 1.16, 0.62), "fov": 30.0, "seconds": 4.2},
]

const AssetFolder := preload("res://scripts/asset_folder.gd")
const TIMINGS_PATH := "res://Content/Data/intro_timings.tres"

signal finished(was_skipped: bool)

## Carpeta donde se busca "intro.ogg".
@export var audio_dir := "res://assets/audio"

var timings: Resource
var skipped := false
## Textos mostrados (en orden) y si el audio de la intro llegó a sonar; lo comprueban las pruebas.
var cards_shown: Array[String] = []
var audio_started := false

var _done := false
var _time := 0.0
var _audio := AudioStreamPlayer.new()
var _audio_tween: Tween
var _cam_base := Transform3D.IDENTITY
## Plano en curso (índice de SHOTS) y cuánto lleva; los lee la prueba de la intro.
var shot_index := 0
var shot_time := 0.0
var shot_log: Array[String] = []

@onready var _black: ColorRect = %Black
@onready var _outside: Node3D = $Outside
@onready var _cam: Camera3D = $CarCam


func _ready() -> void:
	timings = load(TIMINGS_PATH)
	super._ready()
	_black.color.a = 1.0
	_outside.speed = timings.car_speed
	_apply_shot(0.0)
	shot_log.append(str(SHOTS[0]["name"]))
	add_child(_audio)
	_start_audio()
	DialogueManager.node_finished.connect(_on_node_finished)
	GameFlow.begin_cinematic(skip)
	_run()


func _process(delta: float) -> void:
	# El auto vibra y se mece un poco; al frenar la vibración se calma.
	_time += delta
	shot_time += delta * (40.0 if DialogueManager.fast_forward else 1.0)
	while shot_time >= float(SHOTS[shot_index]["seconds"]):  # corte al siguiente plano
		shot_time -= float(SHOTS[shot_index]["seconds"])
		shot_index = (shot_index + 1) % SHOTS.size()
		shot_log.append(str(SHOTS[shot_index]["name"]))
	_apply_shot(shot_time / float(SHOTS[shot_index]["seconds"]))
	var motion := clampf(_outside.speed / maxf(float(timings.car_speed), 0.1), 0.0, 1.0)
	_cam.transform = _cam_base
	_cam.rotation += Vector3(sin(_time * 1.3) * 0.0025, sin(_time * 0.9) * 0.0035, sin(_time * 1.7) * 0.002) * (0.4 + 0.6 * motion)
	_cam.position.y += sin(_time * 9.0) * 0.004 * motion


## Coloca la cámara en el punto `t` (0-1) del plano en curso.
func _apply_shot(t: float) -> void:
	var shot: Dictionary = SHOTS[shot_index]
	var eased := smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))
	var pos: Vector3 = (shot["from"] as Vector3).lerp(shot["to"], eased)
	var look: Vector3 = (shot["look_from"] as Vector3).lerp(shot["look_to"], eased)
	_cam_base = Transform3D(Basis.looking_at((look - pos).normalized(), Vector3.UP), pos)
	_cam.fov = shot["fov"]


## Negro -> textos -> auto -> radio. Lo que sigue (la llamada y la llegada) lo dirigen las señales del diálogo.
func _run() -> void:
	await _wait(timings.black_hold)
	for card: Dictionary in DialogueManager.get_cards("INTRO_00"):
		if skipped:
			return
		var style := str(card.get("style", "title"))
		var hold: float = timings.long_card_hold if style == "body" else timings.card_hold
		cards_shown.append(str(card.get("text", "")))
		if GameFlow.title_cards != null:
			await GameFlow.title_cards.play_card(str(card.get("text", "")), style, timings.card_fade_in, hold, timings.card_fade_out)
		await _wait(timings.card_gap)
	await _wait(timings.after_cards_black)
	if skipped:
		return
	shot_index = 0  # el primer plano visible es el del rostro
	shot_time = 0.0
	shot_log = [str(SHOTS[0]["name"])]
	await _fade_black(0.0, timings.interior_fade_in)  # fundido lento al interior del auto
	await _wait(timings.interior_settle)
	if skipped:
		return
	_fade_audio(timings.intro_audio_fade_out)  # la radio corta el tema
	DialogueManager.play_node("INTRO_01")  # locutor -> INTRO_LLAMADA_LUCIA


func _on_node_finished(node_id: String) -> void:
	if node_id == "INTRO_LLAMADA_LUCIA" and not skipped and not _done:
		_arrive()


## El auto frena, las luces se detienen y la imagen se funde a negro.
func _arrive() -> void:
	var start_speed: float = _outside.speed
	var elapsed := 0.0
	while elapsed < timings.arrival_brake and not skipped:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_outside.speed = lerpf(start_speed, 0.0, smoothstep(0.0, 1.0, elapsed / maxf(float(timings.arrival_brake), 0.01)))
	await _wait(timings.arrival_hold)
	await _fade_black(1.0, timings.arrival_fade_out)
	if not skipped:
		_finish(false)


## Salta toda la intro (ESPACIO mantenido 1 s): directo al terminal, sin la llegada de Nash ni el título.
func skip() -> void:
	if skipped or _done:
		return
	skipped = true
	if GameFlow.title_cards != null:
		GameFlow.title_cards.cancel()
	DialogueManager.stop_dialogue()
	_fade_audio(0.3)
	_black.color.a = 1.0
	_finish(true)


func _finish(was_skipped: bool) -> void:
	if _done:
		return
	_done = true
	GameFlow.end_cinematic()
	GameFlow.arrival_pending = not was_skipped
	GameFlow.next_fade_in_seconds = 0.4 if was_skipped else float(timings.terminal_fade_in)
	finished.emit(was_skipped)
	GameFlow.set_state(GameFlow.State.TERMINAL)


func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and not skipped:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _fade_black(to_alpha: float, seconds: float) -> void:
	var from := _black.color.a
	var elapsed := 0.0
	while elapsed < seconds and not skipped:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_black.color.a = lerpf(from, to_alpha, smoothstep(0.0, 1.0, clampf(elapsed / seconds, 0.0, 1.0)))
	if not skipped:
		_black.color.a = to_alpha


# ---------- audio de la intro (opcional) ----------

func _start_audio() -> void:
	var stream := AssetFolder.load_audio(AssetFolder.find_file(audio_dir, "intro", AssetFolder.AUDIO_EXTS))
	if stream == null:
		return  # sin archivo: la intro sigue en silencio
	_audio.stream = stream
	_audio.volume_db = timings.intro_audio_volume_db
	_audio.play()
	audio_started = true


func _fade_audio(seconds: float) -> void:
	if not _audio.playing:
		return
	if _audio_tween:
		_audio_tween.kill()
	_audio_tween = create_tween()
	_audio_tween.tween_property(_audio, "volume_db", -60.0, maxf(seconds, 0.05))
	_audio_tween.tween_callback(_audio.stop)
