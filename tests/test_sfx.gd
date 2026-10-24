extends Node
## Efectos de sonido (Sfx):
##  - los archivos de assets/audio/efectos/ (WALK, RUN, lluvia_recortada, protesta) se encuentran por nombre y tienen prioridad
##    sobre los sintéticos de assets/audio/sfx/;
##  - cada efecto que el código pide por nombre existe (sin eso ese momento quedaría mudo);
##  - una clave sin archivo no suena ni da errores; la misma clave se reinicia en vez de apilarse;
##  - los pasos arrancan de cero cada vez que empieza a caminar o a correr y se cortan al detenerse;
##  - la lluvia y la protesta responden a la escena y a `set_protest`.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestSfx.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var sfx := Sfx

	# --- Los archivos de Kevin se encuentran y mandan sobre los sintéticos
	for key in ["walk", "run", "lluvia_recortada", "protesta"]:
		var path: String = sfx.find_path(key)
		if not path.begins_with("res://assets/audio/efectos/"):
			return _fail("'%s' debía salir de assets/audio/efectos/ (salió '%s')" % [key, path])
		if not sfx.has(key):
			return _fail("'%s' existe pero no se pudo cargar" % key)
	if sfx.find_path("ui_click") != "res://assets/audio/sfx/ui_click.wav":
		return _fail("'ui_click' debía salir de assets/audio/sfx/ (salió '%s')" % sfx.find_path("ui_click"))
	if sfx.find_path("WALK") != sfx.find_path("walk"):
		return _fail("la búsqueda no debía distinguir mayúsculas")

	# --- Todo efecto que el código pide existe
	var missing := _missing_effects()
	if not missing.is_empty():
		return _fail("el código pide efectos que no existen: %s" % ", ".join(missing))

	# --- Sin archivo: nada suena y no hay errores
	if sfx.play("no_existe_este_efecto") != null or sfx.play_3d("no_existe", Vector3.ZERO) != null:
		return _fail("un efecto sin archivo no debía sonar")
	sfx.loop("canal_mudo", "no_existe")
	if sfx.loop_active("canal_mudo"):
		return _fail("un bucle sin archivo no debía abrirse")

	# --- La misma clave se reinicia (no se apila) salvo `stack`
	var first: AudioStreamPlayer = sfx.play("ui_click")
	var second: AudioStreamPlayer = sfx.play("ui_click")
	if first == null or first != second:
		return _fail("la misma clave debía reiniciar su reproductor")
	var stacked: AudioStreamPlayer = sfx.play("ui_click", 0.0, 1.0, 0.0, Sfx.BUS_SFX, true)
	if stacked == first:
		return _fail("con stack la clave debía usar otro reproductor")

	# --- Pasos: cada cambio de marcha empieza el sonido de cero y detenerse lo corta
	sfx.footsteps(1)
	if sfx.loop_key("steps") != "walk":
		return _fail("al caminar debía sonar WALK (suena '%s')" % sfx.loop_key("steps"))
	var walk_player: AudioStreamPlayer = sfx._loops["steps"]["player"]
	if absf(float(sfx.STEP_START)) > 0.5:
		return _fail("los pasos debían empezar cerca del inicio del archivo")
	sfx.footsteps(2)
	if sfx.loop_key("steps") != "run":
		return _fail("al correr debía sonar RUN (suena '%s')" % sfx.loop_key("steps"))
	var run_player: AudioStreamPlayer = sfx._loops["steps"]["player"]
	if run_player == walk_player:
		return _fail("correr debía empezar un sonido nuevo, no seguir con el de caminar")
	sfx.footsteps(1)
	var walk_again: AudioStreamPlayer = sfx._loops["steps"]["player"]
	if walk_again == run_player or sfx.loop_key("steps") != "walk":
		return _fail("volver a caminar debía reiniciar WALK")
	sfx.footsteps(0)
	await _frames(40)
	if sfx.loop_active("steps"):
		return _fail("al detenerse los pasos debían cortarse")

	# --- Pasos sueltos (uno por pisada) y el quejido de Nash al saltar
	if not sfx.has_steps():
		return _fail("faltan los pasos cortados de WALK y RUN (python Tools/slice_steps.py)")
	sfx.step(false)
	sfx.step(true)
	if not (sfx.is_playing("step_walk_1") or sfx.is_playing("step_walk_2") or sfx.is_playing("step_walk_3") or sfx.is_playing("step_walk_4")
			or sfx.is_playing("step_walk_5") or sfx.is_playing("step_walk_6") or sfx.is_playing("step_walk_7") or sfx.is_playing("step_walk_8")
			or sfx.is_playing("step_walk_9") or sfx.is_playing("step_walk_10")):
		return _fail("un paso de caminar debía sonar")
	if sfx.has("nash_jump_1") or sfx.has("splash_land"):
		return _fail("el quejido de Nash al saltar y el chapoteo al caer se quitaron a pedido del jugador")

	# --- Bucles por canal: el mismo bucle no se reinicia al ajustar volumen y tono
	sfx.loop("prueba", "engine_taxi", -10.0, 1.0)
	var engine: AudioStreamPlayer = sfx._loops["prueba"]["player"]
	sfx.loop("prueba", "engine_taxi", -6.0, 1.4)
	if sfx._loops["prueba"]["player"] != engine or not is_equal_approx(engine.pitch_scale, 1.4):
		return _fail("ajustar un bucle en marcha no debía reiniciarlo")
	sfx.loop("prueba", "engine_taxi", -6.0, 1.0, 0.1, Sfx.BUS_SFX, 0.0, true)
	if sfx._loops["prueba"]["player"] == engine:
		return _fail("restart debía empezar el bucle otra vez")
	sfx.stop_loop("prueba", 0.05)
	await _frames(40)
	if sfx.loop_active("prueba"):
		return _fail("stop_loop debía apagar el bucle")

	# --- Protesta: sube y baja hacia lo pedido y se apaga
	sfx.set_protest(-12.0, 1500.0)
	await _frames(120)
	if absf(sfx.protest_db() - (-12.0)) > 0.5 or not sfx.loop_active("protest"):
		return _fail("la protesta debía sonar a -12 dB (suena a %.1f)" % sfx.protest_db())
	sfx.set_protest(Sfx.SILENT_DB)
	await _frames(200)
	if sfx.loop_active("protest"):
		return _fail("la protesta debía apagarse con SILENT_DB")

	# --- Lluvia: según la escena. Un nodo suelto (sin lluvia) con estado TERMINAL = dentro del auto; con lluvia = afuera
	GameFlow.state = GameFlow.State.TERMINAL
	var player := Node3D.new()
	player.name = "Player"
	var rain := GPUParticles3D.new()
	rain.name = "Rain"
	rain.emitting = false
	player.add_child(rain)
	stage.add_child(player)
	await _frames(5)
	if sfx.rain_mode() != "car":
		return _fail("terminal sin lluvia sobre Nash debía oírse desde el auto (modo '%s')" % sfx.rain_mode())
	rain.emitting = true
	await _frames(200)
	if sfx.rain_mode() != "out" or not sfx.loop_active("rain"):
		return _fail("con lluvia sobre Nash debía oírse afuera (modo '%s')" % sfx.rain_mode())
	GameFlow.state = GameFlow.State.PARAGSHA
	rain.emitting = false
	await _frames(5)
	if sfx.rain_mode() != "indoor":
		return _fail("en la empresa sin lluvia sobre Nash debía oírse apagada (modo '%s')" % sfx.rain_mode())
	GameFlow.state = GameFlow.State.CREDITS
	await _frames(300)
	if sfx.loop_active("rain"):
		return _fail("en los créditos no debía llover")
	GameFlow.state = GameFlow.State.INTRO

	_done = true
	print("PASS  efectos de sonido: archivos de la carpeta, reinicio, pasos, lluvia y protesta")
	get_tree().quit(0)


## Claves de efectos que aparecen en las llamadas a Sfx de los scripts y no tienen archivo.
func _missing_effects() -> Array[String]:
	var found := {}
	var calls := RegEx.new()
	calls.compile("Sfx\\.(?:play|play_3d|play_on|attach_loop_3d)\\((?:[^\"\\n),]*,\\s*)?\"([a-z0-9_]+)\"")
	var loops := RegEx.new()
	loops.compile("Sfx\\.loop\\(\"[a-z_0-9]+\",\\s*\"([a-z0-9_]+)\"")
	var inner := RegEx.new()
	inner.compile("\\b(?:play|play_3d|attach_loop_3d)\\(\"([a-z0-9_]+)\"")
	var inner_loop := RegEx.new()
	inner_loop.compile("\\bloop\\(\"[a-z_0-9]+\",\\s*\"([a-z0-9_]+)\"")
	var ternary := RegEx.new()
	ternary.compile("\"([a-z0-9_]+)\" if [^\\n]*? else \"([a-z0-9_]+)\"")
	for dir in ["res://scripts", "res://scripts/autoload", "res://scripts/ui"]:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			var text := FileAccess.get_file_as_string(dir.path_join(file))
			for pattern in [calls, loops]:
				for m in pattern.search_all(text):
					found[m.get_string(1)] = true
			if file == "sfx_manager.gd":
				for m in inner.search_all(text) + inner_loop.search_all(text):
					found[m.get_string(1)] = true
			for line in text.split("\n"):
				if "Sfx." in line or file == "sfx_manager.gd":
					var m := ternary.search(line)
					if m != null and ("play(" in line or "loop(" in line or "play_on(" in line or "play_3d(" in line):
						found[m.get_string(1)] = true
						found[m.get_string(2)] = true
	# los silenciados a propósito (Tools/sfx_prompts.json "silenced": sonaban a videojuego) no tienen archivo y las llamadas quedan mudas
	var silenced: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Tools/sfx_prompts.json")).get("silenced", [])
	var missing: Array[String] = []
	for key: String in found:
		if key.ends_with("_") or key in silenced:  # "nash_jump_" es un prefijo (nash_jump_1..3)
			continue
		if not Sfx.has(key):
			missing.append(key)
	missing.sort()
	return missing


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  efectos de sonido: ", reason)
	get_tree().quit(1)
