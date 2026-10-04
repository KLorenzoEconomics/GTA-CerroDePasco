# assets/audio

El audio final (intro y soundtrack) se agrega después. **El juego funciona sin ninguno de estos archivos**: si falta, simplemente suena silencio.

| Archivo | Quién lo usa |
|---|---|
| `intro.ogg` (o `.wav` / `.mp3`) | Reproductor de la intro (`scripts/intro_level.gd`). Empieza con la pantalla negra y se desvanece cuando entra la radio del bus. |
| `music/<clave>.ogg` | Música por escena (`scripts/autoload/music_manager.gd`). Ver `music/README.md`. |

Para recortar un tema con fundidos y dejarlo en `.ogg`:

```
python Tools/trim_audio.py "C:\ruta\tema.mp3" --start 12.5 --end 48 --fade-in 1.5 --fade-out 3 -o assets/audio/intro.ogg
```

(necesita ffmpeg: `winget install Gyan.FFmpeg`, o descomprimirlo en `Tools/ffmpeg/`; con `--dry-run` solo muestra el comando.
Sin `--end` usa hasta el final del archivo. Más opciones: `python Tools/trim_audio.py --help`)

Después de copiar archivos nuevos, abre el proyecto en Godot (o corre `Godot --headless --path . --import`) para que los importe.
