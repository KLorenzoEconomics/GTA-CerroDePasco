# GRAND THEORY AUTO: CERRO DE PASCO
> **Cambio de motor (2026-10-03):** el proyecto migró de Unreal Engine 5 a **Godot 4 + GDScript** porque el equipo de desarrollo (Ryzen 5 2400G / Vega 11 integrada / 16 GB RAM / HDD) no aguanta Unreal. El modelo económico (§1) y el guion base (§6) siguen siendo la fuente de verdad.
> **Iteración 2 (2026-10-03):** retratos junto a los subtítulos, interfaz de llamada estilo GTA (`INTRO_LLAMADA_LUCIA`), afiche y portada de Lucía (placeholders), tramo manejable de 20 s en el taxi (`TAXI_LLAMADA_WILMER`), panel "LO QUE ESTÁ EN JUEGO", traducción en lenguaje simple durante la Visión, "¿VALIÓ LA PENA?" y epílogo "PASCO, 6:00 A.M." distinto por final. Ver §2, §4, §5, §6 y §9.
> **Iteración 3 (2026-10-04):** intro estilo *Arkham Knight* (negro → 4 textos → bus bajo la lluvia → locutor → llamada de Lucía → llegada al terminal → título), controles sin tutoriales (SHIFT corre, ESPACIO avanza el diálogo o salta, ESPACIO mantenido 1 s salta la cinemática con un anillo), el jugador **maneja a Wilmer** ("Agárrese, causa."), encuadre de la sala hacia la protesta del ventanal, pantallas de carga y créditos con imágenes de `assets/ui/`, sistema de música por escena (sin archivos: silencio) y `Tools/trim_audio.py`. **El audio final (intro y soundtrack) va después, cuando estén las voces: por ahora no hay música integrada.** Ver §0.3, §2, §3, §4 y §6.
> **Iteración 4 (2026-10-04):** el taxi se maneja **de la salida a la garita sin cinemáticas** (ruta nueva de ~370 m con curvas cerradas y abiertas, subidas y bajadas, tráfico, el Castillo de Lourdes a la vista y frenado automático en la garita; ya no hay paso elevado ni volquete), el final verdadero **sin Wilmer** termina con Nash alejándose bajo la lluvia, el cartel de llegada dice **EMPRESA ADMINISTRADORA – CRÁTER S.A.A.**, la protesta lleva **carteles hechos a mano** (cartón con letra irregular, algunos mojados) y el panel de la Visión de Equilibrio (**LO QUE ESTÁ EN JUEGO**) dura ≥ 8 s, sigue toda la elección y se oculta o muestra con Q. Ver §2, §3, §4, §5 y §6.
> **Iteración 5 (2026-10-05):** llegada estilo *Resident Evil 4* (un **auto negro viejo** deja a Nash en el terminal y se va; la intro es ahora el interior de ese auto), hora de partida **9:20 p.m.** y sin el texto "CERRO DE PASCO" al inicio (el terminal está casi vacío a esa hora: por eso hay pocos NPC), **reloj de la misión** en el HUD (la negociación es antes de las **10:30 p.m.**: cerca del límite el reloj se pone rojo y Wilmer apura; si el jugador llega tarde no se reinicia nada: Lourdes lo comenta y el termómetro social empieza **15 puntos más alto**), **cámara cinematográfica** sobre quien habla (`DialogueCamera`), **Wilmer apoyado en su taxi, afuera**, pensamientos claramente distintos (cursiva, otro color, boca quieta y **voz interior**), frases nuevas de Wilmer (chicha, tráfico, frenada, choque; Nash responde sin groserías), tráfico con **buses y autos chicos como el de Wilmer**, QTE de **tres pulsaciones**, llegada con **Cráter S.A.A. a la derecha y el Castillo de Lourdes de fondo**, y sincronía voz-subtítulos (cada subtítulo dura lo que su audio; una voz de otro texto no suena). Ver §0.2, §0.3, §2, §3, §4, §5, §6 y §7.
> **Iteración 6 (2026-10-05):** el Terminal se rehízo fiel a las fotos de `reference/terminal/` (satélite, croquis y Street View): patio de concreto mojado de 90×70 m rodeado por edificios de dos pisos (paredes crema, barandas rojas, calamina roja) con fachadas **recortadas de las fotos** (`Tools/make_terminal_textures.py` → `assets/terminal/`), edificios de 4–6 pisos detrás (ladrillo, fierros, tanques, antenas, cables), arco azul de salida al sur con el escudo y el letrero "Terminal Terrestre", avenida de doble vía con baranda central, botica y hotel ficticios, buses verdes y blancos, combis y triciclos, y pasaje norte con la línea de carpas amarillas. El auto negro entra por el arco y deja a Nash en el centro-sur; Wilmer espera en la avenida junto a su station wagon. Piezas en `dev/build_terminal_town.gd`. Orientación: **norte = -Z**.
> **Iteración 7 (2026-10-05):** la escena Taxi se rehízo según `reference/ruta/` (satélite del recorrido y Street View), comprimida a ~19 s de manejo y en **tres tramos**: **urbano** (salida del terminal por la avenida entre edificios de ladrillo con comercios y tráfico), **el tajo** (la calle bordea el borde del tajo abierto, a la izquierda: un pozo de 9 bancos y 70 m de profundidad iluminado por torres de focos industriales, con la cámara abriéndose hacia el abismo) y **avenida El Minero** (más abierta: bermas de tierra, árboles secos, postes con cables, torres de alta tensión, semáforo, torre minera marrón y el rótulo pintado en la calzada). La llegada es una **explanada de tierra frente a la garita de Cráter S.A.A.**: valla de banderolas con el logo **ficticio** de Cráter (un cráter de anillos), casetas de techo rojo, paradero techado y motos; el Castillo de Lourdes es ahora una **torre blanca iluminada** al fondo. Las curvas (2 horquillas, curvas abiertas, subidas y bajadas), el tráfico y el diálogo de Wilmer se mantienen. Ver §3 y §4.
> **Iteración 8 (2026-10-05):** interfaz fiel a la hoja `reference/ui/` con las fuentes de `assets/fonts/` (Barlow, Barlow SemiBold/Italic, Barlow Condensed SemiBold/Bold; tema global en `Content/Data/ui_theme.tres`). Estilo común en `scripts/ui/ui_style.gd` (`UiStyle`: colores, fuentes, `px()` pasa los tamaños del lienzo 1920 a 1280) e iconos dibujados en `ui_icon.gd`. **Los títulos usan Barlow Condensed Bold como reemplazo temporal: al poner `Pricedown.ttf` (o .otf) en `assets/fonts/` pasan solos a Pricedown (`UiStyle.title()`).** HUD con reloj arriba a la derecha y estado del termómetro, subtítulos con retrato circular y "EN SIMPLE:", tarjeta de llamada, panel de decisión con fila resaltada, tarjeta de resultado de "¿VALIÓ LA PENA?", indicador de saltar con texto y cartel de ubicación abajo a la derecha. Los hablantes tienen `short` y `cardRole` en el JSON.
> **Iteración 9 (2026-10-05):** los cinco personajes (Nash, Wilmer, Lucía, Valdivia, Lourdes) y los cinco vehículos (taxi, auto negro, bus, combi, camioneta del tráfico) ya son modelos de Meshy/Mixamo, armados **solo con Godot (sin Blender)** por `dev/build_models.gd`: malla reducida a ≤ 35 000 triángulos (personajes) / ≤ 45 000 (vehículos), textura a 1024 px, todas las animaciones en un `AnimationPlayer` (`CharacterModel`: idle, walk, run, talk, argue, phone, point, handshake, drive, sit) y vehículos orientados a -Z con su largo real. Nash anda y corre con animación, cada hablante hace `talk` (o la `anim` de su línea / la `pose` de su nodo, en el JSON), Wilmer maneja sentado en el taxi, el tráfico lleva tintes distintos. Ver §0.3 y §4.
> **Iteración 10 (2026-10-05):** la intro enfoca a **Nash sentado en el asiento de atrás** (rostro, manos y la ventana lluviosa con cortes lentos; ya no mira el parabrisas), el reloj corre a **12 s de juego por segundo real** (una partida normal llega a Lourdes hacia las 10:10 p.m. y solo quien se demora pasa de las 10:30), el **lobby de Cráter** es una sede corporativa (mármol, recepción con vigilante, pared con el logo, maqueta del tajo en vitrina, sillones, plantas, cuadros, ventanal hacia la protesta y ascensores de puertas metálicas), **Lourdes recibe a Nash en el lobby, sube con él y está sentada en la sala** toda la negociación, la sala tiene **solo los cuatro** con la mesa larga (Valdivia de pie en la cabecera junto al ventanal, Lourdes sentada al centro del lado este, Lucía entra y se para al otro extremo, Nash de pie del lado oeste) y **plano y contraplano** (`DialogueCamera.pairs`), la cara de Lourdes ya no se deforma (se bloquean las pistas de **cabeza y cuello** en `dev/build_models.gd`), el pie de foto del quiosco va **encima** de la portada, desaparecen las marcas PLACEHOLDER del afiche y las portadas, y los mineros son el **modelo de Meshy** con casco y chaleco naranja (mallas de ~2 000 triángulos en 3 poses) con **carteles** más grandes, de borde irregular y a distintas alturas. Ver §0.2, §2, §3, §4 y §7.
> **Iteración 11 (2026-10-05):** NPC con esqueleto de `assets/characters/npc/` (cobrador_1/2/3, joven, señorita; `dev/build_models.gd`, `NPC_CHARACTERS`): si ningún FBX trae la malla con skin (cobrador_2, cobrador_3, joven, señorita) se **skinea sola** la del OBJ al esqueleto de Mixamo (`_auto_skin`, por cercanía a los huesos); la señorita hornea el color de su atlas en colores de vértice; las animaciones que faltan se prestan de otro personaje (`NPC_LOANS`, `_retarget_hips`). Salen `scenes/models/npc_*.scn` (≤ 12 000 triángulos). **Los tres cobradores** (`JALADOR_1/2/3`, sin colisión) llaman a los pasajeros y en `TERM_JALADORES` persiguen a un pasajero que se les escapa, parándose a gritar cuando les toca su línea (`scripts/jaladores_chase.gd`). **Peatones** (`scripts/pedestrian.gd`: joven y señorita con ropa de otros colores) por rutas fijas con pausas de celular / mirar alrededor, en el patio, en las veredas de la avenida y en el tramo urbano del taxi; sin colisión y se hacen a un lado si el jugador pasa encima. Prueba nueva: `TestNpcs` (29 en total). Los retratos `JALADOR_*`, `ANTICUCHERA`, `LOCUTOR`, `LOURDES`, `VALDIVIA` y `WILMER` eran JPEG con extensión `.png` (Godot no los cargaba): se reencodearon a PNG.
> **Iteración 12 (2026-10-05):** la intro mira a Nash **a la altura de sus ojos** (respaldos delanteros altos que tapan al chofer; sin la cabeza-domo), los personajes ya no se hunden en el patio del terminal (`foot_lift` por escena, ver §0.2), Lourdes se sienta sobre la silla, **plano del vidrio** cuando Nash escribe la matriz y antes de cada decisión (`SalaCamera.Shot.GLASS`: números con halo, reflejo tenue de Nash, lluvia corriendo por el cristal con `GlassRain` —que difumina lo que hay detrás— y pausa `lingerSeconds` antes de apuestas y opciones), panel de apuestas rehecho como tarjeta de la hoja en la columna derecha (nunca se corta), lluvia fuera de lobby y sala, celular para Valdivia, **"Paragsha" → "La Cruz"** en textos, y **final verdadero nuevo**: firma → Nash va al ascensor de la sala y Lucía lo alcanza (`END_VERDADERO_ADIOS`) → ascensor → lobby → plaza bajo la lluvia con el tajo encendiéndose (`TajoLights`) → portada (`END_VERDADERO_PORTADA`) → cartel final (`END_VERDADERO_FIN`, usa `assets/ui/end_card.png` si existe) → créditos. **Sin amanecer ni "¿VALIÓ LA PENA?"** en ese final. Ver §0.2, §3 y §6.
> **Iteración 13 (2026-10-06):** el Castillo de Lourdes vuelve a ser **la torre de la foto** (fuste de concreto, caja blanca en la cima con letrero y ventanitas, antena, galpón y edificio blanco), los **ascensores tienen cabina iluminada** (`_elevator_cabin` en `dev/build_paragsha.gd`: al abrirse las puertas se ve un interior, no un hueco negro; la de la sala sale de la pared, las del lobby van detrás del muro con colisión en el piso) y los diálogos del taxi van de **por qué Nash va a La Cruz y de la obra de la pista / la huelga** (Wilmer maneja: nadie le "da el volante" a Nash). Nash camina a 2.25 m/s y corre a 3.9, Lourdes se sienta sobre la silla (medido con la malla deformada y probado en `TestStaging`), las gotas del ventanal son estelas finas y las voces nuevas están generadas y versionadas.
### Misión única: "Equilibrio a 4,338 metros"
Un juego de **Kevin Adolfo Lorenzo Condor** · Lateralus Project
Proyecto académico — Grupo 4: Negociación salarial en minería (MTPE – SUNAFIL)

---

## 0. Contexto para Claude Code (LEER PRIMERO)

- **Motor:** Godot 4.x (probado con 4.7.2 en `E:\Godot`), **GDScript**. Proyecto en `E:\Proyectos\CerroDePasco_Godot`.
- **Renderer:** Forward+ (Vulkan) con **presupuesto bajo para GPU integrada (Vega 11)**: ver sección 0.1. Si en el equipo de Kevin va lento, arrancar con `--rendering-method gl_compatibility`.
- **Plazo:** 48 horas. **Duración de la misión:** 3 minutos máximo en la ruta dorada. ⚠ **La estimación actual es 5:06 hasta la decisión final** (5:50 con epílogo y créditos; ver §2 y `dev/estimate_runtime.py`): hay que recortar.
- **Kevin** maneja el editor de Godot (escenografía, luces, modelos, animaciones). **Claude Code** escribe GDScript, JSON, scripts de Python y construye las escenas base por script (`dev/build_scenes.gd`).
- Las escenas `.tscn` se generan con `dev/build_scenes.gd`; **si Kevin las edita a mano en el editor, no volver a ejecutar el builder sin avisar** (sobrescribe).
- Código y nombres en inglés; comentarios y textos del juego en español peruano.
- **Prioridad absoluta: que la ruta dorada funcione de inicio a fin.** Nada de features extra hasta que eso esté completo y exportado.
- Todo diálogo y lógica de decisiones vive en **`Content/Data/Dialogues.json`** (data-driven). No hardcodear líneas en GDScript.
- Al exportar, añadir `*.json` (y `*.wav`) en *Export → Resources → Filters to export non-resource files*.
- **Pruebas:** `powershell -ExecutionPolicy Bypass -File dev\run_tests.ps1` corre las 29 pruebas (28 de Godot en headless y las de las herramientas en Python; cualquier `ERROR` de script las hace fallar). `dev/shots.gd` saca capturas con ventana real (ver `README.md`).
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
- **Cámara de los diálogos:** `DialogueCamera` (autoload) tiene su propia `Camera3D`: en cada `line_started` de un hablante que tenga un `SpeakerActor` en escena se acerca a su cara (plano cerrado, tres cuartos, con un empuje lento) y, al terminar el diálogo, **devuelve la cámara anterior solo si nadie más tomó el control** (la sala y el final tienen las suyas). Mientras dura el plano el jugador queda quieto (`GameFlow.focus_lock`, parte de `is_player_locked()`). No corta si el hablante no está en escena (locutor, llamadas, la multitud), si el nodo trae `"focus": false` o si hay opciones/apuestas. Un `Node3D` hablante necesita un hijo `SpeakerActor` (`dev/build_scenes.gd: _npc(..., speaker, yaw)` lo agrega); su `front_node` es la ruta **relativa al actor** (`"../Lean/Head"`). Nash lo recibe en `player.gd`, así no se toca `Player.tscn`.
- **Pensamientos** (`"thought": true`): subtítulo en cursiva violeta con "· piensa" junto al nombre, el hablante **no mueve la boca** (`SpeakerActor`) y su voz sale por el bus `Pensamiento` (pasa-altos + pasa-bajos + reverberación, creado en `DialogueManager._ready`). Gritos: `"shout": true` (solo cambia el perfil de la voz al generarla).
- **Voz y subtítulo:** `DialogueManager` emite `line_ended` justo antes de la línea siguiente; los subtítulos se ocultan ahí (no con un temporizador aparte), así cada subtítulo dura lo que su audio (más la latencia de salida, máx. 0.12 s, para no cortarle la cola). `Tools/generate_voices.py` escribe `manifest.json` {LineId: sha1(texto)[:12]} junto a los `.wav`: si el texto del guion cambió después de generar la voz, esa voz **no suena** (`DialogueManager.stale_voices`) y la línea usa la duración estimada hasta regenerarla (`generate_voices.py --audit` las lista; las pruebas usan `--no-voice`).
- **Reloj de la misión:** `MissionClock` (autoload) corre mientras el jugador tiene control (TERMINAL, TAXI y PARAGSHA; no en la intro, ni durante la llegada al terminal —`hold`—, ni sentado a negociar). `Interactable` reproduce la variante `<NODO>_TARDE` si ya pasaron las 10:30 p.m. y esa variante existe; el nodo `PAR_LOURDES_TARDE` aplica sus `effects` (+15 termómetro, flag `LlegoTarde`) al empezar. Para probar: `-- --clock=22:25`.
- **El Castillo de Lourdes se reubica:** está delante de la salida (se ve al arrancar y al salir de la primera horquilla); cuando queda atrás y fuera de la cámara (a más de ~80° del frente, pasada la distancia `castle_relocate_after_s`) `taxi_level.gd` lo mueve a `castle_arrival_position`, delante de la garita, para el plano de llegada. El jugador no ve las dos posiciones a la vez.
- **Planos de la sala (plano y contraplano):** `DialogueCamera.pairs` ({"VALDIVIA": "LUCIA", "LUCIA": "VALDIVIA", "NASH": "LUCIA", "LOURDES": "NASH"}, lo pone `paragsha_level.gd` al subir y lo limpia al salir) hace que el plano de quien habla salga **por encima del hombro de su oyente** (cámara 0.55 m detrás del oyente, mirando al hablante); si el oyente no está en escena o algo estorba, vuelve al plano cerrado. Así Valdivia sale con el ventanal y los mineros de fondo y Lourdes sobre el hombro de Nash.
- **Personaje sentado:** Lourdes no trae la animación de sentarse: `dev/build_models.gd` toma la `Sitting Idle` de Nash (`BORROWED_ANIMS`, mismo esqueleto de Mixamo) y en la sala su `CharacterModel` lleva `rest_anim` y `talk_anim` = `sit` (habla sin levantarse). Las pistas de **cabeza y cuello** de todas sus animaciones se quitan (`LOCKED_BONES`): ahí conserva la pose del esqueleto y la cara no se deforma.
- **Mineros sin esqueleto:** el OBJ de `assets/characters/npc/mineros/` no trae rig, así que `dev/build_models.gd` (`_build_miners`) lo suelda por posición (`_simplify_welded`: las costuras de UV impedían bajar de 15 000 triángulos), lo reduce a ~1 900, **deforma los vértices del brazo alrededor del hombro** para bajarlo o subirlo (`_pose_arms`) y le suma casco y chaleco como segunda superficie con color por vértice. Salen `minero_{relaxed,fist,cheer}_mesh.res` y `vigilante_mesh.res` (el vigilante usa la malla detallada y una gorra). `ProtestCrowd` reparte las tres poses en tres `MultiMesh` (con la consigna cada minero pasa de brazos abajo a puño o a los dos brazos en alto; quien lleva cartel siempre un brazo en alto).
- **Las escenas se regeneran por partes:** `-- --only=Intro,Terminal,Taxi,Paragsha` (ver §7); las piezas del terminal viven en `dev/build_terminal_extras.gd`. Python en Windows escribe `\r\n` si se abre un archivo en modo texto: usar `newline=""` o la herramienta de edición.

- **Pies sobre el suelo:** el patio del terminal, la avenida y las veredas se ven 4-8 cm sobre la colisión; `terminal_level.gd` declara la meta `foot_lift` y `CharacterModel` sube esa altura (cualquier ancestro puede declararla).
- **Desenfoque del fondo sin DOF:** la profundidad de campo de `CameraAttributes` también desenfoca lo transparente (números, halos). El plano del vidrio difumina con el propio cristal (`glass_rain.gd`, `hint_screen_texture` con mipmaps); lo que va delante (la matriz, `Label3D.render_priority = 5`) queda nítido.
- **`Label3D` y orden de transparencia:** un plano transparente más cercano a la cámara (por su centro) se dibuja después; si otro objeto debe quedar encima, subirle `render_priority`.
- **Heredocs y `
`:** al editar `.gd` desde Python en Bash, `"
"` llega como un salto de línea real y rompe el GDScript; usar la herramienta de edición o `chr(92)`.

### 0.3 Assets que se llenan después (el juego funciona sin ellos)
Todo es opcional: si falta el archivo o la carpeta, el juego sigue sin errores (silencio, pantalla negra con título o solo la tarjeta de texto). Después de copiar archivos abre el proyecto en Godot (o `Godot --headless --path . --import`).

| Dónde | Qué | Si falta |
|---|---|---|
| `assets/audio/intro.ogg` (o `.wav`/`.mp3`) | Tema de la intro; empieza en el negro y la radio del auto lo corta con un fundido | Intro en silencio |
| `assets/audio/music/<clave>.ogg` | Música por escena con fundido cruzado y bucle: `menu`, `terminal`, `taxi`, `paragsha`, `sala` (si falta, `paragsha`), `epilogue_<final>` (si falta, `epilogue`), `credits`. La intro no usa esta carpeta | Silencio |
| `assets/ui/loading/` | Imágenes de las pantallas de carga (`taxi*`, `paragsha*`, `epilogue*`, `default*`; se alternan) | Negro con el título del nivel |
| `assets/ui/end_card.png` | Cartel final del final verdadero (se muestra a pantalla completa en vez del texto "EQUILIBRIO ALCANZADO…" de `END_VERDADERO_FIN`) | La tarjeta de texto |
| `assets/ui/credits/` | Imágenes de los créditos (orden alfabético) antes de la tarjeta de texto | Solo la tarjeta |
| `assets/signs/SIGN_<ID>.png` y `SIGN_<ID>_WET.png` | Carteles hechos a mano de las protestas (los genera `Tools/make_signs.py` desde `protestSigns` del JSON; se pueden reemplazar por arte real con el mismo nombre) | Cartón liso con el texto escrito encima |
| `assets/characters/<n>/` y `assets/vehicles/` | Fuentes pesadas (Meshy + Mixamo, `.glb` de vehículos). Para regenerar los modelos: `python Tools/make_model_textures.py`, `Godot --headless --path . --import` y `Godot --headless --path . --script res://dev/build_models.gd` (`-- --only=nash,taxi` para uno solo). Escribe `scenes/models/*.scn` y las mallas `*_mesh.res`; las escenas del juego solo usan esos. Un personaje sin `anims/idle` recibe un idle generado de su `talking` | Los modelos ya armados siguen funcionando |
| `Audio/VO/<LineId>.wav` o `Tools/out/VO/<LineId>.wav` | Voces (`Tools/generate_voices.py`); su duración manda sobre la estimada. Si el texto de la línea cambió después de generarla (`manifest.json`), no suena | Duración estimada por palabras |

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
| 1 | **Intro:** negro → 3 textos (4,338 m.s.n.m. · **9:20 p.m.** · el cierre a las 10:30 p.m. y la huelga a las 6:00 a.m.) → fundido lento al interior de un **auto negro viejo** bajo la lluvia → locutor (`INTRO_01`) → **llamada de Lucía** (`INTRO_LLAMADA_LUCIA`) → el auto frena | `Intro.tscn` | 0:45 | Cinemática (saltable) |
| 2 | **Llegada estilo Resident Evil 4:** el auto negro entra al terminal, Nash baja por la puerta de atrás y el auto se va; aparece el título **GRAND THEORY AUTO: CERRO DE PASCO**; el reloj de la misión arranca; camina por el terminal casi vacío, escena de jaladores (automática), Wilmer apoyado en su taxi (TERM_TAXI) | `Terminal.tscn` | 1:14 | Cinemática + jugable (3ra persona) |
| 3 | Taxi: Wilmer dice "Agárrese nomás, joven." → **el jugador maneja la ruta entera** (curvas cerradas y abiertas, cuestas, tráfico de buses y autos chicos, Castillo de Lourdes, QTE de 3 pulsaciones; Wilmer comenta la chicha, el tráfico, las frenadas y los choques; ≤ 20 s a velocidad normal) → el taxi frena solo y se estaciona junto a **Cráter S.A.A. (a la derecha)** con el Castillo de Lourdes de fondo → llegada | `Taxi.tscn` | 0:36 | Jugable, **sin cinemáticas** |
| 4 | Pantalla de carga con el cartel **EMPRESA ADMINISTRADORA – CRÁTER S.A.A.**, mineros con carteles, lobby corporativo donde Lourdes recibe a Nash y sube con él en el ascensor | `Paragsha.tscn` | 0:38 | Jugable corto (Lourdes: a tiempo o, pasadas las 10:30 p.m., `PAR_LOURDES_TARDE`) |
| 5 | Sala: Lucía, Visión de Equilibrio, matriz en el vidrio, **LO QUE ESTÁ EN JUEGO** (≥ 8 s, Q lo oculta) + 2 decisiones con tiempo + final (el verdadero termina con Nash alejándose bajo la lluvia) | `Paragsha.tscn` (NEGOTIATION / ENDING) | 1:52 | Diálogo + mecánica + elección |
| 6 | Epílogo **PASCO, 6:00 A.M.** (uno por final, con portada de periódico) + **¿VALIÓ LA PENA?** | `Dawn.tscn` | 0:35 | Cinemática + UI |
| 7 | Créditos (imágenes de `assets/ui/credits/` + tarjeta de texto) | `Dawn.tscn` | 0:08 (+0:06 por imagen) | Cinemática |

**Reloj de la misión:** parte a las 9:20 p.m. y avanza en tiempo de juego (`MissionClock.DEFAULT_TIME_SCALE` = 12 s de juego por segundo real: un minuto de juego son 5 s). Una partida normal (~4 min reales, mirando el terminal) llega con Lourdes hacia las **10:10 p.m.**; la ruta ideal sin detenerse, a las ~9:39 (`dev/estimate_runtime.py` lo informa). Con 24 s (el valor anterior) una partida normal llegaba a las 10:58. Desde las 10:20 p.m. el reloj del HUD se pone rojo y Wilmer apura (`TAXI_APURA`); pasadas las 10:30 p.m. la misión sigue, Lourdes comenta la demora y el termómetro social empieza en 93 (78 + 15). En la sala el reloj queda detenido.

Regla de producción: **solo se construye lo que la cámara ve.** La única parte manejable es el taxi, y es **toda la ruta**: el jugador maneja a Wilmer de la salida a la garita con un auto arcade (sin `VehicleBody3D`, sin bugs de física) sobre una ruta de calles empinadas con curvas (`scripts/route_builder.gd`); al llegar, el taxi frena solo y sigue la escena de llegada. No hay piloto automático ni cinemáticas intermedias.

### Controles (sin tutoriales ni carteles en pantalla)

| Tecla | Hace |
|---|---|
| WASD / flechas | Mover (en el tramo manejable: W/S acelerar y frenar, A/D girar) |
| **SHIFT** | Correr (×1.75; el campo de visión se abre un poco) |
| **ESPACIO** | Pasa a la siguiente línea del diálogo; sin diálogo, **salta**; en el QTE del taxi se pulsa **tres veces** (pulsaciones sueltas: mantenerlo apretado no cuenta) |
| **ESPACIO mantenido 1 s** en una cinemática | La salta entera, con un anillo circular que se va llenando (aparece a los 0.2 s). Intro y llegada: directo al terminal con control; nodos `"cinematic": true` (llegada del taxi, finales) y créditos: avance rápido hasta el siguiente momento jugable |
| E / Q | Interactuar (el prompt solo dice "Interactuar") / Visión de Equilibrio. Mientras hay un panel **LO QUE ESTÁ EN JUEGO** en pantalla (hasta que se cumple su tiempo mínimo), Q **oculta o muestra el panel** |
| 1–3 o clic | Elegir opción |

### Duración estimada (medida con `dev/estimate_runtime.py`)

```
python dev/estimate_runtime.py              # tabla por escena + detalle de cada una
python dev/estimate_runtime.py --verbose    # además, cada línea con su duración y su origen (wav / est.)
```

Por escena suma **voz** (la duración real del `.wav` en `Audio/VO/<id>.wav` o `Tools/out/VO/<id>.wav` si existe; si no, `max(2.0, palabras × 0.38)` s como `DialogueManager`), **cine** (tarjetas, fundidos, timbre de la llamada, pausas, panel de apuestas; los tiempos de la intro salen de `intro_timings.tres`), **juego** (supuestos de caminata y decisiones, editables al inicio del script, y la ruta del taxi: largo de `route_builder.gd` ÷ velocidad normal + el frenado de la garita) y **carga**. Con las 68 voces generadas (ElevenLabs; todas con `.wav` vigente):

| Escena | voz | cine | juego | carga | total | acumulado |
|---|---|---|---|---|---|---|
| 1 Intro | 19 s | 26 s | — | — | 0:45 | 0:45 |
| 2 Terminal | 38 s | 15 s | 20 s | 2.0 s | 1:14 | 1:59 |
| 3 Taxi | 11 s | 0.8 s | 19 s | 5.5 s | 0:36 | 2:35 |
| 4 Paragsha | 21 s | 2.2 s | 10 s | 5.5 s | 0:38 | 3:14 |
| 5 Sala (hasta la decisión final) | 91 s | 16 s | 6.0 s | — | 1:52 | **5:06** |
| 6 Epílogo + ¿VALIÓ LA PENA? | 11 s | 19 s | — | 5.5 s | 0:35 | 5:42 |
| 7 Créditos (sin imágenes) | — | 8.0 s | — | — | 0:08 | 5:50 |

**La ruta dorada estima 5:06 contra el tope de 3:00.** Para volver a 3:00 hay que recortar ~2:06 de texto o mover beats opcionales fuera de la ruta dorada (lo que más pesa: `SALA_LUCIA` 27 s, `TERM_TAXI` 22 s, `SALA_PROPUESTA` 22 s, `TERM_JALADORES` 16 s, `PAR_LOURDES` 14 s, `END_VERDADERO` 13 s); las voces reales cambiarán estas cifras. El taxi bajó de 1:12 a 0:36 al quitar la cinemática del volquete.

---

## 3. Niveles

- **L_MainMenu** — logo (fuente Pricedown), botón "JUGAR", lluvia de fondo, crédito "Un juego de Kevin Adolfo Lorenzo Condor". Su música es la clave `menu`.
- **L_Intro** (`Intro.tscn`, `scripts/intro_level.gd`) — interior de un **auto negro viejo** de noche visto desde el asiento de atrás (chofer de silueta, radio en el tablero, rosario en el retrovisor): cristal con gotas de lluvia (`rain_glass.gd`), limpiaparabrisas (`wipers.gd`), luces de la ciudad, postes y faros que pasan (`bus_scroller.gd`: el auto "avanza" sin moverse) y vibración de cámara. Empieza en negro total. Todos los tiempos están en `Content/Data/intro_timings.tres` (Inspector de Godot).
- **L_Terminal** — área jugable ~60×80 m: andén con 2 buses, carpas amarillas de comida, puesto de anticuchos, quiosco de periódicos, 3 jaladores, salida a la calle donde espera el taxi con **Don Wilmer afuera, apoyado en él** (gorro de lana, brazos cruzados, inclinado contra el auto; todavía no sube nadie). A esa hora el terminal está casi vacío: de ahí los pocos NPC (anticuchera y tres jaladores). **Afiche de Lucía en una pared y portada del periódico con su foto en el quiosco** (placeholders en `assets/`). Noche, lluvia, neblina. Si se llega desde la intro sin saltarla, la llegada es estilo *Resident Evil 4* (`terminal_level.gd`): una cámara fija ve entrar por el sur (por la `AccessRoad`) un **auto negro viejo** con los faros encendidos; frena, abre la puerta trasera izquierda, Nash baja y camina a su lugar, el auto se va en reversa y aparece el título del juego antes de dar el control. El reloj de la misión está detenido durante la llegada.
- **L_Taxi** (`Taxi.tscn`, `scripts/taxi_level.gd`) — el jugador maneja a Wilmer **de la salida a la garita**, sin cinemáticas. Ruta de ~380 m (`scripts/route_builder.gd`) que a 20 m/s (72 km/h, la "velocidad normal") dura 19 s, en tres tramos según las fotos de `reference/ruta/`:
  1. **Urbano** (0–70 m, plano): avenida recta con veredas, **edificios de ladrillo de 3 a 5 pisos** pegados unos a otros con vitrinas y letreros de colores en la planta baja (`route_scenery.gd`), farolas de sodio cada 22 m y tráfico; el Castillo de Lourdes se ve de frente a lo lejos.
  2. **El tajo** (70–230 m): una **curva abierta a la izquierda (radio 62)** rodea el borde del **tajo abierto** (`scripts/pit_site.gd`; su centro es el de esa curva): pozo en terrazas de 9 bancos, 70 m de profundidad y radio irregular, rocas grises y pardas con vetas ocres, **torres de focos industriales** (paneles emisivos que atraviesan la niebla, 4 luces reales, haces tenues), puntos de luz en los bancos, volquetes parados, bloques de concreto y balizas rojas junto a la calle. La cámara de persecución se abre hacia el tajo mientras la calle lo bordea (`pit_look_yaw`). Después **dos horquillas cerradas** (radio 16 y 15) suben el cerro y se ve el tajo desde arriba.
  3. **Avenida El Minero** (230–380 m): la calle baja con una curva abierta a la derecha y una ese, y se abre: **bermas de tierra**, **árboles secos**, **postes de madera con cables**, **torres de alta tensión**, un **semáforo** (verde, sobre la calle), la **torre minera marrón** a la izquierda con focos y el rótulo "Av. EL MINERO" pintado en la calzada (`scripts/route_landmarks.gd`).
  Desnivel de 14 m con pendientes de 10 a 18 % y tráfico de **buses** y **autos chicos** como el de Wilmer en dos carriles. Al final, la **explanada de tierra mojada** (con charcos) frente a la garita de **Cráter S.A.A.**, a la **derecha** de la calle (`dev/build_taxi_garita.gd`): **valla de banderolas** (paneles de vinil con el logo ficticio de Cráter, banderas largas y guirnalda de banderines), **casetas de techo rojo** junto a la pluma, edificio de oficinas con techo a dos aguas, el cartel **EMPRESA ADMINISTRADORA / CRÁTER S.A.A.**, **paradero techado** en primer plano, **motos estacionadas**, vigilantes con chaleco, un volquete y una torre de alta tensión al fondo; el taxi frena solo en la línea de parada. La cámara pasa a un plano fijo (`ArrivalCam`, detrás y a la izquierda del taxi) con la garita a la derecha del cuadro y, de fondo, el **Castillo de Lourdes: una torre blanca iluminada** sobre su cerro (se reubica delante de la garita mientras el jugador no lo ve; ver §0.2). La niebla de esta escena es más ligera (`fog_density` 0.013) para que se vean el tajo y la torre. **Ya no existen el paso elevado ni el volquete.**
- **L_Paragsha** — exterior de la garita con decenas de mineros (unos pocos con **carteles hechos a mano**), **lobby de sede corporativa** (`dev/build_paragsha.gd: _lobby`: piso de mármol con greca y medallón del logo, mostrador de recepción con un **vigilante** de malla detallada, pared con el **logo ficticio de Cráter** iluminado, **maqueta del tajo** en una vitrina de vidrio, dos sillones de cuero con mesa baja y alfombra, plantas, cuadros de operaciones mineras (`Tools/make_lobby_art.py` → `assets/lobby/`), fachada de vidrio con la puerta hacia la protesta y dos ascensores de puertas metálicas; luz cálida) y la **sala de directorio elevada (piso a 4.5 m) con un ventanal al norte** y una **mesa larga a lo largo de Z** (Valdivia de pie en la cabecera norte, junto al ventanal; Lourdes sentada al centro del lado este; Lucía entra por la puerta del sur y se para al otro extremo; Nash de pie al centro del lado oeste; nadie más). Abajo, a 45–66 m del ventanal, la **protesta**: 70 mineros NPC de Meshy (casco y chaleco naranja) con linternas frontales encendidas, un puño o los dos brazos en alto al festejar, la banderola "8 % O PARAMOS" y unos 14 **carteles hechos a mano** ("SIN MINEROS NO HAY MINA", "NUESTROS PULMONES NO SON GRATIS", "RESPETO AL MINERO", "¡JUSTICIA SALARIAL!" y el del 8 %: cartón con letra irregular sostenido en alto, algunos mojados; no todos llevan). La cámara de la sala (`sala_camera.gd`) tiene un **plano abierto** (diálogos, Visión y matriz; desde la esquina sureste ve la mesa larga con los cuatro, el ventanal, la banderola y los mineros de fondo) y un **plano del ventanal** (decisiones: la banderola y las linternas quedan en la franja libre entre el panel de apuestas, arriba, y las opciones, abajo, y los mineros se agitan). Todo el encuadre es exportado (Inspector).
- **L_Dawn** — epílogo "PASCO, 6:00 A.M.": plaza con multitud, ciudad a los lados y el tajo (pared de 7 terrazas con focos). Una escena, cuatro cinemáticas (cielo, luces del tajo, camiones, multitud y cámara cambian según el final; ver §6).

---

## 4. Sistemas en GDScript

| Equivalente Godot | Tipo | Responsabilidad |
|---|---|---|
| `DialogueManager` (`scripts/autoload/dialogue_manager.gd`) | Autoload | Carga `Dialogues.json` (`game_title`). `play_node(id)`: audio (`res://Audio/VO/<LineId>.wav` o `res://Tools/out/VO/<LineId>.wav`) y señales `node_started`, `line_started(speaker, text, duration, thought)`, `line_ended(speaker)` (justo antes de la línea siguiente; los subtítulos se ocultan ahí), `choices_presented`, `choice_made`, `screen_text`, `node_finished`, `dialogue_stopped`. Extras de presentación (todo desde el JSON): `call_started/call_connected`, `stakes_presented` / `stakes_ready`, `translation_changed`, `vision_requested`, `zoom_requested`, `worth_it_requested`, `credits_requested`, `node_event` (`onStart`/`onFinish`). Control del jugador: `can_advance()` / `skip_line()` (ESPACIO pasa de línea), `fast_forward_cinematic()` (los temporizadores corren ×40 por los nodos `"cinematic": true`), `get_cards(id)` (tarjetas de la intro), `stakes_appeared(id)` (la UI avisa que el panel de apuestas terminó de aparecer: recién ahí corren la pausa de lectura y el tiempo de la decisión), `protest_signs` (carteles de la protesta del JSON), `external_done(id)` (un nodo que dirige una UI, como los créditos, avisa que terminó). Retratos: `get_portrait(speaker)` (`res://assets/portraits/<SPEAKER>.png`), nombre y cargo: `get_speaker_name/role`. Voces: `voice_dirs` + `manifest.json` (una voz de otro texto no suena: `stale_voices`), precarga de la voz siguiente, bus `Pensamiento` para los pensamientos (`voice_bus()`); campos de nodo `effects` y `focus`. |
| `ConsequenceManager` (`scripts/autoload/consequence_manager.gd`) | Autoload | Termómetro Social (0–100, inicia en 78; `END_VERDADERO` lo fija en 12), flags (`LuciaOfendida`), `thermometer_changed`, `memory_notice(text)`, guarda el final alcanzado (`ending`; para probar: `-- --ending=END_APAGADA`). Aplica el campo `effects` de un nodo al empezar (llegar tarde: +15 y flag `LlegoTarde`). |
| `GameFlow` (`scripts/autoload/game_flow.gd`) | Autoload | Estados `INTRO → TERMINAL → TAXI → PARAGSHA → NEGOTIATION → ENDING → EPILOGUE → CREDITS`; transiciones de escena: fundido a negro y, **solo al entrar a TAXI, PARAGSHA y EPILOGUE, pantalla de carga** con una imagen de `assets/ui/loading/` (si no hay, negro con el cartel del nivel: "EMPRESA ADMINISTRADORA – CRÁTER S.A.A." al llegar a la empresa, "PASCO, 6:00 A.M." en el epílogo). Objetivo y prompt del HUD; bloqueos del jugador (cinemática, opciones y `focus_lock` del plano sobre quien habla); `vision_active`; mapa de input (WASD/flechas, SHIFT, E, Q, ESPACIO); **ESPACIO**: `_input` pasa de línea y `_process` mide el ESPACIO mantenido (`skip_progress` → anillo) y salta la cinemática activa (`begin_cinematic(callable)` / `end_cinematic()`); instancia las 10 UI; `--test-node=ID`. |
| `MusicManager` (`scripts/autoload/music_manager.gd`) | Autoload | Música por escena según `GameFlow.state_changed`: lee `assets/audio/music/<clave>.ogg` (también `.wav`/`.mp3`) con fundido cruzado y bucle; sin archivo no hace nada. Fundidos y volumen en `Content/Data/music_settings.tres`. |
| `MissionClock` (`scripts/autoload/mission_clock.gd`) | Autoload | Reloj de la misión: 9:20 p.m. de partida, límite 10:30 p.m., rojo desde las 10:20 (`WARNING_MINUTES`); `time_scale` 12 s de juego por segundo real; corre en TERMINAL, TAXI y PARAGSHA (`hold` lo detiene en la llegada al terminal). `clock_text()`, `is_warning()`, `is_late()`, señales `clock_changed`, `warning_started`, `deadline_passed`; `-- --clock=22:25` para probar. |
| `DialogueCamera` (`scripts/autoload/dialogue_camera.gd`) | Autoload | Plano cinematográfico sobre quien habla (ver §0.2): `active`, `current_speaker`, `shots`, `compute_shot(actor)` (prueba varios lados con un rayo para no meterse en paredes), `release()`; solo en TERMINAL, PARAGSHA y NEGOTIATION. |
| `SpeakerActor` (`scripts/speaker_actor.gd`) | `Node` hijo del personaje | Un personaje que habla: `speaker_id`, `focus_point()` (su cara), `front_direction()`; arma su boca sobre el nodo `Head` y la mueve solo cuando dice una línea suya (un pensamiento no la mueve). |
| `AssetFolder` (`scripts/asset_folder.gd`) | Helper estático | Lista y carga archivos de carpetas opcionales (imágenes y audio) tolerando que la carpeta o el archivo no existan y los sidecars `.import`; también lee `.ogg/.wav/.mp3` sin importar. |
| `Interactable` (`scripts/interactable.gd`) | `Area3D` | Prompt "Interactuar" (sin nombre de tecla), dispara un nodo de diálogo con E; `auto_trigger` para triggers (TERM_JALADORES); si ya pasaron las 10:30 p.m. y existe `<NODO>_TARDE`, dispara esa variante (Lourdes). |
| `EquilibriumVision` (`scripts/equilibrium_vision.gd`) | `Node` hijo del jugador | **Q** (o un nodo con `"vision": true`): shader de pantalla azul desaturado, lluvia en cámara lenta, pagos sobre nodos del grupo `payoffs` (meta `payoff_text`). |
| `MatrixBoard` (`scripts/matrix_board.gd`) | `Node3D` | Matriz 2×2 con `Label3D`: `play_write_sequence()`, `play_backward_induction()`, `show_pareto_deal()`. |
| `IntroLevel` (`scripts/intro_level.gd`, `intro_timings.gd`) | Nivel | La intro: negro → `INTRO_00.cards` → auto negro → `INTRO_01` → llamada de Lucía → llegada. Lee `intro_timings.tres` (`IntroTimings`, un `Resource`) y reproduce `assets/audio/intro.ogg` si existe. Es saltable (ESPACIO 1 s). |
| `TerminalLevel` (`scripts/terminal_level.gd`) | Nivel | La llegada estilo *Resident Evil 4*: el `BlackCar` entra por el sur, frena, abre la puerta (`RearDoor`), Nash baja y el auto se va en reversa (`ArrivalCam` fija); después el título (`GameFlow.title_cards`). `MissionClock.hold` mientras dura. Saltable. |
| `TitleCards` (`scripts/ui/title_cards.gd`) | `CanvasLayer` | Tarjetas de texto sobre negro con estilos `title`, `sub`, `clock`, `body` y `game_title`; `play_card()` es una corrutina cancelable. |
| `TaxiLevel` (`scripts/taxi_level.gd`) | Nivel | Modos `WAIT → DRIVE → STOPPING → ARRIVED`. `TAXI_AGARRESE` (`onFinish: start_drive`) suelta el volante: el jugador maneja el `ArcadeCar` por toda la ruta. Wilmer comenta con prioridad creciente: el QTE (`qte_trigger_s`) manda sobre todo, luego `TAXI_APURA` (reloj en rojo), el Castillo (`castle_trigger_s`) y la chicha (`TAXI_CHICHA`, evento `chicha_on`); además reacciona al **tráfico en el camino** (medido en coordenadas de calle: `TAXI_TRAFICO_1/2` alternados), a una **frenada fuerte** (`TAXI_FRENO`) y a un **choque** (tráfico o riel: `TAXI_CHOQUE_1/2`, con respuesta de Nash), cada uno con su enfriamiento. Reubica el castillo y, al detenerse, pasa a `ArrivalCam`. Al entrar en la zona de frenado (`brake_distance` antes de la línea de parada, `stop_margin` antes del final) el auto frena solo y, al detenerse, empieza `TAXI_LLEGADA`. Una sola cámara de persecución para todo el viaje; HUD con barra de avance y km/h. |
| `ArcadeCar` (`scripts/arcade_car.gd`) | `Node3D` | Auto arcade en coordenadas de calle (`s`, `d`, `psi`; ver §0.2): W/S acelerar y frenar, A/D girar (a alta velocidad gira menos: una horquilla de radio 15 m obliga a bajar de ~60 km/h), la cuesta frena o empuja, los rieles limitan `d` y avisan (`bumped`), el tráfico lo golpea por `Area3D`, `boost()` del QTE y `begin_stop(parada, lateral)` (frenado automático con compensación de curvatura que además lo arrima al lado indicado; emite `stopped`). |
| `RouteBuilder`, `RoadModel` (`scripts/route_builder.gd`, `road_model.gd`) | Helpers estáticos | La ruta del taxi: `SEGMENTS` (rectas y arcos en planta), `ELEVATION` (perfil de alturas), `NORMAL_SPEED`/`MAX_DRIVE_SECONDS` y la posición del castillo. `RoadModel` toma el `Path3D` y da posición, rumbo, curvatura, pendiente y `project(punto) → (s, d)`. El estimador de tiempos lee `SEGMENTS` de aquí. |
| `RouteScenery` (`scripts/route_scenery.gd`) | `Node3D` | Genera al arrancar la calzada (cinta de asfalto), las laderas (cerro a la izquierda, valle a la derecha; se acortan por dentro de las curvas cerradas; planas en el tramo urbano, sin ladera junto al tajo y con bermas de tierra en la avenida; color de suelo por zona), los edificios de ladrillo con comercios (`urban_count`) y las casas con ventanas (dos `MultiMesh`). |
| `PitSite` (`scripts/pit_site.gd`) | `Node3D` | El tajo abierto a la izquierda de la primera curva (se genera en `_ready`): pozo de revolución con 9 bancos (`ShaderMaterial` con color de roca emitido), terraplén que sube y baja con la calle, 10 torres de focos (`floodlight_count`), puntos de luz en los bancos (un `MultiMesh`, `bench_light_count`), 4 volquetes y bloques de concreto con balizas. Sin sombras y con 4 luces reales (§0.1). |
| `RouteLandmarks` (`scripts/route_landmarks.gd`) | `Node3D` | Veredas del tramo urbano y la avenida El Minero: árboles secos (2 `MultiMesh`), postes con cables, torres de alta tensión, semáforo (`traffic_light`), torre minera (`mining_tower`) y rótulo en la calzada. Deja despejados los últimos 80 m para el plano de llegada. |
| `TrafficCar` (`scripts/traffic_car.gd`) | `PathFollow3D` | Buses y autos chicos (meta `kind`: `bus` o `car`) en un `Path3D` **cerrado** que recorre la ruta por dos carriles, con retornos en U fuera de la vista (`visible_ranges` marca los tramos donde se ven). Misma velocidad para todos: no se atraviesan. |
| `RouteDressing`, `CrowdFill` | `Node3D`, `MultiMeshInstance3D` | Rellenan en `_ready` los `MultiMesh` de rieles y rayas de la calle y de la multitud de la garita (ver §0.2); `CrowdFill` también reparte los carteles. |
| `ParagshaLevel` (`scripts/paragsha_level.gd`) | Nivel | Ascensor, encadena los nodos de la sala, dirige la matriz y, en las decisiones, acerca la cámara al ventanal, agita la protesta y oculta la matriz. En `END_VERDADERO`, al salir la tarjeta del final, corta a `EndingCam`: Nash camina hacia el norte entre los mineros que festejan, con la cámara detrás de él (pasa por debajo de la banderola) y una luz cálida que lo sigue. |
| `SalaCamera` (`scripts/sala_camera.gd`) | `Camera3D` | Plano abierto ↔ plano del ventanal (`set_window_shot()`), todo exportado. |
| `ProtestCrowd` (`scripts/protest_crowd.gd`) | `Node3D` | 70 mineros en 3 `MultiMesh` (cuerpos, puños, linternas con halo aditivo) y un pasillo libre en el centro; `set_intensity()` (0–1): en calma se mecen, en las decisiones se balancean fuerte, saltan y levantan los puños **y los carteles** (`sign_share`: ~20 % lleva uno). |
| `ProtestSigns` (`scripts/protest_signs.gd`) | Helper estático | Carteles hechos a mano: reparte los diseños de `protestSigns` entre quienes los llevan (todos salen, secos y mojados), arma cada cartel (cartón de frente con su textura, de espaldas liso y palo) y comparte mallas y materiales por un caché de la multitud. Mojados: más oscuros, con brillo. |
| `Dawn` (`scripts/dawn.gd`) | `Node3D` | Epílogo: cielo, luces del tajo (cascada al encender/apagar), camiones, multitud y cámara distintos por final. |
| `Qte` (`scripts/qte.gd`) | `CanvasLayer` | QTE "¡MÁS RÁPIDO!" (ESPACIO **tres veces** en 2 s, pulsaciones sueltas: el eco de la tecla mantenida no cuenta; sin carteles). Éxito = empujón de velocidad y línea de Wilmer; fallo = otra línea. |
| `Player` (`scenes/Player.tscn`) | `CharacterBody3D` | Tercera persona, WASD, **SHIFT corre**, **ESPACIO salta** (solo sin diálogo), ratón para la cámara, E interactuar, Q visión, Esc suelta el ratón. |

UI (escenas en `scenes/ui/`, instanciadas por `GameFlow`; `layer` entre paréntesis):
- `HUD.tscn` (5): objetivo, Termómetro Social, prompt de interacción, aviso de memoria y el **reloj de la misión** (arriba al centro, "9:20 p.m." con "LÍMITE 10:30 p.m." debajo; rojo desde las 10:20; lo arma `hud.gd`, no la escena).
- `ZoomView.tscn` (9): imagen ampliada (portada del quiosco, portada del periódico del epílogo).
- `Subtitles.tscn` (10): **retrato del hablante** junto al nombre y el texto (los pensamientos: cursiva violeta y "· piensa"; se ocultan al terminar la línea), **línea de traducción** (solo con la Visión activa) y texto de pantalla.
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
| `lines` | `[{ "id", "speaker", "text", "thought"?, "shout"? }]` (`thought`: pensamiento, `shout`: grito para la voz). Duración = audio si existe (y es de este texto); si no `max(2.0, palabras × 0.38)` s. |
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
| `effects` | `{ "thermometer", "flags", "memory" }` aplicados al empezar el nodo (`PAR_LOURDES_TARDE`: +15, `LlegoTarde`). |
| `focus` | `false` → la cámara de los diálogos no corta a quien habla en este nodo (matriz, protesta, finales). |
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
Secuencia (tiempos en `Content/Data/intro_timings.tres`): pantalla negra → las 3 tarjetas de `INTRO_00.cards` aparecen y se desvanecen sobre negro → fundido lento al interior del auto negro (lluvia en el cristal, limpiaparabrisas, luces de la ciudad que pasan) → radio (`INTRO_01`) → `INTRO_LLAMADA_LUCIA` → el auto frena y se funde a negro → terminal (estilo Resident Evil 4): un auto negro viejo entra bajo la lluvia, Nash baja, el auto se va y aparece el título **GRAND THEORY AUTO: CERRO DE PASCO** → el jugador recibe el control y el reloj de la misión arranca.
- `INTRO_00` (solo `cards`): "4,338 m.s.n.m." · "9:20 p.m." · "A las 10:30 p.m. se cierra la negociación. A las 6:00 a.m., si no hay acuerdo, empieza la huelga minera." (ya no sale el texto "CERRO DE PASCO"; el título del juego aparece al llegar al terminal)
- `INTRO_01` LOCUTOR: "¡Último minuto, Pasco! Los mineros de Cráter piden ocho por ciento, la empresa ofrece cuatro. Si no hay acuerdo hasta las seis de la mañana… paran todo."
- `INTRO_LLAMADA_LUCIA` — *(PROVISIONAL, a reemplazar por el texto de Kevin)* llamada de Lucía en el auto, con la interfaz estilo GTA (retrato, nombre, cargo):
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
- `TERM_TAXI` (interacción con el taxi → cinemática; Wilmer espera **afuera, apoyado en su taxi**, y la cámara hace un plano cerrado sobre quien habla):
  - NASH: "Paragsha. Minera Cráter."
  - WILMER (**pensamiento**: cursiva violeta, "· piensa", boca quieta y voz interior): "Uy… gabardina, maletín, cara de no ser de acá. Este tiene plata. Paragsha es acá nomás, cinco minutos… pero sus veinte soles le saco facilito."
  - WILMER: "Veinte soles, joven. Es lejitos, ah. Y con esta lluvia…"
  - NASH: "Lléveme como si el mundo se acabara a las seis."
  - WILMER: "¿Así es la cosa? Ya pe… suba nomás, joven."

### TAXI (el jugador es Wilmer; toda la ruta se maneja)
- Música: clave `taxi` (chicha a todo volumen, cuando haya audio).
- `TAXI_AGARRESE` WILMER (al subir): "Agárrese nomás, joven." → al terminar (`onFinish: start_drive`) **el jugador toma el volante** y maneja la ruta entera (HUD: barra de avance de la ruta y km/h). Nash va de pasajero (no existen `TAXI_LLAMADA_WILMER` ni su FIN).
- `TAXI_LOURDES` (Castillo de Lourdes, sobre el cerro delante de la salida; suena apenas arranca) NASH (VO): "Esta ciudad vive de lo que hay bajo sus pies. La pregunta es quién se queda con lo que sale."
- `TAXI_CHICHA` (al poner la chicha, ~1 s de manejo; evento `chicha_on`): WILMER: "¿Qué lo trae a La Cruz a esta hora, joven?" → NASH: "Una negociación. Si fracasa, los mineros paran a las seis."
- Tráfico en el camino (se alternan): `TAXI_TRAFICO_1` WILMER: "Están ensanchando esta pista para los camiones nuevos de la minera. Por eso está hecha un colador." · `TAXI_TRAFICO_2` WILMER: "Cada bus de estos lleva mineros al turno. Si hay huelga mañana, esta pista queda vacía."
- `TAXI_FRENO` WILMER (frenada fuerte): "¡Uy, esta bajada engaña! Aguante, joven."
- Choque (tráfico o riel; se alternan): `TAXI_CHOQUE_1` WILMER: "¡Ay, mi carro! Es lo único que tengo, joven." → NASH: "Tranquilo, don Wilmer. Lo importante es llegar." · `TAXI_CHOQUE_2` WILMER: "Perdone, joven. Estas pistas en obra están hechas un colador." → NASH: "No se preocupe. Siga con calma, don Wilmer." (**Nash nunca dice groserías de la zona**)
- `TAXI_APURA` WILMER (reloj en rojo, desde las 10:20 p.m.): "¡Se nos hace tarde, joven! ¡Ya casi son las diez y media!"
- QTE "¡MÁS RÁPIDO!" (al 62 % de la ruta; pulsar ESPACIO tres veces; tiene prioridad sobre las líneas):
  - Éxito `TAXI_QTE_OK` WILMER: "¡Eso, joven! Ya se ven las luces de la minera." (y un empujón de velocidad)
  - Fallo `TAXI_QTE_FAIL` WILMER: "Tranquilo, joven, que por esta pista se llega entero, no rápido."
- Garita: el jugador pierde el control a 55 m de la línea de parada y el taxi frena solo (desaceleración cómoda de ~8 m/s²) y se arrima a la derecha, sin cinemática en medio. Cráter S.A.A. queda a la derecha y, al fondo, el Castillo de Lourdes (plano `ArrivalCam`). No hay paso elevado ni volquete (se eliminó `TAXI_VOLQUETE`).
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
  - LOURDES: "Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Arriba lo esperan dos personas que no se soportan. Y yo tengo hasta las diez y media para sentarlas a negociar."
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
- `Tools/generate_voices.py` — lee `Dialogues.json`, genera un `.wav` por línea con la API de ElevenLabs (voice_id por speaker en `Tools/voices.json`), guarda en `Tools/out/VO/<LineId>.wav`. **Godot los importa en el sitio** (`res://Tools/out/VO/`) y `DialogueManager` los encuentra solo; no hace falta copiarlos. Salta líneas ya generadas **y vigentes**: escribe `manifest.json` (huella sha1 del texto de cada línea) y regenera solas las líneas cuyo texto cambió. `--audit` lista voces ok / viejas / sin registro / faltantes (sale con 1 si hay viejas), `--adopt` da por buenas las voces sin registro. API key en `ELEVENLABS_API_KEY` (nunca en el repo). Las líneas nuevas (llamadas, epílogo, frases de Wilmer) ya entran en el lote.
- `Tools/trim_audio.py` — recorta un audio con **ffmpeg** (inicio, fin o duración, fundido de entrada y de salida) y lo guarda como `.ogg`: `python Tools/trim_audio.py tema.mp3 --start 0:30 --end 1:20 --fade-in 1 --fade-out 3 -o assets/audio/intro.ogg` (sin `-o`: `assets/audio/<nombre>.ogg`). Opciones: `--duration`, `--gain-db`, `--quality`, `--mono`, `--sample-rate`, `--dry-run` (muestra el comando sin ejecutarlo), `--force`. Sin `--end` usa hasta el final (con `ffprobe`). Busca ffmpeg en `--ffmpeg`, la variable `FFMPEG`, el PATH o `Tools/ffmpeg/`. **ffmpeg no viene con el proyecto** (`winget install Gyan.FFmpeg`).
- `Tools/make_placeholders.py` — con Pillow genera las texturas **PLACEHOLDER**: retratos de cada hablante (`assets/portraits/`), afiche de Lucía (`assets/posters/`), portada del quiosco y portadas de los 4 finales (`assets/newspapers/`) y los carteles de la protesta (`assets/signs/`, vía `Tools/make_signs.py`). Lee nombres, cargos, titulares y textos de carteles de `Dialogues.json`. Para poner arte real basta reemplazar el PNG con el mismo nombre.
- `Tools/make_signs.py` — dibuja los **carteles hechos a mano** de la protesta (`protestSigns`): cartón corrugado con ruido propio (reproducible), borde roto, esquina arrancada y cintas; el texto, letra por letra con tamaño, inclinación y altura irregulares, plumón grueso que sangra y subrayado torcido (negro, rojo o azul). Cada cartel sale seco (`SIGN_<ID>.png`) y mojado (`SIGN_<ID>_WET.png`: más oscuro y frío, manchas de agua, tinta que chorrea y brillo). `python Tools/make_signs.py` (o `make_placeholders.py --only signs`); después `Godot --headless --path . --import`.
- `Tools/export_subtitles.py` — *(pendiente)* exporta `.srt` del guion para el video de respaldo.

Carpeta `/dev` (herramientas del proyecto):
- `dev/build_scenes.gd` (`res://dev/Builder.tscn`) — genera las escenas base; sobrescribe `scenes/*.tscn`. **`-- --only=Taxi,Paragsha` regenera solo esas** (nombres: `ui`, `Player`, `MainMenu`, `Intro`, `Terminal`, `Taxi`, `Paragsha`, `Dawn`): úsalo siempre que Kevin pueda haber editado a mano las demás (hoy está armando el menú con `assets/ui/menu/` en el editor). Cada corrida reasigna ids al azar: el diff de una escena regenerada trae ruido; si una escena no cambió de verdad, restáurala con `git checkout -- scenes/<escena>.tscn`. Se apoya en `build_intro.gd`, `build_taxi.gd`, `build_paragsha.gd` y `build_ui_extra.gd` (cada uno arma una escena o un grupo de UI).
- `dev/run_tests.ps1` — corre las 29 pruebas (28 de Godot en headless + `tests/test_tools.py`); `dev/Validate.tscn` compila todos los `.gd`.
- `dev/estimate_runtime.py` — duración por escena de la ruta dorada desde el JSON, `intro_timings.tres`, el largo de la ruta del taxi (`route_builder.gd`) y los `.wav` de voces que existan (ver §2).
- `dev/shots.gd` (`res://dev/Shots.tscn`) — capturas con ventana real: `terminal`, `subtitles`, `call`, `zoom`, `intro`, `arrival`, `drive` (un piloto automático maneja la ruta entera), `route` (vista de pájaro), `paragsha`, `signs`, `sala`, `walk` (final verdadero), `loading`, `cartel`, `credits`, `dawn_<FINAL>`, `worth`, `wilmer` (planos de la conversación del taxi), `thought` (pensamiento de Wilmer), `late` (reloj en rojo), `salafocus` (planos de la sala).

Pruebas (`tests/`): `TestDialogueData` (JSON), `TestJaladores`/`TestJaladoresTrigger`, `TestIntroFlow` (intro completa y llegada), `TestIntroSkip` (ESPACIO 1 s), `TestControls` (SHIFT, ESPACIO, sin tutoriales), `TestChoices`, `TestUiFlow`, `TestSceneAssets`, `TestSala` (encuadre del ventanal), `TestStakesPanel` (panel de la Visión: aparece, ≥ 8 s, Q, temporizador), `TestSigns` (carteles), `TestEndingWalk` (final sin Wilmer y Nash que se aleja), `TestRoute` (geometría de la ruta: curvas, cuestas, 20 s, castillo visible, sin paso elevado), `TestLoadingCredits`, `TestMusic` (audio opcional), `TestEndings`, `TestDrive` (controles, rieles, cuestas, tráfico, frenado), `TestTaxiRide` (un piloto automático hace la ruta entera sin cinemáticas), `TestModels` (personajes y vehículos ≤ 50 000 triángulos, animaciones, Nash anda y corre, Wilmer al volante) y `test_tools.py` (`trim_audio.py` con un ffmpeg falso, `estimate_runtime.py` y `make_signs.py`). `tests/taxi_bot.gd` es el piloto automático que usan las pruebas y las capturas.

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
- [x] F2e — Iteración 5: llegada estilo Resident Evil 4 (auto negro), 9:20 p.m., reloj de la misión (rojo, Wilmer apura, llegar tarde), cámara de los diálogos, Wilmer apoyado en su taxi, pensamientos con voz interior, frases de Wilmer, tráfico con buses y autos chicos, QTE de tres pulsaciones, llegada con Cráter a la derecha y el castillo de fondo, sincronía voz-subtítulos (probado: `TestDialogueCamera`, `TestMissionClock`, `TestTaxiReactions`, `TestQte`, `TestVoiceSync`, `TestIntroFlow`, `TestTaxiRide`, `test_tools.py`).

### Pendientes y decisiones abiertas
1. **Duración:** la ruta dorada estima 5:06 (5:50 con epílogo y créditos) contra el tope de 3:00 (§2). Decidir qué recortar; `python dev/estimate_runtime.py` muestra cada escena y se afina solo cuando existan los `.wav`.
2. **Texto provisional** (`_placeholder` en el JSON): llamada de Lucía, epílogos `PASCO_*`, veredictos, titulares, traducciones y subtítulos del panel de apuestas.
3. **Dato del modelo a revisar:** en `END_ORGULLO` (8 %, huelga) los Trabajadores obtienen **80**, más que los **73** del final verdadero. Por eso en el panel de `SALA_D2` la marca roja de Trabajadores queda por encima de la barra, y en "¿VALIÓ LA PENA?" ese final muestra Trabajadores en verde. Es lo que dice la tabla del §1 (que no se toca); conviene que el guion lo explique ("el sindicato gana más parando, pero Pasco pierde 45").
4. Texturas de `assets/` son placeholders (retratos, afiche, portadas y carteles de la protesta); los retratos son siluetas.
5. **Audio:** el audio final (intro y soundtrack) va después, con las voces. Por ahora no hay timbre, música ni sonido de motor/choque; `assets/audio/` y `assets/ui/` están vacías a propósito (con README) y el juego funciona sin ellas.
6. El taxi, las casas, el castillo y los personajes son blockout; los modelos reales los pone Kevin en el editor (sin volver a correr `dev/build_scenes.gd`).
7. **Voces pendientes:** `JALADOR_3` y `MINERO_PE` no tienen `voice_id` en `Tools/voices.json` (se dejan vacíos a propósito). Sus líneas (`TERM_JALADORES_03`, `PAR_MINEROS_02`) no generan audio: `generate_voices.py` las salta y en el juego salen como subtítulo con la duración estimada (palabras × 0.38 s, mínimo 2 s), sin romper el flujo. Cuando haya voz, pegar el `voice_id` y correr `python Tools/generate_voices.py`. Las demás voces se generan por tandas (`--only INTRO_`, `--only TERM_`...) para revisarlas antes del lote completo.
