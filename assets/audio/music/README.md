# assets/audio/music

Música por escena. El nombre del archivo (sin extensión) es la clave; se aceptan `.ogg` (recomendado), `.wav` y `.mp3`.
Cada tema se repite en bucle y entra/sale con fundidos. Si no hay archivo para una clave, esa escena queda en silencio.

| Clave | Cuándo suena | Si falta, prueba con |
|---|---|---|
| `menu` | Menú principal | — |
| `terminal` | Terminal (Nash camina, jaladores, taxi) | — |
| `taxi` | Viaje en taxi (tramo manejable y cinemática del volquete) | — |
| `paragsha` | Exterior y lobby de la minera | — |
| `sala` | Sala de negociación y finales de la sala | `paragsha` |
| `epilogue_verdadero`, `epilogue_pazfria`, `epilogue_apagada`, `epilogue_orgullo` | Epílogo "PASCO, 6:00 A.M." según el final | `epilogue` |
| `epilogue` | Epílogo (cualquier final) | — |
| `credits` | Créditos | — |

La intro **no** usa esta carpeta: usa `assets/audio/intro.ogg`.

Los fundidos se configuran en `Content/Data/music_settings.tres` (Inspector de Godot): `fade_in`, `fade_out`, `volume_db`.
