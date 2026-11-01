extends RefCounted
## Autocomprobación del paquete (`GrandTheoryAuto_CerroDePasco.exe --selfcheck -- --windowed`): comprueba que el juego exportado trae lo que necesita
## (escenas, modelos, voces vigentes de cada línea, retratos, portadas, fuentes, videos, efectos y música) y deja el resultado en
## user://selfcheck.txt y en la consola antes de salir (código 0 = todo bien, 1 = falta algo). Lo llama boot.gd; no hace nada sin la bandera.

const SFX_KEYS := ["ui_click", "ui_select", "chime_pareto", "engine_taxi", "tire_skid", "crash_heavy", "horn", "door_slam", "lights_off", "bell_toll",
	"elevator_doors", "step_walk_1", "step_run_1", "qte_start", "radio_tune", "stamp_thud"]
const MUSIC_KEYS := ["sala", "ending_verdadero"]
const VIDEOS := ["res://assets/ui/menu/menu1.ogv", "res://assets/ui/credits/creditos.ogv"]


static func requested() -> bool:
	return OS.get_cmdline_args().has("--selfcheck") or OS.get_cmdline_user_args().has("--selfcheck")


static func run(tree: SceneTree) -> void:
	var report: Array[String] = []
	var missing := 0
	# escenas y modelos
	for dir in ["res://scenes", "res://scenes/ui", "res://scenes/models"]:
		for file in DirAccess.get_files_at(dir):
			var clean := file.trim_suffix(".remap")
			if not (clean.ends_with(".tscn") or clean.ends_with(".scn")):
				continue
			var path: String = dir.path_join(clean)
			if ResourceLoader.load(path) == null:
				report.append("FALTA escena/modelo: " + path)
				missing += 1
	# voces: cada línea con su audio vigente
	var lines := 0
	var voiced := 0
	var unvoiced: Array[String] = []
	for node_id: String in DialogueManager.nodes:
		for line: Dictionary in DialogueManager.nodes[node_id].get("lines", []):
			lines += 1
			if DialogueManager._load_voice(str(line.get("id", "")), str(line.get("text", ""))) != null:
				voiced += 1
			else:
				unvoiced.append(str(line.get("id", "")))
	report.append("voces: %d de %d líneas con audio vigente" % [voiced, lines])
	if not unvoiced.is_empty():
		report.append("  sin voz: " + ", ".join(unvoiced.slice(0, 12)) + (" …" if unvoiced.size() > 12 else ""))
	# retratos y portadas
	for speaker: String in DialogueManager.speakers:
		if bool(DialogueManager.speakers[speaker].get("portrait", true)) and DialogueManager.get_portrait(speaker) == null:
			report.append("FALTA retrato: " + speaker)
			missing += 1
	for ending in ["VERDADERO", "PAZFRIA", "APAGADA", "ORGULLO"]:
		if not ResourceLoader.exists("res://assets/newspapers/FRONT_END_%s.png" % ending):
			report.append("FALTA portada: " + ending)
			missing += 1
	# fuentes, videos, efectos y música
	if UiStyle.body() == null or UiStyle.cond_bold() == null or UiStyle.semi() == null:
		report.append("FALTAN las fuentes Barlow")
		missing += 1
	for video: String in VIDEOS:
		if not ResourceLoader.exists(video):
			report.append("FALTA video: " + video)
			missing += 1
	for key: String in SFX_KEYS:
		if not Sfx.has(key):
			report.append("FALTA efecto: " + key)
			missing += 1
	for key: String in MUSIC_KEYS:
		if MusicManager.resolve(key) == "":
			report.append("FALTA música: " + key)
			missing += 1
	var text := "AUTOCOMPROBACIÓN %s: %s\n%s\n" % [str(ProjectSettings.get_setting("application/config/version", "?")),
			"TODO BIEN" if missing == 0 else "%d PROBLEMAS" % missing, "\n".join(report)]
	print(text)
	var file := FileAccess.open("user://selfcheck.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()
	tree.quit(0 if missing == 0 else 1)
