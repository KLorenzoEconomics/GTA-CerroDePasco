extends Resource
## Ajustes de la música por escena. Se editan en el Inspector (Content/Data/music_settings.tres).

## Segundos que tarda en entrar el tema de la escena nueva.
@export var fade_in := 1.5
## Segundos que tarda en apagarse el tema anterior (también al cambiar de nivel).
@export var fade_out := 1.2
## Volumen del tema (dB).
@export var volume_db := -6.0
