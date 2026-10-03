# Grand Theory Auto: Cerro de Pasco

Misión única "Equilibrio a 4,338 metros" · Godot 4 (GDScript) · ver `CLAUDE.md` para el diseño completo.

## Jugar / abrir
- Abrir `project.godot` con Godot 4.7 (`E:\Godot`) y pulsar F5 (escena principal: `scenes/MainMenu.tscn`).
- Controles: WASD / flechas mover · ratón cámara · E interactuar · Q Visión de Equilibrio · Esc suelta el ratón ·
  Espacio (QTE del taxi) · 1-3 o clic para elegir. En el tramo manejable del taxi: W/S acelerar y frenar, A/D girar.
- Si va lento en la GPU integrada: `Godot --path . --rendering-method gl_compatibility`.
- Probar un nodo de diálogo suelto en el terminal: `Godot --path . res://scenes/Terminal.tscn -- --test-node=TERM_JALADORES`.
- Ver un epílogo suelto: `Godot --path . res://scenes/Dawn.tscn -- --ending=END_APAGADA` (END_VERDADERO, END_PAZFRIA, END_APAGADA, END_ORGULLO).

## Pruebas (headless)
Todas de una vez (10 pruebas; falla ante cualquier `ERROR` de script):
```
powershell -ExecutionPolicy Bypass -File dev\run_tests.ps1
```
O una por una (`Godot --headless --path . <escena>`; las del taxi llevan `--fixed-fps 60`):
```
res://dev/Validate.tscn                  compila todos los .gd
res://tests/TestJaladores.tscn           diálogo TERM_JALADORES
res://tests/TestJaladoresTrigger.tscn    trigger automático en Terminal.tscn
res://tests/TestIntroFlow.tscn           títulos -> locutor -> llamada de Lucía -> control al jugador
res://tests/TestChoices.tscn             elecciones con tiempo y panel LO QUE ESTÁ EN JUEGO
res://tests/TestUiFlow.tscn              retratos, llamada GTA, zoom del quiosco, traducción en la Visión
res://tests/TestSceneAssets.tscn         afiche/portada con textura, calzada del taxi, multitud de Paragsha
res://tests/TestEndings.tscn             los 4 epílogos, portada de periódico, ¿VALIÓ LA PENA?, créditos
res://tests/TestDrive.tscn               tramo manejable: controles, rieles, choques, tráfico en bucle, reincorporación
res://tests/TestTaxiRide.tscn            recorrido completo: llamada, 20 s al volante, Wilmer recupera, volquete, llegada
```

## Herramientas
- `Tools/generate_voices.py` — voces con ElevenLabs (`Tools/voices.json` para los voice_id).
- `Tools/make_placeholders.py` — retratos, afiche de Lucía y portadas de periódico **placeholder** (Pillow). Después: `Godot --headless --path . --import`.
- `python dev/estimate_runtime.py` — estima la duración de la ruta dorada desde `Dialogues.json`.
- `Godot --path . res://dev/Shots.tscn -- --shot=<nombre> --out=<carpeta>` — capturas con ventana real
  (`terminal`, `subtitles`, `call`, `stakes`, `zoom`, `drive`, `paragsha`, `dawn_VERDADERO|PAZFRIA|APAGADA|ORGULLO`, `worth`).

## Escenas
`dev/build_scenes.gd` genera las escenas base (`Godot --headless --path . res://dev/Builder.tscn`).
Sobrescribe `scenes/*.tscn`: no ejecutarlo después de editar escenas a mano en el editor.
Los `MultiMesh` se rellenan al arrancar (`route_dressing.gd`, `crowd_fill.gd`), no al construir: ver `CLAUDE.md` §0.2.
