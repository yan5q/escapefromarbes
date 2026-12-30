extends RefCounted
class_name PixelUI

## Shared UI kit: Geist Pixel Square text and nine-slice sprites from
## tools/gen_pixel_ui.py (sprites drawn at whole-number scales, nearest).

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"
const DIR := "res://assets/ui/pixel/"
## Font base size: font_size = BASE * scale gives crisp whole-pixel glyphs.
const BASE := 10
const C_TEXT := Color(0.93, 0.89, 0.8)
const C_DIM := Color(0.56, 0.53, 0.47)
## The one HUD accent, used by every menu and overlay: faded steel blue,
## the colour of a corridor fluorescent at 4:47.
const C_ACCENT := Color(0.44, 0.6, 0.68)
const C_INK := Color(0.04, 0.035, 0.05)

static var _font: FontFile


static func font() -> FontFile:
	if _font == null:
		_font = load(FONT_PATH) as FontFile
		if _font:
			# The window stretch is canvas_items, so text is rasterised at the real
			# window resolution: render Geist Pixel as a clean vector font.
			_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			_font.hinting = TextServer.HINTING_NONE
			_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _font


## UI scale step -> font size. Scale 1 is the small caption size.
const SIZES := [10, 13, 20, 28, 38, 48]


static func size(scale: int) -> int:
	return SIZES[clampi(scale, 0, SIZES.size() - 1)] if scale < SIZES.size() else BASE * scale


## Styles a Label / Button / RichTextLabel with the pixel font at `scale`.
static func style(c: Control, scale: int = 2, col: Color = C_TEXT, shadow: bool = true) -> void:
	var f := font()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if c is RichTextLabel:
		c.add_theme_font_override("normal_font", f)
		c.add_theme_font_size_override("normal_font_size", size(scale))
		c.add_theme_color_override("default_color", col)
	else:
		c.add_theme_font_override("font", f)
		c.add_theme_font_size_override("font_size", size(scale))
		c.add_theme_color_override("font_color", col)
	c.add_theme_constant_override("outline_size", 0)
	if shadow:
		c.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		c.add_theme_constant_override("shadow_offset_x", scale)
		c.add_theme_constant_override("shadow_offset_y", scale)
		c.add_theme_constant_override("shadow_outline_size", 0)
	if c is Label:
		(c as Label).add_theme_constant_override("line_spacing", scale * 2)


static func label(text: String, scale: int = 2, col: Color = C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style(l, scale, col)
	return l


static func tex(name: String) -> Texture2D:
	return load(DIR + name) as Texture2D


## Nine-slice box from one of the kit panels (sprites are pre-scaled x2, so
## the margin is 8 screen px). `pad` is the content padding in screen px.
static func stylebox(name: String = "panel.png", margin: int = 8,
		pad: Vector2 = Vector2(12, 8)) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(name)
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


## A NinePatchRect from a pre-scaled kit sprite.
static func patch(name: String, margin: int) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = tex(name)
	p.patch_margin_left = margin
	p.patch_margin_top = margin
	p.patch_margin_right = margin
	p.patch_margin_bottom = margin
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
