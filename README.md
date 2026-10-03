# Grand Theory Auto: Cerro de Pasco

Misión única "Equilibrio a 4,338 metros" · Godot 4 (GDScript) · ver `CLAUDE.md` para el diseño completo.

## Jugar / abrir
- Abrir `project.godot` con Godot 4.7 (`E:\Godot`) y pulsar F5 (escena principal: `scenes/MainMenu.tscn`).
- Controles: WASD mover · ratón cámara · E interactuar · Q Visión de Equilibrio · Esc suelta el ratón · Espacio (QTE del taxi) · 1-3 o clic para elegir.
- Si va lento en la GPU integrada: `Godot --path . --rendering-method gl_compatibility`.
- Probar un nodo de diálogo suelto en el terminal: `Godot --path . res://scenes/Terminal.tscn -- --test-node=TERM_JALADORES`.

## Pruebas (headless)
```
Godot --headless --path . res://dev/Validate.tscn                          # compila todos los .gd
Godot --headless --path . res://tests/TestJaladores.tscn                   # diálogo TERM_JALADORES
Godot --headless --path . res://tests/TestJaladoresTrigger.tscn            # trigger automático en Terminal.tscn
Godot --headless --path . res://tests/TestChoices.tscn                     # elecciones con tiempo y termómetro
Godot --headless --path . --fixed-fps 60 res://tests/TestTaxiRide.tscn    # recorrido del taxi hasta PARAGSHA
```

## Escenas
`dev/build_scenes.gd` genera las escenas base (`Godot --headless --path . res://dev/Builder.tscn`). Sobrescribe `scenes/*.tscn`: no ejecutarlo después de editar escenas a mano.
