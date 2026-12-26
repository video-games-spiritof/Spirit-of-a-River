## Small faceted icons and signs, drawn as vectors so they stay sharp at any size.
class_name Icons
extends RefCounted

const INK := Color("14265c")
const PAPER := Color("fff6e0")
const GOLD := Color("f0c04c")
const RED := Color("d9412f")
const LAPIS := Color("3474d6")
const FOAM := Color("eaf6ff")


static func _poly(ci: CanvasItem, at: Vector2, s: float, pts: Array, col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(at + Vector2(p[0], p[1]) * s)
	ci.draw_colored_polygon(out, col)
	out.append(out[0])
	ci.draw_polyline(out, col, maxf(s * 0.03, 1.0), true)


## Draw icon `name` centred at `at`, about `s` wide.
static func draw(ci: CanvasItem, name: String, at: Vector2, s: float, alpha := 1.0, grey := false) -> void:
	var tone := func(hex: String) -> Color:
		var c := Color(hex)
		if grey:
			var v := c.get_luminance() * 0.55 + 0.25
			c = Color(v, v, v * 1.08)
		return Color(c, alpha)
	match name:
		"Drop":
			_poly(ci, at, s, [[0, -0.5], [0.32, 0.08], [0.24, 0.38], [0, 0.5], [-0.24, 0.38], [-0.32, 0.08]], tone.call("2f6cd8"))
			_poly(ci, at, s, [[0, -0.5], [0, 0.5], [-0.24, 0.38], [-0.32, 0.08]], tone.call("6aa5f2"))
			_poly(ci, at, s, [[0, 0.02], [0.24, 0.38], [0, 0.5]], tone.call("1a49b0"))
		"Leaf":
			_poly(ci, at, s, [[-0.42, 0.42], [-0.36, -0.06], [0.0, -0.36], [0.46, -0.44]], tone.call("5fd0ac"))
			_poly(ci, at, s, [[-0.42, 0.42], [0.46, -0.44], [0.36, 0.06], [0.04, 0.34]], tone.call("17907a"))
			ci.draw_line(at + Vector2(-0.5, 0.5) * s, at + Vector2(0.3, -0.28) * s, tone.call("0d5f6e"), s * 0.05, true)
		"Home":
			# The map: a folded sheet.
			_poly(ci, at, s, [[-0.48, -0.26], [-0.16, -0.4], [-0.16, 0.28], [-0.48, 0.42]], Color(PAPER, alpha))
			_poly(ci, at, s, [[-0.16, -0.4], [0.16, -0.26], [0.16, 0.42], [-0.16, 0.28]], Color(PAPER.darkened(0.2), alpha))
			_poly(ci, at, s, [[0.16, -0.26], [0.48, -0.4], [0.48, 0.28], [0.16, 0.42]], Color(PAPER, alpha))
			ci.draw_circle(at + Vector2(0.02, 0.0) * s, s * 0.09, Color(RED, alpha), true, -1.0, true)
		"Undo":
			ci.draw_arc(at + Vector2(0.04, 0.08) * s, s * 0.3, -PI * 0.75, PI * 0.6, 24, Color(PAPER, alpha), s * 0.13, true)
			_poly(ci, at, s, [[-0.46, -0.1], [-0.06, -0.42], [-0.02, 0.04]], Color(PAPER, alpha))


## Three stacked waves on a lapis plate: the waterfall sign. They fill from the bottom.
static func waves(ci: CanvasItem, cx: float, top: float, progress: float, time: float) -> void:
	var glow := 0.5 + 0.5 * sin(time * 2.0)
	var c := Vector2(cx, top + 5.0)
	var plate := []
	for p in [[-7, -9], [7, -9], [10, -6], [10, 6], [7, 9], [-7, 9], [-10, 6], [-10, -6]]:
		plate.append(p)
	_poly(ci, c, 1.0, plate, Color(INK, 0.82))
	var rim := PackedVector2Array()
	for p in plate + [plate[0]]:
		rim.append(c + Vector2(p[0], p[1]))
	ci.draw_polyline(rim, Color(GOLD, 0.6 + 0.4 * glow), 0.9, true)
	for k in 3:
		var filled := clampf(progress * 3.0 - (2 - k), 0.0, 1.0)
		var pts := PackedVector2Array()
		for x in 15:
			pts.append(c + Vector2(-7.0 + x, (k - 1) * 4.8 + sin(x * 0.9 + time * 2.0 + k) * 1.1))
		ci.draw_polyline(pts, PAPER, 1.5, true)
		var n := int(filled * 15.0)
		if n >= 2:
			ci.draw_polyline(pts.slice(0, n), Color("5fa2ff"), 1.9, true)


## A roman numeral (I to IV) centred at `c`.
static func numeral(ci: CanvasItem, n: int, c: Vector2, col: Color) -> void:
	var h := 4.2
	var x := -(minf(n, 3) - 1.0) * 1.8 if n < 4 else -2.8
	for k in (n if n < 4 else 1):
		var p := c + Vector2(x + k * 3.6, 0)
		ci.draw_line(p - Vector2(0, h), p + Vector2(0, h), col, 1.6, true)
		for s in [-1.0, 1.0]:
			ci.draw_line(p + Vector2(-1.4, h * s), p + Vector2(1.4, h * s), col, 1.1, true)
	if n == 4:
		ci.draw_polyline(PackedVector2Array([c + Vector2(-0.6, -h), c + Vector2(2.0, h), c + Vector2(4.6, -h)]), col, 1.5, true)
