# assets/ui/loading

Imágenes de las pantallas de carga entre niveles (PNG, JPG o WebP; se ajustan a pantalla completa).
**Si la carpeta está vacía** la pantalla de carga es negra con el título del nivel.

Hay pantalla de carga al entrar a estos niveles (la intro y el terminal solo hacen fundido a negro, para no cortar la cinemática):

| Nombre de archivo | Nivel |
|---|---|
| `taxi.png` | Viaje en taxi |
| `paragsha.png` | Paragsha (garita, lobby y sala) |
| `epilogue.png` | Epílogo "PASCO, 6:00 A.M." |

Reglas para elegir la imagen:
1. Un archivo cuyo nombre empiece con la clave (`taxi.png`, `taxi_2.jpg`...). Si hay varios, se van alternando.
2. Si no hay, uno que empiece con `default` (por ejemplo `default.png`).
3. Si tampoco, cualquier imagen de la carpeta (se alternan en orden alfabético).
4. Si no hay imágenes, fondo negro con el título.

Tiempo en pantalla: `GameFlow.loading_seconds` (3 s).
