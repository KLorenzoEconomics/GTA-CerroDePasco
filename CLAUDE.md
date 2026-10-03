# GRAND THEORY AUTO: CERRO DE PASCO
> **Cambio de motor (2026-10-03):** el proyecto migró de Unreal Engine 5 a **Godot 4 + GDScript** porque el equipo de desarrollo (Ryzen 5 2400G / Vega 11 integrada / 16 GB RAM / HDD) no aguanta Unreal. El modelo económico (§1) y el guion base (§6) siguen siendo la fuente de verdad.
> **Iteración 2 (2026-10-03):** retratos junto a los subtítulos, interfaz de llamada estilo GTA (`INTRO_LLAMADA_LUCIA`), afiche y portada de Lucía (placeholders), tramo manejable de 20 s en el taxi (`TAXI_LLAMADA_WILMER`), panel "LO QUE ESTÁ EN JUEGO", traducción en lenguaje simple durante la Visión, "¿VALIÓ LA PENA?" y epílogo "PASCO, 6:00 A.M." distinto por final. Ver §2, §4, §5, §6 y §9.
### Misión única: "Equilibrio a 4,338 metros"
Un juego de **Kevin Adolfo Lorenzo Condor** · Lateralus Project
Proyecto académico — Grupo 4: Negociación salarial en minería (MTPE – SUNAFIL)

---

## 0. Contexto para Claude Code (LEER PRIMERO)

- **Motor:** Godot 4.x (probado con 4.7.2 en `E:\Godot`), **GDScript**. Proyecto en `E:\Proyectos\CerroDePasco_Godot`.
- **Renderer:** Forward+ (Vulkan) con **presupuesto bajo para GPU integrada (Vega 11)**: ver sección 0.1. Si en el equipo de Kevin va lento, arrancar con `--rendering-method gl_compatibility`.
- **Plazo:** 48 horas. **Duración de la misión:** 3 minutos máximo en la ruta dorada. ⚠ **La estimación actual es 5:07** (ver §2 y `dev/estimate_runtime.py`): hay que recortar.
- **Kevin** maneja el editor de Godot (escenografía, luces, modelos, animaciones). **Claude Code** escribe GDScript, JSON, scripts de Python y construye las escenas base por script (`dev/build_scenes.gd`).
- Las escenas `.tscn` se generan con `dev/build_scenes.gd`; **si Kevin las edita a mano en el editor, no volver a ejecutar el builder sin avisar** (sobrescribe).
- Código y nombres en inglés; comentarios y textos del juego en español peruano.
- **Prioridad absoluta: que la ruta dorada funcione de inicio a fin.** Nada de features extra hasta que eso esté completo y exportado.
- Todo diálogo y lógica de decisiones vive en **`Content/Data/Dialogues.json`** (data-driven). No hardcodear líneas en GDScript.
- Al exportar, añadir `*.json` (y `*.wav`) en *Export → Resources → Filters to export non-resource files*.
- **Pruebas:** `powershell -ExecutionPolicy Bypass -File dev\run_tests.ps1` corre las 10 pruebas headless (cualquier `ERROR` de script las hace fallar). `dev/shots.gd` saca capturas con ventana real (ver `README.md`).
- **Texto provisional:** lo marcado `_placeholder` en `Dialogues.json` (llamada de Lucía, llamada de Wilmer, epílogos, veredictos, traducciones, subtítulos del panel de apuestas) es borrador; Kevin lo reemplaza. Las texturas de `assets/` son placeholders generados por `Tools/make_placeholders.py` (llevan la marca PLACEHOLDER).

### 0.1 Presupuesto gráfico (Vega 11 + 16 GB + HDD)
- Resolución 3D al 75 % con FSR 1.0 (`rendering/scaling_3d`), MSAA/SSAA desactivados.
- **Prohibido:** SDFGI, VoxelGI, SSR, SSAO, SSIL, niebla volumétrica, glow pesado. Niebla = `fog_enabled` simple (exponencial).
- Sombras: solo la luz direccional puede tener sombras, atlas 1024. Farolas sin sombra.
- Lluvia: un `GPUParticles3D` (~800 partículas) que sigue al jugador, no volumétrico.
- Multitudes con `MultiMeshInstance3D`. Geometría = blockout de cajas; nada de texturas 4K.
- Texturas ≤ 1024 px, audio en WAV/OGG, nada se carga en caliente desde disco durante la misión (HDD mecánico).

### 0.2 Reglas técnicas aprendidas (no repetir los errores)
- **Los `MultiMesh` se rellenan en `_ready`** (`route_dressing.gd`, `crowd_fill.gd`): un MultiMesh guardado desde Godot en modo `--headless` pierde sus instancias (el servidor de render "dummy" no las conserva) y la escena queda vacía. Nunca rellenarlos en `dev/build_scenes.gd`.
- Las **lambdas de GDScript capturan las variables locales por valor**: para devolver datos desde una lambda usar una variable miembro o un `Dictionary`.
- Un `Control` anclado (p. ej. la tarjeta de llamada) no se desliza con `position`: animar `offset_left`/`offset_right`.
- El contorno de un `Label3D` no sigue a `modulate`: igualar `outline_modulate.a`.
- El parámetro de un shader no se puede animar con `shader_parameter/x` en headless: usar una propiedad propia con `set_shader_parameter` (ver `equilibrium_vision.gd`).
- Los scripts de UI buscan nodos por nombre único (`%PortraitFrame`, `%CallPanel`...). Si Kevin renombra uno en el editor, se rompe la UI.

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

## 2. Estructura de la misión (ruta dorada ≤ 3:00)

| # | Beat | Nivel | Tiempo | Tipo |
|---|---|---|---|---|
| 1 | Texto de apertura + bus llega + **llamada de Lucía** (`INTRO_LLAMADA_LUCIA`, interfaz estilo GTA) | L_Terminal | 0:00–0:15 | Cinemática |
| 2 | Nash camina por el terminal, interacciones opcionales, escena de jaladores | L_Terminal | 0:15–0:50 | Jugable (3ra persona) |
| 3 | Llama al taxi, diálogo con Wilmer | L_Terminal | 0:50–1:00 | Cinemática |
| 4 | Viaje: **llamada de Wilmer → 20 s al volante con tráfico → Wilmer recupera el volante**, Castillo de Lourdes, QTE, volquete | L_Taxi | 1:00–1:40 | Spline + tramo manejable + 1 QTE |
| 5 | Pantalla de carga "PARAGSHA" | — | 1:40–1:45 | Imagen |
| 6 | Lobby, Lourdes, ascensor de vidrio | L_Paragsha | 1:45–2:00 | Jugable corto + cinemática |
| 7 | Sala: entrada de Lucía, Visión de Equilibrio, matriz en el vidrio | L_Paragsha | 2:00–2:35 | Diálogo + mecánica |
| 8 | Panel **LO QUE ESTÁ EN JUEGO** + decisiones con tiempo + final | L_Paragsha | 2:35–3:00 | Elección + cinemática |
| 9 | Epílogo **PASCO, 6:00 A.M.** (uno por final, con portada de periódico) + **¿VALIÓ LA PENA?** + créditos | L_Dawn | después de 3:00 | Cinemática + UI |

Regla de producción: **solo se construye lo que la cámara ve.** El taxi se mueve sobre un spline; la **única** parte manejable es el tramo de 20 s de la llamada de Wilmer, con un auto arcade cinemático (sin `VehicleBody3D`, sin bugs de física) y el spline como "vía de recuperación".

### Presupuesto de tiempo (medido con `dev/estimate_runtime.py`)

| Beat | Presupuesto | Estimado |
|---|---|---|
| 1 Intro + llamada de Lucía | 0:15 | 0:30 |
| 2 Terminal jugable | 0:35 | 0:58 |
| 3 Taxi: llamada de Wilmer | 0:10 | 0:11 |
| 4 Taxi: volante 20 s, castillo, QTE, volquete | 0:40 | 0:57 |
| 5 Carga PARAGSHA | 0:05 | 0:03 |
| 6 Exterior, Lourdes, ascensor | 0:15 | 0:33 |
| 7 Sala (Lucía, Visión) | 0:35 | 0:56 |
| 8 Decisiones y final de la sala | 0:25 | 1:00 |
| **Ruta dorada** | **3:00** | **5:07** |
| 9 Epílogo + ¿VALIÓ LA PENA? (después de las 3:00) | — | 0:33 |

Antes de la iteración 2 el guion ya estimaba ~4:08; la llamada de Lucía, la llamada de Wilmer, los 20 s al volante y los dos paneles de apuestas suman ~1:00. Para volver a 3:00 hay que recortar texto (los nodos que más pesan son `END_VERDADERO`, `SALA_LUCIA`, `SALA_PROPUESTA`, `TERM_TAXI` y `SALA_VISION`) o mover beats opcionales fuera de la ruta dorada. Los supuestos de caminata están al inicio de `dev/estimate_runtime.py`.

---

## 3. Niveles

- **L_MainMenu** — logo (fuente Pricedown), botón "JUGAR", lluvia de fondo, crédito "Un juego de Kevin Adolfo Lorenzo Condor".
- **L_Terminal** — área jugable ~60×80 m: andén con 2 buses, carpas amarillas de comida, puesto de anticuchos, quiosco de periódicos, 3 jaladores, salida a la calle donde espera el taxi. **Afiche de Lucía en una pared y portada del periódico con su foto en el quiosco** (placeholders en `assets/`). Noche, lluvia, neblina.
- **L_Taxi** — ruta lineal de 1314 m construida solo a lo largo del spline: una **recta de 700 m con tráfico de combis y taxis en bucle** (tramo manejable), luego curvas con el Castillo de Lourdes, el cruce del volquete y la garita de Cráter.
- **L_Paragsha** — exterior de la garita con decenas de mineros, lobby de mármol con logo de Compañía Minera Cráter S.A.A. y maqueta del tajo, ascensor de vidrio, sala de directorio con ventanal hacia la protesta y el tajo.
- **L_Dawn** — epílogo "PASCO, 6:00 A.M.": plaza con multitud, ciudad a los lados y el tajo (pared de 7 terrazas con focos). Una escena, cuatro cinemáticas (cielo, luces del tajo, camiones, multitud y cámara cambian según el final; ver §6).

---

## 4. Sistemas en GDScript

| Equivalente Godot | Tipo | Responsabilidad |
|---|---|---|
| `DialogueManager` (`scripts/autoload/dialogue_manager.gd`) | Autoload | Carga `Dialogues.json`. `play_node(id)`: audio (`res://Audio/VO/<LineId>.wav` o `res://Tools/out/VO/<LineId>.wav`) y señales `node_started`, `line_started(speaker, text, duration, thought)`, `choices_presented`, `choice_made`, `screen_text`, `node_finished`, `dialogue_stopped`. Extras de presentación (todo desde el JSON): `call_started/call_connected`, `stakes_presented`, `translation_changed`, `vision_requested`, `zoom_requested`, `worth_it_requested`, `node_event` (`onStart`/`onFinish`). Retratos: `get_portrait(speaker)` (`res://assets/portraits/<SPEAKER>.png`), nombre y cargo: `get_speaker_name/role`. |
| `ConsequenceManager` (`scripts/autoload/consequence_manager.gd`) | Autoload | Termómetro Social (0–100, inicia en 78; `END_VERDADERO` lo fija en 12), flags (`LuciaOfendida`), `thermometer_changed`, `memory_notice(text)`, guarda el final alcanzado (`ending`; para probar: `-- --ending=END_APAGADA`). |
| `GameFlow` (`scripts/autoload/game_flow.gd`) | Autoload | Estados `INTRO → TERMINAL → TAXI → PARAGSHA → NEGOTIATION → ENDING → EPILOGUE → CREDITS`; transiciones de escena con pantalla de carga (el título del estado: "PARAGSHA", "PASCO, 6:00 A.M."); objetivo y prompt del HUD; bloqueos del jugador; `vision_active`; instancia las 7 UI; mapa de input (WASD/flechas, E, Q, Espacio); `--test-node=ID`. |
| `Interactable` (`scripts/interactable.gd`) | `Area3D` | Prompt "E – Interactuar", dispara un nodo de diálogo; `auto_trigger` para triggers (TERM_JALADORES). |
| `EquilibriumVision` (`scripts/equilibrium_vision.gd`) | `Node` hijo del jugador | **Q** (o un nodo con `"vision": true`): shader de pantalla azul desaturado, lluvia en cámara lenta, pagos sobre nodos del grupo `payoffs` (meta `payoff_text`). |
| `MatrixBoard` (`scripts/matrix_board.gd`) | `Node3D` | Matriz 2×2 con `Label3D`: `play_write_sequence()`, `play_backward_induction()`, `show_pareto_deal()`. |
| Taxi (`scripts/taxi_mover.gd`, `taxi_level.gd`) | `Path3D` + `PathFollow3D` | Taxi sobre el spline con curva de velocidad y eventos por **distancia en metros** (`llamada`, `castillo`, `qte`, `volquete`, `arrived`). `taxi_level.gd` entrega y recupera el volante según `node_event` (`give_control` / `take_control`) y mueve una única cámara de persecución. |
| `ArcadeCar` (`scripts/arcade_car.gd`) | `CharacterBody3D` | Auto arcade del tramo manejable (W/S acelerar y frenar, A/D girar; rieles sólidos; choques con el tráfico por `Area3D`); piloto automático que lo reincorpora al spline. |
| `TrafficCar` (`scripts/traffic_car.gd`) | `PathFollow3D` | Combis y taxis en un `Path3D` **cerrado** (carril de ida, retorno en U, carril de vuelta). Misma velocidad para todos: no se atraviesan. |
| `RouteDressing`, `CrowdFill` | `Node3D`, `MultiMeshInstance3D` | Rellenan los `MultiMesh` de la calzada y de la multitud en `_ready` (ver §0.2). |
| `Dawn` (`scripts/dawn.gd`) | `Node3D` | Epílogo: cielo, luces del tajo (cascada al encender/apagar), camiones, multitud y cámara distintos por final. |
| `Qte` (`scripts/qte.gd`) | `CanvasLayer` | QTE "¡MÁS RÁPIDO!" (Espacio, 1.5 s). Éxito o fallo cambian la línea de Wilmer. |
| `Player` (`scenes/Player.tscn`) | `CharacterBody3D` | Tercera persona, WASD, ratón para la cámara, E interactuar, Q visión, Esc suelta el ratón. |

UI (escenas en `scenes/ui/`, instanciadas por `GameFlow`; `layer` entre paréntesis):
- `HUD.tscn` (5): objetivo, Termómetro Social, prompt de interacción, aviso de memoria.
- `Subtitles.tscn` (10): **retrato del hablante** junto al nombre y el texto (cursiva para pensamientos), **línea de traducción** (solo con la Visión activa) y texto de pantalla.
- `PhoneCall.tscn` (12): **tarjeta de llamada estilo GTA** (retrato, nombre, cargo, "LLAMADA ENTRANTE… / EN LLAMADA 00:07 / LLAMADA FINALIZADA").
- `ZoomView.tscn` (9): imagen ampliada (portada del quiosco, portada del periódico del epílogo).
- `Stakes.tscn` (18): panel **LO QUE ESTÁ EN JUEGO** con barras Empresa / Trabajadores / Pasco y marca roja (el valor "si sale mal").
- `Choices.tscn` (20): 2–3 opciones con barra de tiempo (clic o teclas 1–3).
- `WorthIt.tscn` (30): pantalla **¿VALIÓ LA PENA?** (tu final frente a las otras tres alternativas, con diferencias y veredicto).
- Pendiente: sonido del timbre de la llamada, música, pantalla `MissionComplete` estilo GTA con la fuente Pricedown (F7).

---

## 5. Formato de `Content/Data/Dialogues.json`

Estructura de primer nivel:

```json
{
  "speakers":    { "WILMER": { "name": "Don Wilmer", "role": "Taxista" } },
  "payoffScale": { "company": 130, "workers": 100, "pasco": 200 },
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

Campos de un nodo (todos opcionales):

| Campo | Efecto |
|---|---|
| `lines` | `[{ "id", "speaker", "text", "thought"? }]`. Duración = audio si existe; si no `max(2.0, palabras × 0.38)` s. |
| `next` | Nodo que arranca solo al terminar. |
| `choices`, `timeLimit`, `timeoutChoice` | Elecciones `{ "text", "effects": { "thermometer", "flags", "memory" }, "next" }`; `timeoutChoice` es el índice (base 0) que se toma al agotarse el tiempo. |
| `stakes` | `{ "seconds", "value": "END_X", "marker": "END_Y", "subtitle" }` → panel **LO QUE ESTÁ EN JUEGO** antes de las opciones (no gasta el tiempo de la decisión). Barra = final `value`; marca roja = final `marker`. |
| `call` | `{ "caller": "LUCIA", "ring": 2.5 }` → tarjeta de llamada; `ring` = segundos de timbre antes de hablar. |
| `translation` | Línea en lenguaje simple; se muestra bajo el subtítulo **mientras la Visión está activa**. |
| `vision` | `true` → activa la Visión de Equilibrio mientras dura el nodo. |
| `zoom` | `{ "texture", "caption", "at": "start" \| "end" }` → imagen ampliada. |
| `worthIt` | `true` → pantalla ¿VALIÓ LA PENA? |
| `screenText` | Texto en pantalla (se muestra tras las líneas). |
| `duration` | Pausa (s) tras las líneas antes de terminar el nodo. |
| `onStart`, `onFinish` | Emiten `DialogueManager.node_event(nombre)`. Ejemplo: `TAXI_LLAMADA_WILMER` → `"onFinish": "give_control"`; `TAXI_LLAMADA_WILMER_FIN` → `"onStart": "take_control"`. |
| `_placeholder` | Marca el texto provisional (se ignora al reproducir). |

Ejemplo:

```json
"SALA_D1": {
  "stakes": { "seconds": 3.0, "value": "END_PAZFRIA", "marker": "END_APAGADA",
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

### INTRO (cinemática)
- Texto en pantalla: "CERRO DE PASCO – 23:47" / "A las 6:00 a.m. empieza la huelga minera." / "A menos que alguien logre un acuerdo esta noche."
- `INTRO_01` LOCUTOR: "¡Último minuto, Pasco! Los mineros de Cráter piden ocho por ciento, la empresa ofrece cuatro. Si no hay acuerdo hasta las seis de la mañana… paran todo."
- `INTRO_LLAMADA_LUCIA` — *(PROVISIONAL, a reemplazar por el texto de Kevin)* llamada de Lucía en el bus, con la interfaz estilo GTA (retrato, nombre, cargo):
  - LUCIA: "¿Señor Nash? Lucía Quispe, del sindicato. A las seis, si no hay ocho por ciento, paramos." / NASH: "Entendido. Voy en camino." / LUCIA: "No es amenaza, es fecha. Aquí lo espero."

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

### TAXI (spline + QTE)
- Música: chicha a todo volumen.
- `TAXI_COMBI` WILMER: "¡Muévete, pe, compadre!"
- `TAXI_LLAMADA_WILMER` — *(PROVISIONAL)* Wilmer atiende la base y le **entrega el volante a Nash**: WILMER: "¡Uy, la base me llama! Joven, agárreme el timón un ratito." / NASH: "¿Yo?" / WILMER: "Dos manos y sin estrellarse, pe. ¡Todo recto!" → al terminar (`onFinish: give_control`) empieza el **tramo manejable de 20 s** en una recta con combis y taxis.
- `TAXI_LLAMADA_WILMER_FIN` — *(PROVISIONAL)* a los 20 s (o al llegar al final de la recta) **Wilmer recupera el volante antes del volquete** (`onStart: take_control`): WILMER: "¡Ya, ya, deme, deme! Gracias, joven, ahora sí me toca a mí." / "Más adelante viene el volquete, y ahí no se juega."
- `TAXI_LOURDES` (Castillo de Lourdes, relámpago, cámara lenta) NASH (VO): "Esta ciudad construyó castillos con plata del subsuelo. La pregunta es quién se queda con la próxima."
- QTE "¡MÁS RÁPIDO!":
  - Éxito `TAXI_QTE_OK` WILMER: "¡Ahí vamos, carajo!"
  - Fallo `TAXI_QTE_FAIL` WILMER: "¡Ya, ya, tranquilo, joven, que este carro tiene sus años!"
- `TAXI_VOLQUETE` (pasan bajo el volquete) WILMER: "¡Ahí está, pe! ¡Veinte años manejando en Pasco, carajo! ¿Vio, joven? Por eso le cobro veinte… el susto viene incluido."
  - NASH: "Siga."
- `TAXI_LLEGADA`:
  - WILMER: "Llegamos, joven. Veinte, como quedamos."
  - (Nash deja un billete de cien.)
  - WILMER: "Oiga… no tengo vuelto pa' esto."
  - NASH: "No lo necesito. Espéreme."
  - WILMER (pensamiento): "…Ya decía yo que tenía plata."

### PARAGSHA – EXTERIOR Y LOBBY
- Decenas de mineros con linternas frontales, banderola "8 % O PARAMOS".
- `PAR_MINEROS` MINERO_VE: "¡Pana, de aquí nadie se mueve hasta que firmen, ¿oíste?!" / MINERO_PE: "¡Así es, causa! ¡Hasta las seis!"
- `PAR_LOURDES`:
  - LOURDES: "Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Arriba lo esperan dos personas que no se soportan. Y yo tengo hasta las seis para que firmen."
  - NASH: "Entonces tenemos tiempo de sobra."
  - LOURDES: "Eso dicen todos."
- Ascensor de vidrio: se ve la protesta abajo. Termómetro Social inicia en 78.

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
- `SALA_D1` — antes de las opciones aparece el panel **LO QUE ESTÁ EN JUEGO** (3 s): barras Empresa 120 / Trabajadores 70 / Pasco 190 (4 %, negocian) con la marca roja de la huelga (60 / 55 / 115). Elección (6 s, timeout = opción B):
  - A: "Lucía, tu huelga es un farol." → +8 termómetro, flag `LuciaOfendida`, aviso "Lucía recordará esto." → `END_APAGADA`
  - B: "Ingeniero, ofrezca 4 %. Ella no va a parar." → −4 → `END_PAZFRIA`
  - C: "Hay un acuerdo donde los dos ganan más." → −10 → `SALA_PROPUESTA`
- `SALA_PROPUESTA`:
  - NASH: "Ocho por ciento. Pero no como regalo. A cambio, el sindicato firma una cláusula de productividad y dos años de paz laboral. Ante el MTPE. Y SUNAFIL fiscaliza que se cumpla."
  - (Matriz se reconfigura: Antes 120 / 70 → Ahora 122 / 73.)
  - VALDIVIA: "…Gano más que con el cuatro."
  - LUCIA: "Y nosotros más que parando. Pero si ustedes no cumplen…"
  - LOURDES: "Si no cumplen, SUNAFIL les cae, señorita. Para eso estamos."
- `SALA_D2` — panel **LO QUE ESTÁ EN JUEGO** (2.5 s): Firmar 122 / 73 / 195 con la marca roja de esperar (70 / 80 / 150). Elección (5 s, timeout = Esperar):
  - [Firmar] → `END_VERDADERO`
  - [Esperar] → `END_ORGULLO`

### FINALES
- `END_VERDADERO` — "Equilibrio a 4,338 m" (8 % + cláusula: 122 / 73). Termómetro → 12.
  - Apretón de manos, Lourdes sella el acta, mineros estallan, luces del tajo se encienden en cascada.
  - LUCIA: "Oiga, señor Nash. ¿Usted siempre sabe cómo termina el juego?"
  - NASH: "No. Solo sé dónde nadie quiere moverse… y cómo hacer que valga la pena moverse."
  - LUCIA: "Si vuelve a Pasco, búsqueme. Pero no pa' negociar."
  - WILMER: "¿Y, joven? ¿Firmaron?" / NASH: "Firmaron." / WILMER: "Bacán. ¿Al terminal?" / NASH: "No. Todavía no."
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

### CRÉDITOS
"GRAND THEORY AUTO: CERRO DE PASCO — Un juego de Kevin Adolfo Lorenzo Condor · Lateralus Project · Grupo 4 · Fuente de datos: MTPE y SUNAFIL"

---

## 7. Herramientas auxiliares

Carpeta `/Tools` (Python, solo librería estándar salvo Pillow):
- `Tools/generate_voices.py` — lee `Dialogues.json`, genera un `.wav` por línea con la API de ElevenLabs (voice_id por speaker en `Tools/voices.json`), guarda en `Tools/out/VO/<LineId>.wav`. **Godot los importa en el sitio** (`res://Tools/out/VO/`) y `DialogueManager` los encuentra solo; no hace falta copiarlos. Salta líneas ya generadas. API key en `ELEVENLABS_API_KEY` (nunca en el repo). Las líneas nuevas (llamadas, epílogo) ya entran en el lote.
- `Tools/make_placeholders.py` — con Pillow genera las texturas **PLACEHOLDER**: retratos de cada hablante (`assets/portraits/`), afiche de Lucía (`assets/posters/`), portada del quiosco y portadas de los 4 finales (`assets/newspapers/`). Lee nombres, cargos y titulares de `Dialogues.json`. Cubre lo que antes se llamaba `make_headlines.py`. Para poner arte real basta reemplazar el PNG con el mismo nombre.
- `Tools/export_subtitles.py` — *(pendiente)* exporta `.srt` del guion para el video de respaldo.

Carpeta `/dev` (herramientas del proyecto):
- `dev/build_scenes.gd` (`res://dev/Builder.tscn`) — genera las escenas base; sobrescribe `scenes/*.tscn`.
- `dev/run_tests.ps1` — corre las pruebas headless; `dev/Validate.tscn` compila todos los `.gd`.
- `dev/estimate_runtime.py` — estima la duración de la ruta dorada desde el JSON.
- `dev/shots.gd` (`res://dev/Shots.tscn`) — capturas con ventana real (terminal, subtítulos, llamada, apuestas, taxi, amaneceres...).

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
- [x] F3 — Taxi (`Path3D`/`PathFollow3D`) + QTE + eventos por distancia + **tramo manejable de 20 s con tráfico** (probado: `TestTaxiRide`, `TestDrive`).
- [x] F4 — `ConsequenceManager`, `Choices` con tiempo, **panel LO QUE ESTÁ EN JUEGO**, resolución de finales (probado: `TestChoices`). Falta ver el aviso de memoria en pantalla.
- [ ] F5 — `EquilibriumVision` (hecha, probada) + `MatrixBoard` con sus tres animaciones (base escrita, falta pulir y revisar visualmente).
- [ ] F6 — Voces generadas (`Tools/generate_voices.py`), duración por audio, música, timbre de la llamada.
- [ ] F7 — Menú y créditos hechos; falta la pantalla `MissionComplete` estilo GTA, la fuente Pricedown y pulir las pantallas de carga.
- [ ] F8 — Exportar Windows, prueba completa en otra PC si es posible, video de respaldo grabado.
- [x] F2b — Iteración 2: retratos, llamada GTA, afiche y portada de Lucía, traducción en la Visión, ¿VALIÓ LA PENA?, epílogo por final (probado: `TestUiFlow`, `TestSceneAssets`, `TestEndings`).

### Pendientes y decisiones abiertas
1. **Duración:** la ruta dorada estima 5:07 contra el tope de 3:00 (§2). Decidir qué recortar.
2. **Texto provisional** (`_placeholder` en el JSON): llamada de Lucía, llamada de Wilmer (+ FIN), epílogos `PASCO_*`, veredictos, titulares, traducciones y subtítulos del panel de apuestas.
3. **Dato del modelo a revisar:** en `END_ORGULLO` (8 %, huelga) los Trabajadores obtienen **80**, más que los **73** del final verdadero. Por eso en el panel de `SALA_D2` la marca roja de Trabajadores queda por encima de la barra, y en "¿VALIÓ LA PENA?" ese final muestra Trabajadores en verde. Es lo que dice la tabla del §1 (que no se toca); conviene que el guion lo explique ("el sindicato gana más parando, pero Pasco pierde 45").
4. Texturas de `assets/` son placeholders; los retratos son siluetas.
5. Sin audio de timbre ni música; sin sonido de motor/choque en el tramo manejable.
6. `TaxiVisual` / personajes son blockout; los modelos reales los pone Kevin en el editor (sin volver a correr `dev/build_scenes.gd`).
