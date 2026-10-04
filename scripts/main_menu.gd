extends Control
## Menú principal: JUGAR / SALIR.

@onready var _play: Button = %PlayButton
@onready var _quit: Button = %QuitButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameFlow.set_hud_visible(false)
	MusicManager.play_for("menu")  # sin archivo en assets/audio/music/: silencio
	_play.pressed.connect(GameFlow.start_new_game)
	_quit.pressed.connect(get_tree().quit)
	_play.grab_focus()
