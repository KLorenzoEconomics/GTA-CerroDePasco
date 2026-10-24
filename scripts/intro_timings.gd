extends Resource
## Tiempos de la intro, en segundos. Se editan en el Inspector de Godot (doble clic en
## Content/Data/intro_timings.tres) o a mano en ese archivo; dev/estimate_runtime.py también lo lee.
##
## El juego es corto: todo va rápido (la intro y la llegada suman ~40 s con las voces).
##
## Línea de tiempo:  negro -> 3 tarjetas de texto -> fundido al interior del auto (la radio entra a mitad del fundido) -> radio (INTRO_01)
## -> llamada de Lucía -> el auto frena y llega -> fundido a negro -> terminal (estilo Resident Evil 4): un auto negro viejo
## llega bajo la lluvia, Nash baja, el auto se va y aparece el título del juego.

@export_group("Pantalla negra y textos")
## Negro total antes del primer texto.
@export var black_hold := 0.3
@export var card_fade_in := 0.35
@export var card_hold := 0.7
@export var card_fade_out := 0.35
## Negro entre un texto y el siguiente.
@export var card_gap := 0.1
## Pausa de la tarjeta larga ("A las 6:00 a.m. empieza la huelga minera...", estilo "body").
@export var long_card_hold := 2.8
## Negro después de la última tarjeta, antes del fundido al auto.
@export var after_cards_black := 0.2

@export_group("Interior del auto")
## Fundido de negro al interior del auto.
@export var interior_fade_in := 1.4
## La radio (el locutor) entra a estos segundos de EMPEZAR el fundido: habla mientras la imagen todavía aparece.
@export var interior_settle := 0.5
## Velocidad del auto (m/s): ritmo al que pasan las luces de la ciudad.
@export var car_speed := 11.0
@export var arrival_brake := 1.6
@export var arrival_hold := 0.2
@export var arrival_fade_out := 0.6

@export_group("Terminal: llega el auto, Nash baja y título")
## Fundido de negro a la escena del terminal.
@export var terminal_fade_in := 0.7
## El auto negro entra al terminal y frena (desde que se funde la imagen).
@export var car_arrive_seconds := 2.8
## Pausa con el auto parado antes de abrir la puerta, y lo que tarda la puerta en abrirse.
@export var door_pause := 0.35
@export var door_open_seconds := 0.4
## Lo que tarda Nash en bajar y caminar hasta su lugar; el auto arranca (en reversa) cuando Nash ya se alejó.
@export var nash_exit_seconds := 2.2
@export var car_leave_delay := 0.5
@export var car_leave_seconds := 2.5
@export var title_delay := 0.2
@export var title_fade_in := 0.8
@export var title_hold := 1.7
@export var title_fade_out := 0.8

@export_group("Audio (assets/audio/intro.ogg)")
## Cuánto tarda en apagarse el tema cuando la radio lo corta (o al saltar la intro).
@export var intro_audio_fade_out := 0.8
@export var intro_audio_volume_db := -11.0
## Cuánto baja el tema (dB) cuando entra la radio del locutor y la llamada: sigue sonando por debajo.
@export var intro_audio_duck_db := -24.0
## Cuánto tarda en apagarse del todo desde que termina la intro: así se acaba justo cuando aparece el título en el terminal.
@export var intro_audio_tail := 9.0
## Efecto de entrada del tema: arranca bajito y apagado (filtro paso-bajo cerrado) y se abre y sube durante este tiempo.
@export var intro_audio_swell := 3.5
## Frecuencia (Hz) con la que arranca el filtro y a la que lo cierra el corte.
@export var intro_audio_open_hz := 600.0
## Efecto de corte (la radio lo interrumpe): el tema se apaga con el filtro cerrándose, el tono cayendo (como una cinta que se frena) y
## un chasquido de radio. Estos son el tono final (1 = sin cambio) y cuánto dura la caída.
@export var intro_audio_cut_pitch := 0.55
