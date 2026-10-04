# GRAND THEORY AUTO: CERRO DE PASCO
> **Cambio de motor (2026-10-03):** el proyecto migró de Unreal Engine 5 a **Godot 4 + GDScript** porque el equipo de desarrollo (Ryzen 5 2400G / Vega 11 integrada / 16 GB RAM / HDD) no aguanta Unreal. El modelo económico (§1) y el guion base (§6) siguen siendo la fuente de verdad.
> **Iteración 2 (2026-10-03):** retratos junto a los subtítulos, interfaz de llamada estilo GTA (`INTRO_LLAMADA_LUCIA`), afiche y portada de Lucía (placeholders), tramo manejable de 20 s en el taxi (`TAXI_LLAMADA_WILMER`), panel "LO QUE ESTÁ EN JUEGO", traducción en lenguaje simple durante la Visión, "¿VALIÓ LA PENA?" y epílogo "PASCO, 6:00 A.M." distinto por final. Ver §2, §4, §5, §6 y §9.
> **Iteración 3 (2026-10-04):** intro estilo *Arkham Knight* (negro → 4 textos → bus bajo la lluvia → locutor → llamada de Lucía → llegada al terminal → título), controles sin tutoriales (SHIFT corre, ESPACIO avanza el diálogo o salta, ESPACIO mantenido 1 s salta la cinemática con un anillo), el jugador **maneja a Wilmer** ("Agárrese, causa."), encuadre de la sala hacia la protesta del ventanal, pantallas de carga y créditos con imágenes de `assets/ui/`, sistema de música por escena (sin archivos: silencio) y `Tools/trim_audio.py`. **El audio final (intro y soundtrack) va después, cuando estén las voces: por ahora no hay música integrada.** Ver §0.3, §2, §3, §4 y §6.
> **Iteración 4 (2026-10-04):** el taxi se maneja **de la salida a la garita sin cinemáticas** (ruta nueva de ~370 m con curvas cerradas y abiertas, subidas y bajadas, tráfico, el Castillo de Lourdes a la vista y frenado automático en la garita; ya no hay paso elevado ni volquete), el final verdadero **sin Wilmer** termina con Nash alejándose bajo la lluvia, el cartel de llegada dice **EMPRESA ADMINISTRADORA – CRÁTER S.A.A.**, la protesta lleva **carteles hechos a mano** (cartón con letra irregular, algunos mojados) y el panel de la Visión de Equilibrio (**LO QUE ESTÁ EN JUEGO**) dura ≥ 8 s, sigue toda la elección y se oculta o muestra con Q. Ver §2, §3, §4, §5 y §6.
### Misión única: "Equilibrio a 4,338 metros"
Un juego de **Kevin Adolfo Lorenzo Condor** · Lateralus Project
Proyecto académico — Grupo 4: Negociación salarial en minería (MTPE – SUNAFIL)

---

## 0. Contexto para Claude Code (LEER PRIMERO)

- **Motor:** Godot 4.x (probado con 4.7.2 en `E:\Godot`), **GDScript**. Proyecto en `E:\Proyectos\CerroDePasco_Godot`.
- **Renderer:** Forward+ (Vulkan) con **presupuesto bajo para GPU integrada (Vega 11)**: ver sección 0.1. Si en el equipo de Kevin va lento, arrancar con `--rendering-method gl_compatibility`.
- **Plazo:** 48 horas. **Duración de la misión:** 3 minutos máximo en la ruta dorada. ⚠ **La estimación actual es 5:05 hasta la decisión final** (5:49 con epílogo y créditos; ver §2 y `dev/estimate_runtime.py`): hay que recortar.
- **Kevin** maneja el editor de Godot (escenografía, luces, modelos, animaciones). **Claude Code** escribe GDScript, JSON, scripts de Python y construye las escenas base por script (`dev/build_scenes.gd`).
- Las escenas `.tscn` se generan con `dev/build_scenes.gd`; **si Kevin las edita a mano en el editor, no volver a ejecutar el builder sin avisar** (sobrescribe).
- Código y nombres en inglés; comentarios y textos del juego en español peruano.
- **Prioridad absoluta: que la ruta dorada funcione de inicio a fin.** Nada de features extra hasta que eso esté completo y exportado.
- Todo diálogo y lógica de decisiones vive en **`Content/Data/Dialogues.json`** (data-driven). No hardcodear líneas en GDScript.
- Al exportar, añadir `*.json` (y `*.wav`) en *Export → Resources → Filters to export non-resource files*.
- **Pruebas:** `powershell -ExecutionPolicy Bypass -File dev\run_tests.ps1` corre las 21 pruebas (20 de Godot en headless y las de las herramientas en Python; cualquier `ERROR` de script las hace fallar). `dev/shots.gd` saca capturas con ventana real (ver `README.md`).
- **Texto provisional:** lo marcado `_placeholder` en `Dialogues.json` (llamada de Lucía, epílogos, veredictos, traducciones, subtítulos del panel de apuestas) es borrador; Kevin lo reemplaza. Las texturas de `assets/` son placeholders generados por `Tools/make_placeholders.py` (llevan la marca PLACEHOLDER).

### 0.1 Presupuesto gráfico (Vega 11 + 16 GB + HDD)
- Resolución 3D al 75 % con FSR 1.0 (`rendering/scaling_3d`), MSAA/SSAA desactivados.
- **Prohibido:** SDFGI, VoxelGI, SSR, SSAO, SSIL, niebla volumétrica, glow pesado. Niebla = `fog_enabled` simple (exponencial).
- Sombras: solo la luz direccional puede tener sombras, atlas 1024. Farolas sin sombra.
- Lluvia: un `GPUParticles3D` (~800 partículas) que sigue al jugador, no volumétrico.
- Multitudes con `MultiMeshInstance3D`. Geometría = blockout de cajas; nada de texturas 4K.
- Texturas ≤ 1024 px, audio en OGG/WAV, nada se carga en caliente desde disco durante la misión (HDD mecánico).

### 0.2 Reglas técnicas aprendidas (no repetir los errores)
- **Los `MultiMesh` se rellenan en `_ready`** (`route_dressing.gd`, `crowd_fill.gd`): un MultiMesh guardado desde Godot en modo `--headless` pierde sus instancias (el servidor de render "dummy" no las conserva) y la escena queda vacía. Nunca rellenarlos en `dev/build_scenes.gd`.
- Las **lambdas de GDScript capturan las variables locales por valor**: para devolver datos desde una lambda usar una variable miembro o un `Dictionary`.
- Un `Control` anclado (p. ej. la tarjeta de llamada) no se desliza con `position`: animar `offset_left`/`offset_right`.
- El contorno de un `Label3D` no sigue a `modulate`: igualar `outline_modulate.a`.
- El parámetro de un shader no se puede animar con `shader_parameter/x` en headless: usar una propiedad propia con `set_shader_parameter` (ver `equilibrium_vision.gd`).
- Los scripts de UI buscan nodos por nombre único (`%PortraitFrame`, `%CallPanel`...). Si Kevin renombra uno en el editor, se rompe la UI.
- Las cinemáticas se escriben con **bucles por fotograma** (`await get_tree().process_frame` acumulando `get_process_delta_time()`), no con `Tween`: así se pueden cancelar al saltarlas, aceleran con el avance rápido y respetan `--fixed-fps` en las pruebas.
- Las pruebas con tiempos se corren con `--fixed-fps 60` (el tiempo simulado no depende de la máquina). Un cambio de escena de `GameFlow` libera la escena actual: las pruebas ponen un nodo suelto como `current_scene` para sobrevivir.
- En headless el viewport **no es 16:9** (≈1280×1280): las pruebas que miden pantalla fijan `get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP`. Tampoco se puede leer un `MultiMesh` (el render "dummy" no guarda instancias): `ProtestCrowd.body_position(i)` expone las posiciones.
- Para que el QTE funcione a toda velocidad no puede esperar a que termine un comentario: el QTE tiene prioridad sobre las líneas de Wilmer en el tramo manejable.
- El auto del taxi (`arcade_car.gd`) **no usa física**: se mueve en *coordenadas de calle* (`s` distancia, `d` desplazamiento lateral, `psi` giro respecto a la calle) sobre el `RoadModel` de la ruta. Así sigue curvas y cuestas sin rebotes ni ruedas enganchadas y los rieles son un límite lateral (`lateral_limit`). El frenado de la garita compensa la curvatura para no irse a un riel dentro de una curva.
- **No guardar `Resource` (mallas, materiales) en `static var`**: quedan vivos al cerrar y Godot imprime `ERROR: ... resources still in use at exit`, que el corredor de pruebas toma como fallo. Los cachés van en la instancia (ver `protest_signs.gd`).
- `Image.effect_noise` de Pillow no es reproducible: los generadores de texturas (`Tools/make_signs.py`) usan su propia semilla para que regenerar los PNG no cambie los archivos. Los PNG nuevos hay que importarlos (`Godot --headless --path . --import`) y se versionan con su `.png.import`.
- El tiempo del panel de apuestas va con `Tween`/`Timer` escalados por `DialogueManager.speed_scale` (las pruebas lo suben para no esperar); un `Tween` que se mata no reanuda un `await` pendiente, así que quien espera revisa que su panel siga vigente.

### 0.3 Assets que se llenan después (el juego funciona sin ellos)
Todo es opcional: si falta el archivo o la carpeta, el juego sigue sin errores (silencio, pantalla negra con título o solo la tarjeta de texto). Después de copiar archivos abre el proyecto en Godot (o `Godot --headless --path . --import`).

| Dónde | Qué | Si falta |
|---|---|---|
| `assets/audio/intro.ogg` (o `.wav`/`.mp3`) | Tema de la intro; empieza en el negro y la radio del bus lo corta con un fundido | Intro en silencio |
| `assets/audio/music/<clave>.ogg` | Música por escena con fundido cruzado y bucle: `menu`, `terminal`, `taxi`, `paragsha`, `sala` (si falta, `paragsha`), `epilogue_<final>` (si falta, `epilogue`), `credits`. La intro no usa esta carpeta | Silencio |
| `assets/ui/loading/` | Imágenes de las pantallas de carga (`taxi*`, `paragsha*`, `epilogue*`, `default*`; se alternan) | Negro con el título del nivel |
| `assets/ui/credits/` | Imágenes de los créditos (orden alfabético) antes de la tarjeta de texto | Solo la tarjeta |
| `assets/signs/SIGN_<ID>.png` y `SIGN_<ID>_WET.png` | Carteles hechos a mano de las protestas (los genera `Tools/make_signs.py` desde `protestSigns` del JSON; se pueden reemplazar por arte real con el mismo nombre) | Cartón liso con el texto escrito encima |
| `Audio/VO/<LineId>.wav` o `Tools/out/VO/<LineId>.wav` | Voces (`Tools/generate_voices.py`); su duración manda sobre la estimada | Duración estimada por palabras |

`python Tools/trim_audio.py tema.mp3 --start 0:30 --end 1:20 --fade-in 1 --fade-out 3 -o assets/audio/intro.ogg` recorta con fundidos y deja el `.ogg` (necesita ffmpeg; ver §7). Volumen y fundidos: `Content/Data/music_settings.tres` (música) e `intro_timings.tres` (intro).

---

## 1. Modelo económico (fuente de verdad, no modificar)

Pagos (Empresa, Sindicato):

| | Sindicato negocia | Sindicato va a huelga |
|---|---|---|
| Oferta 8 % | (100, 95) — total 195 | (70, 80) — total 150 |
| Oferta 4 % | (120, 70) — total 190 | (60, 55) — total 115 |

- Negociar es estrategia dominante del sindicato (95>80, 70>55).
- Equilibrio de Nash único: **(4 %, Negocia) = (120, 70)**.
- Inducción hacia atrás (empresa mueve primero): mismo resultado. **La amenaza de huelga no es creíble.**
- Resultado eficiente: (8 %, Negocia) = 195. Se pierden 5 de valor en el equilibrio.
- **Final verdadero:** 8 % + cláusula de productividad y 2 años de paz laboral, conciliado por MTPE y fiscalizado por SUNAFIL → **Empresa 122 / Sindicato 73** (mejora de Pareto sobre 120/70).

---

## 2. Estructura de la misión (ruta dorada)

| # | Beat | Escena (`GameFlow`) | Estimado | Tipo |
|---|---|---|---|---|
| 1 | **Intro:** negro → 4 textos → fundido lento al interior de un bus bajo la lluvia → locutor (`INTRO_01`) → **llamada de Lucía** (`INTRO_LLAMADA_LUCIA`) → el bus llega y frena | `Intro.tscn` | 0:50 | Cinemática (saltable) |
| 2 | Nash baja del bus y aparece el título **GRAND THEORY AUTO: CERRO DE PASCO**; camina por el terminal, escena de jaladores (automática), taxi | `Terminal.tscn` | 1:09 | Cinemática + jugable (3ra persona) |
| 3 | Taxi: Wilmer dice "Agárrese, causa." → **el jugador maneja la ruta entera** (curvas cerradas y abiertas, cuestas, tráfico, Castillo de Lourdes, QTE; ≤ 20 s a velocidad normal) → el taxi frena solo en la garita → llegada | `Taxi.tscn` | 0:36 | Jugable, **sin cinemáticas** |
| 4 | Pantalla de carga con el cartel **EMPRESA ADMINISTRADORA – CRÁTER S.A.A.**, mineros con carteles, Lourdes, ascensor de vidrio | `Paragsha.tscn` | 0:37 | Jugable corto |
| 5 | Sala: Lucía, Visión de Equilibrio, matriz en el vidrio, **LO QUE ESTÁ EN JUEGO** (≥ 8 s, Q lo oculta) + 2 decisiones con tiempo + final (el verdadero termina con Nash alejándose bajo la lluvia) | `Paragsha.tscn` (NEGOTIATION / ENDING) | 1:52 | Diálogo + mecánica + elección |
| 6 | Epílogo **PASCO, 6:00 A.M.** (uno por final, con portada de periódico) + **¿VALIÓ LA PENA?** | `Dawn.tscn` | 0:35 | Cinemática + UI |
| 7 | Créditos (imágenes de `assets/ui/credits/` + tarjeta de texto) | `Dawn.tscn` | 0:08 (+0:06 por imagen) | Cinemática |

Regla de producción: **solo se construye lo que la cámara ve.** La única parte manejable es el taxi, y es **toda la ruta**: el jugador maneja a Wilmer de la salida a la garita con un auto arcade (sin `VehicleBody3D`, sin bugs de física) sobre una ruta de calles empinadas con curvas (`scripts/route_builder.gd`); al llegar, el taxi frena solo y sigue la escena de llegada. No hay piloto automático ni cinemáticas intermedias.

### Controles (sin tutoriales ni carteles en pantalla)

| Tecla | Hace |
|---|---|
| WASD / flechas | Mover (en el tramo manejable: W/S acelerar y frenar, A/D girar) |
| **SHIFT** | Correr (×1.75; el campo de visión se abre un poco) |
| **ESPACIO** | Pasa a la siguiente línea del diálogo; sin diálogo, **salta**; en el QTE del taxi se machaca |
| **ESPACIO mantenido 1 s** en una cinemática | La salta entera, con un anillo circular que se va llenando (aparece a los 0.2 s). Intro y llegada: directo al terminal con control; nodos `"cinematic": true` (llegada del taxi, finales) y créditos: avance rápido hasta el siguiente momento jugable |
| E / Q | Interactuar (el prompt solo dice "Interactuar") / Visión de Equilibrio. Mientras hay un panel **LO QUE ESTÁ EN JUEGO** en pantalla (hasta que se cumple su tiempo mínimo), Q **oculta o muestra el panel** |
| 1–3 o clic | Elegir opción |

### Duración estimada (medida con `dev/estimate_runtime.py`)

```
python dev/estimate_runtime.py              # tabla por escena + detalle de cada una
python dev/estimate_runtime.py --verbose    # además, cada línea con su duración y su origen (wav / est.)
```

Por escena suma **voz** (la duración real del `.wav` en `Audio/VO/<id>.wav` o `Tools/out/VO/<id>.wav` si existe; si no, `max(2.0, palabras × 0.38)` s como `DialogueManager`), **cine** (tarjetas, fundidos, timbre de la llamada, pausas, panel de apuestas; los tiempos de la intro salen de `intro_timings.tres`), **juego** (supuestos de caminata y decisiones, editables al inicio del script, y la ruta del taxi: largo de `route_builder.gd` ÷ velocidad normal + el frenado de la garita) y **carga**. Con las voces aún sin generar (0 de 45 líneas con `.wav`):

| Escena | voz | cine | juego | carga | total | acumulado |
|---|---|---|---|---|---|---|
| 1 Intro | 21 s | 29 s | — | — | 0:50 | 0:50 |
| 2 Terminal | 38 s | 9.0 s | 20 s | 2.0 s | 1:09 | 1:59 |
| 3 Taxi | 11 s | 0.8 s | 19 s | 5.5 s | 0:36 | 2:35 |
| 4 Paragsha | 20 s | 2.2 s | 10 s | 5.5 s | 0:37 | 3:13 |
| 5 Sala (hasta la decisión final) | 91 s | 16 s | 6.0 s | — | 1:52 | **5:05** |
| 6 Epílogo + ¿VALIÓ LA PENA? | 11 s | 19 s | — | 5.5 s | 0:35 | 5:41 |
| 7 Créditos (sin imágenes) | — | 8.0 s | — | — | 0:08 | 5:49 |

**La ruta dorada estima 5:05 contra el tope de 3:00.** Para volver a 3:00 hay que recortar ~2:05 de texto o mover beats opcionales fuera de la ruta dorada (lo que más pesa: `SALA_LUCIA` 27 s, `TERM_TAXI` 22 s, `SALA_PROPUESTA` 22 s, `TERM_JALADORES` 16 s, `PAR_LOURDES` 14 s, `END_VERDADERO` 13 s); las voces reales cambiarán estas cifras. El taxi bajó de 1:12 a 0:36 al quitar la cinemática del volquete.

---

## 3. Niveles

- **L_MainMenu** — logo (fuente Pricedown), botón "JUGAR", lluvia de fondo, crédito "Un juego de Kevin Adolfo Lorenzo Condor". Su música es la clave `menu`.
- **L_Intro** (`Intro.tscn`, `scripts/intro_level.gd`) — interior de un bus de noche visto desde un asiento: cristal con gotas de lluvia (`rain_glass.gd`), limpiaparabrisas (`wipers.gd`), luces de la ciudad, postes y faros que pasan (`bus_scroller.gd`: el bus "avanza" sin moverse) y vibración de cámara. Empieza en negro total. Todos los tiempos están en `Content/Data/intro_timings.tres` (Inspector de Godot).
- **L_Terminal** — área jugable ~60×80 m: andén con 2 buses, carpas amarillas de comida, puesto de anticuchos, quiosco de periódicos, 3 jaladores, salida a la calle donde espera el taxi. **Afiche de Lucía en una pared y portada del periódico con su foto en el quiosco** (placeholders en `assets/`). Noche, lluvia, neblina. Si se llega desde la intro sin saltarla, el bus del andén sur (letrero PASCO) abre la puerta, Nash baja, camina al andén y aparece el título del juego antes de dar el control (`terminal_level.gd`).
- **L_Taxi** (`Taxi.tscn`, `scripts/taxi_level.gd`) — el jugador maneja a Wilmer **de la salida a la garita**, sin cinemáticas. Ruta de ~370 m (`scripts/route_builder.gd`: tramos rectos y arcos más un perfil de alturas) que a 20 m/s (72 km/h, la "velocidad normal") dura 18.5 s: salida recta, **curva abierta a la izquierda** subiendo, **horquilla cerrada a la derecha** (radio 16 m), **horquilla cerrada a la izquierda** en lo alto (radio 15 m), **curva abierta a la derecha** ya bajando y una ese moderada antes de la recta final a la garita. Desnivel de 14 m con pendientes de 10 a 16 % (cuestas como las de Cerro de Pasco), laderas (a la izquierda el cerro sube, a la derecha el valle baja) y casas con ventanas encendidas apoyadas en ellas. **Tráfico** de combis y taxis en dos carriles (los de ida con el sentido del jugador y los de vuelta de frente) que da la vuelta fuera de la vista. El **Castillo de Lourdes** está sobre un cerro delante de la salida (silueta con ventanas encendidas que atraviesan la niebla): se ve de frente al arrancar y otra vez al salir de la primera horquilla. Al final, la **garita de Cráter** con pluma baja y línea de parada: el taxi frena solo ahí. **Ya no existen el paso elevado ni el volquete** (ni lo que cruzaba por arriba).
- **L_Paragsha** — exterior de la garita con decenas de mineros (unos pocos con **carteles hechos a mano**), lobby de mármol con logo de Compañía Minera Cráter S.A.A. y maqueta del tajo, ascensor de vidrio y la **sala de directorio elevada (piso a 4.5 m) con un ventanal al norte**. Abajo, a 48–80 m del ventanal, la **protesta**: 70 mineros NPC con linternas frontales encendidas, puños, la banderola "8 % O PARAMOS" y unos 14 **carteles hechos a mano** ("SIN MINEROS NO HAY MINA", "NUESTROS PULMONES NO SON GRATIS", "RESPETO AL MINERO", "¡JUSTICIA SALARIAL!" y el del 8 %: cartón con letra irregular sostenido en alto, algunos mojados; no todos llevan). La cámara de la sala (`sala_camera.gd`) tiene un **plano abierto** (diálogos, Visión y matriz; ve la mesa, a Nash junto al ventanal y la banderola por encima de la cabeza de Lourdes) y un **plano del ventanal** (decisiones: la banderola y las linternas quedan en la franja libre entre el panel de apuestas, arriba, y las opciones, abajo, y los mineros se agitan). Todo el encuadre es exportado (Inspector).
- **L_Dawn** — epílogo "PASCO, 6:00 A.M.": plaza con multitud, ciudad a los lados y el tajo (pared de 7 terrazas con focos). Una escena, cuatro cinemáticas (cielo, luces del tajo, camiones, multitud y cámara cambian según el final; ver §6).

---

## 4. Sistemas en GDScript

| Equivalente Godot | Tipo | Responsabilidad |
|---|---|---|
| `DialogueManager` (`scripts/autoload/dialogue_manager.gd`) | Autoload | Carga `Dialogues.json` (`game_title`). `play_node(id)`: audio (`res://Audio/VO/<LineId>.wav` o `res://Tools/out/VO/<LineId>.wav`) y señales `node_started`, `line_started(speaker, text, duration, thought)`, `choices_presented`, `choice_made`, `screen_text`, `node_finished`, `dialogue_stopped`. Extras de presentación (todo desde el JSON): `call_started/call_connected`, `stakes_presented` / `stakes_ready`, `translation_changed`, `vision_requested`, `zoom_requested`, `worth_it_requested`, `credits_requested`, `node_event` (`onStart`/`onFinish`). Control del jugador: `can_advance()` / `skip_line()` (ESPACIO pasa de línea), `fast_forward_cinematic()` (los temporizadores corren ×40 por los nodos `"cinematic": true`), `get_cards(id)` (tarjetas de la intro), `stakes_appeared(id)` (la UI avisa que el panel de apuestas terminó de aparecer: recién ahí corren la pausa de lectura y el tiempo de la decisión), `protest_signs` (carteles de la protesta del JSON), `external_done(id)` (un nodo que dirige una UI, como los créditos, avisa que terminó). Retratos: `get_portrait(speaker)` (`res://assets/portraits/<SPEAKER>.png`), nombre y cargo: `get_speaker_name/role`. |
| `ConsequenceManager` (`scripts/autoload/consequence_manager.gd`) | Autoload | Termómetro Social (0–100, inicia en 78; `END_VERDADERO` lo fija en 12), flags (`LuciaOfendida`), `thermometer_changed`, `memory_notice(text)`, guarda el final alcanzado (`ending`; para probar: `-- --ending=END_APAGADA`). |
| `GameFlow` (`scripts/autoload/game_flow.gd`) | Autoload | Estados `INTRO → TERMINAL → TAXI → PARAGSHA → NEGOTIATION → ENDING → EPILOGUE → CREDITS`; transiciones de escena: fundido a negro y, **solo al entrar a TAXI, PARAGSHA y EPILOGUE, pantalla de carga** con una imagen de `assets/ui/loading/` (si no hay, negro con el cartel del nivel: "EMPRESA ADMINISTRADORA – CRÁTER S.A.A." al llegar a la empresa, "PASCO, 6:00 A.M." en el epílogo). Objetivo y prompt del HUD; bloqueos del jugador; `vision_active`; mapa de input (WASD/flechas, SHIFT, E, Q, ESPACIO); **ESPACIO**: `_input` pasa de línea y `_process` mide el ESPACIO mantenido (`skip_progress` → anillo) y salta la cinemática activa (`begin_cinematic(callable)` / `end_cinematic()`); instancia las 10 UI; `--test-node=ID`. |
| `MusicManager` (`scripts/autoload/music_manager.gd`) | Autoload | Música por escena según `GameFlow.state_changed`: lee `assets/audio/music/<clave>.ogg` (también `.wav`/`.mp3`) con fundido cruzado y bucle; sin archivo no hace nada. Fundidos y volumen en `Content/Data/music_settings.tres`. |
| `AssetFolder` (`scripts/asset_folder.gd`) | Helper estático | Lista y carga archivos de carpetas opcionales (imágenes y audio) tolerando que la carpeta o el archivo no existan y los sidecars `.import`; también lee `.ogg/.wav/.mp3` sin importar. |
| `Interactable` (`scripts/interactable.gd`) | `Area3D` | Prompt "Interactuar" (sin nombre de tecla), dispara un nodo de diálogo con E; `auto_trigger` para triggers (TERM_JALADORES). |
| `EquilibriumVision` (`scripts/equilibrium_vision.gd`) | `Node` hijo del jugador | **Q** (o un nodo con `"vision": true`): shader de pantalla azul desaturado, lluvia en cámara lenta, pagos sobre nodos del grupo `payoffs` (meta `payoff_text`). |
| `MatrixBoard` (`scripts/matrix_board.gd`) | `Node3D` | Matriz 2×2 con `Label3D`: `play_write_sequence()`, `play_backward_induction()`, `show_pareto_deal()`. |
| `IntroLevel` (`scripts/intro_level.gd`, `intro_timings.gd`) | Nivel | La intro: negro → `INTRO_00.cards` → bus → `INTRO_01` → llamada de Lucía → llegada. Lee `intro_timings.tres` (`IntroTimings`, un `Resource`) y reproduce `assets/audio/intro.ogg` si existe. Es saltable (ESPACIO 1 s). |
| `TerminalLevel` (`scripts/terminal_level.gd`) | Nivel | La llegada: Nash baja del bus (`ArrivalCam`) y aparece el título (`GameFlow.title_cards`). Saltable. |
| `TitleCards` (`scripts/ui/title_cards.gd`) | `CanvasLayer` | Tarjetas de texto sobre negro con estilos `title`, `sub`, `clock`, `body` y `game_title`; `play_card()` es una corrutina cancelable. |
| `TaxiLevel` (`scripts/taxi_level.gd`) | Nivel | Modos `WAIT → DRIVE → STOPPING → ARRIVED`. `TAXI_AGARRESE` (`onFinish: start_drive`) suelta el volante: el jugador maneja el `ArcadeCar` por toda la ruta. Suenan el Castillo (`castle_trigger_s`), la combi (a los 4 s) y el QTE (`qte_trigger_s`, con prioridad). Al entrar en la zona de frenado (`brake_distance` antes de la línea de parada, `stop_margin` antes del final) el auto frena solo y, al detenerse, empieza `TAXI_LLEGADA`. Una sola cámara de persecución para todo el viaje; HUD con barra de avance y km/h. |
| `ArcadeCar` (`scripts/arcade_car.gd`) | `Node3D` | Auto arcade en coordenadas de calle (`s`, `d`, `psi`; ver §0.2): W/S acelerar y frenar, A/D girar (a alta velocidad gira menos: una horquilla de radio 15 m obliga a bajar de ~60 km/h), la cuesta frena o empuja, los rieles limitan `d` y avisan (`bumped`), el tráfico lo golpea por `Area3D`, `boost()` del QTE y `begin_stop()` (frenado automático con compensación de curvatura; emite `stopped`). |
| `RouteBuilder`, `RoadModel` (`scripts/route_builder.gd`, `road_model.gd`) | Helpers estáticos | La ruta del taxi: `SEGMENTS` (rectas y arcos en planta), `ELEVATION` (perfil de alturas), `NORMAL_SPEED`/`MAX_DRIVE_SECONDS` y la posición del castillo. `RoadModel` toma el `Path3D` y da posición, rumbo, curvatura, pendiente y `project(punto) → (s, d)`. El estimador de tiempos lee `SEGMENTS` de aquí. |
| `RouteScenery` (`scripts/route_scenery.gd`) | `Node3D` | Genera al arrancar la calzada (cinta de asfalto), las laderas (cerro a la izquierda, valle a la derecha; se acortan por dentro de las curvas cerradas) y las casas con ventanas (dos `MultiMesh`). |
| `TrafficCar` (`scripts/traffic_car.gd`) | `PathFollow3D` | Combis y taxis en un `Path3D` **cerrado** que recorre la ruta por dos carriles, con retornos en U fuera de la vista (`visible_ranges` marca los tramos donde se ven). Misma velocidad para todos: no se atraviesan. |
| `RouteDressing`, `CrowdFill` | `Node3D`, `MultiMeshInstance3D` | Rellenan en `_ready` los `MultiMesh` de rieles y rayas de la calle y de la multitud de la garita (ver §0.2); `CrowdFill` también reparte los carteles. |
| `ParagshaLevel` (`scripts/paragsha_level.gd`) | Nivel | Ascensor, encadena los nodos de la sala, dirige la matriz y, en las decisiones, acerca la cámara al ventanal, agita la protesta y oculta la matriz. En `END_VERDADERO`, al salir la tarjeta del final, corta a `EndingCam`: Nash camina hacia el norte entre los mineros que festejan, con la cámara detrás de él (pasa por debajo de la banderola) y una luz cálida que lo sigue. |
| `SalaCamera` (`scripts/sala_camera.gd`) | `Camera3D` | Plano abierto ↔ plano del ventanal (`set_window_shot()`), todo exportado. |
| `ProtestCrowd` (`scripts/protest_crowd.gd`) | `Node3D` | 70 mineros en 3 `MultiMesh` (cuerpos, puños, linternas con halo aditivo) y un pasillo libre en el centro; `set_intensity()` (0–1): en calma se mecen, en las decisiones se balancean fuerte, saltan y levantan los puños **y los carteles** (`sign_share`: ~20 % lleva uno). |
| `ProtestSigns` (`scripts/protest_signs.gd`) | Helper estático | Carteles hechos a mano: reparte los diseños de `protestSigns` entre quienes los llevan (todos salen, secos y mojados), arma cada cartel (cartón de frente con su textura, de espaldas liso y palo) y comparte mallas y materiales por un caché de la multitud. Mojados: más oscuros, con brillo. |
| `Dawn` (`scripts/dawn.gd`) | `Node3D` | Epílogo: cielo, luces del tajo (cascada al encender/apagar), camiones, multitud y cámara distintos por final. |
| `Qte` (`scripts/qte.gd`) | `CanvasLayer` | QTE "¡MÁS RÁPIDO!" (ESPACIO, 8 pulsaciones en 1.5 s, sin carteles). Éxito = empujón de velocidad y línea de Wilmer; fallo = otra línea. |
| `Player` (`scenes/Player.tscn`) | `CharacterBody3D` | Tercera persona, WASD, **SHIFT corre**, **ESPACIO salta** (solo sin diálogo), ratón para la cámara, E interactuar, Q visión, Esc suelta el ratón. |

UI (escenas en `scenes/ui/`, instanciadas por `GameFlow`; `layer` entre paréntesis):
- `HUD.tscn` (5): objetivo, Termómetro Social, prompt de interacción, aviso de memoria.
- `ZoomView.tscn` (9): imagen ampliada (portada del quiosco, portada del periódico del epílogo).
- `Subtitles.tscn` (10): **retrato del hablante** junto al nombre y el texto (cursiva para pensamientos), **línea de traducción** (solo con la Visión activa) y texto de pantalla.
- `PhoneCall.tscn` (12): **tarjeta de llamada estilo GTA** (retrato, nombre, cargo, "LLAMADA ENTRANTE… / EN LLAMADA 00:07 / LLAMADA FINALIZADA").
- `Stakes.tscn` (18): panel **LO QUE ESTÁ EN JUEGO** compacto, pegado arriba, con barras Empresa / Trabajadores / Pasco y marca roja (el valor "si sale mal"). Aparece con fundido (0.7 s) y recién entonces corre la decisión; se queda **toda la elección y al menos `minSeconds` (8 s)**, aunque el jugador decida antes; **Q lo oculta o lo muestra** mientras está vigente.
- `Choices.tscn` (20): 2–3 opciones con barra de tiempo (clic o teclas 1–3). Con el panel de apuestas en pantalla se pegan al borde inferior para dejar libre la franja del medio (el ventanal de la sala).
- `TitleCards.tscn` (25): tarjetas de la intro y título del juego.
- `WorthIt.tscn` (30): pantalla **¿VALIÓ LA PENA?** (tu final frente a las otras tres alternativas, con diferencias y veredicto).
- `Credits.tscn` (35): imágenes de `assets/ui/credits/` con fundido y zoom lento y luego la tarjeta de texto (`credits` del nodo `CREDITS`); saltable; al terminar el juego vuelve al menú.
- `SkipIndicator.tscn` (40): anillo que se llena mientras se mantiene ESPACIO durante una cinemática (sin texto).
- La pantalla de carga (capa 100) la crea `GameFlow`.
- Pendiente: sonido del timbre de la llamada, música y voces (audio final), pantalla `MissionComplete` estilo GTA con la fuente Pricedown (F7).

---

## 5. Formato de `Content/Data/Dialogues.json`

Estructura de primer nivel:

```json
{
  "gameTitle":   "GRAND THEORY AUTO: CERRO DE PASCO",
  "speakers":    { "WILMER": { "name": "Don Wilmer", "role": "Taxista" } },
  "payoffScale": { "company": 130, "workers": 100, "pasco": 200 },
  "protestSigns": [ { "id": "PARAMOS", "text": "8 % O PARAMOS" }, { "id": "SIN_MINEROS", "text": "SIN MINEROS NO HAY MINA" } ],
  "endings": {
    "END_VERDADERO": { "title": "Equilibrio a 4,338 m", "offer": "8 % + cláusula de productividad y 2 años de paz",
                       "company": 122, "workers": 73, "headline": "ACUERDO EN PARAGSHA: ...", "verdict": "Sí valió la pena. ..." }
  },
  "nodes": { "...": {} }
}
```

- `speakers`: nombre y **cargo** (lo usa la tarjeta de llamada). El retrato de cada hablante es `assets/portraits/<SPEAKER>.png`.
- `endings`: **fuente única de los pagos** (§1). **Pasco = valor social = Empresa + Trabajadores** (se calcula, no se guarda). Lo leen el panel de apuestas y "¿VALIÓ LA PENA?"; `headline` sale en la portada del periódico.
- `payoffScale`: valor máximo de cada barra del panel.
- `protestSigns`: los textos de los carteles de la protesta (5). `Tools/make_signs.py` dibuja `assets/signs/SIGN_<id>.png` y `SIGN_<id>_WET.png` con ellos.

Campos de un nodo (todos opcionales):

| Campo | Efecto |
|---|---|
| `lines` | `[{ "id", "speaker", "text", "thought"? }]`. Duración = audio si existe; si no `max(2.0, palabras × 0.38)` s. |
| `next` | Nodo que arranca solo al terminar. |
| `choices`, `timeLimit`, `timeoutChoice` | Elecciones `{ "text", "effects": { "thermometer", "flags", "memory" }, "next" }`; `timeoutChoice` es el índice (base 0) que se toma al agotarse el tiempo. |
| `stakes` | `{ "seconds", "minSeconds", "value": "END_X", "marker": "END_Y", "subtitle" }` → panel **LO QUE ESTÁ EN JUEGO** antes de las opciones. Cuando termina de aparecer corre la pausa de lectura `seconds` y luego salen las opciones con su `timeLimit` (el panel no gasta el tiempo de la decisión). Se queda en pantalla durante toda la elección y al menos `minSeconds` (8 s si falta) desde que empezó a aparecer; Q lo oculta o lo muestra. Barra = final `value`; marca roja = final `marker`. |
| `call` | `{ "caller": "LUCIA", "ring": 2.5 }` → tarjeta de llamada; `ring` = segundos de timbre antes de hablar. |
| `translation` | Línea en lenguaje simple; se muestra bajo el subtítulo **mientras la Visión está activa**. |
| `vision` | `true` → activa la Visión de Equilibrio mientras dura el nodo. |
| `zoom` | `{ "texture", "caption", "at": "start" \| "end" }` → imagen ampliada. |
| `worthIt` | `true` → pantalla ¿VALIÓ LA PENA? |
| `screenText` | Texto en pantalla (se muestra tras las líneas). |
| `duration` | Pausa (s) tras las líneas antes de terminar el nodo. |
| `onStart`, `onFinish` | Emiten `DialogueManager.node_event(nombre)`. Ejemplo: `TAXI_AGARRESE` → `"onFinish": "start_drive"` (el jugador toma el volante). |
| `cards` | `[{ "text", "style": "title" \| "sub" \| "clock" \| "body" }]` → tarjetas de texto sobre negro (solo `INTRO_00`; las reproduce `intro_level.gd`, no el flujo de líneas). |
| `cinematic` | `true` → mantener ESPACIO 1 s acelera el nodo (y los siguientes con `cinematic`) hasta el siguiente momento jugable; las opciones nunca se saltan. |
| `credits` | `{ "lines": [...], "secondsPerImage", "fade", "endCard" }` → el nodo `CREDITS` entrega el control a la UI de créditos. |
| `_placeholder` | Marca el texto provisional (se ignora al reproducir). |

Ejemplo:

```json
"SALA_D1": {
  "stakes": { "seconds": 3.0, "minSeconds": 8.0, "value": "END_PAZFRIA", "marker": "END_APAGADA",
              "subtitle": "Barra: si negocian con 4 %. Marca roja: si hay huelga." },
  "choices": [
    { "text": "Lucía, tu huelga es un farol.", "effects": { "thermometer": 8, "flags": ["LuciaOfendida"], "memory": "Lucía recordará esto." }, "next": "END_APAGADA" },
    { "text": "Ingeniero, ofrezca 4 %. Ella no va a parar.", "effects": { "thermometer": -4 }, "next": "END_PAZFRIA" },
    { "text": "Hay un acuerdo donde los dos ganan más.", "effects": { "thermometer": -10 }, "next": "SALA_PROPUESTA" }
  ],
  "timeLimit": 6.0,
  "timeoutChoice": 1
}
```

`Tools/generate_voices.py` solo lee `nodes[*].lines`, así que sigue funcionando sin cambios.

---

## 6. Guion con IDs

### Reparto
- **NASH** — Jon Nash. Saco de tweed años 50, corbata delgada, gabardina oscura encima. Habla poco, voz baja.
- **WILMER** — Don Wilmer, taxista ~55, gorro de lana negro, station wagon blanca tipo Nissan AD con letrero TAXI.
- **LUCIA** — Lucía Quispe, ~27, secretaria general del sindicato, operadora de camión minero. Pelo negro largo y suelto, chaqueta reflectiva naranja entallada.
- **VALDIVIA** — Ing. Ricardo Valdivia, gerente de operaciones, gordito, terno negro apretado, corbata roja, lentes, vaso de café.
- **LOURDES** — Lourdes Ccanto, conciliadora del MTPE, ~45, traje sastre gris, elegante y seria.
- **LOCUTOR**, **ANTICUCHERA**, **JALADOR_1/2/3**, **MINERO_VE** (venezolano), **MINERO_PE**.

### INTRO (cinemática, `Intro.tscn`)
Secuencia (tiempos en `Content/Data/intro_timings.tres`): pantalla negra → las 4 tarjetas de `INTRO_00.cards` aparecen y se desvanecen sobre negro → fundido lento al interior del bus (lluvia en el cristal, limpiaparabrisas, luces de la ciudad que pasan) → radio (`INTRO_01`) → `INTRO_LLAMADA_LUCIA` → el bus frena y se funde a negro → terminal: Nash baja del bus, camina al andén y aparece el título **GRAND THEORY AUTO: CERRO DE PASCO** → el jugador recibe el control.
- `INTRO_00` (solo `cards`): "CERRO DE PASCO" · "4,338 m.s.n.m." · "23:47" · "A las 6:00 a.m. empieza la huelga minera. A menos que alguien logre un acuerdo esta noche."
- `INTRO_01` LOCUTOR: "¡Último minuto, Pasco! Los mineros de Cráter piden ocho por ciento, la empresa ofrece cuatro. Si no hay acuerdo hasta las seis de la mañana… paran todo."
- `INTRO_LLAMADA_LUCIA` — *(PROVISIONAL, a reemplazar por el texto de Kevin)* llamada de Lucía en el bus, con la interfaz estilo GTA (retrato, nombre, cargo):
  - LUCIA: "¿Señor Nash? Lucía Quispe, del sindicato. A las seis, si no hay ocho por ciento, paramos." / NASH: "Entendido. Voy en camino." / LUCIA: "No es amenaza, es fecha. Aquí lo espero."
- Audio: `assets/audio/intro.ogg` si existe (si no, silencio); la radio lo corta con un fundido. Mantener ESPACIO 1 s salta toda la intro y la llegada.

### TERMINAL (jugable)
- Objetivo HUD: "Toma un taxi a Paragsha".
- `TERM_ANTICUCHERA` ANTICUCHERA: "¡Anticuchos, papay, calientitos! ¡Con su papita, con su ají!"
- `TERM_QUIOSCO` (zoom a titulares) NASH (VO): "Todos saben cómo empieza mañana. Nadie sabe cómo termina."
  - Titulares (portada del quiosco, con la foto de Lucía; se amplía con `zoom` mientras habla Nash): "¡PARAN A LAS 6!" · "CRÁTER NO SUELTA MÁS DEL 4 %" · "MINEROS EN PIE DE LUCHA"
  - Afiche de Lucía "¡8 % O PARAMOS!" en una pared del terminal (decorado).
- `TERM_JALADORES` (trigger automático al pasar):
  - JALADOR_1: "¡Lima, Lima, Lima! ¡Sale ya!"
  - JALADOR_2: "¡Huancayo, Huancayo!"
  - JALADOR_3: "¡Yanahuanca, sube, sube, sube!"
  - (Los tres persiguen al mismo pasajero, que se les escapa. Números brillan sobre ellos: la Visión se activa sola y muestra "Mismo: 0 / Suyo: 1" y la línea de traducción "En simple: …".)
  - NASH (VO): "Si todos persiguen al mismo pasajero, ninguno lo sube. Si cada uno va por el suyo… todos ganan. Esta ciudad ya está jugando. Solo no lo sabe."
- `TERM_TAXI` (interacción con el taxi → cinemática):
  - NASH: "Paragsha. Minera Cráter."
  - WILMER (pensamiento): "Uy… gabardina, maletín, cara de no ser de acá. Este tiene plata. Paragsha es acá nomás, cinco minutos… pero sus veinte soles le saco facilito."
  - WILMER: "Veinte soles, joven. Es lejitos, ah. Y con esta lluvia…"
  - NASH: "Lléveme como si el mundo se acabara a las seis."
  - WILMER: "¿Así es la cosa? Ya pe… agárrese."

### TAXI (el jugador es Wilmer; toda la ruta se maneja)
- Música: clave `taxi` (chicha a todo volumen, cuando haya audio).
- `TAXI_AGARRESE` WILMER: "Agárrese, causa." → al terminar (`onFinish: start_drive`) **el jugador toma el volante** y maneja la ruta entera (HUD: barra de avance de la ruta y km/h). Nash va de pasajero (no existen `TAXI_LLAMADA_WILMER` ni su FIN).
- `TAXI_LOURDES` (Castillo de Lourdes, sobre el cerro delante de la salida; suena apenas arranca) NASH (VO): "Esta ciudad construyó castillos con plata del subsuelo. La pregunta es quién se queda con la próxima."
- `TAXI_COMBI` WILMER: "¡Muévete, pe, compadre!" (a los 4 s de manejo, cuando no hay otra línea)
- QTE "¡MÁS RÁPIDO!" (al 62 % de la ruta; tiene prioridad sobre las líneas):
  - Éxito `TAXI_QTE_OK` WILMER: "¡Ahí vamos, carajo!" (y un empujón de velocidad)
  - Fallo `TAXI_QTE_FAIL` WILMER: "¡Ya, ya, tranquilo, joven, que este carro tiene sus años!"
- Garita: el jugador pierde el control a 55 m de la línea de parada y el taxi frena solo (desaceleración cómoda de ~8 m/s²), sin cinemática en medio. No hay paso elevado ni volquete (se eliminó `TAXI_VOLQUETE`).
- `TAXI_LLEGADA` (al detenerse; lleva a Paragsha):
  - WILMER: "Llegamos, joven. Veinte, como quedamos."
  - (Nash deja un billete de cien.)
  - WILMER: "Oiga… no tengo vuelto pa' esto."
  - NASH: "No lo necesito. Espéreme."
  - WILMER (pensamiento): "…Ya decía yo que tenía plata."

### PARAGSHA – EXTERIOR Y LOBBY
- Decenas de mineros con linternas frontales, banderola "8 % O PARAMOS" y, en unos pocos, **carteles hechos a mano**: "8 % O PARAMOS", "SIN MINEROS NO HAY MINA", "NUESTROS PULMONES NO SON GRATIS", "RESPETO AL MINERO" y "¡JUSTICIA SALARIAL!" (cartones con letra irregular, sostenidos en alto, algunos mojados por la lluvia).
- `PAR_MINEROS` MINERO_VE: "¡Pana, de aquí nadie se mueve hasta que firmen, ¿oíste?!" / MINERO_PE: "¡Así es, causa! ¡Hasta las seis!"
- `PAR_LOURDES`:
  - LOURDES: "Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Arriba lo esperan dos personas que no se soportan. Y yo tengo hasta las seis para que firmen."
  - NASH: "Entonces tenemos tiempo de sobra."
  - LOURDES: "Eso dicen todos."
- Ascensor de vidrio: se ve la protesta abajo. Termómetro Social inicia en 78. Al llegar, la pantalla de carga (imagen de `assets/ui/loading/` `paragsha*`; sin imagen, negro con el cartel) dice **EMPRESA ADMINISTRADORA – CRÁTER S.A.A.**, no "PARAGSHA".

### SALA DE NEGOCIACIÓN
- `SALA_01`:
  - VALDIVIA (al teléfono): "…sí, señor. Cuatro por ciento, ni un sol más. Entendido." (cuelga) "Usted debe ser el inversionista. Llega en la peor noche del año."
  - NASH: "Llego en la única que importa."
- `SALA_LUCIA` (la puerta se abre de golpe; casco mojado sobre la mesa):
  - LUCIA: "Buenas noches, ingeniero. No vine a tomar café."
  - VALDIVIA: "Señorita Quispe, no estamos en la feria para regatear."
  - LUCIA: "No, pues. En la feria por lo menos te dan la yapa. Mi viejo se dejó los pulmones treinta años en ese tajo pa' que ustedes vengan a ofrecernos cuatro por ciento como si fuera limosna."
  - LOURDES: "A ver, calma. Aquí se viene a conciliar, no a pelear. Señor Nash, usted tiene la palabra."
- `SALA_VISION` (tutorial: "Q – Visión de Equilibrio"; en el JSON está partido en `SALA_VISION` y `SALA_VISION_B` para insertar la animación de la matriz; la Visión se activa sola y muestra la traducción "En simple: …"):
  - Pagos flotantes: Valdivia "4 % = 120 · 8 % = 100" / Lucía "Huelga = 55 · Negociar = 70".
  - NASH (VO): "Ella amenaza con huelga. Y lo hace bien: casi le creo. Pero si le ofrecen cuatro, la huelga le cuesta quince. No va a parar. Su amenaza no es creíble."
  - (Nash escribe la matriz con plumón en el ventanal; los números brillan y se desprenden al aire; poda hacia atrás.)
  - LUCIA: "¿Y eso qué es? ¿Brujería?"
  - NASH: "No. Es lo que van a hacer los dos… antes de que lo hagan."
- `SALA_D1` — antes de las opciones aparece el panel **LO QUE ESTÁ EN JUEGO** (aparece en 0.7 s, se lee 3 s y recién entonces salen las opciones y corre el tiempo; el panel se queda toda la elección y al menos 8 s, y Q lo oculta o lo muestra): barras Empresa 120 / Trabajadores 70 / Pasco 190 (4 %, negocian) con la marca roja de la huelga (60 / 55 / 115). Elección (6 s, timeout = opción B):
  - A: "Lucía, tu huelga es un farol." → +8 termómetro, flag `LuciaOfendida`, aviso "Lucía recordará esto." → `END_APAGADA`
  - B: "Ingeniero, ofrezca 4 %. Ella no va a parar." → −4 → `END_PAZFRIA`
  - C: "Hay un acuerdo donde los dos ganan más." → −10 → `SALA_PROPUESTA`
- `SALA_PROPUESTA`:
  - NASH: "Ocho por ciento. Pero no como regalo. A cambio, el sindicato firma una cláusula de productividad y dos años de paz laboral. Ante el MTPE. Y SUNAFIL fiscaliza que se cumpla."
  - (Matriz se reconfigura: Antes 120 / 70 → Ahora 122 / 73.)
  - VALDIVIA: "…Gano más que con el cuatro."
  - LUCIA: "Y nosotros más que parando. Pero si ustedes no cumplen…"
  - LOURDES: "Si no cumplen, SUNAFIL les cae, señorita. Para eso estamos."
- `SALA_D2` — panel **LO QUE ESTÁ EN JUEGO** (misma mecánica; 2.5 s de lectura): Firmar 122 / 73 / 195 con la marca roja de esperar (70 / 80 / 150). Elección (5 s, timeout = Esperar):
  - [Firmar] → `END_VERDADERO`
  - [Esperar] → `END_ORGULLO`

### FINALES
- `END_VERDADERO` — "Equilibrio a 4,338 m" (8 % + cláusula: 122 / 73). Termómetro → 12.
  - Apretón de manos, Lourdes sella el acta, mineros estallan, luces del tajo se encienden en cascada.
  - LUCIA: "Oiga, señor Nash. ¿Usted siempre sabe cómo termina el juego?"
  - NASH: "No. Solo sé dónde nadie quiere moverse… y cómo hacer que valga la pena moverse."
  - LUCIA: "Si vuelve a Pasco, búsqueme. Pero no pa' negociar."
  - **Ya no sale Wilmer** (ni el taxi esperando ni su diálogo). El final termina con **Nash alejándose bajo la lluvia**: tras la última línea se corta (fundido corto) a la plaza del norte, los mineros festejan con los carteles en alto y Nash camina hacia el norte entre ellos, visto desde atrás, mientras sale la tarjeta del final y dura la pausa del nodo (9 s); después, el epílogo.
  - Pantalla: "EQUILIBRIO ALCANZADO — Mejora de Pareto: 122 / 73 · +5 de valor social"
- `END_PAZFRIA` — "Paz fría" (4 %, Negocia: 120 / 70). Se firma; los mineros se dispersan en silencio.
  - LUCIA: "Firmamos. Pero no se olvide de esta noche, ingeniero."
  - Pantalla: "EQUILIBRIO DE NASH — Estable, pero se perdieron 5 de valor social."
- `END_APAGADA` — "Ciudad apagada" (4 %, Huelga: 60 / 55).
  - LUCIA: "Usted vino a contar plata, no gente." (se va)
  - Focos del tajo se apagan uno por uno. Pantalla: "HUMILLAR AL RIVAL VOLVIÓ CREÍBLE UNA AMENAZA QUE NO LO ERA."
- `END_ORGULLO` — "Orgullo" (8 %, Huelga: 70 / 80).
  - LOURDES: "Se nos acabó el tiempo, señores."
  - Radio: plaza llena, tajo detenido. Pantalla: "LLEGAR TARDE TAMBIÉN TIENE UN PRECIO."

### EPÍLOGO "PASCO, 6:00 A.M." y "¿VALIÓ LA PENA?" (escena L_Dawn, un nodo por final — texto del locutor *PROVISIONAL*)
Tras la pantalla de cada final se carga el título "PASCO, 6:00 A.M." y arranca `PASCO_<FINAL>` (LOCUTOR de radio) con una cinemática distinta; al final de las líneas se ve la **portada del periódico** (`assets/newspapers/FRONT_<FINAL>.png`, placeholder con el titular de `endings`).
- `PASCO_VERDADERO` — amanecer dorado; las luces del tajo se encienden en cascada de abajo hacia arriba; la multitud salta y festeja; los camiones trabajan; la cámara sube en grúa. Portada: "ACUERDO EN PARAGSHA: 8 % Y DOS AÑOS DE PAZ".
- `PASCO_PAZFRIA` — amanecer gris; luces fijas y tenues; la multitud se dispersa en silencio; el tajo vuelve despacio. Portada: "FIRMAN CON 4 %: CALMA TENSA EN LA MINA".
- `PASCO_APAGADA` — cielo oscuro; las luces del tajo se apagan una por una; plaza casi vacía; camiones parados. Portada: "HUELGA PARALIZA EL TAJO: PASCO A OSCURAS".
- `PASCO_ORGULLO` — cielo encapotado; plaza llena y apretada bajo la banderola "8 % O PARAMOS"; el tajo, detenido. Portada: "SE ACABÓ EL TIEMPO: PARO TOTAL EN PASCO".
- `VALIO_LA_PENA` — pantalla **¿VALIÓ LA PENA?**: tu final y las otras tres alternativas con Empresa / Trabajadores / Pasco, la diferencia contra tu resultado (verde si mejora, rojo si empeora) y el veredicto del final (`endings[...].verdict`). Después, créditos.

### CRÉDITOS (`CREDITS`, tras `VALIO_LA_PENA`)
Las imágenes de `assets/ui/credits/` (orden alfabético, `secondsPerImage` 4 s con fundido de 1 s y zoom lento) y después la tarjeta: "GRAND THEORY AUTO: CERRO DE PASCO — Un juego de Kevin Adolfo Lorenzo Condor · Lateralus Project · Grupo 4 · Fuente de datos: MTPE y SUNAFIL". Sin imágenes solo se ve la tarjeta. Al terminar el juego vuelve al menú.

---

## 7. Herramientas auxiliares

Carpeta `/Tools` (Python, solo librería estándar salvo Pillow):
- `Tools/generate_voices.py` — lee `Dialogues.json`, genera un `.wav` por línea con la API de ElevenLabs (voice_id por speaker en `Tools/voices.json`), guarda en `Tools/out/VO/<LineId>.wav`. **Godot los importa en el sitio** (`res://Tools/out/VO/`) y `DialogueManager` los encuentra solo; no hace falta copiarlos. Salta líneas ya generadas. API key en `ELEVENLABS_API_KEY` (nunca en el repo). Las líneas nuevas (llamadas, epílogo) ya entran en el lote.
- `Tools/trim_audio.py` — recorta un audio con **ffmpeg** (inicio, fin o duración, fundido de entrada y de salida) y lo guarda como `.ogg`: `python Tools/trim_audio.py tema.mp3 --start 0:30 --end 1:20 --fade-in 1 --fade-out 3 -o assets/audio/intro.ogg` (sin `-o`: `assets/audio/<nombre>.ogg`). Opciones: `--duration`, `--gain-db`, `--quality`, `--mono`, `--sample-rate`, `--dry-run` (muestra el comando sin ejecutarlo), `--force`. Sin `--end` usa hasta el final (con `ffprobe`). Busca ffmpeg en `--ffmpeg`, la variable `FFMPEG`, el PATH o `Tools/ffmpeg/`. **ffmpeg no viene con el proyecto** (`winget install Gyan.FFmpeg`).
- `Tools/make_placeholders.py` — con Pillow genera las texturas **PLACEHOLDER**: retratos de cada hablante (`assets/portraits/`), afiche de Lucía (`assets/posters/`), portada del quiosco y portadas de los 4 finales (`assets/newspapers/`) y los carteles de la protesta (`assets/signs/`, vía `Tools/make_signs.py`). Lee nombres, cargos, titulares y textos de carteles de `Dialogues.json`. Para poner arte real basta reemplazar el PNG con el mismo nombre.
- `Tools/make_signs.py` — dibuja los **carteles hechos a mano** de la protesta (`protestSigns`): cartón corrugado con ruido propio (reproducible), borde roto, esquina arrancada y cintas; el texto, letra por letra con tamaño, inclinación y altura irregulares, plumón grueso que sangra y subrayado torcido (negro, rojo o azul). Cada cartel sale seco (`SIGN_<ID>.png`) y mojado (`SIGN_<ID>_WET.png`: más oscuro y frío, manchas de agua, tinta que chorrea y brillo). `python Tools/make_signs.py` (o `make_placeholders.py --only signs`); después `Godot --headless --path . --import`.
- `Tools/export_subtitles.py` — *(pendiente)* exporta `.srt` del guion para el video de respaldo.

Carpeta `/dev` (herramientas del proyecto):
- `dev/build_scenes.gd` (`res://dev/Builder.tscn`) — genera las escenas base; sobrescribe `scenes/*.tscn`. **`-- --only=Taxi,Paragsha` regenera solo esas** (nombres: `ui`, `Player`, `MainMenu`, `Intro`, `Terminal`, `Taxi`, `Paragsha`, `Dawn`): úsalo siempre que Kevin pueda haber editado a mano las demás (hoy está armando el menú con `assets/ui/menu/` en el editor). Cada corrida reasigna ids al azar: el diff de una escena regenerada trae ruido; si una escena no cambió de verdad, restáurala con `git checkout -- scenes/<escena>.tscn`. Se apoya en `build_intro.gd`, `build_taxi.gd`, `build_paragsha.gd` y `build_ui_extra.gd` (cada uno arma una escena o un grupo de UI).
- `dev/run_tests.ps1` — corre las 21 pruebas (20 de Godot en headless + `tests/test_tools.py`); `dev/Validate.tscn` compila todos los `.gd`.
- `dev/estimate_runtime.py` — duración por escena de la ruta dorada desde el JSON, `intro_timings.tres`, el largo de la ruta del taxi (`route_builder.gd`) y los `.wav` de voces que existan (ver §2).
- `dev/shots.gd` (`res://dev/Shots.tscn`) — capturas con ventana real: `terminal`, `subtitles`, `call`, `zoom`, `intro`, `arrival`, `drive` (un piloto automático maneja la ruta entera), `route` (vista de pájaro), `paragsha`, `signs`, `sala`, `walk` (final verdadero), `loading`, `cartel`, `credits`, `dawn_<FINAL>`, `worth`.

Pruebas (`tests/`): `TestDialogueData` (JSON), `TestJaladores`/`TestJaladoresTrigger`, `TestIntroFlow` (intro completa y llegada), `TestIntroSkip` (ESPACIO 1 s), `TestControls` (SHIFT, ESPACIO, sin tutoriales), `TestChoices`, `TestUiFlow`, `TestSceneAssets`, `TestSala` (encuadre del ventanal), `TestStakesPanel` (panel de la Visión: aparece, ≥ 8 s, Q, temporizador), `TestSigns` (carteles), `TestEndingWalk` (final sin Wilmer y Nash que se aleja), `TestRoute` (geometría de la ruta: curvas, cuestas, 20 s, castillo visible, sin paso elevado), `TestLoadingCredits`, `TestMusic` (audio opcional), `TestEndings`, `TestDrive` (controles, rieles, cuestas, tráfico, frenado), `TestTaxiRide` (un piloto automático hace la ruta entera sin cinemáticas) y `test_tools.py` (`trim_audio.py` con un ffmpeg falso, `estimate_runtime.py` y `make_signs.py`). `tests/taxi_bot.gd` es el piloto automático que usan las pruebas y las capturas.

---

## 8. Dirección visual

- Noche, lluvia constante, niebla exponencial simple (no volumétrica), asfalto mojado (rugosidad baja; sin reflejos en tiempo real, ver §0.1).
- Paleta: sombras azul-verdosas, luces de sodio naranjas (estilo GTA IV).
- Amaneceres del epílogo: dorado (verdadero), gris azulado (paz fría), oscuro azul marino (ciudad apagada), cobre encapotado (orgullo).
- UI: marcos amarillos para los retratos de los subtítulos, verde para la llamada, azul/naranja/verde para las barras Empresa/Trabajadores/Pasco, marca roja = "si sale mal".
- Fuente de títulos: Pricedown (gratuita). Subtítulos: sans serif limpia con sombra.
- Visión de Equilibrio: desaturado azul, números blancos emisivos, equilibrio en amarillo, óptimo de Pareto en verde.
- Contraste de sonido: adentro silencio y calefacción; afuera lluvia y coros. Al abrir la puerta, el ruido entra de golpe.

---

## 9. Fases (marcar al completar)

- [x] F1 — Proyecto Godot abre; `GameFlow` con máquina de estados; `DialogueManager` lee JSON y muestra subtítulos.
- [x] F2 — `Interactable` + HUD + objetivo; terminal jugable con interacciones y trigger de jaladores (`--test-node=TERM_JALADORES`).
- [x] F3 — Taxi: **el jugador maneja a Wilmer toda la ruta** (curvas, cuestas, tráfico, castillo, QTE, frenado en la garita), sin cinemáticas (probado: `TestRoute`, `TestTaxiRide`, `TestDrive`).
- [x] F4 — `ConsequenceManager`, `Choices` con tiempo, **panel LO QUE ESTÁ EN JUEGO**, resolución de finales (probado: `TestChoices`). Falta ver el aviso de memoria en pantalla.
- [ ] F5 — `EquilibriumVision` (hecha, probada) + `MatrixBoard` con sus tres animaciones (base escrita, falta pulir y revisar visualmente).
- [ ] F6 — Voces generadas (`Tools/generate_voices.py`), duración por audio, **audio final de la intro y soundtrack** (los sistemas ya existen y esperan los archivos), timbre de la llamada.
- [ ] F7 — Menú y créditos hechos; falta la pantalla `MissionComplete` estilo GTA, la fuente Pricedown y las imágenes reales de carga y créditos.
- [ ] F8 — Exportar Windows, prueba completa en otra PC si es posible, video de respaldo grabado.
- [x] F2b — Iteración 2: retratos, llamada GTA, afiche y portada de Lucía, traducción en la Visión, ¿VALIÓ LA PENA?, epílogo por final (probado: `TestUiFlow`, `TestSceneAssets`, `TestEndings`).
- [x] F2c — Iteración 3: intro Arkham Knight, controles sin tutoriales, saltar cinemáticas, Wilmer al volante, encuadre de la sala, cargas y créditos con imágenes, música por escena (sistema), `trim_audio.py`, estimador por escena (probado: `TestIntroFlow`, `TestIntroSkip`, `TestControls`, `TestSala`, `TestLoadingCredits`, `TestMusic`, `TestDialogueData`, `test_tools.py`).
- [x] F2d — Iteración 4: ruta nueva del taxi sin cinemáticas, final verdadero sin Wilmer (Nash se aleja bajo la lluvia), cartel de llegada de la empresa, carteles hechos a mano en las protestas, panel de la Visión (≥ 8 s, Q, temporizador al aparecer) y estimador con el modelo nuevo (probado: `TestRoute`, `TestEndingWalk`, `TestSigns`, `TestStakesPanel`, `TestLoadingCredits`, `test_tools.py`).

### Pendientes y decisiones abiertas
1. **Duración:** la ruta dorada estima 5:05 (5:49 con epílogo y créditos) contra el tope de 3:00 (§2). Decidir qué recortar; `python dev/estimate_runtime.py` muestra cada escena y se afina solo cuando existan los `.wav`.
2. **Texto provisional** (`_placeholder` en el JSON): llamada de Lucía, epílogos `PASCO_*`, veredictos, titulares, traducciones y subtítulos del panel de apuestas.
3. **Dato del modelo a revisar:** en `END_ORGULLO` (8 %, huelga) los Trabajadores obtienen **80**, más que los **73** del final verdadero. Por eso en el panel de `SALA_D2` la marca roja de Trabajadores queda por encima de la barra, y en "¿VALIÓ LA PENA?" ese final muestra Trabajadores en verde. Es lo que dice la tabla del §1 (que no se toca); conviene que el guion lo explique ("el sindicato gana más parando, pero Pasco pierde 45").
4. Texturas de `assets/` son placeholders (retratos, afiche, portadas y carteles de la protesta); los retratos son siluetas.
5. **Audio:** el audio final (intro y soundtrack) va después, con las voces. Por ahora no hay timbre, música ni sonido de motor/choque; `assets/audio/` y `assets/ui/` están vacías a propósito (con README) y el juego funciona sin ellas.
6. El taxi, las casas, el castillo y los personajes son blockout; los modelos reales los pone Kevin en el editor (sin volver a correr `dev/build_scenes.gd`).
7. **Voces pendientes:** `JALADOR_3` y `MINERO_PE` no tienen `voice_id` en `Tools/voices.json` (se dejan vacíos a propósito). Sus líneas (`TERM_JALADORES_03`, `PAR_MINEROS_02`) no generan audio: `generate_voices.py` las salta y en el juego salen como subtítulo con la duración estimada (palabras × 0.38 s, mínimo 2 s), sin romper el flujo. Cuando haya voz, pegar el `voice_id` y correr `python Tools/generate_voices.py`. Las demás voces se generan por tandas (`--only INTRO_`, `--only TERM_`...) para revisarlas antes del lote completo.
