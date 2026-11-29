## Drawing helpers: sprites by name (one PNG each in assets/sprites), the
## isometric projection, palette colours and a few shapes Godot lacks.
class_name Gfx
extends RefCounted

const SPRITES := "res://assets/sprites/"

# Isometric view: x and y on the ground become a diamond; ISO_K scales it.
const ISO_K := 0.5
## Room above the island for tall things, and the depth of its cliff.
const ISO_TOP := 44.0
const ISO_DEPTH := 30.0

## Palette (DawnBringer 32) by the letters the sprites were drawn with.
const PAL := {
	"s": Color8(0xd9, 0xa0, 0x66), "S": Color8(0xee, 0xc3, 0x9a), "B": Color8(0x8f, 0x56, 0x3b),
	"b": Color8(0x66, 0x39, 0x31), "K": Color8(0x45, 0x28, 0x3c), "G": Color8(0x6a, 0xbe, 0x30),
	"g": Color8(0x99, 0xe5, 0x50), "D": Color8(0x37, 0x94, 0x6e), "d": Color8(0x4b, 0x69, 0x2f),
	"W": Color8(0x63, 0x9b, 0xff), "w": Color8(0x5f, 0xcd, 0xe4), "l": Color8(0x5b, 0x6e, 0xe1),
	"f": Color8(0xcb, 0xdb, 0xfc), "R": Color8(0x84, 0x7e, 0x87), "r": Color8(0x9b, 0xad, 0xb7),
	"e": Color8(0x8a, 0x6f, 0x30), "E": Color8(0x52, 0x4b, 0x24), "q": Color8(0x59, 0x56, 0x52),
	"x": Color8(0x69, 0x6a, 0x6a),
}

static var _cache := {}


static func c(ch: String) -> Color:
	return PAL[ch]


static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		var path := SPRITES + name + ".png"
		var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if t == null:
			push_warning("Missing sprite " + path)
			var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			t = ImageTexture.create_from_image(img)
		_cache[name] = t
	return _cache[name]


static func size(name: String) -> Vector2:
	return tex(name).get_size()


## Top-left at (x, y), pixel-snapped.
static func spr(ci: CanvasItem, name: String, x: float, y: float, flip := false, col := Color.WHITE) -> void:
	var t := tex(name)
	var s := t.get_size()
	_part(ci, t, Rect2(roundf(x), roundf(y), s.x, s.y), Rect2(Vector2.ZERO, s), flip, col)


## Draw part of a texture, mirrored left-right if `flip` (the source rows stay put).
static func _part(ci: CanvasItem, t: Texture2D, dst: Rect2, src: Rect2, flip: bool, col: Color) -> void:
	if flip:
		ci.draw_set_transform(Vector2(2.0 * dst.position.x + dst.size.x, 0), 0.0, Vector2(-1, 1))
		ci.draw_texture_rect_region(t, dst, src, col)
		ci.draw_set_transform(Vector2.ZERO)
	else:
		ci.draw_texture_rect_region(t, dst, src, col)


## Scaled up (screen-space UI).
static func spr_scaled(ci: CanvasItem, name: String, x: float, y: float, scale: float, col := Color.WHITE) -> void:
	var t := tex(name)
	ci.draw_texture_rect(t, Rect2(roundf(x), roundf(y), t.get_width() * scale, t.get_height() * scale), false, col)


## Anchored at its bottom-centre.
static func foot(ci: CanvasItem, name: String, x: float, y: float, flip := false, col := Color.WHITE) -> void:
	var s := size(name)
	spr(ci, name, x - floorf(s.x / 2.0), y - s.y, flip, col)


## Bottom-centre anchored, with the upper part shifted by `dx` pixels (the
## bottom `keep` rows stay put): pixel-crisp wind sway.
static func foot_sway(ci: CanvasItem, name: String, x: float, y: float, flip: bool, col: Color, dx: float, keep: float) -> void:
	var t := tex(name)
	var s := t.get_size()
	var x0 := roundf(x - floorf(s.x / 2.0))
	var y0 := roundf(y - s.y)
	var top := s.y - keep
	_part(ci, t, Rect2(x0 + dx, y0, s.x, top), Rect2(0, 0, s.x, top), flip, col)
	_part(ci, t, Rect2(x0, y0 + top, s.x, keep), Rect2(0, top, s.x, keep), flip, col)


# --- Isometric projection -----------------------------------------------------
## Size of a stage's iso canvas in pixels.
static func canvas() -> Vector2:
	var span := (World.W + World.H) * World.TILE * ISO_K
	return Vector2(span, span * 0.5 + ISO_TOP + ISO_DEPTH)


static func _origin() -> Vector2:
	return Vector2(World.H * World.TILE * ISO_K, ISO_TOP)


## World pixels → iso canvas pixels.
static func iso(p: Vector2) -> Vector2:
	return _origin() + Vector2((p.x - p.y) * ISO_K, (p.x + p.y) * ISO_K * 0.5)


## Iso canvas pixels → world pixels (on the ground plane).
static func uniso(q: Vector2) -> Vector2:
	var d := q - _origin()
	return Vector2((d.x + 2.0 * d.y) / (2.0 * ISO_K), (2.0 * d.y - d.x) / (2.0 * ISO_K))


# --- Shapes -------------------------------------------------------------------
static func quad(ci: CanvasItem, a: Vector2, b: Vector2, cc: Vector2, d: Vector2, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([a, b, cc, d]), col)


static func _ellipse_pts(cx: float, cy: float, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := clampi(int(maxf(rx, ry) * 2.0), 10, 40)
	for k in n:
		var a := TAU * k / n
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return pts


static func ellipse(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	if rx > 0.0 and ry > 0.0:
		ci.draw_colored_polygon(_ellipse_pts(cx, cy, rx, ry), col)


static func ellipse_lines(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var pts := _ellipse_pts(cx, cy, rx, ry)
	pts.append(pts[0])
	ci.draw_polyline(pts, col, 1.0)


## A ring from `r` outward to `r + thick` (like macroquad's draw_arc), starting
## at `from_deg` (0 = right, clockwise) and spanning `span_deg`.
static func arc(ci: CanvasItem, cx: float, cy: float, r: float, thick: float, col: Color, from_deg := 0.0, span_deg := 360.0) -> void:
	if span_deg <= 0.0:
		return
	var a0 := deg_to_rad(from_deg)
	ci.draw_arc(Vector2(cx, cy), r + thick / 2.0, a0, a0 + deg_to_rad(span_deg), 32, col, thick)


static func rect(ci: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	ci.draw_rect(Rect2(x, y, w, h), col)


static func rect_lines(ci: CanvasItem, x: float, y: float, w: float, h: float, width: float, col: Color) -> void:
	ci.draw_rect(Rect2(x + width / 2.0, y + width / 2.0, w - width, h - width), col, false, width)


# --- Text ---------------------------------------------------------------------
static func font() -> Font:
	return ThemeDB.fallback_font


static func text_width(t: String, size: float) -> float:
	return font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x


## Text with its baseline at y.
static func text(ci: CanvasItem, t: String, x: float, y: float, size: float, col: Color) -> void:
	ci.draw_string(font(), Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), col)


## Slow time-of-day tint: morning, noon, golden hour, dusk (90 s each).
static func day_tint(time: float) -> Color:
	var keys := [Vector3(1.01, 0.98, 0.97), Vector3(1.0, 1.0, 1.0), Vector3(1.04, 0.98, 0.91), Vector3(0.94, 0.93, 1.02)]
	var t := fposmod(time / 90.0, 4.0)
	var i := int(t)
	var f := t - i
	f = f * f * (3.0 - 2.0 * f)
	var v: Vector3 = keys[i].lerp(keys[(i + 1) % 4], f)
	return Color(v.x, v.y, v.z, 1.0)
