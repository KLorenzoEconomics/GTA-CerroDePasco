# GRAND THEORY AUTO: CERRO DE PASCO
> **Cambio de motor (2026-10-03):** el proyecto migró de Unreal Engine 5 a **Godot 4 + GDScript** porque el equipo de desarrollo (Ryzen 5 2400G / Vega 11 integrada / 16 GB RAM / HDD) no aguanta Unreal. Las secciones 1, 2, 3, 5, 6 y 8 (diseño, guion, niveles, JSON, dirección visual) **no cambian**; cambian la 0, la 4, la 7 y la 9.
### Misión única: "Equilibrio a 4,338 metros"
Un juego de **Kevin Adolfo Lorenzo Condor** · Lateralus Project
Proyecto académico — Grupo 4: Negociación salarial en minería (MTPE – SUNAFIL)

---

## 0. Contexto para Claude Code (LEER PRIMERO)

- **Motor:** Godot 4.x (probado con 4.7.2 en `E:\Godot`), **GDScript**. Proyecto en `E:\Proyectos\CerroDePasco_Godot`.
- **Renderer:** Forward+ (Vulkan) con **presupuesto bajo para GPU integrada (Vega 11)**: ver sección 0.1. Si en el equipo de Kevin va lento, arrancar con `--rendering-method gl_compatibility`.
- **Plazo:** 48 horas. **Duración de la misión:** 3 minutos máximo en la ruta dorada.
- **Kevin** maneja el editor de Godot (escenografía, luces, modelos, animaciones). **Claude Code** escribe GDScript, JSON, scripts de Python y construye las escenas base por script (`dev/build_scenes.gd`).
- Las escenas `.tscn` se generan con `dev/build_scenes.gd`; **si Kevin las edita a mano en el editor, no volver a ejecutar el builder sin avisar** (sobrescribe).
- Código y nombres en inglés; comentarios y textos del juego en español peruano.
- **Prioridad absoluta: que la ruta dorada funcione de inicio a fin.** Nada de features extra hasta que eso esté completo y exportado.
- Todo diálogo y lógica de decisiones vive en **`Content/Data/Dialogues.json`** (data-driven). No hardcodear líneas en GDScript.
- Al exportar, añadir `*.json` (y `*.wav`) en *Export → Resources → Filters to export non-resource files*.

### 0.1 Presupuesto gráfico (Vega 11 + 16 GB + HDD)
- Resolución 3D al 75 % con FSR 1.0 (`rendering/scaling_3d`), MSAA/SSAA desactivados.
- **Prohibido:** SDFGI, VoxelGI, SSR, SSAO, SSIL, niebla volumétrica, glow pesado. Niebla = `fog_enabled` simple (exponencial).
- Sombras: solo la luz direccional puede tener sombras, atlas 1024. Farolas sin sombra.
- Lluvia: un `GPUParticles3D` (~800 partículas) que sigue al jugador, no volumétrico.
- Multitudes con `MultiMeshInstance3D`. Geometría = blockout de cajas; nada de texturas 4K.
- Texturas ≤ 1024 px, audio en WAV/OGG, nada se carga en caliente desde disco durante la misión (HDD mecánico).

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
| 1 | Texto de apertura + bus llega | L_Terminal | 0:00–0:15 | Cinemática (Sequencer) |
| 2 | Nash camina por el terminal, interacciones opcionales, escena de jaladores | L_Terminal | 0:15–0:50 | Jugable (3ra persona) |
| 3 | Llama al taxi, diálogo con Wilmer | L_Terminal | 0:50–1:00 | Cinemática |
| 4 | Viaje épico: Castillo de Lourdes, QTE, volquete | L_Taxi | 1:00–1:40 | Cinemática sobre spline + 1 QTE |
| 5 | Pantalla de carga "PARAGSHA" | — | 1:40–1:45 | Imagen |
| 6 | Lobby, Lourdes, ascensor de vidrio | L_Paragsha | 1:45–2:00 | Jugable corto + cinemática |
| 7 | Sala: entrada de Lucía, Visión de Equilibrio, matriz en el vidrio | L_Paragsha | 2:00–2:35 | Diálogo + mecánica |
| 8 | Decisiones con tiempo + final | L_Paragsha | 2:35–3:00 | Elección + cinemática |
| 9 | Pantalla "EQUILIBRIO ALCANZADO" + créditos | — | después de 3:00 | UI |

Regla de producción: **solo se construye lo que la cámara ve.** El taxi NO se maneja; se mueve sobre un spline (más épico y sin bugs de física).

---

## 3. Niveles

- **L_MainMenu** — logo (fuente Pricedown), botón "JUGAR", lluvia de fondo, crédito "Un juego de Kevin Adolfo Lorenzo Condor".
- **L_Terminal** — área jugable ~60×80 m: andén con 2 buses, carpas amarillas de comida, puesto de anticuchos, quiosco de periódicos, 3 jaladores, salida a la calle donde espera el taxi. Noche, lluvia, neblina.
- **L_Taxi** — calle/ruta lineal construida solo a lo largo del spline: curva empinada, Castillo de Lourdes, borde del tajo, cruce del volquete, garita de Cráter.
- **L_Paragsha** — exterior de la garita con decenas de mineros, lobby de mármol con logo de Compañía Minera Cráter S.A.A. y maqueta del tajo, ascensor de vidrio, sala de directorio con ventanal hacia la protesta y el tajo.

---

## 4. Sistemas en GDScript

| Equivalente Godot | Tipo | Responsabilidad |
|---|---|---|
| `DialogueManager` (`scripts/autoload/dialogue_manager.gd`) | Autoload | Carga `Dialogues.json`. `play_node(id)`: reproduce audio (`res://Audio/VO/<LineId>.wav`, o `res://Tools/out/VO/<LineId>.wav`), emite señales `line_started(speaker, text, duration, thought)`, `choices_presented(choices, time_limit)`, `choice_made`, `screen_text`, `node_started`, `node_finished`. Soporta `"thought": true` (cursiva). |
| `ConsequenceManager` (`scripts/autoload/consequence_manager.gd`) | Autoload | Termómetro Social (0–100, inicia en 78), flags (`LuciaOfendida`, etc.), señales `thermometer_changed`, `memory_notice(text)`, resuelve el final según elecciones. |
| `GameFlow` (`scripts/autoload/game_flow.gd`) | Autoload | Máquina de estados `INTRO → TERMINAL → TAXI → PARAGSHA → NEGOTIATION → ENDING → CREDITS`, transiciones de escena con pantalla de carga, objetivo y prompt del HUD, mapa de input (WASD/E/Q/Espacio), argumento de prueba `--test-node=ID`. Reemplaza a `ANashGameMode`. |
| `Interactable` (`scripts/interactable.gd`) | `Area3D` | Prompt "E – Interactuar", dispara un nodo de diálogo; `auto_trigger` para triggers (TERM_JALADORES). Señal `interacted`. |
| `EquilibriumVision` (`scripts/equilibrium_vision.gd`) | `Node` hijo del jugador | Tecla **Q**: shader de pantalla (desaturado azul), lluvia en cámara lenta (`speed_scale` 0.3), muestra pagos sobre nodos del grupo `payoffs` (meta `payoff_text`). |
| `MatrixBoard` (`scripts/matrix_board.gd`) | `Node3D` | Matriz 2×2 con `Label3D`. `play_write_sequence()`, `play_backward_induction()`, `show_pareto_deal()`. |
| Taxi (`scripts/taxi_mover.gd`) | `Path3D` + `PathFollow3D` | Mueve el taxi por el spline con curva de velocidad (`Curve`), señal `distance_event(name)` (castillo, qte, volquete, arrived). |
| `Qte` (`scripts/qte.gd`) | `CanvasLayer` | QTE "¡MÁS RÁPIDO!" (Espacio, 1.5 s). Éxito o fallo continúan; cambia la línea de Wilmer. |
| `Player` (`scenes/Player.tscn`) | `CharacterBody3D` | Tercera persona, WASD, ratón para cámara (SpringArm3D), E interactuar, Q visión, Esc suelta el ratón. |

UI (escenas en `scenes/ui/`, autoinstanciadas por `GameFlow`):
- `HUD.tscn`: objetivo actual, Termómetro Social, prompt de interacción, aviso de memoria ("Lucía recordará esto.").
- `Subtitles.tscn`: nombre del hablante + texto; cursiva para pensamientos; texto de pantalla (títulos y finales).
- `Choices.tscn`: 2–3 opciones con barra de tiempo que se consume (clic o teclas 1–3).
- Pendientes: `WBP_Payoff` (ya cubierto por Label3D), pantalla `MissionComplete` estilo GTA y créditos (F7).


---

## 5. Formato de `Content/Data/Dialogues.json`

```json
{
  "nodes": {
    "TAXI_01": {
      "lines": [
        { "id": "TAXI_01_01", "speaker": "NASH", "text": "Paragsha. Minera Cráter." },
        { "id": "TAXI_01_02", "speaker": "WILMER", "thought": true, "text": "Uy… gabardina, maletín, cara de no ser de acá. Este tiene plata." }
      ],
      "next": "TAXI_02"
    },
    "SALA_D1": {
      "choices": [
        { "text": "Lucía, tu huelga es un farol.", "effects": { "thermometer": 8, "flags": ["LuciaOfendida"], "memory": "Lucía recordará esto." }, "next": "END_APAGADA_PRE" },
        { "text": "Ingeniero, ofrezca 4 %. Ella no va a parar.", "effects": { "thermometer": -4 }, "next": "END_PAZFRIA_PRE" },
        { "text": "Hay un acuerdo donde los dos ganan más.", "effects": { "thermometer": -10 }, "next": "SALA_PROPUESTA" }
      ],
      "timeLimit": 6.0,
      "timeoutChoice": 1
    }
  }
}
```

Duración de cada línea = duración del audio si existe; si no, `max(2.0, palabras × 0.38)` segundos.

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

### TERMINAL (jugable)
- Objetivo HUD: "Toma un taxi a Paragsha".
- `TERM_ANTICUCHERA` ANTICUCHERA: "¡Anticuchos, papay, calientitos! ¡Con su papita, con su ají!"
- `TERM_QUIOSCO` (zoom a titulares) NASH (VO): "Todos saben cómo empieza mañana. Nadie sabe cómo termina."
  - Titulares (texturas): "¡PARAN A LAS 6!" · "CRÁTER NO SUELTA MÁS DEL 4 %" · "MINEROS EN PIE DE LUCHA"
- `TERM_JALADORES` (trigger automático al pasar):
  - JALADOR_1: "¡Lima, Lima, Lima! ¡Sale ya!"
  - JALADOR_2: "¡Huancayo, Huancayo!"
  - JALADOR_3: "¡Yanahuanca, sube, sube, sube!"
  - (Los tres persiguen al mismo pasajero, que se les escapa. Números brillan sobre ellos.)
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
- `SALA_VISION` (tutorial: "Q – Visión de Equilibrio"):
  - Pagos flotantes: Valdivia "4 % = 120 · 8 % = 100" / Lucía "Huelga = 55 · Negociar = 70".
  - NASH (VO): "Ella amenaza con huelga. Y lo hace bien: casi le creo. Pero si le ofrecen cuatro, la huelga le cuesta quince. No va a parar. Su amenaza no es creíble."
  - (Nash escribe la matriz con plumón en el ventanal; los números brillan y se desprenden al aire; poda hacia atrás.)
  - LUCIA: "¿Y eso qué es? ¿Brujería?"
  - NASH: "No. Es lo que van a hacer los dos… antes de que lo hagan."
- `SALA_D1` — elección (6 s, timeout = opción B):
  - A: "Lucía, tu huelga es un farol." → +8 termómetro, flag `LuciaOfendida`, aviso "Lucía recordará esto." → `END_APAGADA`
  - B: "Ingeniero, ofrezca 4 %. Ella no va a parar." → −4 → `END_PAZFRIA`
  - C: "Hay un acuerdo donde los dos ganan más." → −10 → `SALA_PROPUESTA`
- `SALA_PROPUESTA`:
  - NASH: "Ocho por ciento. Pero no como regalo. A cambio, el sindicato firma una cláusula de productividad y dos años de paz laboral. Ante el MTPE. Y SUNAFIL fiscaliza que se cumpla."
  - (Matriz se reconfigura: Antes 120 / 70 → Ahora 122 / 73.)
  - VALDIVIA: "…Gano más que con el cuatro."
  - LUCIA: "Y nosotros más que parando. Pero si ustedes no cumplen…"
  - LOURDES: "Si no cumplen, SUNAFIL les cae, señorita. Para eso estamos."
- `SALA_D2` — elección (5 s, timeout = Esperar):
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

### CRÉDITOS
"GRAND THEORY AUTO: CERRO DE PASCO — Un juego de Kevin Adolfo Lorenzo Condor · Lateralus Project · Grupo 4 · Fuente de datos: MTPE y SUNAFIL"

---

## 7. Herramientas auxiliares (Python, carpeta `/Tools`)

- `Tools/generate_voices.py` — lee `Dialogues.json`, genera un `.wav`/`.mp3` por línea con la API de ElevenLabs (voice_id por speaker en `Tools/voices.json`), guarda en `Tools/out/VO/<LineId>.wav`. **Godot los importa en el sitio** (`res://Tools/out/VO/`) y `DialogueManager` los encuentra solo; no hace falta copiarlos. Saltar líneas ya generadas. API key en variable de entorno `ELEVENLABS_API_KEY` (nunca en el repo).
- `Tools/make_headlines.py` — genera con Pillow las texturas PNG de los titulares del quiosco y la banderola "8 % O PARAMOS".
- `Tools/export_subtitles.py` — exporta `.srt` del guion para el video de respaldo.

---

## 8. Dirección visual

- Noche, lluvia constante, neblina volumétrica, asfalto mojado con reflejos (Lumen).
- Paleta: sombras azul-verdosas, luces de sodio naranjas (estilo GTA IV). LUT en post-proceso.
- Fuente de títulos: Pricedown (gratuita). Subtítulos: sans serif limpia con sombra.
- Visión de Equilibrio: desaturado azul, números blancos emisivos, equilibrio en amarillo, óptimo de Pareto en verde.
- Contraste de sonido: adentro silencio y calefacción; afuera lluvia y coros. Al abrir la puerta, el ruido entra de golpe.

---

## 9. Fases (marcar al completar)

- [x] F1 — Proyecto Godot abre; `GameFlow` con máquina de estados; `DialogueManager` lee JSON y muestra subtítulos de prueba.
- [x] F2 — `Interactable` + HUD + objetivo; terminal jugable con interacciones y trigger de jaladores (`--test-node=TERM_JALADORES`).
- [ ] F3 — Taxi (`Path3D`/`PathFollow3D`) + QTE + eventos por distancia (base escrita, falta pulir).
- [ ] F4 — `ConsequenceManager`, `Choices` con tiempo, avisos de memoria, resolución de finales (base escrita, falta probar de punta a punta).
- [ ] F5 — `EquilibriumVision` + `MatrixBoard` con sus tres animaciones (base escrita, falta pulir visual).
- [ ] F6 — Voces generadas (`Tools/generate_voices.py`), duración por audio, música.
- [ ] F7 — Pantallas de carga finales, menú, misión completada, créditos.
- [ ] F8 — Exportar Windows, prueba completa en otra PC si es posible, video de respaldo grabado.
