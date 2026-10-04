extends Resource
## Tiempos de la intro, en segundos. Se editan en el Inspector de Godot (doble clic en
## Content/Data/intro_timings.tres) o a mano en ese archivo; dev/estimate_runtime.py también lo lee.
##
## Línea de tiempo:  negro -> 3 tarjetas de texto -> fundido lento al interior del auto -> radio (INTRO_01)
## -> llamada de Lucía -> el auto frena y llega -> fundido a negro -> terminal (estilo Resident Evil 4): un auto negro viejo
## llega bajo la lluvia, Nash baja, el auto se va y aparece el título del juego.

@export_group("Pantalla negra y textos")
## Negro total antes del primer texto.
@export var black_hold := 1.0
@export var card_fade_in := 0.8
@export var card_hold := 1.2
@export var card_fade_out := 0.8
## Negro entre un texto y el siguiente.
@export var card_gap := 0.3
## Pausa de la tarjeta larga ("A las 6:00 a.m. empieza la huelga minera...", estilo "body").
@export var long_card_hold := 3.6
## Negro después de la última tarjeta, antes del fundido al auto.
@export var after_cards_black := 0.8

@export_group("Interior del auto")
## Fundido lento de negro al interior del auto.
@export var interior_fade_in := 3.5
## Tiempo que se ve el auto antes de que hable la radio.
@export var interior_settle := 1.0
## Velocidad del auto (m/s): ritmo al que pasan las luces de la ciudad.
@export var car_speed := 11.0
@export var arrival_brake := 3.0
@export var arrival_hold := 0.5
@export var arrival_fade_out := 1.2

@export_group("Terminal: llega el auto, Nash baja y título")
## Fundido de negro a la escena del terminal.
@export var terminal_fade_in := 1.2
## El auto negro entra al terminal y frena (desde que se funde la imagen).
@export var car_arrive_seconds := 4.5
## Pausa con el auto parado antes de abrir la puerta, y lo que tarda la puerta en abrirse.
@export var door_pause := 0.7
@export var door_open_seconds := 0.6
## Lo que tarda Nash en bajar y caminar hasta su lugar; el auto arranca (en reversa) cuando Nash ya se alejó.
@export var nash_exit_seconds := 3.0
@export var car_leave_delay := 1.0
@export var car_leave_seconds := 4.0
@export var title_delay := 0.6
@export var title_fade_in := 1.4
@export var title_hold := 2.6
@export var title_fade_out := 1.4

@export_group("Audio (assets/audio/intro.ogg)")
## Cuánto tarda en apagarse el tema cuando la radio lo corta (o al saltar la intro).
@export var intro_audio_fade_out := 1.5
@export var intro_audio_volume_db := -3.0
