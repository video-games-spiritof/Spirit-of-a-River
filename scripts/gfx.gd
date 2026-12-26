## Drawing helpers: the isometric projection, a few shapes, text, and the day's tint.
class_name Gfx
extends RefCounted

# Isometric view: x and y on the ground become a diamond; ISO_K scales it.
const ISO_K := 0.5
## Room above the island for tall things, and the depth of its cliff.
const ISO_TOP := 44.0
const ISO_DEPTH := 30.0


# --- Isometric projection -----------------------------------------------------
## Size of a stage's iso canvas in canvas pixels.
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
static func ellipse_lines(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 21:
		pts.append(Vector2(cx + cos(TAU * k / 20.0) * rx, cy + sin(TAU * k / 20.0) * ry))
	ci.draw_polyline(pts, col, 0.6, true)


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
