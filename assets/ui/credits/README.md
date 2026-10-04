# assets/ui/credits

Imágenes de los créditos finales (PNG, JPG o WebP). Se muestran **en orden alfabético** (`01_...`, `02_...`), una tras otra con fundido
y un zoom lento, y al final aparece la tarjeta con los créditos de texto (`CREDITS` en `Content/Data/Dialogues.json`).
**Si la carpeta está vacía** solo se ve la tarjeta de texto.

Tiempos (en el JSON, nodo `CREDITS.credits`): `secondsPerImage` (4 s por imagen), `fade` (1 s), `endCard` (6 s).
Mantener ESPACIO 1 s salta los créditos.
