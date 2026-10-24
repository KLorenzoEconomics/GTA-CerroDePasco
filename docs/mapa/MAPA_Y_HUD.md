# Mapa de Cerro Plomo y su HUD (especificación para implementar)

Referencia visual: `docs/mapa/mapa_cerro_de_pasco.svg` · Datos: `Content/Data/map.json` · Generador: `python Tools/make_map_concept.py`.
**La fuente única es `map.json`** (igual que `Dialogues.json`): el HUD lo lee, no hardcodea coordenadas.

## 1. Geografía (inspirada en la real, con nombres propios)

Como GTA con Los Santos: la forma de la ciudad sale de las fotos (`reference/ruta/1.png`, `reference/terminal/1.png`), pero **todos los nombres son inventados** para no depender de lugares ni marcas reales. Norte arriba, esquemático.

| Elemento | Nombre en el juego | En el mapa | En el juego |
|---|---|---|---|
| Ciudad | **Cerro Plomo** (4,338 m) | Título del mapa | — |
| Tajo | **Tajo La Esperanza** | Elipse de 12 bancos, **bloqueada** | `PitSite`, a la derecha de la calle |
| Autopista que rodea el tajo | **Carretera del Cobre** | Línea ámbar al oeste | Tramo B del taxi |
| Relaves | **Laguna Gris** | Lago al oeste de la carretera | Solo mapa |
| Centro histórico | **Casco Viejo** | Barrio al sureste | Terminal y Plaza |
| Plaza | **Plaza Los Mineros** | Marcador 4 | Epílogo (Dawn.tscn) |
| Terminal | **Terminal Altiplano** | Marcador 1 | Terminal.tscn |
| Avenida del arranque | **Av. La Veta** | Calle horizontal al sur | Tramo A (urbano) |
| Anillo | **Av. del Anillo** | Calle curva al este | Solo mapa |
| Barrios | **Pampa Roja** (suroeste), **Villa Escoria** (sur), **San Telmo** (este), **La Cruz** (noreste) | Casas encendidas | Cerros del fondo y la protesta |
| Empresa | **Cráter S.A.A.** y **Castillo de Lourdes** | Marcador 3 / torre | Paragsha.tscn |
| Salidas del mapa | "A Villa Arriba" (norte), "A la Costa" (suroeste) | Flechas en el borde | — |

Marcadores de misión (estilo GTA): **1** Terminal Altiplano → **2** El tajo y la subida → **3** Cráter S.A.A. → **4** Plaza Los Mineros (epílogo). Ruta roja con borde negro; lo recorrido se apaga a gris.

### Lugares de interés (iconos del radar y del mapa de pausa)

Definidos en `map.json` (`poi_kinds` y `pois`); cada uno tiene `id`, `kind`, `name` y `at`. Todos los nombres son inventados.

| Icono | Tipo (`kind`) | Lugares |
|---|---|---|
| Tijeras | `barberia` | Barbería El Filo (Casco Viejo), Barbería Don Lucho (Pampa Roja) |
| Bolsa con $ | `tienda24` | Minimarket Siempre 24/7 (Casco Viejo), Minimarket La Veta 24/7 (sur), Minimarket La Cruz 24/7 |
| Zapato de tacón | `club` | Club Terciopelo (este del Casco Viejo), Club Medianoche (Pampa Roja, oeste) |
| Escudo | `comisaria` | Comisaría Central de Cerro Plomo |
| Cruz médica | `hospital` | Hospital San Rafael (Pampa Roja, junto a la Carretera del Cobre) |
| Camiseta | `ropa` | Boutique Veta Fina (Casco Viejo), Modas El Altiplano (San Telmo) |
| Pistola | `armeria` | Armería El Cóndor (junto al Terminal) |

Reglas del HUD: en el radar solo se dibujan los de la zona cercana (círculo de 120 m), con el icono en un círculo del color de su tipo; en el mapa de pausa se ven todos y el jugador puede filtrarlos por tipo. Hoy son solo referencia del mapa: ninguno es jugable ni tiene escena; cuando se haga uno (tienda, barbería, hospital que cura), basta añadir su `scene` y `interaction` al registro en `map.json`.

Pendiente de coherencia: los textos del juego (`Dialogues.json`, título, epílogo "PASCO, 6:00 A.M.", titulares, rótulo pintado "Av. EL MINERO" en `route_landmarks.gd`, "Paragsha" en el código) siguen con los nombres reales. Si quieres el cambio completo, hay que renombrarlos a "Cerro Plomo" / "Av. La Veta" también (y regenerar voces y portadas afectadas).

## 2. Tres vistas (como GTA)

1. **Radar** (siempre visible, circular, abajo a la izquierda): recorte local alrededor del jugador.
   - A pie: Nash fijo al centro, el mapa gira con la cámara, norte con una "N" en el borde.
   - Manejando: escala más abierta (×2) y flecha del taxi; la ruta roja se ve por delante.
   - Fuera del radio, el marcador activo se pega al borde con un triángulo.
   - Tamaño 220 px a 1280 (`UiStyle.px()`), borde fino blanco, fondo `#0c141b`, ruta `UiStyle.ACCENT` (`#e51b32`).
2. **Mapa de pausa** (tecla **M**): el SVG completo, desplazable con ratón, leyenda a la derecha, marcador de posición, tecla para centrar en la misión. Pausa el juego **pero no** el `MissionClock` en cinemáticas (solo abre con control del jugador).
3. **Mapa de ubicación**: el cartel actual de abajo a la derecha ("EMPRESA ADMINISTRADORA – CRÁTER S.A.A.") se mantiene; ya existe en el HUD.

Conflictos con el HUD actual (`scripts/ui/hud.gd`): objetivo arriba a la izquierda, reloj arriba a la derecha, velocímetro abajo a la derecha. El radar va **abajo a la izquierda**; al manejar, los subtítulos (hoy abajo a la izquierda) se corren a la derecha del radar (~260 px).

## 3. Cómo se conecta al juego

- Nuevo autoload `MapData` (`scripts/autoload/map_data.gd`): carga `map.json`, expone `markers`, `route`, `pit`, `to_map(escena, posición_mundo) -> Vector2` usando `game_anchors`.
- Nuevo `Radar` (`scripts/ui/radar.gd`, `CanvasLayer` capa 6, entre HUD=5 y subtítulos=10): dibuja con `_draw()` (sin texturas pesadas); **precalcula una textura** del mapa una vez (no redibuja 1000 casas por fotograma: presupuesto Vega 11, §0.1).
- Nuevo `MapScreen` (`scripts/ui/map_screen.gd`, capa 22) para la vista de pausa; acción de input `map` (M) añadida en `GameFlow` y en `GameSettings` (pestaña BOTONES).
- El marcador activo sale de `GameFlow.state`: TERMINAL→M1, TAXI→M2→M3 (por `s` del `RoadModel`), PARAGSHA/NEGOTIATION→M3, EPILOGUE→M4. En INTRO, ENDING y créditos el radar se oculta.
- Posición del jugador: Terminal y Paragsha usan `game_anchors` (centro del mapa, centro del mundo, metros por unidad, norte = -Z); el Taxi usa la distancia de calle `s` interpolada sobre `route.points`.
- Las zonas de regreso (`return_zone.gd`) ya delimitan el mundo jugable: en el mapa son las zonas rayadas (`locked`).

## 4. Pruebas y límites

- `TestMapData`: el JSON carga, los 4 marcadores existen, `route.points` empieza en M1 y termina junto a M3, la elipse del tajo no contiene ningún marcador.
- `TestRadar`: con `s` = 0 / mitad / fin el marcador activo cambia 1 → 2 → 3; oculto en INTRO.
- Rendimiento: una sola textura del mapa (≤ 1024 px), radar con `SubViewport` desactivado (nada de 3D extra).
- Mantener consistencia: si cambia `route_builder.gd` o el terminal, regenerar `map.json` con el script y revisar los `game_anchors`.

## 5. Cómo extenderlo a mundo abierto (futuro)

`locked` define las zonas futuras: abrir una significa quitarla de la lista, añadir su escena en `game_anchors` y marcadores nuevos (hospital, parque El Minero, mercado). El diseño ya trae barrios con nombre para poder ponerles misiones secundarias sin rehacer el mapa.
