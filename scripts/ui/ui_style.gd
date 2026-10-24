class_name UiStyle
extends RefCounted
## Estilo común de la interfaz, fiel a reference/ui/ (hoja de estilo del HUD).
## Fuentes (assets/fonts/): Barlow (normal, SemiBold, Italic) para el texto y Barlow Condensed (SemiBold, Bold) para
## títulos, etiquetas y cifras. Los títulos grandes usan Pricedown si está en esa carpeta; si no, Barlow Condensed Bold.
## Los tamaños de la hoja son de un lienzo de 1920×1080; el proyecto es 1280×720, así que `px()` los reduce a 2/3.
## (No se guardan Resource en `static var`: ver CLAUDE.md §0.2. Las fuentes las cachea ResourceLoader.)

const FONT_DIR := "res://assets/fonts/"

## Acento de la interfaz nueva (UI Kit HUD): rojo #e51b32. ORANGE queda como alias para no tocar cada uso.
const ACCENT := Color("e51b32")
const ORANGE := ACCENT
const NAME_RED := Color("ff4d5e")  # nombre del hablante sobre fondo oscuro
const AMBER := Color("f2b84b")
const RED := ACCENT
const GREEN := Color("4cc46a")
const WHITE := Color("ffffff")
const TEXT_DIM := Color("b4b4bc")
const CAPTION := Color("a0a0aa")
const THOUGHT := Color("aab6d0")
const THOUGHT_NAME := Color("b4c0da")
const PANEL_BG := Color(0.059, 0.063, 0.086, 0.88)
const TRACK := Color(1, 1, 1, 0.12)
const SHADOW := Color(0, 0, 0, 0.85)

const DESIGN_SCALE := 2.0 / 3.0


## Tamaño de la hoja (lienzo 1920) a unidades del proyecto (1280).
static func px(design: float) -> int:
	return maxi(int(round(design * DESIGN_SCALE)), 1)


static func _load(file: String) -> Font:
	var path := FONT_DIR + file
	if ResourceLoader.exists(path):
		return load(path) as Font
	return null


## `spacing`: separación extra entre letras (en px del proyecto); sirve para las etiquetas en mayúsculas de la hoja.
static func _with_spacing(base: Font, spacing: float) -> Font:
	if base == null or spacing == 0.0:
		return base
	var variation := FontVariation.new()
	variation.base_font = base
	variation.spacing_glyph = int(round(spacing))
	return variation


static func body(spacing := 0.0) -> Font:
	return _with_spacing(_load("Barlow-Regular.ttf"), spacing)


static func semi(spacing := 0.0) -> Font:
	return _with_spacing(_load("Barlow-SemiBold.ttf"), spacing)


static func italic(spacing := 0.0) -> Font:
	return _with_spacing(_load("Barlow-Italic.ttf"), spacing)


static func cond_semi(spacing := 0.0) -> Font:
	return _with_spacing(_load("BarlowCondensed-SemiBold.ttf"), spacing)


static func cond_bold(spacing := 0.0) -> Font:
	return _with_spacing(_load("BarlowCondensed-Bold.ttf"), spacing)


## Fuente de los títulos: Pricedown si el archivo está en assets/fonts/ (cualquier .ttf/.otf cuyo nombre la contenga);
## mientras no esté, reemplazo temporal: Barlow Condensed Bold.
static func title(spacing := 0.0) -> Font:
	for file in DirAccess.get_files_at(FONT_DIR):
		var clean := file.trim_suffix(".import")
		if clean.to_lower().contains("pricedown") and clean.get_extension().to_lower() in ["ttf", "otf"]:
			var font := _load(clean)
			if font != null:
				return _with_spacing(font, spacing)
	return cond_bold(spacing)


## Aplica fuente, tamaño (ya en unidades del proyecto), color y contorno a un Label o Button.
static func style(control: Control, font: Font, size: int, color: Color, outline := 0, outline_color := SHADOW) -> void:
	if font != null:
		control.add_theme_font_override("font", font)
	control.add_theme_font_size_override("font_size", size)
	control.add_theme_color_override("font_color", color)
	control.add_theme_constant_override("outline_size", outline)
	control.add_theme_color_override("font_outline_color", outline_color)


## Caja plana: fondo, banda de color a la izquierda (opcional) y márgenes.
static func box(bg: Color, bar := Color(0, 0, 0, 0), bar_width := 0, margin := Vector4(10, 6, 10, 6)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bar
	sb.border_width_left = bar_width
	sb.content_margin_left = margin.x
	sb.content_margin_top = margin.y
	sb.content_margin_right = margin.z
	sb.content_margin_bottom = margin.w
	return sb


## Fuente por nombre ("title", "cond_bold", "cond_semi", "semi", "italic", "body"): para estilos definidos en datos.
static func named(kind: String, spacing := 0.0) -> Font:
	match kind:
		"title":
			return title(spacing)
		"cond_bold":
			return cond_bold(spacing)
		"cond_semi":
			return cond_semi(spacing)
		"semi":
			return semi(spacing)
		"italic":
			return italic(spacing)
	return body(spacing)


## Pricedown es mucho más ancha que Barlow Condensed: con ella los títulos grandes bajan de cuerpo para ocupar lo mismo.
static func title_px(size: int) -> int:
	return size if not has_title_font() else maxi(int(round(size * 0.74)), 1)


## ¿Hay un archivo Pricedown en assets/fonts/?
static func has_title_font() -> bool:
	for file in DirAccess.get_files_at(FONT_DIR):
		var clean := file.trim_suffix(".import")
		if clean.to_lower().contains("pricedown") and clean.get_extension().to_lower() in ["ttf", "otf"]:
			return true
	return false
