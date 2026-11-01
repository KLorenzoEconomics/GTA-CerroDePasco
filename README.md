# Grand Theory Auto: Cerro de Pasco

Misión única "Equilibrio a 4,338 metros" · Godot 4 (GDScript) · ver `CLAUDE.md` para el diseño completo.

## Jugar / abrir
- Abrir `project.godot` con Godot 4.7 (`E:\Godot`) y pulsar F5 (escena principal: `scenes/Boot.tscn`, que pasa al menú).
- Controles (el juego no muestra carteles de controles):
  - WASD / flechas mover · **SHIFT corre** · ratón cámara · E interactuar · Q Visión de Equilibrio · M mapa · **Esc pausa** (reanudar, opciones, menú principal, salir).
  - **ESPACIO**: pasa a la siguiente línea del diálogo; sin diálogo, salta; en el QTE del taxi se machaca.
  - **ESPACIO mantenido 1 s** durante una cinemática la salta entera (se llena un anillo circular).
  - 1-3 o clic para elegir. En las decisiones de la sala, **Q oculta o muestra el panel LO QUE ESTÁ EN JUEGO**.
  - **El taxi se maneja entero** (eres Wilmer): W/S acelerar y frenar, A/D girar. Hay horquillas: baja la velocidad. En la garita el taxi frena solo.
- Si va lento en la GPU integrada: `Godot --path . --rendering-method gl_compatibility`.
- Probar un nodo de diálogo suelto en el terminal: `Godot --path . res://scenes/Terminal.tscn -- --test-node=TERM_JALADORES`.
- Ver una escena suelta: `res://scenes/Intro.tscn` (la intro), `res://scenes/Taxi.tscn`, `res://scenes/Paragsha.tscn`.
- Ver un epílogo suelto: `Godot --path . res://scenes/Dawn.tscn -- --ending=END_APAGADA` (END_VERDADERO, END_PAZFRIA, END_APAGADA, END_ORGULLO).

## Audio e imágenes que se agregan después
El juego funciona sin estos archivos (silencio, pantalla negra con título, solo la tarjeta de créditos). Cada carpeta tiene un `README.md`.

| Dónde | Qué |
|---|---|
| `assets/audio/intro.ogg` | Tema de la intro (opcional; la radio del bus lo corta) |
| `assets/audio/music/<clave>.ogg` | Música por escena (`menu`, `terminal`, `taxi`, `paragsha`, `sala`, `epilogue_<final>`, `credits`) |
| `assets/ui/loading/` | Imágenes de las pantallas de carga (`taxi*`, `paragsha*`, `epilogue*`, `default*`). Sin imágenes, la carga es negra con el cartel (al llegar a la empresa: "EMPRESA ADMINISTRADORA – CRÁTER S.A.A.") |
| `assets/ui/credits/` | Imágenes de los créditos (orden alfabético) |
| `assets/signs/SIGN_<ID>[_WET].png` | Carteles hechos a mano de las protestas (los genera `Tools/make_signs.py`; se pueden reemplazar por arte real con el mismo nombre) |
| `Audio/VO/<LineId>.wav` | Voces (las genera `Tools/generate_voices.py`) |

Para recortar un tema con fundidos y dejarlo en `.ogg` (necesita ffmpeg: `winget install Gyan.FFmpeg`):
```
python Tools/trim_audio.py "C:\ruta\tema.mp3" --start 0:30 --end 1:20 --fade-in 1 --fade-out 3 -o assets/audio/intro.ogg
```
Añade `--dry-run` para ver el comando de ffmpeg sin ejecutarlo. Los tiempos de la intro están en `Content/Data/intro_timings.tres`
y la música en `Content/Data/music_settings.tres` (se editan en el Inspector de Godot).

## Pruebas
Todas de una vez (las de Godot en headless + las herramientas en Python; falla ante cualquier `ERROR` de script; ver `dev/run_tests.ps1`):
```
powershell -ExecutionPolicy Bypass -File dev\run_tests.ps1
```
O una por una (`Godot --headless --path . <escena>`; las marcadas con * llevan `--fixed-fps 60`):
```
res://dev/Validate.tscn                  compila todos los .gd
res://tests/TestDialogueData.tscn        Dialogues.json: título, intro de 3 tarjetas (9:20 p.m.), frases de Wilmer, pensamientos, llegada tarde, enlaces
res://tests/TestJaladores.tscn           diálogo TERM_JALADORES
res://tests/TestJaladoresTrigger.tscn    trigger automático en Terminal.tscn
res://tests/TestIntroFlow.tscn *         intro completa: textos -> auto negro -> locutor -> llamada -> llega el auto negro, Nash baja, el auto se va -> título -> control
res://tests/TestIntroSkip.tscn *         ESPACIO: un toque no salta; 1 s salta la intro (anillo)
res://tests/TestControls.tscn *          SHIFT corre, ESPACIO pasa línea o salta, ESPACIO 1 s acelera la cinemática, sin tutoriales
res://tests/TestChoices.tscn             elecciones con tiempo y panel LO QUE ESTÁ EN JUEGO
res://tests/TestUiFlow.tscn              retratos, llamada GTA, zoom del quiosco, traducción en la Visión
res://tests/TestSceneAssets.tscn         afiche/portada con textura, calle del taxi, multitud y protesta
res://tests/TestSala.tscn *              ventanal: banderola y linternas visibles entre los paneles, mineros en movimiento
res://tests/TestStakesPanel.tscn *       panel de la Visión: aparece, el tiempo de la decisión corre después, dura >= 8 s, Q lo oculta/muestra
res://tests/TestSigns.tscn               carteles hechos a mano: 5 textos, secos y mojados, en alto y no en todos
res://tests/TestEndingWalk.tscn *        final verdadero sin Wilmer: Nash se aleja bajo la lluvia entre los mineros
res://tests/TestRoute.tscn               ruta del taxi: curvas cerradas y abiertas, cuestas, <= 20 s, castillo visible, sin paso elevado
res://tests/TestLoadingCredits.tscn *    imagen de carga por clave, cartel de la empresa, créditos con imágenes, saltar, volver al menú
res://tests/TestMusic.tscn *             música y audio de la intro opcionales (sin archivos = silencio)
res://tests/TestEndings.tscn             los 4 epílogos, portada de periódico, ¿VALIÓ LA PENA?, créditos
res://tests/TestDrive.tscn *             manejar el taxi: controles, rieles, cuestas, choques, tráfico en bucle, frenado en la garita
res://tests/TestTaxiRide.tscn *          un piloto automático hace la ruta entera: "Agárrese nomás, joven." -> chicha -> castillo -> QTE -> garita (Cráter a la derecha, castillo de fondo) -> llegada
res://tests/TestTaxiReactions.tscn *     buses y autos chicos; quejas del tráfico, "¡Miércoles!", choques con Nash sin groserías, QTE con prioridad
res://tests/TestQte.tscn *               QTE: tres pulsaciones sueltas; mantener ESPACIO no cuenta
res://tests/TestMissionClock.tscn *      reloj 9:20 p.m., rojo desde las 10:20, Wilmer apura, llegar tarde: Lourdes lo comenta y el termómetro empieza +15
res://tests/TestDialogueCamera.tscn *    Wilmer apoyado en su taxi, plano cerrado sobre quien habla, boca quieta en los pensamientos
res://tests/TestVoiceSync.tscn *         cada subtítulo dura lo que su audio, voz de otro texto descartada, voz interior de los pensamientos
res://tests/TestAvenue.tscn *            avenida del terminal: tráfico vivo por el carril correcto, frena ante Nash, zonas prohibidas que lo regresan con Wilmer ("no llegará a la reunión")
res://tests/TestDriveFeel.tscn *         manejo estilo GTA V: volante con inercia, patinada, freno de mano (ESPACIO), humo, chispas, cámara con retraso y fov, C mira atrás, NPC empujado
python -m unittest discover -s tests -p "test_*.py"    trim_audio.py (con un ffmpeg falso), estimate_runtime.py y make_signs.py
```

## Herramientas
- `Tools/generate_voices.py` — voces con ElevenLabs (`Tools/voices.json` para los voice_id). Guarda `manifest.json` con la huella del texto de cada voz: si el guion cambia, esa voz se regenera y mientras tanto no suena (`--audit` las lista, `--adopt` registra las que no tienen registro).
- `Tools/trim_audio.py` — recorta un audio con ffmpeg (inicio, fin, fundidos) y lo guarda como `.ogg`.
- `Tools/make_placeholders.py` — retratos, afiche de Lucía, portadas de periódico y carteles de la protesta **placeholder** (Pillow). Después: `Godot --headless --path . --import`.
- `Tools/make_signs.py` — solo los carteles de la protesta (textos en `protestSigns` de `Dialogues.json`).
- `python dev/estimate_runtime.py` — duración por escena de la ruta dorada, usando la duración real de los `.wav` de voces cuando existen (`--verbose` lista cada línea).
- `Godot --path . res://dev/Shots.tscn -- --shot=<nombre> --out=<carpeta>` — capturas con ventana real
  (`terminal`, `subtitles`, `call`, `zoom`, `intro`, `arrival`, `drive` (un piloto automático maneja la ruta), `route` (vista de pájaro), `paragsha`, `signs`, `sala`, `walk` (final verdadero), `loading`, `cartel`, `credits`,
  `dawn_VERDADERO|PAZFRIA|APAGADA|ORGULLO`, `worth`, `wilmer`, `thought`, `late`, `salafocus`, `avenue` (tráfico y regreso con Wilmer), `glassframe` (encuadres del plano del vidrio), `lourdeswalk`).

## Escenas
`dev/build_scenes.gd` genera las escenas base (`Godot --headless --path . res://dev/Builder.tscn`; solo algunas: `-- --only=Taxi,Paragsha`).
Sobrescribe `scenes/*.tscn`: no regenerar las que editaste a mano en el editor (usa `--only` con las demás).
Los `MultiMesh` se rellenan al arrancar (`route_dressing.gd`, `route_scenery.gd`, `crowd_fill.gd`, `protest_crowd.gd`), no al construir: ver `CLAUDE.md` §0.2.
La ruta del taxi se cambia en `scripts/route_builder.gd` (tramos y alturas) y se vuelve a correr el builder; `TestRoute` avisa si deja de cumplir los 20 s o las curvas.

## Publicar (Windows)
```
powershell -ExecutionPolicy Bypass -File dev\build_release.ps1            # pruebas + exportación + LEEME y licencias + .zip con su SHA-256
powershell -ExecutionPolicy Bypass -File dev\build_release.ps1 -SkipTests   # solo exportar y empaquetar
```
Sale en `build\release\` y `build\GrandTheoryAuto_CerroDePasco_v<versión>_win64.zip`. La versión es `application/config/version` de `project.godot`
(súbela también en `export_presets.cfg`: `file_version` / `product_version`). El texto para el jugador es `docs/LEEME_JUGADOR.txt` y las licencias
`docs/LICENCIAS.txt`. Hacen falta las plantillas de exportación de Godot 4.7.2 y `rcedit` (para el icono; Configuración del editor > Exportar > Windows).

Comprobar el paquete exportado (escenas, modelos, las 146 voces vigentes, retratos, portadas, fuentes, videos, efectos y música; deja `user://selfcheck.txt`):
```
build\release\GrandTheoryAuto_CerroDePasco.exe --selfcheck -- --windowed
```
El juego exportado arranca como lo dejó el jugador en OPCIONES > PANTALLA (de fábrica, a pantalla completa); `-- --windowed` lo deja en ventana esa vez y F11 alterna. `--rendering-method gl_compatibility` es el modo de respaldo para GPU antiguas.
Las voces viven en `Tools/out/VO/` (la carpeta está en `.gitignore`: **respáldala aparte**, no están en git). `Tools/out/venv_mesh`, `lucia_mixamo` y `radio`
llevan un `.gdignore` para que Godot no los importe ni los exporte.
