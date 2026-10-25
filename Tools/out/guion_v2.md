# GRAND THEORY AUTO: CERRO DE PASCO — Guion v2

Reescritura de diálogos sobre el guion actual. Reglas:
- Mismos nodos, mismos LineIds y misma puesta en escena. Solo cambian las palabras.
- Líneas **nuevas** solo donde no hace falta ninguna acción ni animación nueva.
- Nash analiza en clave económica, con frases cortas, claras y con estilo, que cualquiera pueda entender. Los demás personajes nunca usan términos técnicos.
- Todo porcentaje se entiende como aumento salarial.
- Estado de cada línea: **CAMBIA**, **NUEVA** o **IGUAL** (las IGUAL no se regeneran).

---

## A. INTRO

### INTRO_00 (tarjetas)
| Tarjeta | Texto nuevo | Estado |
|---|---|---|
| title | 4,338 m.s.n.m. | IGUAL |
| clock | 8:00 p.m. | CAMBIA (el reloj de misión arranca a las 8:00 p.m.) |
| body | A las 10:30 p.m. vence la conciliación por el aumento salarial. / Si no hay acuerdo, empieza la huelga. | CAMBIA |

### INTRO_01
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| INTRO_01_01 | LOCUTOR | grito | ¡Último minuto, Pasco! Esta noche, en La Cruz, Cráter y el sindicato tienen hasta las diez y media para ponerse de acuerdo. Los mineros piden ocho por ciento de aumento salarial; la empresa ofrece cuatro. Si no hay firma… empieza la huelga, y ni un camión baja al tajo. | CAMBIA |

### INTRO_LLAMADA_LUCIA (quitar la marca `_placeholder`)
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| INTRO_LLAMADA_LUCIA_01 | LUCIA | normal | ¿Señor Nash? Habla Lucía Quispe, secretaria general del sindicato. Me contaron que usted apuesta por invertir en Cráter. | CAMBIA |
| INTRO_LLAMADA_LUCIA_02 | NASH | normal | Solo si hay acuerdo. Si no, no pongo ni un sol. | CAMBIA |
| INTRO_LLAMADA_LUCIA_03 | LUCIA | normal | Entonces ya sabe lo que necesitamos: ocho por ciento de aumento para mis compañeros. Lo espero en La Cruz antes de las diez y media. | CAMBIA |

---

## B. TERMINAL

### AMBIENTE_ANTICUCHERA
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| AMBIENTE_ANTICUCHERA_01 | ANTICUCHERA | grito | ¡Anticuchos, anticuchos! ¡Ricos anticuchos! | CAMBIA |

### TERM_ANTICUCHERA
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_ANTICUCHERA_01 | ANTICUCHERA | grito | ¡Anticuchos, papay, calientitos! ¡Con su papita, con su ají! | IGUAL |

### TERM_QUIOSCO
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_QUIOSCO_01 | NASH | normal | Todos saben cómo empieza mañana. Nadie sabe cómo termina. | IGUAL |

### TERM_JALADORES
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_JALADORES_01 | JALADOR_1 | grito | ¡Lima, Lima, Lima! ¡Sale ya! | IGUAL |
| TERM_JALADORES_02 | JALADOR_2 | grito | ¡Huancayo, Huancayo! | IGUAL |
| TERM_JALADORES_03 | JALADOR_3 | grito | ¡Yanahuanca, sube, sube, sube! | IGUAL |
| TERM_JALADORES_04 | NASH | normal | Si uno se calla y los otros gritan, pierde al pasajero. Si todos se callan, se reparten la noche. Pero callarse solo es de tontos… así que los tres gritan, y el pasajero se les escapa. El dilema del prisionero: lo mejor para cada uno termina siendo lo peor para todos. | CAMBIA |

### TERM_JALADORES_NE
Cambiar también el cartel: `info` = "Competencia monopolística: muchos venden casi lo mismo y cada uno busca diferenciarse. Aquí, la diferencia es el grito." · `infoTag` = "MÁS INFO:" (sin cambio).

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_JALADORES_NE_01 | NASH | normal | Mismo viaje, mismo precio, mismo frío. Cuando todos venden lo mismo, compites por marca… aunque tu marca sea tu garganta. | CAMBIA (ahora con voz) |

### TERM_PASAJE_1 / TERM_PASAJE_2
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_PASAJE_1_01 | NASH | normal | Ahí adentro no hay taxis. Solo más frío. | CAMBIA |
| TERM_PASAJE_2_01 | NASH | normal | Cada minuto en este pasaje es un minuto menos en la mesa. | CAMBIA |

### TERM_REGRESA_1 / TERM_REGRESA_2
Cambia el hablante a WILMER (Nash reaparece junto a él; es lo que preveía CLAUDE.md).

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_REGRESA_1_01 | WILMER | grito | ¡Oiga, joven! ¿A pie, con esta lluvia? ¡Llega el próximo año! Acá está su taxi. | CAMBIA (hablante y texto) |
| TERM_REGRESA_2_01 | WILMER | grito | ¡Otra vez se me escapa! Joven, acá no hay taxímetro… pero el reloj sí corre. | CAMBIA (hablante y texto) |

### TERM_TAXI
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_TAXI_01 | NASH | normal | La Cruz. Minera Cráter. | IGUAL |
| TERM_TAXI_02 | WILMER | pensamiento | Uy… cara de ser de fuera. Este tiene plata… y La Cruz es acá nomás. | CAMBIA |
| TERM_TAXI_03 | WILMER | normal | Veinte soles, joven. Es lejitos, ah… y con esta lluvia. | CAMBIA |

### TERM_TAXI_DATO
Cartel corto: `info` = "Asimetría de información: cuando uno sabe más que el otro, el que sabe pone el precio. (George Akerlof, Nobel 2001)" · `infoTag` = "MÁS INFO:". La Visión sigue activa.

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_TAXI_DATO_01 | NASH | pensamiento | Él conoce la ciudad y yo no. Esa diferencia tiene precio: veinte soles… o eso cree. | CAMBIA |
| TERM_TAXI_DATO_02 | NASH | pensamiento | Que cobre. Esta noche hay precios más caros que un taxi. | CAMBIA |

### TERM_TAXI_FIN
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_TAXI_04 | NASH | normal | Lléveme como si el mundo se acabara a las diez y media. | CAMBIA |
| TERM_TAXI_05 | WILMER | normal | ¿Así es la cosa? Ya pe… suba, joven, suba. | CAMBIA |

### TERM_TAXI_TARDE (rama tarde)
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TERM_TAXI_TARDE_01 | WILMER | normal | Uy, joven, parece que ya va tarde. A esta hora es tarifa de noche, ah: treinta soles. | CAMBIA |
| TERM_TAXI_TARDE_02 | NASH | normal | Treinta. Pero rápido. | CAMBIA |
| TERM_TAXI_TARDE_03 | WILMER | normal | Ya pe, suba nomás. Lo llevo volando. | CAMBIA |

---

## C. TAXI

### TAXI_AGARRESE
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_AGARRESE_01 | WILMER | normal | ¡Agárrese nomás, joven, que acá las pistas tienen más huecos que promesas de alcalde! | CAMBIA |

### TAXI_LOURDES
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_LOURDES_01 | NASH | normal | Esta ciudad vive de lo que hay bajo sus pies… aunque eso se la esté comiendo de a pocos. | CAMBIA |

### TAXI_CHICHA
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_CHICHA_A | WILMER | normal | Música pa' cambiarle lo malo al tiempo, ¿no, joven? | CAMBIA |
| TAXI_CHICHA_B | WILMER | normal | Chicha, pues. Calienta más que un emoliente de esquina. | CAMBIA |
| TAXI_CHICHA_01 | WILMER | normal | ¿Y qué lo trae a La Cruz a esta hora? ¿Negocios o problemas? | CAMBIA |
| TAXI_CHICHA_02 | NASH | normal | Las dos cosas. Si no hay acuerdo antes de las diez y media, la mina para… y mi plata se queda en el bolsillo. | CAMBIA |
| TAXI_CHICHA_03 | WILMER | normal | Uy… entonces usted no es turista, joven. Es bombero. | ELIMINADA (no cabe en la ruta: terminaría hacia los 24 s) |

### TAXI_TRAFICO_1 / TAXI_TRAFICO_2
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_TRAFICO_1_01 | WILMER | grito | ¡Muévete, pe, cojudo! ¡La pista no es tuya! | CAMBIA |
| TAXI_TRAFICO_2_01 | WILMER | grito | ¡Ya pues, gil! ¡Maneja o bájate! | CAMBIA |

### TAXI_FRENO
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_FRENO_01 | WILMER | grito | ¡Miércoles! ¡Despacio, joven, que esta bajada se ha comido más frenos que yo anticuchos! | CAMBIA |

### TAXI_CHOQUE_1 — ELIMINAR
Se quita el nodo y su línea TAXI_CHOQUE_1_01. TAXI_CHOQUE_2 queda como la única reacción a un choque (sin alternar).

### TAXI_CHOQUE_2
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_CHOQUE_2_01 | WILMER | grito | ¡Miércoles! ¡Eso se lo descuento del billete, ah! | CAMBIA |

### TAXI_APURA
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_APURA_01 | WILMER | grito | ¡Joven, ya casi son las diez y media! ¡Píseles, que allá arriba no esperan a nadie! | CAMBIA |

### TAXI_QTE_OK / TAXI_QTE_FAIL
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_QTE_OK_01 | WILMER | normal | ¡Eso! ¡Así se maneja en Pasco! Ya se ven las luces de la minera. | CAMBIA |
| TAXI_QTE_FAIL_01 | WILMER | normal | Tranquilo, joven… en esta pista se llega entero o no se llega. | CAMBIA |

### TAXI_LLEGADA
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TAXI_LLEGADA_01 | WILMER | normal | Llegamos, joven. Veinte, como quedamos. | IGUAL |
| TAXI_LLEGADA_02 | WILMER | normal | ¿Cien? Oiga… no tengo vuelto pa' esto. | CAMBIA |
| TAXI_LLEGADA_03 | NASH | normal | Quédeselo. Esto se resuelve en una hora… o no se resuelve. | CAMBIA |

---

## D. EXTERIOR Y LOBBY DE CRÁTER

### PAR_MINEROS
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| PAR_MINEROS_01 | MINERO_VE | grito | ¡Epa, pana! ¿Pa' dónde va con ese abrigo de patrón? ¡Aquí nadie pasa hasta que haya respuesta! | CAMBIA |
| PAR_MINEROS_02 | MINERO_PE | grito | ¡Así es, causa! ¿Viene a subirnos el ocho o a defender el cuatro? ¡Diga, pues! | CAMBIA |
| PAR_MINEROS_03 | MINERO_PE | grito | Ya, pase… pero allá arriba dígales: ocho por ciento, o mañana el tajo se queda mudo. | CAMBIA |

### PAR_REGRESA_1 / PAR_REGRESA_2
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| PAR_REGRESA_1_01 | NASH | normal | La salida está atrás. La respuesta está arriba. | CAMBIA |
| PAR_REGRESA_2_01 | NASH | normal | Lourdes no me va a esperar toda la noche. | CAMBIA |

### PAR_LOURDES
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| PAR_LOURDES_01 | LOURDES | normal | Señor Nash. Lourdes Ccanto, Ministerio de Trabajo. Arriba hay dos personas que no se soportan, y yo tengo hasta las diez y media para que firmen algo. | CAMBIA |
| PAR_LOURDES_02 | NASH | normal | Entonces tenemos tiempo de sobra. | IGUAL |
| PAR_LOURDES_03 | LOURDES | normal | Eso dicen todos. A las diez y veinte, todos rezan. | CAMBIA |

### PAR_LOURDES_TARDE (rama tarde)
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| PAR_LOURDES_TARDE_01 | LOURDES | normal | Señor Nash. Son más de las diez y media. El ingeniero ya llamó tres veces a Lima, y la señorita Quispe ya habló de bajar a la plaza. | CAMBIA |
| PAR_LOURDES_TARDE_02 | NASH | normal | Llegué. Eso es lo que importa. | CAMBIA |
| PAR_LOURDES_TARDE_03 | LOURDES | normal | No, señor. Lo que importa es lo que haga en los próximos diez minutos. Suba. | CAMBIA |

---

## E. SALA DE DIRECTORIO

### SALA_01
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| SALA_01_01 | VALDIVIA | normal | …sí, señor. No, señor. Cuatro por ciento, ni un sol más. Sí, señor… entendido, señor. | CAMBIA |
| SALA_01_02 | VALDIVIA | normal | Usted debe ser el inversionista. Disculpe… Lima no me suelta. Llega en la peor noche del año. | CAMBIA |
| SALA_01_03 | NASH | normal | Llego en la única que importa. | IGUAL |

### SALA_01_TARDE — NODO NUEVO (variante de texto, misma puesta en escena que SALA_01; se usa si LlegoTarde)
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| SALA_01_TARDE_01 | VALDIVIA | normal | …no, señor, todavía no llega. Sí, señor… si en diez minutos no hay nada, retiro la oferta. | NUEVA (anim=phone) |
| SALA_01_TARDE_02 | VALDIVIA | normal | ¡Por fin! Usted debe ser el inversionista. Pensé que Lima me iba a colgar antes de verle la cara. | NUEVA |
| SALA_01_TARDE_03 | NASH | normal | Lima puede esperar. Los de abajo, no. | NUEVA |

### SALA_LUCIA
Se separa el chiste de la yapa del momento del padre, para que el dolor golpee solo.

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| SALA_LUCIA_01 | LUCIA | normal | Buenas noches, ingeniero… No vine a tomar café. | IGUAL |
| SALA_LUCIA_02 | VALDIVIA | normal | Señorita Quispe, por favor… no estamos en la feria para regatear. | CAMBIA |
| SALA_LUCIA_03 | LUCIA | normal | No, pues, ingeniero. En la feria por lo menos te dan la yapa. | CAMBIA |
| SALA_LUCIA_03B | LUCIA | normal | Mi papá le dio treinta años a ese tajo. Treinta. Y se fue tosiendo. Así que no me hable de regatear. | NUEVA (pausa de 1 s antes, tono más bajo) |
| SALA_LUCIA_04 | LOURDES | normal | A ver, calma. Aquí se viene a conciliar, no a pelear. Señor Nash… usted tiene la palabra. Y le queda poco reloj. | CAMBIA |

### SALA_LUCIA_TARDE — NODO NUEVO (variante de texto, misma puesta en escena que SALA_LUCIA; se usa si LlegoTarde)
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| SALA_LUCIA_TARDE_01 | LUCIA | normal | Vaya… el señor de la plata. ¿Le agarró el tráfico o le agarró el miedo? | NUEVA |
| SALA_LUCIA_TARDE_02 | VALDIVIA | normal | Señorita Quispe, por favor, ya no tenemos tiempo… | NUEVA (anim=argue) |
| SALA_LUCIA_TARDE_03 | LUCIA | normal | ¿Tiempo? Mi papá le dio treinta años a ese tajo. Ustedes no pueden darme ni treinta minutos. | NUEVA (anim=argue) |
| SALA_LUCIA_TARDE_04 | LOURDES | normal | Basta. Señor Nash, llegó tarde. Así que hable ahora… y hable bien. | NUEVA |

### SALA_VISION
Cambiar también `translation` = "En simple: si la empresa ofrece 4 %, a los trabajadores les conviene más firmar que hacer huelga. Lucía lo sabe: su amenaza es un farol." (sin cifras).

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| SALA_VISION_01 | NASH | normal | Lo dice con todo. Casi le creo. Pero una huelga con cuatro por ciento le cuesta más a su gente que firmar… y ella lo sabe mejor que nadie. | CAMBIA (anim=point) |

### SALA_VISION_B
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| SALA_VISION_B_01 | LUCIA | normal | ¿Y usted qué tanto escribe en esa ventana? ¿Brujería de gringo? | CAMBIA |
| SALA_VISION_B_02 | NASH | normal | No es brujería. Es lo que van a hacer los dos… antes de que lo hagan. | CAMBIA |

### SALA_D1 (solo cambia el texto de las opciones; efectos y destinos iguales)
| Opción | Texto nuevo |
|---|---|
| A → END_APAGADA | «Lucía, su huelga es puro farol.» (desenmascararla delante de todos) |
| B → END_PAZFRIA | «Ingeniero, ofrezca el cuatro. Ella no va a parar.» (la lógica fría) |
| C → SALA_PROPUESTA | «Hay un trato donde los dos ganan más.» (arriesgarse a proponer) |

Panel: `subtitle` = "Barra: si firman con 4 %. Marca roja: si estalla la huelga."

### SALA_PROPUESTA
Cambiar también `translation` = "En simple: con 8 % y más producción, la empresa gana un poco más que con 4 %, y los trabajadores también. Nadie pierde."

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| SALA_PROPUESTA_01 | NASH | normal | Ocho por ciento, ingeniero. Pero no de regalo: ellos producen más, usted paga más… y nadie para en dos años. Con acta del Ministerio. | CAMBIA (anim=point) |
| SALA_PROPUESTA_02 | VALDIVIA | normal | …Espere. Con lo que producen de más… salgo ganando. Lima no me lo va a creer. | CAMBIA |
| SALA_PROPUESTA_03 | LUCIA | normal | Y mis compañeros ganan más que parando. Pero si ustedes no cumplen… | CAMBIA |
| SALA_PROPUESTA_04 | LOURDES | normal | Si no cumplen, SUNAFIL les cae encima, señorita. Y esta vez yo misma traigo la lista. | CAMBIA |

### SALA_D2 (solo cambia el texto de las opciones)
| Opción | Texto nuevo |
|---|---|
| → END_VERDADERO | Firmar ahora |
| → END_ORGULLO | Esperar a ver quién cede |

Panel: `subtitle` = "Barra: si firman ahora. Marca roja: si esperan y estalla la huelga."

---

## F. FINALES

### END_VERDADERO (hoy sin líneas; se agrega una mientras Lourdes sella el acta)
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| END_VERDADERO_SELLO_01 | LOURDES | normal | Veinte años en esto… y es la primera vez que veo a los dos salir ganando. | NUEVA |

### END_VERDADERO_ADIOS (la despedida)
Lucía pasa del "usted" al "tú" justo cuando dice su nombre: es intencional.

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| END_VERDADERO_01 | LUCIA | normal | Señor Nash… espere. ¿Desde cuándo sabía que yo no iba a parar? | CAMBIA |
| END_VERDADERO_02 | NASH | normal | Desde que habló de su papá. Nadie que quiere a su gente la manda a pasar hambre. | CAMBIA |
| END_VERDADERO_03 | LUCIA | normal | …Tienes mi número, Nash. Úsalo para algo que no sea negociar. | CAMBIA |
| END_VERDADERO_04 | NASH | normal | Lo pensaré… cuando deje de llover. | NUEVA |

### END_VERDADERO_PORTADA
Sin líneas. **Corregir el arte** de FRONT_END_VERDADERO.png: todavía dice "PARAGSHA"; debe decir "LA CRUZ".

### END_VERDADERO_FIN
`screenText` = ["EQUILIBRIO ALCANZADO", "Esta vez, nadie tuvo que perder para que otro ganara."]

### END_PAZFRIA
`screenText` = ["PAZ FRÍA", "Hubo firma… pero quedó sobre la mesa algo que pudo ser de todos."]

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| END_PAZFRIA_01 | LUCIA | normal | Firmamos, ingeniero. Pero no se olvide de esta noche… porque mi gente no se va a olvidar. | CAMBIA |

### END_APAGADA
`screenText` = ["CIUDAD APAGADA", "Humillarla convirtió un farol en una huelga de verdad."]

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| END_APAGADA_01 | LUCIA | normal | Usted vino a contar plata, no gente. Compañeros… ¡a la plaza! | CAMBIA |

### END_ORGULLO
`screenText` = ["ORGULLO", "Esperar a que el otro ceda también tiene un precio."]

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| END_ORGULLO_01 | LOURDES | normal | Son las diez y media, señores. Ya no hay acta… y abajo ya no hay paciencia. | CAMBIA |

### TIEMPO_AGOTADO
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| TIEMPO_AGOTADO_01 | LOCUTOR | normal | Medianoche en Pasco. Nadie llegó a la mesa… y mañana, nadie bajará al tajo. | CAMBIA |

---

## G. EPÍLOGO "PASCO, 6:00 A.M." (quitar `_placeholder`)

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| PASCO_VERDADERO_01 | LOCUTOR | grito | Seis de la mañana en Pasco. ¡No hubo paro! | CAMBIA (hoy no se usa) |
| PASCO_VERDADERO_02 | LOCUTOR | grito | Ocho por ciento de aumento y dos años de paz. Hoy el tajo suena… y por primera vez en mucho tiempo, suena a fiesta. | CAMBIA (hoy no se usa) |
| PASCO_PAZFRIA_01 | LOCUTOR | grito | Seis de la mañana en Pasco. Hubo firma… pero nadie aplaudió. | CAMBIA |
| PASCO_PAZFRIA_02 | LOCUTOR | grito | Cuatro por ciento de aumento, y una calma que pesa como neblina. Los mineros bajaron al tajo mirando el piso. | CAMBIA |
| PASCO_APAGADA_01 | LOCUTOR | grito | Seis de la mañana en Pasco. Nadie firmó. | CAMBIA |
| PASCO_APAGADA_02 | LOCUTOR | grito | El tajo amaneció mudo, los camiones parados, y en la plaza solo se escucha la lluvia… y la rabia. | CAMBIA |
| PASCO_ORGULLO_01 | LOCUTOR | grito | Seis de la mañana en Pasco. Se acabó el tiempo. | IGUAL |
| PASCO_ORGULLO_02 | LOCUTOR | grito | El aumento del ocho por ciento estuvo sobre la mesa toda la noche. Nadie quiso ser el primero en estirar la mano. | CAMBIA |

## Veredictos de "¿VALIÓ LA PENA?" (tabla endings)
| Final | Veredicto nuevo |
|---|---|
| END_VERDADERO | Sí. Nadie se llevó todo, pero todos se llevaron más. En Pasco, eso es casi un milagro. |
| END_PAZFRIA | A medias. Hubo paz, pero quedó plata sobre la mesa que pudo ser de todos. |
| END_APAGADA | No. Una frase de más convirtió un farol en huelga, y la pagó toda la ciudad. |
| END_ORGULLO | No. El acuerdo estaba ahí; esperar a que el otro cediera lo destruyó. |

## Créditos
- "Terminal Altiplano de Cerro de Pasco" → **"Terminal Terrestre de Cerro de Pasco"**.

## Titulares de portada (`zoom.caption` y `endings.headline`) — porcentaje siempre como aumento salarial
| Final | Titular nuevo |
|---|---|
| END_VERDADERO | ACUERDO EN LA CRUZ: AUMENTO DE 8 % Y DOS AÑOS DE PAZ |
| END_PAZFRIA | FIRMAN AUMENTO DE 4 %: CALMA TENSA EN LA MINA |
(Si el arte de FRONT_*.png trae texto propio con "8 %" o "4 %", revisarlo igual que el "PARAGSHA".)

---

## H. LÍNEAS QUE EL JUEGO YA TIENE Y v2 NO CUBRÍA (iteración 37)
Todas existen con voz vigente. Solo se regenera lo marcado CAMBIA.

### NASH_FACTO_01..08 (apuntes de Nash, tecla Q) — todas IGUAL
Ya son análisis corto y claro (estrategia dominante, amenaza creíble, Nash, Pareto, inducción hacia atrás, no humillar, árbitro que fiscaliza, esperar cuesta). No se tocan.

### TERM_CRUZA_01..08 (choferes y cobradores que reclaman) — todas IGUAL
Humor local correcto, sin tecnicismos.

### NASH_NO_PELEA_01..05
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| NASH_NO_PELEA_01 | NASH | normal | Pegarle a alguien esta noche costaría más de lo que rinde. | CAMBIA (la actual suena floja) |
| NASH_NO_PELEA_02 | NASH | normal | Vine a negociar, no a pelear. | IGUAL |
| NASH_NO_PELEA_03 | NASH | normal | Un golpe no mejora el pago de nadie. Ni el mío. | IGUAL |
| NASH_NO_PELEA_04 | NASH | normal | Tranquilo, Nash. La violencia es una estrategia dominada. | IGUAL |
| NASH_NO_PELEA_05 | NASH | normal | Guárdate los puños. Esta noche se gana con la cabeza. | IGUAL |

### NASH_TRUCO_ON / NASH_TRUCO_OFF — IGUAL

### NASH_MANEJA_* (cuando Nash maneja por truco)
| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| NASH_MANEJA_BUS | NASH | pensamiento | Doce toneladas, cuarenta asientos vacíos y un solo pasajero apurado. En algún lugar, Pareto está llorando. | IGUAL |
| NASH_MANEJA_TOYOTA | NASH | pensamiento | Una Hilux. En Pasco esto no es una camioneta, es un estatus social con tracción en las cuatro ruedas. | IGUAL |
| NASH_MANEJA_NEGRO | NASH | pensamiento | El auto que me trajo. El chofer no dijo una palabra en todo el viaje… yo tampoco voy a decirle que me lo llevé. | IGUAL |
| NASH_MANEJA_WILMER | NASH | pensamiento | Don Wilmer, prometo devolvérselo entero. Bueno… prometo devolvérselo. | IGUAL |
| NASH_MANEJA_COMBI | NASH | pensamiento | Una combi. Ya entiendo el idioma local: frenar es opcional y la bocina, obligatoria. | IGUAL |
| NASH_MANEJA_RADIO | NASH | pensamiento | A ver qué suena. Esta noche, la música es lo único que no cobra nadie. | CAMBIA (la actual cita "Wilmer tenía razón", pero Wilmer no va en el auto y su frase cambió en v2) |
| NASH_MANEJA_TRAFICO_1 | NASH | pensamiento | Cada auto que se mete le suma un minuto a todos y no paga por eso. Eso se llama externalidad. | CAMBIA (el dilema del prisionero ya se usa en TERM_JALADORES_04; esto es más exacto) |
| NASH_MANEJA_TRAFICO_2 | NASH | pensamiento | Nadie cede, porque ceder es perder el turno. Es un equilibrio… de los que no sirven. | CAMBIA (más claro) |
| NASH_MANEJA_FRENO | NASH | pensamiento | Frenar a tiempo también es una estrategia. Poco glamorosa, pero dominante. | IGUAL |
| NASH_MANEJA_CHOQUE_1 | NASH | pensamiento | Eso no estaba en mi matriz de pagos. | IGUAL |
| NASH_MANEJA_CHOQUE_2 | NASH | pensamiento | Nota mental: los rieles no negocian. | IGUAL |
| NASH_MANEJA_APURA | NASH | pensamiento | Diez y veinte. Si llego tarde, Lourdes me lo cobra con intereses. | IGUAL (coincide con el plazo de 10:30) |
| NASH_MANEJA_QTE_OK | NASH | pensamiento | ¡Eso! La velocidad es el único recurso que hoy me sobra. | IGUAL |
| NASH_MANEJA_QTE_FAIL | NASH | pensamiento | La prisa no siempre paga. Llegaré… entero, que ya es bastante. | IGUAL |
| NASH_MANEJA_LLEGADA_01 | NASH | pensamiento | Llegué. El vehículo… digamos que mañana lo devuelvo. | IGUAL |
| NASH_MANEJA_LLEGADA_02 | NASH | pensamiento | Ahora sí: la negociación. Esa no se maneja a lo loco. | IGUAL |

### CHEAT_LLAMADA_LUCIA (código CAFECONLUCIA, tras el final verdadero)
Solo cambia la 02 por la regla del porcentaje. Las demás ya funcionan y cierran bien con END_VERDADERO_03/04 (el "tú" de Lucía, el "no llegues tarde" como guiño a la rama tarde).

| LineId | Hablante | Tipo | Texto nuevo | Estado |
|---|---|---|---|---|
| CHEAT_LLAMADA_LUCIA_01 | LUCIA | normal | ¿Ya te vas, Nash? Pensé que los economistas se quedaban a ver los resultados. | IGUAL |
| CHEAT_LLAMADA_LUCIA_02 | NASH | normal | Los resultados ya los vi. Ocho por ciento de aumento y dos años de paz. | CAMBIA |
| CHEAT_LLAMADA_LUCIA_03 a _11 | — | — | sin cambios | IGUAL |

---

## I. NOTAS DE INTEGRACIÓN (lo que no es solo texto)
1. **Las ramas _TARDE de la sala necesitan código.** El juego solo busca `<nodo>_TARDE` en nodos `Interactable` (terminal y lobby). SALA_01 y SALA_LUCIA los encadena `paragsha_level.gd` (líneas ~14-16, 316, 357). Hay que elegir `SALA_01_TARDE` / `SALA_LUCIA_TARDE` allí si el flag `LlegoTarde` está activo. Hoy ese flag se escribe y nada lo lee.
2. **Reloj.** Hoy arranca 9:20 p.m. y medianoche = 160 min de juego = 30 min reales con control. Con 8:00 p.m., recalibrar: una conducción limpia llega con margen antes de las 10:30 y perder tiempo (choques, QTE fallado, desvíos) puede pasar el plazo. Revisar también TAXI_APURA (rojo desde 10:20) y el aviso de HUD.
3. **Tarjeta INTRO_00** hoy dice "A las 6:00 a.m. empieza la huelga" y reloj 9:20; pasa a 8:00 p.m. y 10:30 (ver sección A).
4. **END_VERDADERO_FIN `screenText`** hoy trae "Mejora de Pareto: 122 / 73 · +5 de valor social". v2 lo cambia a una frase humana; los pagos 122/73 se conservan en la tabla `endings` (columnas Empresa / Trabajadores) y en la pantalla ¿VALIÓ LA PENA?.
5. **`translation` de SALA_VISION y SALA_PROPUESTA** hoy llevan cifras (55/70, 122/73); v2 las reemplaza por texto sin cifras.
6. **Archivos sobrantes:** borrar de `Tools/out/VO/` y del `manifest.json`: TAXI_CHOQUE_1_02, TAXI_CHOQUE_2_02, TAXI_LLEGADA_04, y también TAXI_CHOQUE_1_01 al quitar ese nodo.
7. **Voces compartidas:** TERM_REGRESA_1_01, TERM_REGRESA_2_01, TERM_PASAJE_1_01 y TERM_PASAJE_2_01 hoy comparten el mismo audio (misma huella). Al dar a cada una su texto propio, cada una necesita su .wav.
8. **Nodos que siguen provisionales** (`_placeholder`): INTRO_LLAMADA_LUCIA y PASCO_*. Quitar la marca al aplicar v2.

---

## Resumen para la regeneración de voces
- Líneas que cambian o son nuevas: todas las marcadas CAMBIA o NUEVA.
- No se regeneran: las marcadas IGUAL.
- Líneas nuevas: TAXI_CHICHA_03, SALA_01_TARDE_01/02/03, SALA_LUCIA_03B, SALA_LUCIA_TARDE_01/02/03/04, END_VERDADERO_SELLO_01, END_VERDADERO_04.
- Cambios de hablante: TERM_REGRESA_1_01 y TERM_REGRESA_2_01 pasan de NASH a WILMER.
- Eliminado: TAXI_CHOQUE_1 (nodo y línea).
- Reloj: arranca a las 8:00 p.m.; recalibrar para que una conducción limpia llegue con margen antes de las 10:30 y que perder tiempo (choques, QTE fallado, desvíos) pueda pasar el plazo.
- TERM_JALADORES_NE_01 ahora necesita voz.
- De la sección H (líneas ya existentes): CAMBIAN NASH_NO_PELEA_01, NASH_MANEJA_RADIO, NASH_MANEJA_TRAFICO_1, NASH_MANEJA_TRAFICO_2 y CHEAT_LLAMADA_LUCIA_02. El resto no se regenera.
- Por la regla del porcentaje cambian también PASCO_VERDADERO_02, PASCO_PAZFRIA_02 y PASCO_ORGULLO_02 (ya marcadas CAMBIA).
- Antes de generar, Claude Code debe reportar el total de caracteres a regenerar.
