extends CanvasLayer
## QTE "¡MÁS RÁPIDO!": pulsar ESPACIO TRES VECES (tres pulsaciones sueltas; mantenerlo apretado no cuenta) dentro de
## `duration` s, sin carteles de controles. Éxito o fallo continúan.
## Mientras está activo ESPACIO es solo del QTE (GameFlow.qte_active): no pasa de línea ni salta.

signal finished(success: bool)

@export var duration := 2.0
@export var presses_needed := 3

var _presses := 0
var _active := false
var _elapsed := 0.0

@onready var _bar: ProgressBar = %QteBar
@onready var _label: Label = $Root/QteLabel

var _alert: PanelContainer


func _ready() -> void:
	visible = false
	_bar.max_value = presses_needed
	_style_alert()


## Aviso del HUD de conducción (reference/ui/ "HUD Conducción"): recuadro de borde rojo arriba al centro con el triángulo de
## advertencia y "¡MÁS RÁPIDO!", y debajo una barrita roja que se llena con cada pulsación.
func _style_alert() -> void:
	var holder := _label.get_parent() as Control
	_label.hide()
	_alert = PanelContainer.new()
	_alert.name = "Alert"
	_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert.anchor_left = 0.5
	_alert.anchor_right = 0.5
	_alert.offset_top = 34.0
	_alert.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.043, 0.05, 0.085, 0.86)
	frame.border_color = UiStyle.ACCENT
	frame.set_border_width_all(1)
	frame.content_margin_left = 20.0
	frame.content_margin_right = 22.0
	frame.content_margin_top = 7.0
	frame.content_margin_bottom = 7.0
	_alert.add_theme_stylebox_override("panel", frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert.add_child(row)
	var icon := UiIcon.new("warning", UiStyle.ACCENT, 24.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := Label.new()
	text.text = "¡MÁS RÁPIDO!"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(text, UiStyle.cond_bold(3.0), 34, UiStyle.WHITE, 0)
	row.add_child(text)
	holder.add_child(_alert)
	# la barra de pulsaciones: fina y roja, justo bajo el recuadro
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 0.0
	_bar.anchor_bottom = 0.0
	_bar.offset_left = -110.0
	_bar.offset_right = 110.0
	_bar.offset_top = 94.0
	_bar.offset_bottom = 100.0
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.ACCENT
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)


func start() -> void:
	_presses = 0
	_elapsed = 0.0
	_bar.value = 0
	_active = true
	visible = true
	GameFlow.qte_active = true
	Sfx.play("qte_start", -4.0)


## Corta el QTE sin resultado (el tramo manejable terminó).
func cancel() -> void:
	if _active:
		_active = false
		visible = false
		GameFlow.qte_active = false


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed >= duration:
		_finish(_presses >= presses_needed)


func _unhandled_input(event: InputEvent) -> void:
	# is_action_pressed(…, false): el eco de la tecla mantenida no suma; cada pulsación es una pulsación
	if _active and event.is_action_pressed("qte_press", false) and not event.is_echo():
		_presses += 1
		_bar.value = _presses
		Sfx.play("qte_press", -4.0, 1.0 + 0.12 * _presses)
		if _presses >= presses_needed:
			_finish(true)


func _finish(success: bool) -> void:
	_active = false
	visible = false
	GameFlow.qte_active = false
	Sfx.play("qte_ok" if success else "qte_fail", -4.0)
	finished.emit(success)
