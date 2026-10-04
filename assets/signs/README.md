# assets/signs

Carteles hechos a mano de las protestas (la garita y la plaza bajo el ventanal de la sala): cartón con letra irregular,
bordes rotos y cinta, sostenido en alto con un palo. Cada texto sale **seco** (`SIGN_<ID>.png`) y **mojado por la lluvia**
(`SIGN_<ID>_WET.png`: más oscuro, con manchas, tinta que chorrea y brillo). Unos pocos mineros los llevan, no todos.

Los textos están en `Content/Data/Dialogues.json` (`protestSigns`: `id` + `text`):

| ID | Texto |
|---|---|
| `PARAMOS` | 8 % O PARAMOS |
| `SIN_MINEROS` | SIN MINEROS NO HAY MINA |
| `PULMONES` | NUESTROS PULMONES NO SON GRATIS |
| `RESPETO` | RESPETO AL MINERO |
| `JUSTICIA` | ¡JUSTICIA SALARIAL! |

Las imágenes son **placeholder generado**: `python Tools/make_signs.py` las dibuja con Pillow (letra irregular, reproducible) y
después hay que importarlas (`Godot --headless --path . --import`). Para poner arte real basta reemplazar el PNG con el
mismo nombre (512×384, con transparencia en el borde roto). Para agregar un cartel, súmalo a `protestSigns` y vuelve a
correr el script; si falta la textura de un cartel, sale cartón liso con el texto escrito encima.
