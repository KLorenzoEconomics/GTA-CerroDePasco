extends RefCounted
## Escenas de UI nuevas de la iteración 3 (las llama dev/build_scenes.gd; `b` es ese constructor con los helpers):
## TitleCards (tarjetas de la intro y título del juego), SkipIndicator (anillo de ESPACIO mantenido) y Credits.

const SCRIPT_DIR := "res://scripts/"


static func build(b: Node) -> void:
	_title_cards(b)
	_skip_indicator(b)
	_credits(b)


static func _title_cards(b: Node) -> void:
	var root := CanvasLayer.new()
	root.name = "TitleCards"
	root.layer = 25
	root.set_script(load(SCRIPT_DIR + "ui/title_cards.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	b._ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)
	var box := VBoxContainer.new()
	box.name = "CardBox"
	b._unique(box)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -560.0
	box.offset_right = 560.0
	box.offset_top = -220.0
	box.offset_bottom = 220.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(box)
	var main := Label.new()
	main.name = "CardLabel"
	b._unique(main)
	main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(main)
	var sub := Label.new()
	sub.name = "CardSubLabel"
	b._unique(sub)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.visible = false
	box.add_child(sub)
	b._save(root, "res://scenes/ui/TitleCards.tscn")


static func _skip_indicator(b: Node) -> void:
	var root := CanvasLayer.new()
	root.name = "SkipIndicator"
	root.layer = 40
	root.set_script(load(SCRIPT_DIR + "ui/skip_indicator.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	b._ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)
	var ring := Control.new()  # el anillo se dibuja desde el script; sin texto
	ring.name = "Ring"
	b._unique(ring)
	ring.anchor_left = 1.0
	ring.anchor_right = 1.0
	ring.anchor_top = 1.0
	ring.anchor_bottom = 1.0
	ring.offset_left = -128.0
	ring.offset_right = -40.0
	ring.offset_top = -128.0
	ring.offset_bottom = -40.0
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(ring)
	b._save(root, "res://scenes/ui/SkipIndicator.tscn")


static func _credits(b: Node) -> void:
	var root := CanvasLayer.new()
	root.name = "Credits"
	root.layer = 35
	root.set_script(load(SCRIPT_DIR + "ui/credits.gd"))
	var ctl := Control.new()
	ctl.name = "CreditsRoot"
	b._unique(ctl)
	b._ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)
	var bg := ColorRect.new()
	bg.name = "Bg"
	b._ctl_full(bg)
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(bg)
	var image := TextureRect.new()
	image.name = "CreditsImage"
	b._unique(image)
	b._ctl_full(image)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(image)
	var shade := ColorRect.new()  # oscurece un poco la imagen para que el texto se lea
	shade.name = "Shade"
	b._ctl_full(shade)
	shade.color = Color(0, 0, 0, 0.25)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(shade)
	var card := VBoxContainer.new()
	card.name = "CreditsCard"
	b._unique(card)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -560.0
	card.offset_right = 560.0
	card.offset_top = -220.0
	card.offset_bottom = 220.0
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 18)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(card)
	b._save(root, "res://scenes/ui/Credits.tscn")
