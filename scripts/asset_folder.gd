extends RefCounted
## Lectura de carpetas de assets que Kevin puede llenar (o dejar vacías): pantallas de carga, imágenes de
## créditos, música e intro. Todo falla en silencio: sin archivos no hay errores ni avisos.
##
## En un juego exportado los archivos originales no existen (solo sus versiones importadas), por eso los
## nombres se leen quitando el sufijo ".import" / ".remap". Si un archivo todavía no está importado
## (carpeta recién llenada, ejecutando desde el editor) se lee directamente del disco.

const IMAGE_EXTS := ["png", "jpg", "jpeg", "webp"]
## Orden de preferencia cuando existen varios formatos con el mismo nombre.
const AUDIO_EXTS := ["ogg", "wav", "mp3"]


## Nombres de archivo (sin ".import") con alguna de las extensiones, ordenados alfabéticamente.
static func list_files(dir: String, exts: Array) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var seen := {}
	for file in DirAccess.get_files_at(dir):
		var file_name := file.trim_suffix(".import").trim_suffix(".remap")
		if file_name.get_extension().to_lower() in exts and not seen.has(file_name):
			seen[file_name] = true
			out.append(file_name)
	out.sort()
	return out


## Archivo cuyo nombre (sin extensión) es exactamente `key`, respetando el orden de `exts`. "" si no hay.
static func find_file(dir: String, key: String, exts: Array) -> String:
	var files := list_files(dir, exts)
	var wanted := key.to_lower()
	for ext: String in exts:
		for file in files:
			if file.get_basename().to_lower() == wanted and file.get_extension().to_lower() == ext:
				return dir.path_join(file)
	return ""


## Archivos cuyo nombre empieza con `prefix` (taxi.png, taxi_2.jpg...), en orden alfabético.
static func find_prefixed(dir: String, prefix: String, exts: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var wanted := prefix.to_lower()
	for file in list_files(dir, exts):
		if file.get_basename().to_lower().begins_with(wanted):
			out.append(dir.path_join(file))
	return out


static func load_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res: Variant = load(path)
		if res is Texture2D:
			return res
	var image := Image.load_from_file(path)  # sin importar: carpeta recién llenada
	if image != null and not image.is_empty():
		return ImageTexture.create_from_image(image)
	return null


static func load_audio(path: String) -> AudioStream:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res: Variant = load(path)
		if res is AudioStream:
			return res
	if not FileAccess.file_exists(path):
		return null
	# Sin importar (carpeta recién llenada o fuera de res://): se lee el archivo directamente
	match path.get_extension().to_lower():
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
		"mp3":
			return AudioStreamMP3.load_from_file(path)
	return null


## Copia del recurso con el bucle activado (no se toca el recurso compartido).
static func looped(stream: AudioStream) -> AudioStream:
	if stream == null:
		return null
	var copy: AudioStream = stream.duplicate()
	if copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = true
	elif copy is AudioStreamMP3:
		(copy as AudioStreamMP3).loop = true
	elif copy is AudioStreamWAV:
		var wav := copy as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = _wav_sample_count(wav)
	return copy


@warning_ignore("integer_division")
static func _wav_sample_count(wav: AudioStreamWAV) -> int:
	var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
	if wav.format == AudioStreamWAV.FORMAT_IMA_ADPCM:
		bytes_per_sample = 1
	var channels := 2 if wav.stereo else 1
	return wav.data.size() / (bytes_per_sample * channels)
