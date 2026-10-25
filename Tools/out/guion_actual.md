# Guion actual — GRAND THEORY AUTO: CERRO DE PASCO

Generado el 2026-10-24 leyendo directamente `Content/Data/Dialogues.json` (más escenas, scripts y `Tools/out/VO/`), **no** de guion_v2.md ni de memoria.
`Tools/export_guion.py` solo produce `guion_voces.*` (agrupado por hablante, sin nodos), así que el reporte se armó con un script aparte; el juego no se modificó.

**Cómo leerlo.** Los campos `translation` («En simple»), `info`, `screenText`, `zoom`, `effects`, `cinematic`, `focus`, `duration`, `call`, `stakes` y `choices` pertenecen al **nodo** en el JSON (no a cada línea): salen en la viñeta del nodo. `thought`/`shout`/`pause`/`anim`/`dry` son de **cada línea** y salen en su tabla.
Tipos: normal · **grito** (`shout`) · **pensamiento** (`thought`). Voz: ✔ vigente · ✖ vieja (texto cambiado) · ∅ falta el .wav · ? sin registro.

Reglas de juego que condicionan líneas: reloj arranca 9:20 p.m.; `_TARDE` si pasan las 10:30 p.m. (`MissionClock.is_late()`); rojo desde 10:20 (`TAXI_APURA`); medianoche = `TIEMPO_AGOTADO`. Flags: `LlegoTarde` (la escribe PAR_LOURDES_TARDE y la lee la sala: SALA_01_TARDE / SALA_LUCIA_TARDE), `LuciaOfendida` (SALA_D1-A), `LlamadaLucia` (CHEAT_LLAMADA_LUCIA). Termómetro social inicia en 78 (oculto en HUD).

## Hablantes

| Id | Nombre | Cargo | Retrato | Voz asignada (voices.json) |
|---|---|---|---|---|
| NASH | Jon Nash | Inversionista | sí | sí |
| WILMER | Don Wilmer | Taxista | sí | sí |
| LUCIA | Lucía Quispe | Secretaria general del sindicato | sí | sí |
| VALDIVIA | Ing. Valdivia | Gerente de operaciones | sí | sí |
| LOURDES | Lourdes Ccanto | Conciliadora del MTPE | sí | sí |
| LOCUTOR | Locutor | Radio local | sí | sí |
| ANTICUCHERA | Anticuchera | Vendedora ambulante | sí | sí |
| CHOFER | Chofer | Avenida del terminal | no | sí |
| COBRADOR_BUS | Cobrador | Bus interprovincial | no | sí |
| JALADOR_1 | Jalador | Terminal terrestre | sí | sí |
| JALADOR_2 | Jalador | Terminal terrestre | sí | sí |
| JALADOR_3 | Jalador | Terminal terrestre | sí | sí |
| MINERO_VE | Minero | Trabajador de Cráter | sí | sí |
| MINERO_PE | Minero | Trabajador de Cráter | sí | sí |

---

## A. INTRO (Intro.tscn, cinemática saltable con ESPACIO 1 s)

### `INTRO_00`
- **Condición / disparo:** Primer nodo al pulsar JUGAR (tarjetas de texto sobre negro).
- **Llega desde:** código/escenas: `scripts/intro_level.gd:106`, `scripts/intro_level.gd:8`
- *(export previo)* **Escena:** Intro.tscn · negro
- *(export previo)* **Acotación:** Pantalla negra; las tres tarjetas aparecen y se desvanecen. Suena el tema INICIO.mp3 emergiendo de la oscuridad. Luego fundido al interior del auto negro viejo.
- *(export previo)* **Condición / banderas:** Siempre, al iniciar partida nueva.
- **Nodo:** tarjetas: «4,338 m.s.n.m.» (title) · «8:00 p.m.» (clock) · «A las 10:30 p.m. vence la conciliación por el aumento salarial.
Si no hay acuerdo, empieza la huelga.» (body)

### `INTRO_01`
- **Condición / disparo:** Dentro de la intro, tras las tarjetas (la radio entra a mitad del fundido al auto).
- **Llega desde:** código/escenas: `scripts/autoload/sfx_manager.gd:633`, `scripts/autoload/sfx_manager.gd:641`, `scripts/intro_level.gd:127`, `scripts/intro_level.gd:4`, `scripts/intro_timings.gd:7`
- *(export previo)* **Escena:** Intro.tscn · interior del auto
- *(export previo)* **Acotación:** Cámara a la altura de los ojos de Nash, sentado atrás, bajo la lluvia (limpiaparabrisas, luces que pasan; el chofer queda tapado por los respaldos). La radio del locutor entra a mitad del fundido; el tema de la intro baja y se corta con el chasquido de la radio.
- *(export previo)* **Condición / banderas:** Sigue a INTRO_00. Encadena a INTRO_LLAMADA_LUCIA.
- **Lleva a:** `INTRO_LLAMADA_LUCIA` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `INTRO_01_01` | LOCUTOR | ¡Último minuto, Pasco! Esta noche, en La Cruz, Cráter y el sindicato tienen hasta las diez y media para ponerse de acuerdo. Los mineros piden ocho por ciento de aumento salarial; la empresa ofrece cuatro. Si no hay firma… empieza la huelga, y ni un camión baja al tajo. | shout | — | — | ✔ |

### `INTRO_LLAMADA_LUCIA`
- **Condición / disparo:** Tras INTRO_01 (`next`). Termina la intro y arranca la llegada al terminal.
- **Llega desde:** nodos: `INTRO_01` (next); código/escenas: `scripts/intro_level.gd:127`, `scripts/intro_level.gd:131`, `scripts/intro_level.gd:4`
- *(export previo)* **Escena:** Intro.tscn · interior del auto
- *(export previo)* **Acotación:** Tarjeta de llamada estilo GTA (retrato de Lucía, 'LLAMADA ENTRANTE'), timbre de 1.2 s. Nash contesta en el asiento de atrás. Al terminar el auto frena y se funde a negro; sigue la llegada al terminal (sin diálogo). Texto marcado _placeholder.
- *(export previo)* **Condición / banderas:** Sigue a INTRO_01.
- **Nodo:** llamada: `LUCIA` timbre 1.2 s · cinemático (ESPACIO 1 s salta) · duration=0.3

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `INTRO_LLAMADA_LUCIA_01` | LUCIA | ¿Señor Nash? Habla Lucía Quispe, secretaria general del sindicato. Me contaron que usted apuesta por invertir en Cráter. | — | — | — | ✔ |
| `INTRO_LLAMADA_LUCIA_02` | NASH | Solo si hay acuerdo. Si no, no pongo ni un sol. | — | — | — | ✔ |
| `INTRO_LLAMADA_LUCIA_03` | LUCIA | Entonces ya sabe lo que necesitamos: ocho por ciento de aumento para mis compañeros. Lo espero en La Cruz antes de las diez y media. | — | — | — | ✔ |

---

## B. TERMINAL (Terminal.tscn, jugable a pie, reloj corriendo)

### `TERM_ANTICUCHERA`
- **Condición / disparo:** Interactuar (E) con la anticuchera, a pie.
- **Llega desde:** código/escenas: `scenes/Terminal.tscn:18870`
- *(export previo)* **Escena:** Terminal.tscn · puesto de la anticuchera
- *(export previo)* **Acotación:** Nash se acerca; ella hace 'idle' y habla de frente a Nash. Plano de DialogueCamera sobre ella.
- *(export previo)* **Condición / banderas:** Interacción con E ('Hablar') en InteractAnticuchera.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_ANTICUCHERA_01` | ANTICUCHERA | ¡Anticuchos, papay, calientitos! ¡Con su papita, con su ají! | shout | — | — | ✔ |

### `AMBIENTE_ANTICUCHERA`
- **Condición / disparo:** No es un nodo de diálogo: es la voz ambiental 3D de la anticuchera (`JaladoresChase.call_lines`, Terminal.tscn:18882); suena al acercarse (≤ 32 m) y se baja a 0.2 si hay un diálogo en curso.
- **Llega desde:** **NADIE (huérfano)**
- *(export previo)* **Escena:** Terminal.tscn · norte, junto a los quioscos
- *(export previo)* **Acotación:** Ambiental: la anticuchera (detrás de su puesto, de frente al patio) llama sola con su voz 3D; el volumen depende de la distancia. No hay cámara de diálogo.
- *(export previo)* **Condición / banderas:** Automático por distancia al jugador (JaladoresChase con call_lines). Se baja a 0.2 si hay otro diálogo.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `AMBIENTE_ANTICUCHERA_01` | ANTICUCHERA | ¡Anticuchos, anticuchos! ¡Ricos anticuchos! | shout | — | — | ✔ |

### `TERM_QUIOSCO`
- **Condición / disparo:** Interactuar (E) con cualquiera de los dos quioscos de periódicos (`InteractQuiosco`, `InteractQuiosco2`); amplía la portada.
- **Llega desde:** código/escenas: `scenes/Terminal.tscn:17632`, `scenes/Terminal.tscn:17745`
- *(export previo)* **Escena:** Terminal.tscn · quioscos junto a cada reja del pasaje norte
- *(export previo)* **Acotación:** Nash mira la portada del periódico (foto de Lucía; titulares '¡PARAN A LAS 6!', 'CRÁTER NO SUELTA MÁS DEL 4 %', 'MINEROS EN PIE DE LUCHA'). La imagen se amplía (zoom) mientras él habla.
- *(export previo)* **Condición / banderas:** Interacción con E ('Mirar') en cualquiera de los dos quioscos.
- **zoom:** {"texture": "res://assets/newspapers/FRONT_KIOSCO.png", "caption": "DIARIO DE PASCO · Edición de hoy", "at": "start"}

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_QUIOSCO_01` | NASH | Todos saben cómo empieza mañana. Nadie sabe cómo termina. | — | — | — | ✔ |

### `TERM_JALADORES`
- **Condición / disparo:** Automático: Nash entra al volumen `TriggerJaladores` (noroeste). Un solo disparo. Las líneas 01-03 también suenan como pregón ambiental de los cobradores (`call_lines`).
- **Llega desde:** código/escenas: `scenes/Terminal.tscn:18948`, `scripts/interactable.gd:3`, `scripts/jaladores_chase.gd:5`, `scripts/jaladores_chase.gd:77`, `scripts/jaladores_chase.gd:94`
- *(export previo)* **Escena:** Terminal.tscn · noroeste del patio, delante de los buses del oeste
- *(export previo)* **Acotación:** Los tres cobradores (JALADOR_1/2/3) gritan destinos en su sitio (no caminan); un pasajero se les escapa y cruza el patio hacia el este. Visión de Equilibrio activa: números sobre ellos ('Mismo: 0 / Suyo: 1'). La cámara NO hace plano sobre quien habla en la línea de Nash (focus false).
- *(export previo)* **Condición / banderas:** Automático al entrar Nash en TriggerJaladores (volumen 12×12 m en (-13, 2)). Una vez.
- **Nodo:** Visión de Equilibrio activa · cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_JALADORES_01` | JALADOR_1 | ¡Lima, Lima, Lima! ¡Sale ya! | shout | — | — | ✔ |
| `TERM_JALADORES_02` | JALADOR_2 | ¡Huancayo, Huancayo! | shout | — | — | ✔ |
| `TERM_JALADORES_03` | JALADOR_3 | ¡Yanahuanca, sube, sube, sube! | shout | — | — | ✔ |
| `TERM_JALADORES_04` | NASH | Si uno se calla y los otros gritan, pierde al pasajero. Si todos se callan, se reparten la noche. Pero callarse solo es de tontos… así que los tres gritan, y el pasajero se les escapa. El dilema del prisionero: lo mejor para cada uno termina siendo lo peor para todos. | focus:false | — | — | ✔ |

### `TERM_JALADORES_NE`
- **Condición / disparo:** Automático: Nash entra al trigger de los cobradores del noreste (`JaladoresChaseNE`).
- **Llega desde:** código/escenas: `scenes/Terminal.tscn:18991`
- *(export previo)* **Escena:** Terminal.tscn · noreste del patio (JaladorNE1/2/3 delante de la fila de autos)
- *(export previo)* **Acotación:** Otros tres cobradores gritan; sale un cartel 'MÁS INFO:' bajo el subtítulo durante 6 s. Sin plano de cámara.
- *(export previo)* **Condición / banderas:** Automático al entrar en TriggerJaladoresNE (14×9 m en (17.2, -6.5)).
- **Nodo:** sin cámara de diálogo (`focus: false`) · duration=6.0
- **info** (MÁS INFO:): Competencia monopolística: muchos venden casi lo mismo y cada uno busca diferenciarse. Aquí, la diferencia es el grito.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_JALADORES_NE_01` | NASH | Mismo viaje, mismo precio, mismo frío. Cuando todos venden lo mismo, compites por marca… aunque tu marca sea tu garganta. | — | — | — | ✔ |

### `TERM_TAXI`
- **Condición / disparo:** Interactuar (E) con Wilmer/taxi **antes de las 10:30 p.m.** Si ya pasaron las 10:30 se usa `TERM_TAXI_TARDE` en su lugar. Plano y contraplano (TAXI_SHOT_PLAN).
- **Llega desde:** código/escenas: `scenes/Terminal.tscn:19030`, `scripts/terminal_level.gd:207`, `scripts/terminal_level.gd:228`, `scripts/terminal_level.gd:231`, `scripts/terminal_level.gd:233`
- *(export previo)* **Escena:** Terminal.tscn · avenida, afuera del arco; Wilmer apoyado en su station wagon
- *(export previo)* **Acotación:** Nash y Wilmer se acercan a 2 m, Wilmer se despega del taxi y se miran. Plano y contraplano sobre el hombro; el pensamiento de Wilmer en plano medio (TAXI_SHOT_PLAN: ['', 'front_left', '', '', '']). Pensamiento = cursiva violeta, boca quieta, voz por bus Pensamiento.
- *(export previo)* **Condición / banderas:** Interacción con E ('Tomar el taxi') en InteractTaxi. Si MissionClock.is_late() (pasadas las 10:30 p.m.) se reproduce TERM_TAXI_TARDE en su lugar. Encadena a TERM_TAXI_DATO.
- **Lleva a:** `TERM_TAXI_DATO` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · duration=1.0

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_TAXI_01` | NASH | La Cruz. Minera Cráter. | — | 0.5 | — | ✔ |
| `TERM_TAXI_02` | WILMER | Uy… cara de ser de fuera. Este tiene plata… y La Cruz es acá nomás. | thought | — | — | ✔ |
| `TERM_TAXI_03` | WILMER | Veinte soles, joven. Es lejitos, ah… y con esta lluvia. | — | 0.4 | — | ✔ |

### `TERM_TAXI_DATO`
- **Condición / disparo:** `next` de TERM_TAXI.
- **Llega desde:** nodos: `TERM_TAXI` (next); código/escenas: `scripts/terminal_level.gd:233`
- *(export previo)* **Escena:** Terminal.tscn · mismo sitio (continúa TERM_TAXI)
- *(export previo)* **Acotación:** Visión de Equilibrio activa; sin plano de cámara. Cartel 'MÁS INFO:' con el dato de Akerlof (Nobel 2001, asimetría de información). Los dos pensamientos de Nash llevan 'dry' (tono seco). 4 s de pausa tras las líneas.
- *(export previo)* **Condición / banderas:** Encadenado desde TERM_TAXI. Encadena a TERM_TAXI_FIN.
- **Lleva a:** `TERM_TAXI_FIN` (next)
- **Nodo:** Visión de Equilibrio activa · cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=4.0
- **info** (MÁS INFO:): Asimetría de información: cuando uno sabe más que el otro, el que sabe pone el precio. (George Akerlof, Nobel 2001)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_TAXI_DATO_01` | NASH | Él conoce la ciudad y yo no. Esa diferencia tiene precio: veinte soles… o eso cree. | thought, dry | 0.8 | — | ✔ |
| `TERM_TAXI_DATO_02` | NASH | Que cobre. Esta noche hay precios más caros que un taxi. | thought, dry | — | — | ✔ |

### `TERM_TAXI_FIN`
- **Condición / disparo:** `next` de TERM_TAXI_DATO. Al terminar: `_board_taxi()` → escena Taxi.
- **Llega desde:** nodos: `TERM_TAXI_DATO` (next); código/escenas: `scripts/terminal_level.gd:233`
- *(export previo)* **Escena:** Terminal.tscn · mismo sitio
- *(export previo)* **Acotación:** Plano y contraplano. Al terminar: fundido a negro y pasa directo a Taxi.tscn (sin escena de subir al taxi ni plano sentado).
- *(export previo)* **Condición / banderas:** Encadenado desde TERM_TAXI_DATO.
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_TAXI_04` | NASH | Lléveme como si el mundo se acabara a las diez y media. | — | — | — | ✔ |
| `TERM_TAXI_05` | WILMER | ¿Así es la cosa? Ya pe… suba, joven, suba. | — | — | — | ✔ |

### `TERM_TAXI_TARDE`
- **Condición / disparo:** Variante `_TARDE` de TERM_TAXI (`Interactable`, `MissionClock.is_late()` = reloj pasó las 10:30 p.m.). Al terminar también pasa al taxi.
- **Llega desde:** código/escenas: `scripts/terminal_level.gd:207`, `scripts/terminal_level.gd:233`
- *(export previo)* **Escena:** Terminal.tscn · mismo sitio (variante de TERM_TAXI)
- *(export previo)* **Acotación:** Wilmer, Nash, Wilmer: sin pensamiento, todo sobre el hombro. Al terminar pasa al taxi igual que TERM_TAXI_FIN.
- *(export previo)* **Condición / banderas:** RAMA TARDE: solo si el reloj pasó las 10:30 p.m. al interactuar con el taxi (Interactable, sufijo _TARDE).
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_TAXI_TARDE_01` | WILMER | Uy, joven, parece que ya va tarde. A esta hora es tarifa de noche, ah: treinta soles. | — | — | — | ✔ |
| `TERM_TAXI_TARDE_02` | NASH | Treinta. Pero rápido. | — | — | — | ✔ |
| `TERM_TAXI_TARDE_03` | WILMER | Ya pe, suba nomás. Lo llevo volando. | — | — | — | ✔ |

---

## B2. TERMINAL – frases reactivas (se disparan por situación, fuera del camino principal)

### `TERM_CRUZA_01`
- **Condición / disparo:** Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_01` | CHOFER | ¡Cruza, compadre! ¿Qué esperas, que te toque la bocina? | shout | — | — | ✔ |

### `TERM_CRUZA_02`
- **Condición / disparo:** (familia) Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_02` | COBRADOR_BUS | ¡Joven, o sube o se quita! ¡Cruza, compadre! | shout | — | — | ✔ |

### `TERM_CRUZA_03`
- **Condición / disparo:** (familia) Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_03` | CHOFER | ¡Oe, causa, muévete, que no tengo toda la noche! | shout | — | — | ✔ |

### `TERM_CRUZA_04`
- **Condición / disparo:** (familia) Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_04` | COBRADOR_BUS | ¡Ahí nomás, ahí nomás! ¡Cruza, que me atraso! | shout | — | — | ✔ |

### `TERM_CRUZA_05`
- **Condición / disparo:** (familia) Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_05` | CHOFER | ¡Ya pues, maestro! La pista no es pa' pararse a mirar. | shout | — | — | ✔ |

### `TERM_CRUZA_06`
- **Condición / disparo:** (familia) Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_06` | COBRADOR_BUS | ¡Gabardina! ¡Si no viaja, cruce pues, papá! | shout | — | — | ✔ |

### `TERM_CRUZA_07`
- **Condición / disparo:** (familia) Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_07` | CHOFER | ¡Ay, el turista! ¡Cruza, compadre, que llueve! | shout | — | — | ✔ |

### `TERM_CRUZA_08`
- **Condición / disparo:** (familia) Si Nash se queda delante de un auto/bus de la avenida > 1.1 s (`traffic_car.blocked_by_player`); se elige al azar entre TERM_CRUZA_01..08 (no repite).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:267` — bucle `TERM_CRUZA_%02d` (chofer/cobrador del bus reclama si Nash estorba > 1.1 s)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_CRUZA_08` | CHOFER | ¡Avanza, hermanito, que el semáforo de aquí soy yo! | shout | — | — | ✔ |

### `TERM_REGRESA_1`
- **Condición / disparo:** Nash cruza una zona prohibida de la avenida (este/oeste/sur): fundido, regreso junto a Wilmer; alterna 1 y 2 (`return_zone.gd`, kind distinto de passage/yard).
- **Llega desde:** código/escenas: `scripts/terminal_level.gd:21`; código dinámico: `scripts/terminal_level.gd:385-396` — `TERM_REGRESA_` + 1/2 alternados (zona prohibida de la avenida)
- *(export previo)* **Escena:** Terminal.tscn · avenida de salida, junto a Wilmer
- *(export previo)* **Acotación:** Fundido corto a negro con el texto; Nash reaparece junto a Wilmer (su taxi, al suroeste) mirándolo. La CLAUDE.md prevé que Wilmer le grite 'no llegará a la reunión', pero el JSON actual solo trae la línea de Nash.
- *(export previo)* **Condición / banderas:** Al entrar Nash en una zona prohibida de la avenida (este, oeste o sur; return_zone).
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_REGRESA_1_01` | WILMER | ¡Oiga, joven! ¿A pie, con esta lluvia? ¡Llega el próximo año! Acá está su taxi. | shout | — | — | ✔ |

### `TERM_REGRESA_2`
- **Condición / disparo:** Nash cruza una zona prohibida de la avenida (este/oeste/sur): fundido, regreso junto a Wilmer; alterna 1 y 2 (`return_zone.gd`, kind distinto de passage/yard).
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:385-396` — `TERM_REGRESA_` + 1/2 alternados (zona prohibida de la avenida)
- *(export previo)* **Escena:** Terminal.tscn · avenida de salida
- *(export previo)* **Acotación:** Igual que TERM_REGRESA_1 (alterna).
- *(export previo)* **Condición / banderas:** Segunda vez que Nash cruza una zona prohibida.
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_REGRESA_2_01` | WILMER | ¡Otra vez se me escapa! Joven, acá no hay taxímetro… pero el reloj sí corre. | shout | — | — | ✔ |

### `TERM_PASAJE_1`
- **Condición / disparo:** Nash intenta entrar al pasaje-mercado del norte (`ReturnPassage`, kind = passage); alterna 1 y 2.
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:385-396` — `TERM_PASAJE_` + 1/2 alternados (Nash intenta entrar al mercado norte)
- *(export previo)* **Escena:** Terminal.tscn · boca del pasaje norte (calle de mercado)
- *(export previo)* **Acotación:** Pantalla negra con el texto en grande; Nash reaparece en la boca del pasaje mirando al patio. Se alternan _1 y _2 por contador.
- *(export previo)* **Condición / banderas:** Al entrar Nash en la zona ReturnPassage (return_zone kind=passage). No se puede entrar al mercado.
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_PASAJE_1_01` | NASH | Ahí adentro no hay taxis. Solo más frío. | — | — | — | ✔ |

### `TERM_PASAJE_2`
- **Condición / disparo:** Nash intenta entrar al pasaje-mercado del norte (`ReturnPassage`, kind = passage); alterna 1 y 2.
- **Llega desde:** código dinámico: `scripts/terminal_level.gd:385-396` — `TERM_PASAJE_` + 1/2 alternados (Nash intenta entrar al mercado norte)
- *(export previo)* **Escena:** Terminal.tscn · boca del pasaje norte
- *(export previo)* **Acotación:** Igual que TERM_PASAJE_1 (alterna).
- *(export previo)* **Condición / banderas:** Segunda vez que Nash intenta entrar al pasaje.
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TERM_PASAJE_2_01` | NASH | Cada minuto en este pasaje es un minuto menos en la mesa. | — | — | — | ✔ |

### `NASH_FACTO_01`
- **Condición / disparo:** Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** código/escenas: `scripts/autoload/consequence_manager.gd:15`; código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** Si una opción siempre te conviene más, la eliges. En la mesa, fíjate qué le conviene a cada lado de verdad.
- **factTitle** (título del apunte en el mapa): Estrategia dominante

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_01` | NASH | Estrategia dominante: la que conviene pase lo que pase. Si a un lado le conviene negociar en todos los casos… va a negociar. | thought | — | — | ✔ |

### `NASH_FACTO_02`
- **Condición / disparo:** (familia) Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** sólo constructor de escenas: `dev/shots.gd:562`; código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** Pregúntate si al otro le conviene cumplir su amenaza. Si no, no te asustes… pero tampoco se lo eches en cara.
- **factTitle** (título del apunte en el mapa): Amenaza creíble

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_02` | NASH | Una amenaza solo vale si cumplirla conviene. Si parar cuesta más que negociar, la huelga es un farol. | thought | — | — | ✔ |

### `NASH_FACTO_03`
- **Condición / disparo:** (familia) Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** Que un acuerdo no se mueva no quiere decir que sea el mejor posible para todos.
- **factTitle** (título del apunte en el mapa): Equilibrio de Nash

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_03` | NASH | Equilibrio de Nash: nadie gana cambiando solo. Es estable… pero estable no siempre es lo mejor. | thought | — | — | ✔ |

### `NASH_FACTO_04`
- **Condición / disparo:** (familia) Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** Busca el trato en el que los dos salen ganando más que ahora.
- **factTitle** (título del apunte en el mapa): Mejora de Pareto

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_04` | NASH | Mejora de Pareto: alguien gana y nadie pierde. Si existe, el trabajo es encontrar cómo llegar a ella. | thought | — | — | ✔ |

### `NASH_FACTO_05`
- **Condición / disparo:** (familia) Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** Piensa qué hará el otro después de tu jugada y decide desde ahí.
- **factTitle** (título del apunte en el mapa): Inducción hacia atrás

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_05` | NASH | Inducción hacia atrás: se empieza por el final. Si sé cómo responderá el otro, sé qué ofrecer primero. | thought | — | — | ✔ |

### `NASH_FACTO_06`
- **Condición / disparo:** (familia) Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** No ofendas a quien negocia contigo: puede cumplir su amenaza solo por orgullo.
- **factTitle** (título del apunte en el mapa): No humillar al rival

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_06` | NASH | Humillar al rival tiene precio. El orgullo vuelve creíble una amenaza que no lo era. | thought | — | — | ✔ |

### `NASH_FACTO_07`
- **Condición / disparo:** (familia) Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** Un acuerdo con árbitro y con alguien que lo vigile les da confianza a los dos lados.
- **factTitle** (título del apunte en el mapa): MTPE concilia · SUNAFIL fiscaliza

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_07` | NASH | Una promesa vale si alguien la hace cumplir. El Ministerio de Trabajo concilia; SUNAFIL fiscaliza. | thought | — | — | ✔ |

### `NASH_FACTO_08`
- **Condición / disparo:** (familia) Q a pie, sin diálogo, en terminal o empresa: piensa el siguiente 'facto' (01→08 en orden); cámara lenta 0.7; el mapa (M) los lista como APUNTES DE NASH.
- **Llega desde:** código dinámico: `scripts/autoload/consequence_manager.gd:80` — bucle `NASH_FACTO_%02d` (apuntes de Nash; Q a pie sin diálogo)
- **Nodo:** sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** Si hay un buen trato sobre la mesa, no lo dejes pasar esperando algo mejor.
- **factTitle** (título del apunte en el mapa): Esperar también cuesta

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_FACTO_08` | NASH | Esperar también cuesta. Cuando se acaba el tiempo, el valor que nadie tomó se pierde para todos. | thought | — | — | ✔ |

### `NASH_NO_PELEA_01`
- **Condición / disparo:** F o clic izquierdo con un NPC a ≤ 2.4 m (`player.gd:_try_punch`); se elige entre 01..05.
- **Llega desde:** código dinámico: `scripts/player.gd:186` — bucle `NASH_NO_PELEA_%02d` (F o clic cerca de un NPC)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_NO_PELEA_01` | NASH | Pegarle a alguien esta noche costaría más de lo que rinde. | — | — | — | ✔ |

### `NASH_NO_PELEA_02`
- **Condición / disparo:** (familia) F o clic izquierdo con un NPC a ≤ 2.4 m (`player.gd:_try_punch`); se elige entre 01..05.
- **Llega desde:** código dinámico: `scripts/player.gd:186` — bucle `NASH_NO_PELEA_%02d` (F o clic cerca de un NPC)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_NO_PELEA_02` | NASH | Vine a negociar, no a pelear. | — | — | — | ✔ |

### `NASH_NO_PELEA_03`
- **Condición / disparo:** (familia) F o clic izquierdo con un NPC a ≤ 2.4 m (`player.gd:_try_punch`); se elige entre 01..05.
- **Llega desde:** código dinámico: `scripts/player.gd:186` — bucle `NASH_NO_PELEA_%02d` (F o clic cerca de un NPC)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_NO_PELEA_03` | NASH | Un golpe no mejora el pago de nadie. Ni el mío. | — | — | — | ✔ |

### `NASH_NO_PELEA_04`
- **Condición / disparo:** (familia) F o clic izquierdo con un NPC a ≤ 2.4 m (`player.gd:_try_punch`); se elige entre 01..05.
- **Llega desde:** código dinámico: `scripts/player.gd:186` — bucle `NASH_NO_PELEA_%02d` (F o clic cerca de un NPC)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_NO_PELEA_04` | NASH | Tranquilo, Nash. La violencia es una estrategia dominada. | — | — | — | ✔ |

### `NASH_NO_PELEA_05`
- **Condición / disparo:** (familia) F o clic izquierdo con un NPC a ≤ 2.4 m (`player.gd:_try_punch`); se elige entre 01..05.
- **Llega desde:** código dinámico: `scripts/player.gd:186` — bucle `NASH_NO_PELEA_%02d` (F o clic cerca de un NPC)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_NO_PELEA_05` | NASH | Guárdate los puños. Esta noche se gana con la cabeza. | — | — | — | ✔ |

---

## C. TAXI (Taxi.tscn: arranca manejable; Wilmer maneja, o Nash con un código secreto)

### `TAXI_AGARRESE`
- **Condición / disparo:** Al cargar Taxi.tscn (arranca ya manejable). `onFinish: start_drive` suelta el volante.
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:178`, `scripts/taxi_level.gd:3`
- *(export previo)* **Escena:** Taxi.tscn · salida del terminal
- *(export previo)* **Acotación:** Primer segundo del viaje: Wilmer ya al volante. Al terminar (onFinish start_drive) el jugador toma el control (no se puede retroceder más allá de la salida).
- *(export previo)* **Condición / banderas:** Automático al cargar la escena.
- **Nodo:** onFinish=start_drive

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_AGARRESE_01` | WILMER | ¡Agárrese nomás, joven, que acá las pistas tienen más huecos que promesas de alcalde! | — | — | — | ✔ |

### `TAXI_LOURDES`
- **Condición / disparo:** Apenas arranca el viaje / al ver el castillo (`castle_trigger_s`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:351`, `scripts/taxi_level.gd:385`, `scripts/taxi_level.gd:6`, `scripts/taxi_level.gd:96`
- *(export previo)* **Escena:** Taxi.tscn · tramo urbano
- *(export previo)* **Acotación:** Se ve de frente el Castillo de Lourdes (torre de la foto) sobre el cerro. Línea en off de Nash, sin plano. Interrumpible por un choque.
- *(export previo)* **Condición / banderas:** Disparo por tiempo de manejo (castle_trigger_s); prioridad menor que el QTE y TAXI_APURA.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_LOURDES_01` | NASH | Esta ciudad vive de lo que hay bajo sus pies… aunque eso se la esté comiendo de a pocos. | — | — | — | ✔ |

### `TAXI_CHICHA`
- **Condición / disparo:** ~1 s de manejo; evento `chicha_on` mete la cumbia (radio `radio`) tras el silencio de 1.1 s.
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:348`, `scripts/taxi_level.gd:382`, `scripts/taxi_level.gd:407`, `scripts/taxi_level.gd:6`, `scripts/taxi_level.gd:96`
- *(export previo)* **Escena:** Taxi.tscn · ~1 s de manejo
- *(export previo)* **Acotación:** Wilmer enciende la radio (silencio de 1.1 s, se oye sintonizar, entra la cumbia radio.ogg). Luego conversación. Evento chicha_on.
- *(export previo)* **Condición / banderas:** Automático por tiempo de manejo. Interrumpible por choque.
- **Nodo:** onStart=chicha_on

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_CHICHA_A` | WILMER | Música pa' cambiarle lo malo al tiempo, ¿no, joven? | — | 1.1 | — | ✔ |
| `TAXI_CHICHA_B` | WILMER | Chicha, pues. Calienta más que un emoliente de esquina. | — | — | — | ✔ |
| `TAXI_CHICHA_01` | WILMER | ¿Y qué lo trae a La Cruz a esta hora? ¿Negocios o problemas? | — | — | — | ✔ |
| `TAXI_CHICHA_02` | NASH | Las dos cosas. Si no hay acuerdo antes de las diez y media, la mina para… y mi plata se queda en el bolsillo. | — | — | — | ✔ |

### `TAXI_TRAFICO_1`
- **Condición / disparo:** Tráfico en el camino (se alternan 1 y 2 con `_traffic_index`), con enfriamiento.
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:382`, `scripts/taxi_level.gd:8`, `scripts/taxi_level.gd:96`; código dinámico: `scripts/taxi_level.gd:354/516` — `TAXI_TRAFICO_%d` / `TAXI_CHOQUE_%d` alternados
- *(export previo)* **Escena:** Taxi.tscn · tráfico en el camino
- *(export previo)* **Acotación:** Wilmer reacciona a buses/autos delante (medido en coordenadas de calle); alterna con _2.
- *(export previo)* **Condición / banderas:** Cuando hay tráfico en el camino; enfriamiento propio; alterna por contador.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_TRAFICO_1_01` | WILMER | ¡Muévete, pe, cojudo! ¡La pista no es tuya! | shout | — | — | ✔ |

### `TAXI_TRAFICO_2`
- **Condición / disparo:** —
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:382`, `scripts/taxi_level.gd:8`, `scripts/taxi_level.gd:96`; código dinámico: `scripts/taxi_level.gd:354/516` — `TAXI_TRAFICO_%d` / `TAXI_CHOQUE_%d` alternados
- *(export previo)* **Escena:** Taxi.tscn · tráfico en el camino
- *(export previo)* **Acotación:** Igual que TAXI_TRAFICO_1 (alterna).
- *(export previo)* **Condición / banderas:** Ídem.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_TRAFICO_2_01` | WILMER | ¡Ya pues, gil! ¡Maneja o bájate! | shout | — | — | ✔ |

### `TAXI_FRENO`
- **Condición / disparo:** Frenada fuerte.
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:353`, `scripts/taxi_level.gd:383`, `scripts/taxi_level.gd:9`, `scripts/taxi_level.gd:96`
- *(export previo)* **Escena:** Taxi.tscn · bajadas
- *(export previo)* **Acotación:** Reacción a una frenada fuerte del jugador.
- *(export previo)* **Condición / banderas:** Frenada dura; enfriamiento.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_FRENO_01` | WILMER | ¡Miércoles! ¡Despacio, joven, que esta bajada se ha comido más frenos que yo anticuchos! | shout | — | — | ✔ |

### `TAXI_CHOQUE_2`
- **Condición / disparo:** —
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:10`, `scripts/taxi_level.gd:383`, `scripts/taxi_level.gd:519`, `scripts/taxi_level.gd:521`, `scripts/taxi_level.gd:97`; código dinámico: `scripts/taxi_level.gd:354/516` — `TAXI_TRAFICO_%d` / `TAXI_CHOQUE_%d` alternados
- *(export previo)* **Escena:** Taxi.tscn · choque
- *(export previo)* **Acotación:** Igual que TAXI_CHOQUE_1 (alterna).
- *(export previo)* **Condición / banderas:** Ídem.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_CHOQUE_2_01` | WILMER | ¡Miércoles! ¡Eso se lo descuento del billete, ah! | shout | — | — | ✔ |

### `TAXI_APURA`
- **Condición / disparo:** Reloj en rojo (desde las 10:20 p.m.).
- **Llega desde:** código/escenas: `scripts/autoload/mission_clock.gd:5`, `scripts/taxi_level.gd:11`, `scripts/taxi_level.gd:344`, `scripts/taxi_level.gd:384`, `scripts/taxi_level.gd:96`
- *(export previo)* **Escena:** Taxi.tscn · reloj en rojo
- *(export previo)* **Acotación:** Wilmer apura.
- *(export previo)* **Condición / banderas:** RAMA TARDE (aviso): solo desde las 10:20 p.m. (MissionClock.is_warning()).

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_APURA_01` | WILMER | ¡Joven, ya casi son las diez y media! ¡Píseles, que allá arriba no esperan a nadie! | shout | — | — | ✔ |

### `TAXI_QTE_OK`
- **Condición / disparo:** QTE «¡MÁS RÁPIDO!» superado (3 pulsaciones de ESPACIO en 2 s).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:384`, `scripts/taxi_level.gd:617`
- *(export previo)* **Escena:** Taxi.tscn · al 62 % de la ruta
- *(export previo)* **Acotación:** QTE '¡MÁS RÁPIDO!' (ESPACIO 3 veces en 2 s). Éxito: empujón de velocidad.
- *(export previo)* **Condición / banderas:** QTE completado.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_QTE_OK_01` | WILMER | ¡Eso! ¡Así se maneja en Pasco! Ya se ven las luces de la minera. | — | — | — | ✔ |

### `TAXI_QTE_FAIL`
- **Condición / disparo:** QTE fallido.
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:384`, `scripts/taxi_level.gd:617`
- *(export previo)* **Escena:** Taxi.tscn · al 62 % de la ruta
- *(export previo)* **Acotación:** QTE fallado: sin empujón.
- *(export previo)* **Condición / banderas:** QTE no completado.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_QTE_FAIL_01` | WILMER | Tranquilo, joven… en esta pista se llega entero o no se llega. | — | — | — | ✔ |

### `TAXI_LLEGADA`
- **Condición / disparo:** Al detenerse el taxi frente a la garita (si Nash NO maneja por truco). Lleva a Paragsha.
- **Llega desde:** código/escenas: `scripts/autoload/game_flow.gd:38`, `scripts/taxi_level.gd:15`, `scripts/taxi_level.gd:573`
- *(export previo)* **Escena:** Taxi.tscn · explanada frente a la garita de Cráter S.A.A.
- *(export previo)* **Acotación:** El taxi frena solo y se estaciona. Solo planos desde afuera (ArrivalCam cambia de plano con cada línea: general → cerca y bajo hacia la garita → inclinada hacia la torre del Castillo). Nash deja un billete de cien. Cinemática saltable.
- *(export previo)* **Condición / banderas:** Al detenerse el taxi. No hay variante tarde. Lleva a Paragsha.tscn.
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TAXI_LLEGADA_01` | WILMER | Llegamos, joven. Veinte, como quedamos. | — | 0.6 | — | ✔ |
| `TAXI_LLEGADA_02` | WILMER | ¿Cien? Oiga… no tengo vuelto pa' esto. | — | 0.8 | — | ✔ |
| `TAXI_LLEGADA_03` | NASH | Quédeselo. Esto se resuelve en una hora… o no se resuelve. | — | — | — | ✔ |

---

## C2. TAXI – variante cuando Nash maneja (códigos secretos CAMIONAZO, TOYOTITA, CARRONEGRO, WILMERMOVIL, COMBIASESINA)

### `NASH_TRUCO_ON`
- **Condición / disparo:** Se escribe un código de vehículo estando en el terminal (CAMIONAZO, TOYOTITA, CARRONEGRO, WILMERMOVIL, COMBIASESINA).
- **Llega desde:** código/escenas: `scripts/autoload/cheats.gd:84`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_TRUCO_ON` | NASH | Qué raro… de pronto tengo unas ganas enormes de manejar. | thought | — | — | ✔ |

### `NASH_TRUCO_OFF`
- **Condición / disparo:** Se escribe WILMERVUELVE.
- **Llega desde:** código/escenas: `scripts/autoload/cheats.gd:84`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_TRUCO_OFF` | NASH | Mejor que maneje Wilmer. Él conoce estas pistas… y yo conozco mis límites. | thought | — | — | ✔ |

### `NASH_MANEJA_BUS`
- **Condición / disparo:** En el taxi, con el truco CAMIONAZO activo (inicio del viaje). Igual para TOYOTA/NEGRO/WILMER/COMBI según el código.
- **Llega desde:** código dinámico: `scripts/taxi_level.gd:411` — `NASH_MANEJA_` + vehículo del truco (Nash maneja solo)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_BUS` | NASH | Doce toneladas, cuarenta asientos vacíos y un solo pasajero apurado. En algún lugar, Pareto está llorando. | thought | — | — | ✔ |

### `NASH_MANEJA_TOYOTA`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código dinámico: `scripts/taxi_level.gd:411` — `NASH_MANEJA_` + vehículo del truco (Nash maneja solo)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_TOYOTA` | NASH | Una Hilux. En Pasco esto no es una camioneta, es un estatus social con tracción en las cuatro ruedas. | thought | — | — | ✔ |

### `NASH_MANEJA_NEGRO`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código dinámico: `scripts/taxi_level.gd:411` — `NASH_MANEJA_` + vehículo del truco (Nash maneja solo)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_NEGRO` | NASH | El auto que me trajo. El chofer no dijo una palabra en todo el viaje… yo tampoco voy a decirle que me lo llevé. | thought | — | — | ✔ |

### `NASH_MANEJA_WILMER`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código dinámico: `scripts/taxi_level.gd:411` — `NASH_MANEJA_` + vehículo del truco (Nash maneja solo)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_WILMER` | NASH | Don Wilmer, prometo devolvérselo entero. Bueno… prometo devolvérselo. | thought | — | — | ✔ |

### `NASH_MANEJA_COMBI`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código dinámico: `scripts/taxi_level.gd:411` — `NASH_MANEJA_` + vehículo del truco (Nash maneja solo)
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_COMBI` | NASH | Una combi. Ya entiendo el idioma local: frenar es opcional y la bocina, obligatoria. | thought | — | — | ✔ |

### `NASH_MANEJA_RADIO`
- **Condición / disparo:** Sustituye a TAXI_CHICHA si Nash maneja (`CHEAT_LINES`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:382`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_RADIO` | NASH | A ver qué suena. Esta noche, la música es lo único que no cobra nadie. | thought | — | — | ✔ |

### `NASH_MANEJA_TRAFICO_1`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:382`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_TRAFICO_1` | NASH | Cada auto que se mete le suma un minuto a todos y no paga por eso. Eso se llama externalidad. | thought | — | — | ✔ |

### `NASH_MANEJA_TRAFICO_2`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:382`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_TRAFICO_2` | NASH | Nadie cede, porque ceder es perder el turno. Es un equilibrio… de los que no sirven. | thought | — | — | ✔ |

### `NASH_MANEJA_FRENO`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:383`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_FRENO` | NASH | Frenar a tiempo también es una estrategia. Poco glamorosa, pero dominante. | thought | — | — | ✔ |

### `NASH_MANEJA_CHOQUE_1`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:383`, `scripts/taxi_level.gd:520`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_CHOQUE_1` | NASH | Eso no estaba en mi matriz de pagos. | thought | — | — | ✔ |

### `NASH_MANEJA_CHOQUE_2`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:383`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_CHOQUE_2` | NASH | Nota mental: los rieles no negocian. | thought | — | — | ✔ |

### `NASH_MANEJA_APURA`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:384`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_APURA` | NASH | Diez y veinte. Si llego tarde, Lourdes me lo cobra con intereses. | thought | — | — | ✔ |

### `NASH_MANEJA_QTE_OK`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:384`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_QTE_OK` | NASH | ¡Eso! La velocidad es el único recurso que hoy me sobra. | thought | — | — | ✔ |

### `NASH_MANEJA_QTE_FAIL`
- **Condición / disparo:** En el taxi con un truco de vehículo activo; sustituye a la línea de Wilmer equivalente (`CHEAT_LINES`, `taxi_level.gd:380`).
- **Llega desde:** código/escenas: `scripts/taxi_level.gd:384`
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_QTE_FAIL` | NASH | La prisa no siempre paga. Llegaré… entero, que ya es bastante. | thought | — | — | ✔ |

### `NASH_MANEJA_LLEGADA`
- **Condición / disparo:** Sustituye a TAXI_LLEGADA si Nash maneja. Lleva a Paragsha.
- **Llega desde:** código/escenas: `scripts/autoload/game_flow.gd:39`, `scripts/taxi_level.gd:573`
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `NASH_MANEJA_LLEGADA_01` | NASH | Llegué. El vehículo… digamos que mañana lo devuelvo. | thought | — | — | ✔ |
| `NASH_MANEJA_LLEGADA_02` | NASH | Ahora sí: la negociación. Esa no se maneja a lo loco. | thought | — | — | ✔ |

---

## D. EXTERIOR Y LOBBY DE CRÁTER (Paragsha.tscn, jugable)

### `PAR_MINEROS`
- **Condición / disparo:** Automático al entrar al laberinto de mineros de la entrada.
- **Llega desde:** código/escenas: `scenes/Paragsha.tscn:5643`
- *(export previo)* **Escena:** Paragsha.tscn · explanada, laberinto de mineros con carteles
- *(export previo)* **Acotación:** Tres filas de mineros con carteles y puños en alto, cada una con un hueco del lado opuesto; al terminar el diálogo el pasillo central se abre. Los mineros hablan solo con texto (sin retrato). Protesta fuerte de fondo.
- *(export previo)* **Condición / banderas:** Automático al entrar en TriggerMineros (franja 40×3 m en z = 33.5).

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PAR_MINEROS_01` | MINERO_VE | ¡Epa, pana! ¿Pa' dónde va con ese abrigo de patrón? ¡Aquí nadie pasa hasta que haya respuesta! | shout | — | — | ✔ |
| `PAR_MINEROS_02` | MINERO_PE | ¡Así es, causa! ¿Viene a subirnos el ocho o a defender el cuatro? ¡Diga, pues! | shout | — | — | ✔ |
| `PAR_MINEROS_03` | MINERO_PE | Ya, pase… pero allá arriba dígales: ocho por ciento, o mañana el tajo se queda mudo. | shout | — | — | ✔ |

### `PAR_REGRESA_1`
- **Condición / disparo:** Nash intenta salir de la explanada (cerco oeste/este o portón); alterna 1 y 2.
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:167`; código dinámico: `scripts/paragsha_level.gd:184` — `PAR_REGRESA_%d` 1/2 alternados (Nash intenta salir de la explanada)
- *(export previo)* **Escena:** Paragsha.tscn · explanada
- *(export previo)* **Acotación:** Si Nash intenta salir (cerco oeste, este o portón): fundido corto, vuelve a (x·0.4, z=36) mirando a las oficinas; pantalla negra con el texto.
- *(export previo)* **Condición / banderas:** Zona 'yard' de return_zone; alterna _1/_2 por contador.
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PAR_REGRESA_1_01` | NASH | La salida está atrás. La respuesta está arriba. | — | — | — | ✔ |

### `PAR_REGRESA_2`
- **Condición / disparo:** Nash intenta salir de la explanada (cerco oeste/este o portón); alterna 1 y 2.
- **Llega desde:** código dinámico: `scripts/paragsha_level.gd:184` — `PAR_REGRESA_%d` 1/2 alternados (Nash intenta salir de la explanada)
- *(export previo)* **Escena:** Paragsha.tscn · explanada
- *(export previo)* **Acotación:** Igual que PAR_REGRESA_1 (alterna).
- *(export previo)* **Condición / banderas:** Ídem.
- **Nodo:** sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PAR_REGRESA_2_01` | NASH | Lourdes no me va a esperar toda la noche. | — | — | — | ✔ |

### `PAR_LOURDES`
- **Condición / disparo:** Interactuar con Lourdes en el lobby **antes de las 10:30 p.m.** Al terminar suben solos.
- **Llega desde:** código/escenas: `scenes/Paragsha.tscn:7531`, `scripts/autoload/game_flow.gd:40`, `scripts/interactable.gd:9`, `scripts/paragsha_level.gd:392`
- *(export previo)* **Escena:** Paragsha.tscn · lobby corporativo (mármol, recepción con vigilante, logo, maqueta del tajo)
- *(export previo)* **Acotación:** Lourdes recibe a Nash en el lobby. Al terminar Lourdes camina al pie de la escalera y Nash sube con ella (pasos, no ascensor); el objetivo del HUD cambia a 'Sube a la reunión'.
- *(export previo)* **Condición / banderas:** Automático al entrar en TriggerLourdes. Variante tarde: PAR_LOURDES_TARDE.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PAR_LOURDES_01` | LOURDES | Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Arriba hay dos personas que no se soportan, y yo tengo hasta las diez y media para que firmen algo. | — | 0.7 | — | ✔ |
| `PAR_LOURDES_02` | NASH | Entonces tenemos tiempo de sobra. | — | 0.5 | — | ✔ |
| `PAR_LOURDES_03` | LOURDES | Eso dicen todos. A las diez y veinte, todos rezan. | — | — | thoughtful_head_shake | ✔ |

### `PAR_LOURDES_TARDE`
- **Condición / disparo:** Variante `_TARDE` si `MissionClock.is_late()`. Efectos: +15 termómetro, flag `LlegoTarde`.
- **Llega desde:** código/escenas: `scripts/autoload/game_flow.gd:41`, `scripts/autoload/mission_clock.gd:5`, `scripts/interactable.gd:9`, `scripts/paragsha_level.gd:320`, `scripts/paragsha_level.gd:392`
- *(export previo)* **Escena:** Paragsha.tscn · lobby (variante de PAR_LOURDES)
- *(export previo)* **Acotación:** Igual que PAR_LOURDES. Aplica effects al empezar: termómetro +15 y flag LlegoTarde (el termómetro está oculto en el HUD y nada lee el flag).
- *(export previo)* **Condición / banderas:** RAMA TARDE: solo si MissionClock.is_late() (pasadas las 10:30 p.m.) al entrar en TriggerLourdes.
- **effects / flags:** {"thermometer": 15, "flags": ["LlegoTarde"], "memory": "Llegó tarde: la tensión sube."}

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PAR_LOURDES_TARDE_01` | LOURDES | Señor Nash. Son más de las diez y media. El ingeniero ya llamó tres veces a Lima, y la señorita Quispe ya habló de bajar a la plaza. | — | 0.6 | — | ✔ |
| `PAR_LOURDES_TARDE_02` | NASH | Llegué. Eso es lo que importa. | — | 0.5 | — | ✔ |
| `PAR_LOURDES_TARDE_03` | LOURDES | No, señor. Lo que importa es lo que haga en los próximos diez minutos. Suba. | — | — | — | ✔ |

---

## E. SALA DE DIRECTORIO (Paragsha.tscn, NEGOTIATION)

### `SALA_01`
- **Condición / disparo:** Entrada a la sala (NEGOTIATION) si Nash NO llegó tarde.
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:14`, `scripts/paragsha_level.gd:317`, `scripts/paragsha_level.gd:366`
- *(export previo)* **Escena:** Paragsha.tscn · sala (estado NEGOTIATION)
- *(export previo)* **Acotación:** Mesa larga a lo largo de Z. Valdivia de pie en la cabecera norte, junto al ventanal, al teléfono (anim 'phone'); Lourdes sentada al centro del lado este; Nash de pie al centro del lado oeste. Lucía todavía no está. Plano y contraplano (pairs). Reloj de misión detenido.
- *(export previo)* **Condición / banderas:** Inicia al terminar la subida (fundido). No hay variante tarde: la sala es idéntica.
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `SALA_01_01` | VALDIVIA | …sí, señor. No, señor. Cuatro por ciento, ni un sol más. Sí, señor… entendido, señor. | — | 0.6 | phone | ✔ |
| `SALA_01_02` | VALDIVIA | Usted debe ser el inversionista. Disculpe… Lima no me suelta. Llega en la peor noche del año. | — | 0.9 | — | ✔ |
| `SALA_01_03` | NASH | Llego en la única que importa. | — | — | — | ✔ |

### `SALA_01_TARDE`
- **Condición / disparo:** Variante de SALA_01 si el flag `LlegoTarde` está activo (`paragsha_level.gd:_sala_node`); mismas cámaras, pausas y anims.
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:15`
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `SALA_01_TARDE_01` | VALDIVIA | …no, señor, todavía no llega. Sí, señor… si en diez minutos no hay nada, retiro la oferta. | — | 0.6 | phone | ✔ |
| `SALA_01_TARDE_02` | VALDIVIA | ¡Por fin! Usted debe ser el inversionista. Pensé que Lima me iba a colgar antes de verle la cara. | — | 0.9 | — | ✔ |
| `SALA_01_TARDE_03` | NASH | Lima puede esperar. Los de abajo, no. | — | — | — | ✔ |

### `SALA_LUCIA`
- **Condición / disparo:** Tras SALA_01; la puerta se abre de golpe.
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:14`, `scripts/paragsha_level.gd:146`, `scripts/paragsha_level.gd:15`, `scripts/paragsha_level.gd:16`, `scripts/paragsha_level.gd:397`
- *(export previo)* **Escena:** Paragsha.tscn · sala
- *(export previo)* **Acotación:** La puerta del sur se abre de golpe, Lucía entra mojada, pone el casco sobre la mesa y se para en el extremo sur. Valdivia y Lucía discuten (anim 'argue'). Plano sobre el hombro del oyente.
- *(export previo)* **Condición / banderas:** Encadenado desde SALA_01 tras _lucia_enters().
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `SALA_LUCIA_01` | LUCIA | Buenas noches, ingeniero… No vine a tomar café. | — | 0.9 | — | ✔ |
| `SALA_LUCIA_02` | VALDIVIA | Señorita Quispe, por favor… no estamos en la feria para regatear. | — | 0.6 | argue | ✔ |
| `SALA_LUCIA_03` | LUCIA | No, pues, ingeniero. En la feria por lo menos te dan la yapa. | — | 1 | argue | ✔ |
| `SALA_LUCIA_03B` | LUCIA | Mi papá le dio treinta años a ese tajo. Treinta. Y se fue tosiendo. Así que no me hable de regatear. | — | 0.8 | — | ✔ |
| `SALA_LUCIA_04` | LOURDES | A ver, calma. Aquí se viene a conciliar, no a pelear. Señor Nash… usted tiene la palabra. Y le queda poco reloj. | — | — | — | ✔ |

### `SALA_LUCIA_TARDE`
- **Condición / disparo:** Variante de SALA_LUCIA si `LlegoTarde`; misma puesta en escena; lleva a SALA_VISION.
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:17`
- **Nodo:** cinemático (ESPACIO 1 s salta)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `SALA_LUCIA_TARDE_01` | LUCIA | Vaya… el señor de la plata. ¿Le agarró el tráfico o le agarró el miedo? | — | 0.9 | — | ✔ |
| `SALA_LUCIA_TARDE_02` | VALDIVIA | Señorita Quispe, por favor, ya no tenemos tiempo… | — | 0.6 | argue | ✔ |
| `SALA_LUCIA_TARDE_03` | LUCIA | ¿Tiempo? Mi papá le dio treinta años a ese tajo. Ustedes no pueden darme ni treinta minutos. | — | 0.8 | argue | ✔ |
| `SALA_LUCIA_TARDE_04` | LOURDES | Basta. Señor Nash, llegó tarde. Así que hable ahora… y hable bien. | — | — | — | ✔ |

### `SALA_VISION`
- **Condición / disparo:** Tras SALA_LUCIA. Activa la Visión de Equilibrio sola.
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:16`, `scripts/paragsha_level.gd:17`, `scripts/paragsha_level.gd:18`, `scripts/paragsha_level.gd:369`
- *(export previo)* **Escena:** Paragsha.tscn · sala
- *(export previo)* **Acotación:** Visión de Equilibrio (efecto celeste). Nash escribe la matriz con plumón en el ventanal (números con halo, reflejo tenue); poda hacia atrás; Valdivia se aparta del ventanal. Plano abierto/del vidrio; el jugador camina libre con Nash. Subtítulo 'En simple' con la traducción. Nash hace anim 'point'.
- *(export previo)* **Condición / banderas:** Encadenado desde SALA_LUCIA. Encadena a SALA_VISION_B.
- **Nodo:** Visión de Equilibrio activa · cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** En simple: si la empresa ofrece 4 %, a los trabajadores les conviene más firmar que hacer huelga. Lucía lo sabe: su amenaza es un farol.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `SALA_VISION_01` | NASH | Lo dice con todo. Casi le creo. Pero una huelga con cuatro por ciento le cuesta más a su gente que firmar… y ella lo sabe mejor que nadie. | — | — | point | ✔ |

### `SALA_VISION_B`
- **Condición / disparo:** Tras la animación de la matriz. `next` → SALA_D1.
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:18`
- *(export previo)* **Escena:** Paragsha.tscn · sala (continúa)
- *(export previo)* **Acotación:** La matriz sigue en el vidrio; Lucía mira cómo escribe. Sin plano de cámara (focus false).
- *(export previo)* **Condición / banderas:** Encadenado desde SALA_VISION. Encadena a SALA_D1.
- **Lleva a:** `SALA_D1` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `SALA_VISION_B_01` | LUCIA | ¿Y usted qué tanto escribe en esa ventana? ¿Brujería de gringo? | — | 0.8 | — | ✔ |
| `SALA_VISION_B_02` | NASH | No es brujería. Es lo que van a hacer los dos… antes de que lo hagan. | — | — | — | ✔ |

### `SALA_D1`
- **Condición / disparo:** Primera decisión: panel LO QUE ESTÁ EN JUEGO + opciones con tiempo (6 s, por defecto = opción B).
- **Llega desde:** nodos: `SALA_VISION_B` (next); código/escenas: `scripts/paragsha_level.gd:373`
- *(export previo)* **Escena:** Paragsha.tscn · sala · plano del vidrio
- *(export previo)* **Acotación:** La cámara se queda 3.5 s en el vidrio (lingerSeconds); aparece el panel LO QUE ESTÁ EN JUEGO; luego las opciones con barra de tiempo. Nash sigue pudiendo caminar; Visión celeste activa; latidos mientras decide; los mineros se agitan abajo. Q oculta/muestra el panel.
- *(export previo)* **Condición / banderas:** Encadenado desde SALA_VISION_B. Sin condiciones por banderas.
- **Lleva a:** `END_APAGADA` (opción «Lucía, su huelga es puro farol.»); `END_PAZFRIA` (opción «Ingeniero, ofrezca el cuatro. Ella no va a parar.»); `SALA_PROPUESTA` (opción «Hay un trato donde los dos ganan más.»)
- **Nodo:** lingerSeconds=3.5 · timeLimit=6.0 · timeoutChoice=1
- **stakes** (LO QUE ESTÁ EN JUEGO): {"seconds": 3.0, "minSeconds": 8.0, "value": "END_PAZFRIA", "marker": "END_APAGADA", "subtitle": "Barra: si firman con 4 %. Marca roja: si estalla la huelga."}
- **Opciones:**
  1. «Lucía, su huelga es puro farol.» → `END_APAGADA` · effects: `{"thermometer": 8, "flags": ["LuciaOfendida"], "memory": "Lucía recordará esto."}`
  2. «Ingeniero, ofrezca el cuatro. Ella no va a parar.» → `END_PAZFRIA` · effects: `{"thermometer": -4}` ← *por defecto si se acaba el tiempo*
  3. «Hay un trato donde los dos ganan más.» → `SALA_PROPUESTA` · effects: `{"thermometer": -10}`

### `SALA_PROPUESTA`
- **Condición / disparo:** Solo si se elige la opción C en SALA_D1.
- **Llega desde:** nodos: `SALA_D1` (opción «Hay un trato donde los dos ganan más.»); código/escenas: `scripts/paragsha_level.gd:376`
- *(export previo)* **Escena:** Paragsha.tscn · sala
- *(export previo)* **Acotación:** La matriz se reconfigura (Antes 120/70 → Ahora 122/73). Sin plano de cámara. Subtítulo con la traducción.
- *(export previo)* **Condición / banderas:** Solo si en SALA_D1 se elige la opción C.
- **Lleva a:** `SALA_D2` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`)
- **translation («En simple»):** En simple: con 8 % y más producción, la empresa gana un poco más que con 4 %, y los trabajadores también. Nadie pierde.

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `SALA_PROPUESTA_01` | NASH | Ocho por ciento, ingeniero. Pero no de regalo: ellos producen más, usted paga más… y nadie para en dos años. Con acta del Ministerio. | — | 0.9 | point | ✔ |
| `SALA_PROPUESTA_02` | VALDIVIA | …Espere. Con lo que producen de más… salgo ganando. Lima no me lo va a creer. | — | 0.7 | — | ✔ |
| `SALA_PROPUESTA_03` | LUCIA | Y mis compañeros ganan más que parando. Pero si ustedes no cumplen… | — | 0.7 | — | ✔ |
| `SALA_PROPUESTA_04` | LOURDES | Si no cumplen, SUNAFIL les cae encima, señorita. Y esta vez yo misma traigo la lista. | — | — | — | ✔ |

### `SALA_D2`
- **Condición / disparo:** Segunda decisión (5 s, por defecto = Esperar). El nodo del JSON tiene `choices`: ver la tabla.
- **Llega desde:** nodos: `SALA_PROPUESTA` (next); código/escenas: `scripts/paragsha_level.gd:373`
- *(export previo)* **Escena:** Paragsha.tscn · sala · plano del vidrio
- *(export previo)* **Acotación:** Igual que SALA_D1: pausa en el vidrio (3 s), panel LO QUE ESTÁ EN JUEGO, opciones con barra de tiempo.
- *(export previo)* **Condición / banderas:** Encadenado desde SALA_PROPUESTA.
- **Lleva a:** `END_VERDADERO` (opción «Firmar ahora»); `END_ORGULLO` (opción «Esperar a ver quién cede»)
- **Nodo:** lingerSeconds=3.0 · timeLimit=5.0 · timeoutChoice=1
- **stakes** (LO QUE ESTÁ EN JUEGO): {"seconds": 2.5, "minSeconds": 8.0, "value": "END_VERDADERO", "marker": "END_ORGULLO", "subtitle": "Barra: si firman ahora. Marca roja: si esperan y estalla la huelga."}
- **Opciones:**
  1. «Firmar ahora» → `END_VERDADERO` · effects: `{}`
  2. «Esperar a ver quién cede» → `END_ORGULLO` · effects: `{}` ← *por defecto si se acaba el tiempo*

---

## F. FINALES

### `END_VERDADERO`
- **Condición / disparo:** Elegir «Firmar» en SALA_D2. Apretón de manos y sello del acta.
- **Llega desde:** nodos: `SALA_D2` (opción «Firmar ahora»); código/escenas: `scripts/autoload/cheats.gd:119`, `scripts/autoload/consequence_manager.gd:10`, `scripts/autoload/consequence_manager.gd:38`, `scripts/autoload/music_manager.gd:53`, `scripts/autoload/sfx_manager.gd:531`, `scripts/autoload/sfx_manager.gd:536` (+8)
- *(export previo)* **Escena:** Paragsha.tscn · sala (estado ENDING)
- *(export previo)* **Acotación:** Firma del acta: Lourdes sella; sin apretón de manos (se omite en el código); los mineros estallan abajo; la música de suspenso se apaga. Sin líneas: 0.8 s. Termómetro fijado en 12. Nash camina al ascensor de la sala.
- *(export previo)* **Condición / banderas:** Solo si en SALA_D2 se elige 'Firmar'. Encadena a END_VERDADERO_ADIOS.
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=0.8

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `END_VERDADERO_SELLO_01` | LOURDES | Veinte años en esto… y es la primera vez que veo a los dos salir ganando. | — | — | — | ✔ |

### `END_VERDADERO_ADIOS`
- **Condición / disparo:** Tras la firma, esquina de la puerta de la sala (Nash y Lucía).
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:388`, `scripts/paragsha_level.gd:613`, `scripts/paragsha_level.gd:642`, `scripts/paragsha_level.gd:7`
- *(export previo)* **Escena:** Paragsha.tscn · sala → ascensor
- *(export previo)* **Acotación:** Nash camina hacia el ascensor; Lucía lo alcanza y se miran (sin cámara de diálogo). Al terminar el jugador recupera el control, baja la escalera él mismo (entra la canción ending_verdadero.mp3), cruza el lobby, y al llegar a la puerta de vidrio sale solo a la plaza.
- *(export previo)* **Condición / banderas:** Encadenado desde END_VERDADERO.
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`)

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `END_VERDADERO_01` | LUCIA | Señor Nash… espere. ¿Desde cuándo sabía que yo no iba a parar? | — | 0.8 | — | ✔ |
| `END_VERDADERO_02` | NASH | Desde que habló de su papá. Nadie que quiere a su gente la manda a pasar hambre. | — | 0.9 | — | ✔ |
| `END_VERDADERO_03` | LUCIA | …Tienes mi número, Nash. Úsalo para algo que no sea negociar. | — | — | — | ✔ |
| `END_VERDADERO_04` | NASH | Lo pensaré… cuando deje de llover. | — | — | — | ✔ |

### `END_VERDADERO_PORTADA`
- **Condición / disparo:** Tras salir a la plaza (paseo libre `FREE_WALK_SECONDS` y luces del tajo).
- **Llega desde:** código/escenas: `scripts/paragsha_level.gd:390`, `scripts/paragsha_level.gd:747`
- *(export previo)* **Escena:** Paragsha.tscn · plaza norte bajo la lluvia
- *(export previo)* **Acotación:** Tras ~12 s de control libre entre los mineros que festejan, se encienden las luces del tajo en cascada y sale la portada ampliada (FRONT_END_VERDADERO.png; el arte aún dice 'PARAGSHA').
- *(export previo)* **Condición / banderas:** Encadenado tras END_VERDADERO_ADIOS y la salida libre.
- **Lleva a:** `END_VERDADERO_FIN` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=4.5
- **zoom:** {"texture": "res://assets/newspapers/FRONT_END_VERDADERO.png", "caption": "ACUERDO EN LA CRUZ: AUMENTO DE 8 % Y DOS AÑOS DE PAZ", "at": "start"}

### `END_VERDADERO_FIN`
- **Condición / disparo:** Tras la portada. `next` → CREDITS (sin epílogo ni ¿VALIÓ LA PENA?).
- **Llega desde:** nodos: `END_VERDADERO_PORTADA` (next); código/escenas: `scripts/autoload/game_flow.gd:43`, `scripts/ui/subtitles.gd:30`
- *(export previo)* **Escena:** Paragsha.tscn · plaza (cartel final)
- *(export previo)* **Acotación:** Cartel de texto (o assets/ui/end_card.png si existe). Sin amanecer ni '¿VALIÓ LA PENA?' en este final. Después, créditos.
- *(export previo)* **Condición / banderas:** Encadenado desde END_VERDADERO_PORTADA. Encadena a CREDITS.
- **Lleva a:** `CREDITS` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=4
- **screenText:** ['EQUILIBRIO ALCANZADO', 'Esta vez, nadie tuvo que perder para que otro ganara.']

### `CHEAT_LLAMADA_LUCIA`
- **Condición / disparo:** Solo con el código CAFECONLUCIA activado y tras el final verdadero (flag `LlamadaLucia`, una sola vez).
- **Llega desde:** código/escenas: `scripts/autoload/cheats.gd:19`, `scripts/autoload/cheats.gd:22`
- **Nodo:** llamada: `LUCIA` timbre 1.6 s · sin cámara de diálogo (`focus: false`)
- **effects / flags:** {"flags": ["LlamadaLucia"]}

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `CHEAT_LLAMADA_LUCIA_01` | LUCIA | ¿Ya te vas, Nash? Pensé que los economistas se quedaban a ver los resultados. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_02` | NASH | Los resultados ya los vi. Ocho por ciento de aumento y dos años de paz. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_03` | LUCIA | No hablaba de la mina. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_04` | NASH | Ese tono no viene en ningún modelo. | thought | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_05` | NASH | ¿Y de qué hablabas, entonces? | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_06` | LUCIA | De un café. Bien caliente, que aquí hace tres bajo cero. En La Cruz, a medianoche… y sin conciliadora. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_07` | NASH | ¿Sin testigos? Eso no lo fiscaliza SUNAFIL. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_08` | LUCIA | Justamente. Esta vez negociamos solos, tú y yo. Sin actas. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_09` | NASH | Entonces llevo mi mejor oferta. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_10` | LUCIA | Más te vale. Y no llegues tarde: esta vez las condiciones las pongo yo. | — | — | — | ✔ |
| `CHEAT_LLAMADA_LUCIA_11` | NASH | La primera negociación de la noche en la que no tengo ningún apuro por llegar al equilibrio. | thought | — | — | ✔ |

### `END_PAZFRIA`
- **Condición / disparo:** SALA_D1 opción B (o por timeout).
- **Llega desde:** nodos: `SALA_D1` (opción «Ingeniero, ofrezca el cuatro. Ella no va a parar.»); código/escenas: `scripts/autoload/game_flow.gd:44`, `scripts/autoload/sfx_manager.gd:531`, `scripts/autoload/sfx_manager.gd:541`, `scripts/autoload/sfx_manager.gd:551`, `scripts/dawn.gd:131`, `scripts/dawn.gd:45` (+2)
- *(export previo)* **Escena:** Paragsha.tscn · sala (ENDING)
- *(export previo)* **Acotación:** Se firma con 4 %; los mineros se dispersan en silencio. Cartel de texto 6 s. Luego epílogo PASCO_PAZFRIA.
- *(export previo)* **Condición / banderas:** Si en SALA_D1 se elige B (o se acaba el tiempo: timeoutChoice = opción 2).
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=6
- **screenText:** ['PAZ FRÍA', 'Hubo firma… pero quedó sobre la mesa algo que pudo ser de todos.']

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `END_PAZFRIA_01` | LUCIA | Firmamos, ingeniero. Pero no se olvide de esta noche… porque mi gente no se va a olvidar. | — | — | — | ✔ |

### `END_APAGADA`
- **Condición / disparo:** SALA_D1 opción A (llamar farol a Lucía; flag `LuciaOfendida`).
- **Llega desde:** nodos: `SALA_D1` (opción «Lucía, su huelga es puro farol.»); código/escenas: `scripts/autoload/consequence_manager.gd:23`, `scripts/autoload/game_flow.gd:251`, `scripts/autoload/game_flow.gd:255`, `scripts/autoload/game_flow.gd:325`, `scripts/autoload/game_flow.gd:45`, `scripts/autoload/sfx_manager.gd:536` (+6)
- *(export previo)* **Escena:** Paragsha.tscn · sala (ENDING)
- *(export previo)* **Acotación:** Lucía se va; huelga. Cartel de texto 6 s. Luego epílogo PASCO_APAGADA. También es el final al que lleva la medianoche (ver TIEMPO_AGOTADO).
- *(export previo)* **Condición / banderas:** Si en SALA_D1 se elige A, o por medianoche (GameFlow.on_midnight).
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=6
- **screenText:** ['CIUDAD APAGADA', 'Humillarla convirtió un farol en una huelga de verdad.']

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `END_APAGADA_01` | LUCIA | Usted vino a contar plata, no gente. Compañeros… ¡a la plaza! | — | — | — | ✔ |

### `END_ORGULLO`
- **Condición / disparo:** SALA_D2 «Esperar» (o por timeout).
- **Llega desde:** nodos: `SALA_D2` (opción «Esperar a ver quién cede»); código/escenas: `scripts/autoload/game_flow.gd:46`, `scripts/autoload/sfx_manager.gd:531`, `scripts/autoload/sfx_manager.gd:533`, `scripts/autoload/sfx_manager.gd:541`, `scripts/dawn.gd:59`
- *(export previo)* **Escena:** Paragsha.tscn · sala (ENDING)
- *(export previo)* **Acotación:** Se acaba el tiempo: plaza llena, tajo detenido. Cartel de texto 6 s. Luego epílogo PASCO_ORGULLO.
- *(export previo)* **Condición / banderas:** Si en SALA_D2 se elige 'Esperar' (o se acaba el tiempo: timeoutChoice = opción 2).
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=6
- **screenText:** ['ORGULLO', 'Esperar a que el otro ceda también tiene un precio.']

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `END_ORGULLO_01` | LOURDES | Son las diez y media, señores. Ya no hay acta… y abajo ya no hay paciencia. | — | — | — | ✔ |

### `TIEMPO_AGOTADO`
- **Condición / disparo:** Se cumple medianoche (12:00 a.m. del reloj) con control: `GameFlow.on_midnight` → final END_APAGADA «Nadie firmó».
- **Llega desde:** código/escenas: `scripts/autoload/game_flow.gd:261`, `scripts/autoload/game_flow.gd:47`
- *(export previo)* **Escena:** Cualquier escena con control (terminal, taxi, lobby) · medianoche
- *(export previo)* **Acotación:** Fundido a negro; locutor en off; cartel. Fija el final END_APAGADA, luego epílogo y créditos.
- *(export previo)* **Condición / banderas:** A las 12:00 a.m. del reloj de misión (160 min de juego = 30 min reales con control). Nunca ocurre dentro de la sala (reloj detenido).
- **Nodo:** cinemático (ESPACIO 1 s salta) · sin cámara de diálogo (`focus: false`) · duration=4
- **screenText:** ['MEDIANOCHE. YA NO HAY TIEMPO.']

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `TIEMPO_AGOTADO_01` | LOCUTOR | Medianoche en Pasco. Nadie llegó a la mesa… y mañana, nadie bajará al tajo. | — | — | — | ✔ |

---

## G. EPÍLOGO 'PASCO, 6:00 A.M.' y ¿VALIÓ LA PENA? (Dawn.tscn)

### `PASCO_VERDADERO`
- **Condición / disparo:** Epílogo del final VERDADERO (en la práctica el verdadero salta al CREDITS; el nodo se conserva).
- **Llega desde:** código dinámico: `scripts/autoload/game_flow.gd:326` — `PASCO_` + final alcanzado
- *(export previo)* **Escena:** Dawn.tscn · plaza al amanecer dorado
- *(export previo)* **Acotación:** Luces del tajo en cascada de abajo hacia arriba; la multitud salta; camiones trabajando; la cámara sube en grúa; al final portada. En el flujo actual el final verdadero va directo a créditos y NO llega a este nodo.
- *(export previo)* **Condición / banderas:** Solo si el flujo pasa por EPILOGUE con END_VERDADERO (hoy no ocurre).
- **Lleva a:** `VALIO_LA_PENA` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · duration=5
- **zoom:** {"texture": "res://assets/newspapers/FRONT_END_VERDADERO.png", "caption": "ACUERDO EN LA CRUZ: AUMENTO DE 8 % Y DOS AÑOS DE PAZ", "at": "end"}

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PASCO_VERDADERO_01` | LOCUTOR | Seis de la mañana en Pasco. ¡No hubo paro! | shout | — | — | ✔ |
| `PASCO_VERDADERO_02` | LOCUTOR | Ocho por ciento de aumento y dos años de paz. Hoy el tajo suena… y por primera vez en mucho tiempo, suena a fiesta. | shout | — | — | ✔ |

### `PASCO_PAZFRIA`
- **Condición / disparo:** Tras END_PAZFRIA (`game_flow.gd:326`: `PASCO_` + final).
- **Llega desde:** sólo constructor de escenas: `dev/shots.gd:1101`; código dinámico: `scripts/autoload/game_flow.gd:326` — `PASCO_` + final alcanzado
- *(export previo)* **Escena:** Dawn.tscn · amanecer gris azulado
- *(export previo)* **Acotación:** Luces fijas y tenues; la multitud se dispersa en silencio; el tajo vuelve despacio; portada.
- *(export previo)* **Condición / banderas:** Tras END_PAZFRIA.
- **Lleva a:** `VALIO_LA_PENA` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · duration=5
- **zoom:** {"texture": "res://assets/newspapers/FRONT_END_PAZFRIA.png", "caption": "FIRMAN AUMENTO DE 4 %: CALMA TENSA EN LA MINA", "at": "end"}

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PASCO_PAZFRIA_01` | LOCUTOR | Seis de la mañana en Pasco. Hubo firma… pero nadie aplaudió. | shout | — | — | ✔ |
| `PASCO_PAZFRIA_02` | LOCUTOR | Cuatro por ciento de aumento, y una calma que pesa como neblina. Los mineros bajaron al tajo mirando el piso. | shout | — | — | ✔ |

### `PASCO_APAGADA`
- **Condición / disparo:** Tras END_APAGADA / TIEMPO_AGOTADO.
- **Llega desde:** código/escenas: `scripts/autoload/game_flow.gd:325`; código dinámico: `scripts/autoload/game_flow.gd:326` — `PASCO_` + final alcanzado
- *(export previo)* **Escena:** Dawn.tscn · cielo oscuro
- *(export previo)* **Acotación:** Luces del tajo se apagan una por una; plaza casi vacía; camiones parados; portada.
- *(export previo)* **Condición / banderas:** Tras END_APAGADA (incluye la medianoche).
- **Lleva a:** `VALIO_LA_PENA` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · duration=5
- **zoom:** {"texture": "res://assets/newspapers/FRONT_END_APAGADA.png", "caption": "HUELGA PARALIZA EL TAJO: PASCO A OSCURAS", "at": "end"}

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PASCO_APAGADA_01` | LOCUTOR | Seis de la mañana en Pasco. Nadie firmó. | shout | — | — | ✔ |
| `PASCO_APAGADA_02` | LOCUTOR | El tajo amaneció mudo, los camiones parados, y en la plaza solo se escucha la lluvia… y la rabia. | shout | — | — | ✔ |

### `PASCO_ORGULLO`
- **Condición / disparo:** Tras END_ORGULLO.
- **Llega desde:** código dinámico: `scripts/autoload/game_flow.gd:326` — `PASCO_` + final alcanzado
- *(export previo)* **Escena:** Dawn.tscn · cielo encapotado cobre
- *(export previo)* **Acotación:** Plaza llena y apretada bajo la banderola '8 % O PARAMOS'; tajo detenido; portada.
- *(export previo)* **Condición / banderas:** Tras END_ORGULLO.
- **Lleva a:** `VALIO_LA_PENA` (next)
- **Nodo:** cinemático (ESPACIO 1 s salta) · duration=5
- **zoom:** {"texture": "res://assets/newspapers/FRONT_END_ORGULLO.png", "caption": "SE ACABÓ EL TIEMPO: PARO TOTAL EN PASCO", "at": "end"}

| LineId | speaker | texto | flags | pause | anim | voz |
|---|---|---|---|---|---|---|
| `PASCO_ORGULLO_01` | LOCUTOR | Seis de la mañana en Pasco. Se acabó el tiempo. | shout | — | — | ✔ |
| `PASCO_ORGULLO_02` | LOCUTOR | El aumento del ocho por ciento estuvo sobre la mesa toda la noche. Nadie quiso ser el primero en estirar la mano. | shout | — | — | ✔ |

### `VALIO_LA_PENA`
- **Condición / disparo:** `next` de cada PASCO_*. Muestra tu final frente a los otros tres.
- **Llega desde:** nodos: `PASCO_VERDADERO` (next), `PASCO_PAZFRIA` (next), `PASCO_APAGADA` (next), `PASCO_ORGULLO` (next); código/escenas: `scripts/autoload/game_flow.gd:48`
- *(export previo)* **Escena:** Dawn.tscn · pantalla UI
- *(export previo)* **Acotación:** Pantalla ¿VALIÓ LA PENA?: tu final y las otras tres alternativas (Empresa / Trabajadores / Pasco), diferencias y veredicto del final (ver tabla de endings). 14 s.
- *(export previo)* **Condición / banderas:** Tras cualquier PASCO_*. Línea base de comparación: END_PAZFRIA.
- **Lleva a:** `CREDITS` (next)
- **Nodo:** duration=14
- **worthIt:** pantalla ¿VALIÓ LA PENA? (tu final vs. los otros tres; veredicto de `endings`)

---

## H. CRÉDITOS

### `CREDITS`
- **Condición / disparo:** `next` de VALIO_LA_PENA y de END_VERDADERO_FIN. ESPACIO/clic los salta; el video se corta a los 20.8 s.
- **Llega desde:** nodos: `END_VERDADERO_FIN` (next), `VALIO_LA_PENA` (next); código/escenas: `scripts/autoload/game_flow.gd:2`, `scripts/autoload/game_flow.gd:20`, `scripts/autoload/game_flow.gd:331`, `scripts/autoload/game_flow.gd:43`, `scripts/autoload/game_flow.gd:48`, `scripts/autoload/game_flow.gd:8` (+6)
- *(export previo)* **Escena:** Dawn.tscn / menú · créditos
- *(export previo)* **Acotación:** El nodo entrega el control a la UI de créditos (secciones con reparto, escenarios, scroll). En el menú, la opción CRÉDITOS reproduce creditos.ogv.
- *(export previo)* **Condición / banderas:** Tras VALIO_LA_PENA o END_VERDADERO_FIN; también desde el menú.
- **Nodo:** cinemático (ESPACIO 1 s salta)
- **credits:** castSeconds=4.5 · endTitle «EQUILIBRIO ALCANZADO» · 7 secciones

---

## Finales (`endings`): pagos, titulares y veredictos

| Final | Título | Oferta | Empresa | Trabajadores | Pasco (calc.) | Titular | Veredicto | Otros campos |
|---|---|---|---|---|---|---|---|---|
| END_VERDADERO | Equilibrio a 4,338 m | 8 % + cláusula de productividad y 2 años de paz | 122 | 73 | 195 | ACUERDO EN LA CRUZ: AUMENTO DE 8 % Y DOS AÑOS DE PAZ | Sí. Nadie se llevó todo, pero todos se llevaron más. En Pasco, eso es casi un milagro. | — |
| END_PAZFRIA | Paz fría | 4 % y negocian | 120 | 70 | 190 | FIRMAN AUMENTO DE 4 %: CALMA TENSA EN LA MINA | A medias. Hubo paz, pero quedó plata sobre la mesa que pudo ser de todos. | — |
| END_APAGADA | Ciudad apagada | 4 % y huelga | 60 | 55 | 115 | HUELGA PARALIZA EL TAJO: PASCO A OSCURAS | No. Una frase de más convirtió un farol en huelga, y la pagó toda la ciudad. | — |
| END_ORGULLO | Orgullo | 8 % y huelga | 70 | 80 | 150 | SE ACABÓ EL TIEMPO: PARO TOTAL EN PASCO | No. El acuerdo estaba ahí; esperar a que el otro cediera lo destruyó. | — |

## Carteles de la protesta (`protestSigns`)

- `PARAMOS`: 8 % O PARAMOS
- `SIN_MINEROS`: SIN MINEROS NO HAY MINA
- `PULMONES`: NUESTROS PULMONES NO SON GRATIS
- `RESPETO`: RESPETO AL MINERO
- `JUSTICIA`: ¡JUSTICIA SALARIAL!

## Créditos (texto)

- **(título)**: Un juego de Kevin Adolfo Lorenzo Condor, Lateralus Project
- **Guion y diseño**: Kevin Adolfo Lorenzo Condor
- **Modelo económico**: Equilibrio de Nash, Inducción hacia atrás, Mejora de Pareto
- **Reparto**: NASH, WILMER, LUCIA, VALDIVIA, LOURDES
- **Escenarios**: Terminal Terrestre de Cerro de Pasco, Castillo de Lourdes, Compañía Minera Cráter S.A.A., La Cruz
- **Fuente de datos**: MTPE y SUNAFIL
- **—**: Grupo 4 · Universidad Nacional Daniel Alcides Carrión

---

## a) LÍNEAS NUEVAS

Referencias: **(0)** las líneas nuevas del guion v2 son las 10 marcadas NUEVA en `Tools/out/guion_v2.md` (TAXI_CHICHA_03 se eliminó por no caber en la ruta). **(1)** el export previo `Tools/out/guion_actual.md` (22-oct-2026 01:23, guardado como `Tools/out/guion_actual.prev.md`): 83 LineIds en tablas, 54 nodos; **(2)** el JSON del último commit anterior a ese export que tocaba el guion (`3bf6451`, 6-oct-2026): 69 líneas.

### a.1 No estaban en el export previo del 22-oct (60)

| LineId | nodo | speaker | texto |
|---|---|---|---|
| `NASH_FACTO_01` | NASH_FACTO_01 | NASH | Estrategia dominante: la que conviene pase lo que pase. Si a un lado le conviene negociar en todos los casos… va a negociar. |
| `NASH_FACTO_02` | NASH_FACTO_02 | NASH | Una amenaza solo vale si cumplirla conviene. Si parar cuesta más que negociar, la huelga es un farol. |
| `NASH_FACTO_03` | NASH_FACTO_03 | NASH | Equilibrio de Nash: nadie gana cambiando solo. Es estable… pero estable no siempre es lo mejor. |
| `NASH_FACTO_04` | NASH_FACTO_04 | NASH | Mejora de Pareto: alguien gana y nadie pierde. Si existe, el trabajo es encontrar cómo llegar a ella. |
| `NASH_FACTO_05` | NASH_FACTO_05 | NASH | Inducción hacia atrás: se empieza por el final. Si sé cómo responderá el otro, sé qué ofrecer primero. |
| `NASH_FACTO_06` | NASH_FACTO_06 | NASH | Humillar al rival tiene precio. El orgullo vuelve creíble una amenaza que no lo era. |
| `NASH_FACTO_07` | NASH_FACTO_07 | NASH | Una promesa vale si alguien la hace cumplir. El Ministerio de Trabajo concilia; SUNAFIL fiscaliza. |
| `NASH_FACTO_08` | NASH_FACTO_08 | NASH | Esperar también cuesta. Cuando se acaba el tiempo, el valor que nadie tomó se pierde para todos. |
| `TERM_CRUZA_01` | TERM_CRUZA_01 | CHOFER | ¡Cruza, compadre! ¿Qué esperas, que te toque la bocina? |
| `TERM_CRUZA_02` | TERM_CRUZA_02 | COBRADOR_BUS | ¡Joven, o sube o se quita! ¡Cruza, compadre! |
| `TERM_CRUZA_03` | TERM_CRUZA_03 | CHOFER | ¡Oe, causa, muévete, que no tengo toda la noche! |
| `TERM_CRUZA_04` | TERM_CRUZA_04 | COBRADOR_BUS | ¡Ahí nomás, ahí nomás! ¡Cruza, que me atraso! |
| `TERM_CRUZA_05` | TERM_CRUZA_05 | CHOFER | ¡Ya pues, maestro! La pista no es pa' pararse a mirar. |
| `TERM_CRUZA_06` | TERM_CRUZA_06 | COBRADOR_BUS | ¡Gabardina! ¡Si no viaja, cruce pues, papá! |
| `TERM_CRUZA_07` | TERM_CRUZA_07 | CHOFER | ¡Ay, el turista! ¡Cruza, compadre, que llueve! |
| `TERM_CRUZA_08` | TERM_CRUZA_08 | CHOFER | ¡Avanza, hermanito, que el semáforo de aquí soy yo! |
| `NASH_NO_PELEA_01` | NASH_NO_PELEA_01 | NASH | Pegarle a alguien esta noche costaría más de lo que rinde. |
| `NASH_NO_PELEA_02` | NASH_NO_PELEA_02 | NASH | Vine a negociar, no a pelear. |
| `NASH_NO_PELEA_03` | NASH_NO_PELEA_03 | NASH | Un golpe no mejora el pago de nadie. Ni el mío. |
| `NASH_NO_PELEA_04` | NASH_NO_PELEA_04 | NASH | Tranquilo, Nash. La violencia es una estrategia dominada. |
| `NASH_NO_PELEA_05` | NASH_NO_PELEA_05 | NASH | Guárdate los puños. Esta noche se gana con la cabeza. |
| `NASH_MANEJA_BUS` | NASH_MANEJA_BUS | NASH | Doce toneladas, cuarenta asientos vacíos y un solo pasajero apurado. En algún lugar, Pareto está llorando. |
| `NASH_MANEJA_TOYOTA` | NASH_MANEJA_TOYOTA | NASH | Una Hilux. En Pasco esto no es una camioneta, es un estatus social con tracción en las cuatro ruedas. |
| `NASH_MANEJA_NEGRO` | NASH_MANEJA_NEGRO | NASH | El auto que me trajo. El chofer no dijo una palabra en todo el viaje… yo tampoco voy a decirle que me lo llevé. |
| `NASH_MANEJA_WILMER` | NASH_MANEJA_WILMER | NASH | Don Wilmer, prometo devolvérselo entero. Bueno… prometo devolvérselo. |
| `NASH_MANEJA_COMBI` | NASH_MANEJA_COMBI | NASH | Una combi. Ya entiendo el idioma local: frenar es opcional y la bocina, obligatoria. |
| `NASH_MANEJA_RADIO` | NASH_MANEJA_RADIO | NASH | A ver qué suena. Esta noche, la música es lo único que no cobra nadie. |
| `NASH_MANEJA_TRAFICO_1` | NASH_MANEJA_TRAFICO_1 | NASH | Cada auto que se mete le suma un minuto a todos y no paga por eso. Eso se llama externalidad. |
| `NASH_MANEJA_TRAFICO_2` | NASH_MANEJA_TRAFICO_2 | NASH | Nadie cede, porque ceder es perder el turno. Es un equilibrio… de los que no sirven. |
| `NASH_MANEJA_FRENO` | NASH_MANEJA_FRENO | NASH | Frenar a tiempo también es una estrategia. Poco glamorosa, pero dominante. |
| `NASH_MANEJA_CHOQUE_1` | NASH_MANEJA_CHOQUE_1 | NASH | Eso no estaba en mi matriz de pagos. |
| `NASH_MANEJA_CHOQUE_2` | NASH_MANEJA_CHOQUE_2 | NASH | Nota mental: los rieles no negocian. |
| `NASH_MANEJA_APURA` | NASH_MANEJA_APURA | NASH | Diez y veinte. Si llego tarde, Lourdes me lo cobra con intereses. |
| `NASH_MANEJA_QTE_OK` | NASH_MANEJA_QTE_OK | NASH | ¡Eso! La velocidad es el único recurso que hoy me sobra. |
| `NASH_MANEJA_QTE_FAIL` | NASH_MANEJA_QTE_FAIL | NASH | La prisa no siempre paga. Llegaré… entero, que ya es bastante. |
| `NASH_MANEJA_LLEGADA_01` | NASH_MANEJA_LLEGADA | NASH | Llegué. El vehículo… digamos que mañana lo devuelvo. |
| `NASH_MANEJA_LLEGADA_02` | NASH_MANEJA_LLEGADA | NASH | Ahora sí: la negociación. Esa no se maneja a lo loco. |
| `NASH_TRUCO_ON` | NASH_TRUCO_ON | NASH | Qué raro… de pronto tengo unas ganas enormes de manejar. |
| `NASH_TRUCO_OFF` | NASH_TRUCO_OFF | NASH | Mejor que maneje Wilmer. Él conoce estas pistas… y yo conozco mis límites. |
| `CHEAT_LLAMADA_LUCIA_01` | CHEAT_LLAMADA_LUCIA | LUCIA | ¿Ya te vas, Nash? Pensé que los economistas se quedaban a ver los resultados. |
| `CHEAT_LLAMADA_LUCIA_02` | CHEAT_LLAMADA_LUCIA | NASH | Los resultados ya los vi. Ocho por ciento de aumento y dos años de paz. |
| `CHEAT_LLAMADA_LUCIA_03` | CHEAT_LLAMADA_LUCIA | LUCIA | No hablaba de la mina. |
| `CHEAT_LLAMADA_LUCIA_04` | CHEAT_LLAMADA_LUCIA | NASH | Ese tono no viene en ningún modelo. |
| `CHEAT_LLAMADA_LUCIA_05` | CHEAT_LLAMADA_LUCIA | NASH | ¿Y de qué hablabas, entonces? |
| `CHEAT_LLAMADA_LUCIA_06` | CHEAT_LLAMADA_LUCIA | LUCIA | De un café. Bien caliente, que aquí hace tres bajo cero. En La Cruz, a medianoche… y sin conciliadora. |
| `CHEAT_LLAMADA_LUCIA_07` | CHEAT_LLAMADA_LUCIA | NASH | ¿Sin testigos? Eso no lo fiscaliza SUNAFIL. |
| `CHEAT_LLAMADA_LUCIA_08` | CHEAT_LLAMADA_LUCIA | LUCIA | Justamente. Esta vez negociamos solos, tú y yo. Sin actas. |
| `CHEAT_LLAMADA_LUCIA_09` | CHEAT_LLAMADA_LUCIA | NASH | Entonces llevo mi mejor oferta. |
| `CHEAT_LLAMADA_LUCIA_10` | CHEAT_LLAMADA_LUCIA | LUCIA | Más te vale. Y no llegues tarde: esta vez las condiciones las pongo yo. |
| `CHEAT_LLAMADA_LUCIA_11` | CHEAT_LLAMADA_LUCIA | NASH | La primera negociación de la noche en la que no tengo ningún apuro por llegar al equilibrio. |
| `SALA_01_TARDE_01` | SALA_01_TARDE | VALDIVIA | …no, señor, todavía no llega. Sí, señor… si en diez minutos no hay nada, retiro la oferta. |
| `SALA_01_TARDE_02` | SALA_01_TARDE | VALDIVIA | ¡Por fin! Usted debe ser el inversionista. Pensé que Lima me iba a colgar antes de verle la cara. |
| `SALA_01_TARDE_03` | SALA_01_TARDE | NASH | Lima puede esperar. Los de abajo, no. |
| `SALA_LUCIA_03B` | SALA_LUCIA | LUCIA | Mi papá le dio treinta años a ese tajo. Treinta. Y se fue tosiendo. Así que no me hable de regatear. |
| `SALA_LUCIA_TARDE_01` | SALA_LUCIA_TARDE | LUCIA | Vaya… el señor de la plata. ¿Le agarró el tráfico o le agarró el miedo? |
| `SALA_LUCIA_TARDE_02` | SALA_LUCIA_TARDE | VALDIVIA | Señorita Quispe, por favor, ya no tenemos tiempo… |
| `SALA_LUCIA_TARDE_03` | SALA_LUCIA_TARDE | LUCIA | ¿Tiempo? Mi papá le dio treinta años a ese tajo. Ustedes no pueden darme ni treinta minutos. |
| `SALA_LUCIA_TARDE_04` | SALA_LUCIA_TARDE | LOURDES | Basta. Señor Nash, llegó tarde. Así que hable ahora… y hable bien. |
| `END_VERDADERO_SELLO_01` | END_VERDADERO | LOURDES | Veinte años en esto… y es la primera vez que veo a los dos salir ganando. |
| `END_VERDADERO_04` | END_VERDADERO_ADIOS | NASH | Lo pensaré… cuando deje de llover. |

Líneas con **texto distinto** al export previo: 72 — `INTRO_01_01`, `AMBIENTE_ANTICUCHERA_01`, `TERM_JALADORES_04`, `TERM_TAXI_02`, `TERM_TAXI_03`, `TERM_TAXI_DATO_01`, `TERM_TAXI_DATO_02`, `TERM_TAXI_04`, `TERM_TAXI_05`, `TERM_TAXI_TARDE_01`, `TERM_TAXI_TARDE_02`, `TERM_TAXI_TARDE_03`, `TERM_REGRESA_1_01`, `TERM_REGRESA_2_01`, `TERM_JALADORES_NE_01`, `TERM_PASAJE_1_01`, `TERM_PASAJE_2_01`, `PAR_REGRESA_1_01`, `PAR_REGRESA_2_01`, `TAXI_AGARRESE_01`, `TAXI_CHICHA_A`, `TAXI_CHICHA_B`, `TAXI_CHICHA_01`, `TAXI_CHICHA_02`, `TAXI_TRAFICO_1_01`, `TAXI_TRAFICO_2_01`, `TAXI_FRENO_01`, `TAXI_CHOQUE_2_01`, `TAXI_APURA_01`, `TAXI_LOURDES_01`, `TAXI_QTE_OK_01`, `TAXI_QTE_FAIL_01`, `TAXI_LLEGADA_02`, `TAXI_LLEGADA_03`, `PAR_MINEROS_01`, `PAR_MINEROS_02`, `PAR_MINEROS_03`, `PAR_LOURDES_01`, `PAR_LOURDES_03`, `PAR_LOURDES_TARDE_01`, `PAR_LOURDES_TARDE_02`, `PAR_LOURDES_TARDE_03`, `SALA_01_01`, `SALA_01_02`, `SALA_LUCIA_02`, `SALA_LUCIA_03`, `SALA_LUCIA_04`, `SALA_VISION_01`, `SALA_VISION_B_01`, `SALA_VISION_B_02`, `SALA_PROPUESTA_01`, `SALA_PROPUESTA_02`, `SALA_PROPUESTA_03`, `SALA_PROPUESTA_04`, `END_VERDADERO_01`, `END_VERDADERO_02`, `END_VERDADERO_03`, `END_PAZFRIA_01`, `END_APAGADA_01`, `END_ORGULLO_01`, `TIEMPO_AGOTADO_01`, `INTRO_LLAMADA_LUCIA_01`, `INTRO_LLAMADA_LUCIA_02`, `INTRO_LLAMADA_LUCIA_03`, `PASCO_VERDADERO_01`, `PASCO_VERDADERO_02`, `PASCO_PAZFRIA_01`, `PASCO_PAZFRIA_02`, `PASCO_APAGADA_01`, `PASCO_APAGADA_02`, `PASCO_ORGULLO_01`, `PASCO_ORGULLO_02`.

Líneas del export previo que **ya no existen** (1): `TAXI_CHOQUE_1_01`.

### a.2 No estaban en el JSON de `3bf6451` (6-oct) — 77 nuevas

Las 60 de a.1 (Iteración 37, commit `122f46b`, 24-oct) están incluidas. Las otras 17 son anteriores al export del 22-oct (reescritura del 23-oct, commit `64d76ff`) y ya estaban en el export previo:

| nodo | LineIds |
|---|---|
| AMBIENTE_ANTICUCHERA | `AMBIENTE_ANTICUCHERA_01` |
| TERM_TAXI_DATO | `TERM_TAXI_DATO_01`, `TERM_TAXI_DATO_02` |
| TERM_TAXI_TARDE | `TERM_TAXI_TARDE_01`, `TERM_TAXI_TARDE_02`, `TERM_TAXI_TARDE_03` |
| TERM_REGRESA_1 | `TERM_REGRESA_1_01` |
| TERM_REGRESA_2 | `TERM_REGRESA_2_01` |
| TERM_JALADORES_NE | `TERM_JALADORES_NE_01` |
| TERM_PASAJE_1 | `TERM_PASAJE_1_01` |
| TERM_PASAJE_2 | `TERM_PASAJE_2_01` |
| PAR_REGRESA_1 | `PAR_REGRESA_1_01` |
| PAR_REGRESA_2 | `PAR_REGRESA_2_01` |
| TAXI_CHICHA | `TAXI_CHICHA_A`, `TAXI_CHICHA_B` |
| PAR_MINEROS | `PAR_MINEROS_03` |
| TIEMPO_AGOTADO | `TIEMPO_AGOTADO_01` |

### a.3 Texto cambiado desde `3bf6451` (56)

| LineId | antes | ahora |
|---|---|---|
| `INTRO_01_01` | ¡Último minuto, Pasco! Los mineros de Cráter piden ocho por ciento, la empresa ofrece cuatro. Si no hay acuerdo hasta las seis de la mañana… paran todo. | ¡Último minuto, Pasco! Esta noche, en La Cruz, Cráter y el sindicato tienen hasta las diez y media para ponerse de acuerdo. Los mineros piden ocho por ciento de aumento salarial; la empresa ofrece cuatro. Si no hay firma… empieza la huelga, y ni un camión baja al tajo. |
| `TERM_JALADORES_04` | Si todos persiguen al mismo pasajero, ninguno lo sube. Si cada uno va por el suyo… todos ganan. Esta ciudad ya está jugando. Solo no lo sabe. | Si uno se calla y los otros gritan, pierde al pasajero. Si todos se callan, se reparten la noche. Pero callarse solo es de tontos… así que los tres gritan, y el pasajero se les escapa. El dilema del prisionero: lo mejor para cada uno termina siendo lo peor para todos. |
| `TERM_TAXI_02` | Uy… gabardina, maletín, cara de no ser de acá. Este tiene plata. La Cruz es acá nomás, cinco minutos… pero sus veinte soles le saco facilito. | Uy… cara de ser de fuera. Este tiene plata… y La Cruz es acá nomás. |
| `TERM_TAXI_03` | Veinte soles, joven. Es lejitos, ah. Y con esta lluvia… | Veinte soles, joven. Es lejitos, ah… y con esta lluvia. |
| `TERM_TAXI_04` | Lléveme como si el mundo se acabara a las seis. | Lléveme como si el mundo se acabara a las diez y media. |
| `TERM_TAXI_05` | ¿Así es la cosa? Ya pe… suba nomás, joven. | ¿Así es la cosa? Ya pe… suba, joven, suba. |
| `TAXI_AGARRESE_01` | Agárrese nomás, joven. | ¡Agárrese nomás, joven, que acá las pistas tienen más huecos que promesas de alcalde! |
| `TAXI_CHICHA_01` | ¿Qué lo trae a La Cruz a esta hora, joven? | ¿Y qué lo trae a La Cruz a esta hora? ¿Negocios o problemas? |
| `TAXI_CHICHA_02` | Una negociación. Si fracasa, los mineros paran a las seis. | Las dos cosas. Si no hay acuerdo antes de las diez y media, la mina para… y mi plata se queda en el bolsillo. |
| `TAXI_TRAFICO_1_01` | Están ensanchando esta pista para los camiones nuevos de la minera. Por eso está hecha un colador. | ¡Muévete, pe, cojudo! ¡La pista no es tuya! |
| `TAXI_TRAFICO_2_01` | Cada bus de estos lleva mineros al turno. Si hay huelga mañana, esta pista queda vacía. | ¡Ya pues, gil! ¡Maneja o bájate! |
| `TAXI_FRENO_01` | ¡Uy, esta bajada engaña! Aguante, joven. | ¡Miércoles! ¡Despacio, joven, que esta bajada se ha comido más frenos que yo anticuchos! |
| `TAXI_CHOQUE_2_01` | Perdone, joven. Estas pistas en obra están hechas un colador. | ¡Miércoles! ¡Eso se lo descuento del billete, ah! |
| `TAXI_APURA_01` | ¡Joven, ya casi son las diez y media! ¡Hay que apurar! | ¡Joven, ya casi son las diez y media! ¡Píseles, que allá arriba no esperan a nadie! |
| `TAXI_LOURDES_01` | Esta ciudad vive de lo que hay bajo sus pies. La pregunta es quién se queda con lo que sale. | Esta ciudad vive de lo que hay bajo sus pies… aunque eso se la esté comiendo de a pocos. |
| `TAXI_QTE_OK_01` | ¡Eso, joven! Ya se ven las luces de la minera. | ¡Eso! ¡Así se maneja en Pasco! Ya se ven las luces de la minera. |
| `TAXI_QTE_FAIL_01` | Tranquilo, joven, que por esta pista se llega entero, no rápido. | Tranquilo, joven… en esta pista se llega entero o no se llega. |
| `TAXI_LLEGADA_02` | Oiga… no tengo vuelto pa' esto. | ¿Cien? Oiga… no tengo vuelto pa' esto. |
| `TAXI_LLEGADA_03` | No lo necesito. Espéreme. | Quédeselo. Esto se resuelve en una hora… o no se resuelve. |
| `PAR_MINEROS_01` | ¡Pana, de aquí nadie se mueve hasta que firmen, ¿oíste?! | ¡Epa, pana! ¿Pa' dónde va con ese abrigo de patrón? ¡Aquí nadie pasa hasta que haya respuesta! |
| `PAR_MINEROS_02` | ¡Así es, causa! ¡Hasta las seis! | ¡Así es, causa! ¿Viene a subirnos el ocho o a defender el cuatro? ¡Diga, pues! |
| `PAR_LOURDES_01` | Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Arriba lo esperan dos personas que no se soportan. Y yo tengo hasta las diez y media para sentarlas a negociar. | Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Arriba hay dos personas que no se soportan, y yo tengo hasta las diez y media para que firmen algo. |
| `PAR_LOURDES_03` | Eso dicen todos. | Eso dicen todos. A las diez y veinte, todos rezan. |
| `PAR_LOURDES_TARDE_01` | Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Son más de las diez y media: llega tarde, y arriba la paciencia se acabó. | Señor Nash. Son más de las diez y media. El ingeniero ya llamó tres veces a Lima, y la señorita Quispe ya habló de bajar a la plaza. |
| `PAR_LOURDES_TARDE_02` | El camino no ayudó. Subamos. | Llegué. Eso es lo que importa. |
| `PAR_LOURDES_TARDE_03` | Suba rápido. La sala está más caliente que hace una hora. | No, señor. Lo que importa es lo que haga en los próximos diez minutos. Suba. |
| `SALA_01_01` | …sí, señor. Cuatro por ciento, ni un sol más. Entendido. | …sí, señor. No, señor. Cuatro por ciento, ni un sol más. Sí, señor… entendido, señor. |
| `SALA_01_02` | Usted debe ser el inversionista. Llega en la peor noche del año. | Usted debe ser el inversionista. Disculpe… Lima no me suelta. Llega en la peor noche del año. |
| `SALA_LUCIA_01` | Buenas noches, ingeniero. No vine a tomar café. | Buenas noches, ingeniero… No vine a tomar café. |
| `SALA_LUCIA_02` | Señorita Quispe, no estamos en la feria para regatear. | Señorita Quispe, por favor… no estamos en la feria para regatear. |
| `SALA_LUCIA_03` | No, pues. En la feria por lo menos te dan la yapa. Mi viejo se dejó los pulmones treinta años en ese tajo pa' que ustedes vengan a ofrecernos cuatro por ciento como si fuera limosna. | No, pues, ingeniero. En la feria por lo menos te dan la yapa. |
| `SALA_LUCIA_04` | A ver, calma. Aquí se viene a conciliar, no a pelear. Señor Nash, usted tiene la palabra. | A ver, calma. Aquí se viene a conciliar, no a pelear. Señor Nash… usted tiene la palabra. Y le queda poco reloj. |
| `SALA_VISION_01` | Ella amenaza con huelga. Y lo hace bien: casi le creo. Pero si le ofrecen cuatro, la huelga le cuesta quince. No va a parar. Su amenaza no es creíble. | Lo dice con todo. Casi le creo. Pero una huelga con cuatro por ciento le cuesta más a su gente que firmar… y ella lo sabe mejor que nadie. |
| `SALA_VISION_B_01` | ¿Y eso qué es? ¿Brujería? | ¿Y usted qué tanto escribe en esa ventana? ¿Brujería de gringo? |
| `SALA_VISION_B_02` | No. Es lo que van a hacer los dos… antes de que lo hagan. | No es brujería. Es lo que van a hacer los dos… antes de que lo hagan. |
| `SALA_PROPUESTA_01` | Ocho por ciento. Pero no como regalo. A cambio, el sindicato firma una cláusula de productividad y dos años de paz laboral. Ante el MTPE. Y SUNAFIL fiscaliza que se cumpla. | Ocho por ciento, ingeniero. Pero no de regalo: ellos producen más, usted paga más… y nadie para en dos años. Con acta del Ministerio. |
| `SALA_PROPUESTA_02` | …Gano más que con el cuatro. | …Espere. Con lo que producen de más… salgo ganando. Lima no me lo va a creer. |
| `SALA_PROPUESTA_03` | Y nosotros más que parando. Pero si ustedes no cumplen… | Y mis compañeros ganan más que parando. Pero si ustedes no cumplen… |
| `SALA_PROPUESTA_04` | Si no cumplen, SUNAFIL les cae, señorita. Para eso estamos. | Si no cumplen, SUNAFIL les cae encima, señorita. Y esta vez yo misma traigo la lista. |
| `END_VERDADERO_01` | Oiga, señor Nash. ¿Usted siempre sabe cómo termina el juego? | Señor Nash… espere. ¿Desde cuándo sabía que yo no iba a parar? |
| `END_VERDADERO_02` | No. Solo sé dónde nadie quiere moverse… y cómo hacer que valga la pena moverse. | Desde que habló de su papá. Nadie que quiere a su gente la manda a pasar hambre. |
| `END_VERDADERO_03` | Si vuelve a Pasco, búsqueme. Pero no pa' negociar. | …Tienes mi número, Nash. Úsalo para algo que no sea negociar. |
| `END_PAZFRIA_01` | Firmamos. Pero no se olvide de esta noche, ingeniero. | Firmamos, ingeniero. Pero no se olvide de esta noche… porque mi gente no se va a olvidar. |
| `END_APAGADA_01` | Usted vino a contar plata, no gente. | Usted vino a contar plata, no gente. Compañeros… ¡a la plaza! |
| `END_ORGULLO_01` | Se nos acabó el tiempo, señores. | Son las diez y media, señores. Ya no hay acta… y abajo ya no hay paciencia. |
| `INTRO_LLAMADA_LUCIA_01` | ¿Señor Nash? Lucía Quispe, del sindicato. A las seis, si no hay ocho por ciento, paramos. | ¿Señor Nash? Habla Lucía Quispe, secretaria general del sindicato. Me contaron que usted apuesta por invertir en Cráter. |
| `INTRO_LLAMADA_LUCIA_02` | Entendido. Voy en camino. | Solo si hay acuerdo. Si no, no pongo ni un sol. |
| `INTRO_LLAMADA_LUCIA_03` | No es amenaza, es fecha. Aquí lo espero. | Entonces ya sabe lo que necesitamos: ocho por ciento de aumento para mis compañeros. Lo espero en La Cruz antes de las diez y media. |
| `PASCO_VERDADERO_01` | Seis de la mañana en Cerro de Pasco. No hubo paro. | Seis de la mañana en Pasco. ¡No hubo paro! |
| `PASCO_VERDADERO_02` | Anoche, Cráter y el sindicato firmaron: ocho por ciento, cláusula de productividad y dos años de paz laboral. | Ocho por ciento de aumento y dos años de paz. Hoy el tajo suena… y por primera vez en mucho tiempo, suena a fiesta. |
| `PASCO_PAZFRIA_01` | Seis de la mañana en Cerro de Pasco. Hubo firma, pero poco ruido. | Seis de la mañana en Pasco. Hubo firma… pero nadie aplaudió. |
| `PASCO_PAZFRIA_02` | Cuatro por ciento, y una calma que pesa. Los mineros volvieron a casa sin celebrar. | Cuatro por ciento de aumento, y una calma que pesa como neblina. Los mineros bajaron al tajo mirando el piso. |
| `PASCO_APAGADA_01` | Seis de la mañana en Cerro de Pasco. Nadie firmó. | Seis de la mañana en Pasco. Nadie firmó. |
| `PASCO_APAGADA_02` | Los mineros pararon, el tajo se quedó a oscuras y la ciudad despertó sin su ritmo de siempre. | El tajo amaneció mudo, los camiones parados, y en la plaza solo se escucha la lluvia… y la rabia. |
| `PASCO_ORGULLO_01` | Seis de la mañana en Cerro de Pasco. Se acabó el tiempo. | Seis de la mañana en Pasco. Se acabó el tiempo. |
| `PASCO_ORGULLO_02` | La plaza está llena y el tajo, detenido. La huelga empezó con el ocho por ciento sobre la mesa. | El aumento del ocho por ciento estuvo sobre la mesa toda la noche. Nadie quiso ser el primero en estirar la mano. |

### a.4 Quitadas desde `3bf6451` (4)

`TAXI_CHOQUE_1_01`, `TAXI_CHOQUE_1_02`, `TAXI_CHOQUE_2_02`, `TAXI_LLEGADA_04`

---

## b) HUÉRFANAS

### b.1 LineIds / nodos del JSON que nada alcanza

Ningún nodo huérfano: todos los nodos tienen un nodo anterior (`next`/opción), una referencia en código/escena o una familia dinámica verificada.

Matices (nodos alcanzables solo por mecanismos indirectos):

- `AMBIENTE_ANTICUCHERA` (y `TERM_JALADORES_01..03` como pregón): se usan como **voz ambiental** vía `call_lines` en `Terminal.tscn`, no como diálogo con subtítulo.
- `PASCO_VERDADERO`: `game_flow.gd:326` lo arma como `PASCO_` + final, pero el final verdadero va a `END_VERDADERO_FIN → CREDITS` (sin epílogo), así que **en una partida normal no se reproduce**; se conserva por la ruta de prueba (`--ending=`, `dev/shots.gd`).
- `INTRO_00` no tiene líneas (solo tarjetas); `END_VERDADERO`, `END_VERDADERO_PORTADA`, `END_VERDADERO_FIN`, `SALA_D1`, `SALA_D2`, `VALIO_LA_PENA` y `CREDITS` son nodos sin líneas (solo pantalla/decisión/cinemática).

### b.2 Referencias en escenas/código a IDs que **no existen** en el JSON

| ID referenciado | dónde | comentario |
|---|---|---|
| `TAXI_CHOQUE_1` | `scripts/taxi_level.gd:97`, `scripts/taxi_level.gd:383`, `scripts/taxi_level.gd:521` | se arma en código (¿es un estado/clave y no una línea?) |

Prefijos de formato detectados (no son IDs): `END_`, `NASH_FACTO_`, `NASH_MANEJA_`, `PASCO_`, `TERM_PASAJE_`, `TERM_REGRESA_`.

Comprobación de familias dinámicas: 

- `NASH_FACTO_%02d`: completa
- `TERM_CRUZA_%02d`: completa
- `NASH_NO_PELEA_%02d`: completa
- `TERM_REGRESA_%d`: completa
- `TERM_PASAJE_%d`: completa
- `PAR_REGRESA_%d`: completa
- `TAXI_TRAFICO_%d`: completa
- `TAXI_CHOQUE_%d`: FALTAN TAXI_CHOQUE_1
- Variantes `_TARDE` existentes (Interactable para terminal y lobby; `paragsha_level.gd` para la sala): `TERM_TAXI_TARDE`, `PAR_LOURDES_TARDE`, `SALA_01_TARDE`, `SALA_LUCIA_TARDE` (el juego solo busca `<nodo>_TARDE` en `Interactable`).

### b.3 Cosas que el guion escribe y el juego nunca lee

- La bandera `LuciaOfendida` se escribe (SALA_D1-A) pero nada la lee. `LlegoTarde` ya la lee la sala (ramas `_TARDE`) y `LlamadaLucia` la lee `cheats.gd`.
- `effects.thermometer` se aplica pero el termómetro está oculto en el HUD (`HUD.SHOW_THERMOMETER`).

---

## c) ESTADO DE VOCES

Fuente: `Tools/out/VO/<LineId>.wav` + `manifest.json` (huella `sha1(texto)[:12]`, la misma que usa `DialogueManager.text_hash` y `generate_voices.py`). Se comparó con el texto **actual** del JSON.

**✔ vigentes: 142 · ✖ desactualizadas: 0 · ∅ sin .wav: 0 · ? sin registro: 0**

| LineId | speaker | .wav | huella registrada | huella del texto actual | estado |
|---|---|---|---|---|---|
| `INTRO_01_01` | LOCUTOR | sí | f8bf4b297d63 | f8bf4b297d63 | vigente |
| `AMBIENTE_ANTICUCHERA_01` | ANTICUCHERA | sí | 243f8a6c2258 | 243f8a6c2258 | vigente |
| `NASH_FACTO_01` | NASH | sí | 1248f37cb72b | 1248f37cb72b | vigente |
| `NASH_FACTO_02` | NASH | sí | 3cea191f90d3 | 3cea191f90d3 | vigente |
| `NASH_FACTO_03` | NASH | sí | 48300d93e755 | 48300d93e755 | vigente |
| `NASH_FACTO_04` | NASH | sí | 587a8285f1f8 | 587a8285f1f8 | vigente |
| `NASH_FACTO_05` | NASH | sí | b505bb53663c | b505bb53663c | vigente |
| `NASH_FACTO_06` | NASH | sí | 7810423734f1 | 7810423734f1 | vigente |
| `NASH_FACTO_07` | NASH | sí | e16df01e484b | e16df01e484b | vigente |
| `NASH_FACTO_08` | NASH | sí | deb52fb35b6a | deb52fb35b6a | vigente |
| `TERM_CRUZA_01` | CHOFER | sí | b0d8639fcbbd | b0d8639fcbbd | vigente |
| `TERM_CRUZA_02` | COBRADOR_BUS | sí | 020ada1402e5 | 020ada1402e5 | vigente |
| `TERM_CRUZA_03` | CHOFER | sí | 15d64f5288c8 | 15d64f5288c8 | vigente |
| `TERM_CRUZA_04` | COBRADOR_BUS | sí | 5ba1a49037ec | 5ba1a49037ec | vigente |
| `TERM_CRUZA_05` | CHOFER | sí | e16538f2da83 | e16538f2da83 | vigente |
| `TERM_CRUZA_06` | COBRADOR_BUS | sí | c61418ba4eae | c61418ba4eae | vigente |
| `TERM_CRUZA_07` | CHOFER | sí | f2bc6242804f | f2bc6242804f | vigente |
| `TERM_CRUZA_08` | CHOFER | sí | 80fce93459ba | 80fce93459ba | vigente |
| `NASH_NO_PELEA_01` | NASH | sí | b3c6312bda0a | b3c6312bda0a | vigente |
| `NASH_NO_PELEA_02` | NASH | sí | 54ce0f981fa1 | 54ce0f981fa1 | vigente |
| `NASH_NO_PELEA_03` | NASH | sí | ba15a0fdbccf | ba15a0fdbccf | vigente |
| `NASH_NO_PELEA_04` | NASH | sí | 4b9260c19d4d | 4b9260c19d4d | vigente |
| `NASH_NO_PELEA_05` | NASH | sí | 7cf0e18be0a1 | 7cf0e18be0a1 | vigente |
| `NASH_MANEJA_BUS` | NASH | sí | 8dc189145351 | 8dc189145351 | vigente |
| `NASH_MANEJA_TOYOTA` | NASH | sí | 88a13c39b59a | 88a13c39b59a | vigente |
| `NASH_MANEJA_NEGRO` | NASH | sí | e6c1ed8dfe1d | e6c1ed8dfe1d | vigente |
| `NASH_MANEJA_WILMER` | NASH | sí | 8c5bbccd4e7c | 8c5bbccd4e7c | vigente |
| `NASH_MANEJA_COMBI` | NASH | sí | 72621deb9ef4 | 72621deb9ef4 | vigente |
| `NASH_MANEJA_RADIO` | NASH | sí | 06b95e8532d1 | 06b95e8532d1 | vigente |
| `NASH_MANEJA_TRAFICO_1` | NASH | sí | 6032b8b31517 | 6032b8b31517 | vigente |
| `NASH_MANEJA_TRAFICO_2` | NASH | sí | 1650a9ebbec4 | 1650a9ebbec4 | vigente |
| `NASH_MANEJA_FRENO` | NASH | sí | a9bebb644c9d | a9bebb644c9d | vigente |
| `NASH_MANEJA_CHOQUE_1` | NASH | sí | f5e09946e1a3 | f5e09946e1a3 | vigente |
| `NASH_MANEJA_CHOQUE_2` | NASH | sí | 62018d39433e | 62018d39433e | vigente |
| `NASH_MANEJA_APURA` | NASH | sí | 618d4646c673 | 618d4646c673 | vigente |
| `NASH_MANEJA_QTE_OK` | NASH | sí | 4ef05559a575 | 4ef05559a575 | vigente |
| `NASH_MANEJA_QTE_FAIL` | NASH | sí | 952da8ed16f9 | 952da8ed16f9 | vigente |
| `NASH_MANEJA_LLEGADA_01` | NASH | sí | cf2d96486692 | cf2d96486692 | vigente |
| `NASH_MANEJA_LLEGADA_02` | NASH | sí | 151f9a5f398a | 151f9a5f398a | vigente |
| `NASH_TRUCO_ON` | NASH | sí | 4e15f85d7010 | 4e15f85d7010 | vigente |
| `NASH_TRUCO_OFF` | NASH | sí | 208cae100183 | 208cae100183 | vigente |
| `CHEAT_LLAMADA_LUCIA_01` | LUCIA | sí | affc834a254a | affc834a254a | vigente |
| `CHEAT_LLAMADA_LUCIA_02` | NASH | sí | e418df9225f6 | e418df9225f6 | vigente |
| `CHEAT_LLAMADA_LUCIA_03` | LUCIA | sí | 533bdd6b8d0a | 533bdd6b8d0a | vigente |
| `CHEAT_LLAMADA_LUCIA_04` | NASH | sí | 244c138574c2 | 244c138574c2 | vigente |
| `CHEAT_LLAMADA_LUCIA_05` | NASH | sí | 5388ebcdda12 | 5388ebcdda12 | vigente |
| `CHEAT_LLAMADA_LUCIA_06` | LUCIA | sí | b64f666865ff | b64f666865ff | vigente |
| `CHEAT_LLAMADA_LUCIA_07` | NASH | sí | 0249b509bc7a | 0249b509bc7a | vigente |
| `CHEAT_LLAMADA_LUCIA_08` | LUCIA | sí | 21f910bbc66c | 21f910bbc66c | vigente |
| `CHEAT_LLAMADA_LUCIA_09` | NASH | sí | 68a4345285ac | 68a4345285ac | vigente |
| `CHEAT_LLAMADA_LUCIA_10` | LUCIA | sí | d7a6262ca198 | d7a6262ca198 | vigente |
| `CHEAT_LLAMADA_LUCIA_11` | NASH | sí | 94d92b536da5 | 94d92b536da5 | vigente |
| `TERM_ANTICUCHERA_01` | ANTICUCHERA | sí | 655647ea8e45 | 655647ea8e45 | vigente |
| `TERM_QUIOSCO_01` | NASH | sí | 91707c3da347 | 91707c3da347 | vigente |
| `TERM_JALADORES_01` | JALADOR_1 | sí | 5fdddb22e337 | 5fdddb22e337 | vigente |
| `TERM_JALADORES_02` | JALADOR_2 | sí | 88e72fc21f5a | 88e72fc21f5a | vigente |
| `TERM_JALADORES_03` | JALADOR_3 | sí | d098995c00df | d098995c00df | vigente |
| `TERM_JALADORES_04` | NASH | sí | c85fc94910b2 | c85fc94910b2 | vigente |
| `TERM_TAXI_01` | NASH | sí | 8801c6bf9f2a | 8801c6bf9f2a | vigente |
| `TERM_TAXI_02` | WILMER | sí | b2c66b2a2fa4 | b2c66b2a2fa4 | vigente |
| `TERM_TAXI_03` | WILMER | sí | b84d67814a67 | b84d67814a67 | vigente |
| `TERM_TAXI_DATO_01` | NASH | sí | 2d6c71a807b5 | 2d6c71a807b5 | vigente |
| `TERM_TAXI_DATO_02` | NASH | sí | fa2268312c46 | fa2268312c46 | vigente |
| `TERM_TAXI_04` | NASH | sí | c0354fd2f50c | c0354fd2f50c | vigente |
| `TERM_TAXI_05` | WILMER | sí | 718b61548fc6 | 718b61548fc6 | vigente |
| `TERM_TAXI_TARDE_01` | WILMER | sí | ce5d5b93ee0a | ce5d5b93ee0a | vigente |
| `TERM_TAXI_TARDE_02` | NASH | sí | 3fcd3978d812 | 3fcd3978d812 | vigente |
| `TERM_TAXI_TARDE_03` | WILMER | sí | de6fa39233bd | de6fa39233bd | vigente |
| `TERM_REGRESA_1_01` | WILMER | sí | 815169b9be8a | 815169b9be8a | vigente |
| `TERM_REGRESA_2_01` | WILMER | sí | 785d8c9c76c3 | 785d8c9c76c3 | vigente |
| `TERM_JALADORES_NE_01` | NASH | sí | 4977fc493b95 | 4977fc493b95 | vigente |
| `TERM_PASAJE_1_01` | NASH | sí | 0cf51c4dd416 | 0cf51c4dd416 | vigente |
| `TERM_PASAJE_2_01` | NASH | sí | 9125fb75d2f7 | 9125fb75d2f7 | vigente |
| `PAR_REGRESA_1_01` | NASH | sí | 024880888534 | 024880888534 | vigente |
| `PAR_REGRESA_2_01` | NASH | sí | 410aa2761301 | 410aa2761301 | vigente |
| `TAXI_AGARRESE_01` | WILMER | sí | b495648ac2f1 | b495648ac2f1 | vigente |
| `TAXI_CHICHA_A` | WILMER | sí | 32f0c9d0c260 | 32f0c9d0c260 | vigente |
| `TAXI_CHICHA_B` | WILMER | sí | 486bec7a5a82 | 486bec7a5a82 | vigente |
| `TAXI_CHICHA_01` | WILMER | sí | ccdad4f80fc1 | ccdad4f80fc1 | vigente |
| `TAXI_CHICHA_02` | NASH | sí | fad5dadf791c | fad5dadf791c | vigente |
| `TAXI_TRAFICO_1_01` | WILMER | sí | a63523e76b78 | a63523e76b78 | vigente |
| `TAXI_TRAFICO_2_01` | WILMER | sí | 6f637add490d | 6f637add490d | vigente |
| `TAXI_FRENO_01` | WILMER | sí | 12605974f082 | 12605974f082 | vigente |
| `TAXI_CHOQUE_2_01` | WILMER | sí | d9148418c2ea | d9148418c2ea | vigente |
| `TAXI_APURA_01` | WILMER | sí | d8f7bbf5f0db | d8f7bbf5f0db | vigente |
| `TAXI_LOURDES_01` | NASH | sí | 3569e2783c3f | 3569e2783c3f | vigente |
| `TAXI_QTE_OK_01` | WILMER | sí | 14c5e4cb6aa2 | 14c5e4cb6aa2 | vigente |
| `TAXI_QTE_FAIL_01` | WILMER | sí | aab2c37b3c23 | aab2c37b3c23 | vigente |
| `TAXI_LLEGADA_01` | WILMER | sí | 21c2a0177661 | 21c2a0177661 | vigente |
| `TAXI_LLEGADA_02` | WILMER | sí | f633c0503ce5 | f633c0503ce5 | vigente |
| `TAXI_LLEGADA_03` | NASH | sí | 64578960f740 | 64578960f740 | vigente |
| `PAR_MINEROS_01` | MINERO_VE | sí | a08dc638114e | a08dc638114e | vigente |
| `PAR_MINEROS_02` | MINERO_PE | sí | f4b74fee1378 | f4b74fee1378 | vigente |
| `PAR_MINEROS_03` | MINERO_PE | sí | 915521bfe4f3 | 915521bfe4f3 | vigente |
| `PAR_LOURDES_01` | LOURDES | sí | aea996df939b | aea996df939b | vigente |
| `PAR_LOURDES_02` | NASH | sí | 8243cceb6dfe | 8243cceb6dfe | vigente |
| `PAR_LOURDES_03` | LOURDES | sí | bb22c0372400 | bb22c0372400 | vigente |
| `PAR_LOURDES_TARDE_01` | LOURDES | sí | 6dde870b5f26 | 6dde870b5f26 | vigente |
| `PAR_LOURDES_TARDE_02` | NASH | sí | 431032705ba9 | 431032705ba9 | vigente |
| `PAR_LOURDES_TARDE_03` | LOURDES | sí | c156998e184b | c156998e184b | vigente |
| `SALA_01_01` | VALDIVIA | sí | 90a9ef304363 | 90a9ef304363 | vigente |
| `SALA_01_02` | VALDIVIA | sí | a86367a8d8c2 | a86367a8d8c2 | vigente |
| `SALA_01_03` | NASH | sí | 04293a6c640f | 04293a6c640f | vigente |
| `SALA_01_TARDE_01` | VALDIVIA | sí | 50a334087f42 | 50a334087f42 | vigente |
| `SALA_01_TARDE_02` | VALDIVIA | sí | a1cd77c76415 | a1cd77c76415 | vigente |
| `SALA_01_TARDE_03` | NASH | sí | 9c22bf8456a2 | 9c22bf8456a2 | vigente |
| `SALA_LUCIA_01` | LUCIA | sí | 28778d994695 | 28778d994695 | vigente |
| `SALA_LUCIA_02` | VALDIVIA | sí | 5cfbfaf1676a | 5cfbfaf1676a | vigente |
| `SALA_LUCIA_03` | LUCIA | sí | dbb0dadc0b3f | dbb0dadc0b3f | vigente |
| `SALA_LUCIA_03B` | LUCIA | sí | 454d9fdb2a15 | 454d9fdb2a15 | vigente |
| `SALA_LUCIA_04` | LOURDES | sí | 7d9040cc4ccb | 7d9040cc4ccb | vigente |
| `SALA_LUCIA_TARDE_01` | LUCIA | sí | 843ed78c83b3 | 843ed78c83b3 | vigente |
| `SALA_LUCIA_TARDE_02` | VALDIVIA | sí | 6215831f9b0b | 6215831f9b0b | vigente |
| `SALA_LUCIA_TARDE_03` | LUCIA | sí | 52466d29639e | 52466d29639e | vigente |
| `SALA_LUCIA_TARDE_04` | LOURDES | sí | 1c7b6a107391 | 1c7b6a107391 | vigente |
| `SALA_VISION_01` | NASH | sí | 9794133cbbdc | 9794133cbbdc | vigente |
| `SALA_VISION_B_01` | LUCIA | sí | 206d08bda2d5 | 206d08bda2d5 | vigente |
| `SALA_VISION_B_02` | NASH | sí | fc18f0e8c84d | fc18f0e8c84d | vigente |
| `SALA_PROPUESTA_01` | NASH | sí | 92e67676e8ea | 92e67676e8ea | vigente |
| `SALA_PROPUESTA_02` | VALDIVIA | sí | 80e98a6ba69f | 80e98a6ba69f | vigente |
| `SALA_PROPUESTA_03` | LUCIA | sí | 679dd0d32f80 | 679dd0d32f80 | vigente |
| `SALA_PROPUESTA_04` | LOURDES | sí | 045b7a026431 | 045b7a026431 | vigente |
| `END_VERDADERO_SELLO_01` | LOURDES | sí | bad07e5496d9 | bad07e5496d9 | vigente |
| `END_VERDADERO_01` | LUCIA | sí | 94b01548a9b8 | 94b01548a9b8 | vigente |
| `END_VERDADERO_02` | NASH | sí | 85a62b0e904f | 85a62b0e904f | vigente |
| `END_VERDADERO_03` | LUCIA | sí | 893ff501030b | 893ff501030b | vigente |
| `END_VERDADERO_04` | NASH | sí | e83c220f2540 | e83c220f2540 | vigente |
| `END_PAZFRIA_01` | LUCIA | sí | e7d9e6761bd5 | e7d9e6761bd5 | vigente |
| `END_APAGADA_01` | LUCIA | sí | 070a4618b9b7 | 070a4618b9b7 | vigente |
| `END_ORGULLO_01` | LOURDES | sí | 5e519bbf4b48 | 5e519bbf4b48 | vigente |
| `TIEMPO_AGOTADO_01` | LOCUTOR | sí | ee342aa15159 | ee342aa15159 | vigente |
| `INTRO_LLAMADA_LUCIA_01` | LUCIA | sí | acff2ff907fb | acff2ff907fb | vigente |
| `INTRO_LLAMADA_LUCIA_02` | NASH | sí | 4e3525517a77 | 4e3525517a77 | vigente |
| `INTRO_LLAMADA_LUCIA_03` | LUCIA | sí | 650615a1e9ca | 650615a1e9ca | vigente |
| `PASCO_VERDADERO_01` | LOCUTOR | sí | d7a2d87d595a | d7a2d87d595a | vigente |
| `PASCO_VERDADERO_02` | LOCUTOR | sí | b99e38017d58 | b99e38017d58 | vigente |
| `PASCO_PAZFRIA_01` | LOCUTOR | sí | 60cb6ef54417 | 60cb6ef54417 | vigente |
| `PASCO_PAZFRIA_02` | LOCUTOR | sí | 5eacd11158fe | 5eacd11158fe | vigente |
| `PASCO_APAGADA_01` | LOCUTOR | sí | 73123e4592ab | 73123e4592ab | vigente |
| `PASCO_APAGADA_02` | LOCUTOR | sí | 92b2c192f88a | 92b2c192f88a | vigente |
| `PASCO_ORGULLO_01` | LOCUTOR | sí | e2a7bb897580 | e2a7bb897580 | vigente |
| `PASCO_ORGULLO_02` | LOCUTOR | sí | 4da2a0855850 | 4da2a0855850 | vigente |

Archivos `.wav` sin línea en el JSON (0): ninguno.
Entradas del manifest sin línea en el JSON (0): ninguna.
Hablantes de líneas sin `voice_id` en `Tools/voices.json`: ninguno.

---

## RESUMEN

- **Nodos:** 94 (87 con líneas). **Líneas:** 142 · **10.093 caracteres** · 1.886 palabras.
- Líneas de **pensamiento** (`thought`): 31 · de **grito** (`shout`): 32 · con `pause`: 27 · con `anim`: 9.
- Textos provisionales (`_placeholder`): ninguno.

| Personaje | Líneas | Caracteres | Pensamientos | Gritos |
|---|---|---|---|---|
| NASH | 62 | 4383 | 30 | 0 |
| WILMER | 20 | 1189 | 1 | 7 |
| LUCIA | 18 | 1356 | 0 | 0 |
| LOCUTOR | 10 | 967 | 0 | 9 |
| LOURDES | 9 | 819 | 0 | 0 |
| VALDIVIA | 7 | 556 | 0 | 0 |
| CHOFER | 5 | 254 | 0 | 5 |
| COBRADOR_BUS | 3 | 132 | 0 | 3 |
| ANTICUCHERA | 2 | 103 | 0 | 2 |
| MINERO_PE | 2 | 162 | 0 | 2 |
| JALADOR_1 | 1 | 28 | 0 | 1 |
| JALADOR_2 | 1 | 20 | 0 | 1 |
| JALADOR_3 | 1 | 30 | 0 | 1 |
| MINERO_VE | 1 | 94 | 0 | 1 |
| **Total** | **142** | **10093** | 31 | 32 |

- **Caracteres a regenerar en ElevenLabs por voces desactualizadas: 0** (0 líneas).
- Caracteres de líneas sin voz o sin registro: 0 (0 líneas).
- Si hubiera que rehacer **todo**: 10093 caracteres.

