## The map of Iraq between valleys: a floating slab of cut stone. Turquoise
## spreads around revitalized cities and the rivers fill again.
class_name CountryMap
extends RefCounted

const LON0 := 38.79
const LAT1 := 37.38
const KX := 0.84 # cos(33°)
## Size of a facet and reach of a revitalized city, in degrees.
const FACET := 0.27
const REACH := 0.8

const SAND := [Color("e6c796"), Color("dcb67f"), Color("efd8ae")]
const STONE := Color("b9b3a6")
const LIVE := [Color("2fa58c"), Color("48b894"), Color("8acca0")]
const BED := Color("b98d55")

var screen: Vector2
var deg: float
var origin: Vector2
var _mesh: ArrayMesh
var _outline := PackedVector2Array()
var _healed := []


func _init(done: Array, seed: int, scr: Vector2) -> void:
	screen = Vector2(maxf(scr.x, 1.0), maxf(scr.y, 1.0))
	var size := Vector2((48.57 - LON0) * KX, LAT1 - 29.06)
	deg = minf(screen.x * 0.9 / size.x, screen.y * 0.86 / size.y)
	origin = (screen - size * deg) / 2.0 - Vector2(0, screen.y * 0.02)
	for i in Country.CITY_COUNT:
		if done[i]:
			_healed.append(_flat(Vector2(Country.CITIES[i][1], Country.CITIES[i][2])))
	_build(seed)


## Longitude/latitude to degrees on the page.
static func _flat(geo: Vector2) -> Vector2:
	return Vector2((geo.x - LON0) * KX, LAT1 - geo.y)


func to_screen(geo: Vector2) -> Vector2:
	return origin + _flat(geo) * deg


func city_screen(i: int) -> Vector2:
	return to_screen(Vector2(Country.CITIES[i][1], Country.CITIES[i][2]))


func stale(scr: Vector2) -> bool:
	return (screen - scr).length() > 1.0


## How alive the land is here: above 0 near a revitalized city.
func _life(p: Vector2, seed: int) -> float:
	var g := -1.0
	for c in _healed:
		g = maxf(g, 1.0 - p.distance_to(c) / REACH)
	return g + (Rng.fbm(p.x * 1.6, p.y * 1.6, seed + 3, 2) - 0.5) * 0.4


## The relief: gentle everywhere, mountains in the north-east.
static func _height(p: Vector2, seed: int) -> float:
	var ridge := clampf((p.x - 3.0 - p.y * 0.9) / 2.2, 0.0, 1.0)
	return Rng.value_noise(p.x * 1.7, p.y * 1.7, seed) * 0.16 + ridge * (0.15 + 0.75 * Rng.value_noise(p.x * 2.6 + 9.0, p.y * 2.6, seed + 1))


func _build(seed: int) -> void:
	var border := PackedVector2Array()
	for k in Country.BORDER.size():
		var a := _flat(Country.BORDER[k])
		var b := _flat(Country.BORDER[(k + 1) % Country.BORDER.size()])
		var n := maxi(int(a.distance_to(b) / 0.2), 1)
		for i in n:
			border.append(a.lerp(b, float(i) / n))
	var pts := border.duplicate()
	for j in 33:
		for i in 33:
			var p := Vector2(i + (0.5 if j % 2 else 0.0) + (Rng.hashf(i, j, 71) - 0.5) * 0.6, j + (Rng.hashf(i, j, 72) - 0.5) * 0.6) * FACET
			if not Geometry2D.is_point_in_polygon(p, border):
				continue
			var clear := true
			for b in border:
				if p.distance_to(b) < 0.12:
					clear = false
					break
			if clear:
				pts.append(p)

	var v := PackedVector2Array()
	var col := PackedColorArray()
	var put := func(q: Array, c: Color):
		for p in q:
			v.append(origin + p * deg)
			col.append(c)
	# The slab's sides: a gold band over lapis rock with a ragged foot.
	for k in border.size():
		var a := border[k]
		var b := border[(k + 1) % border.size()]
		var shade := 0.72 + 0.3 * clampf((b - a).normalized().x * -0.5 + 0.5, 0.0, 1.0) + 0.08 * Rng.hashf(k, 1, 73)
		var da := 0.34 + 0.16 * Rng.hashf(k, 2, 73)
		var db := 0.34 + 0.16 * Rng.hashf((k + 1) % border.size(), 2, 73)
		var g := Vector2(0, 0.13)
		for band in [[Vector2.ZERO, Vector2.ZERO, g, g, "dba93a"], [g, g, Vector2(0, da), Vector2(0, db), "2450b4"]]:
			var c := Color(band[4]).darkened(clampf(1.0 - shade, 0.0, 0.5))
			put.call([a + band[0], b + band[1], b + band[3], a + band[0], b + band[3], a + band[2]], c)
	# The top, facet by facet, lit from the upper right like the valleys.
	var sun := Vector3(0.45, -0.35, 0.82).normalized()
	var ids := Geometry2D.triangulate_delaunay(pts)
	for t in range(0, ids.size(), 3):
		var q := [pts[ids[t]], pts[ids[t + 1]], pts[ids[t + 2]]]
		var m: Vector2 = (q[0] + q[1] + q[2]) / 3.0
		if not Geometry2D.is_point_in_polygon(m, border):
			continue
		var h := []
		for p in q:
			h.append(Vector3(p.x, p.y, _height(p, seed)))
		var n: Vector3 = (h[1] - h[0]).cross(h[2] - h[0]).normalized()
		if n.z < 0.0:
			n = -n
		var r := Rng.hashf(t, 5, 74)
		var k := 0 if r < 0.55 else (1 if r < 0.8 else 2)
		var c: Color = SAND[k].lerp(STONE, clampf((h[0].z - 0.22) * 2.5, 0.0, 0.8))
		if _life(m, seed) > 0.0:
			c = LIVE[k]
		put.call(q, c.darkened(clampf((0.86 - n.dot(sun)) * 0.7, -0.1, 0.32)) if n.dot(sun) < 0.86 else c.lightened((n.dot(sun) - 0.86) * 0.9))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = col
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	for b in border:
		_outline.append(origin + b * deg)
	_outline.append(_outline[0])
	_find_rivers(seed)


var _dry := []
var _wet := []


## Split the rivers into dry and flowing runs, with softened bends.
func _find_rivers(seed: int) -> void:
	for r in [Country.TIGRIS, Country.EUPHRATES, Country.SHATT]:
		var pts := PackedVector2Array()
		for i in r.size() - 1:
			for k in 6:
				pts.append(_flat(r[i].lerp(r[i + 1], k / 6.0)))
		pts.append(_flat(r[r.size() - 1]))
		for _s in 4:
			var o := pts.duplicate()
			for i in range(1, pts.size() - 1):
				o[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) / 4.0
			pts = o
		var line := PackedVector2Array()
		for p in pts:
			line.append(origin + p * deg)
		_dry.append(line)
		var run := PackedVector2Array()
		for i in pts.size():
			if _life(pts[i], seed) > 0.0:
				run.append(line[i])
			else:
				if run.size() > 1:
					_wet.append(run)
				run = PackedVector2Array()
		if run.size() > 1:
			_wet.append(run)


## The city under the mouse, or -1.
func hovered(mouse: Vector2) -> int:
	for i in Country.CITY_COUNT:
		if mouse.distance_to(city_screen(i)) < screen.y * 0.032:
			return i
	return -1


func draw(ci: CanvasItem) -> void:
	ci.draw_mesh(_mesh, null)
	ci.draw_polyline(_outline, Color("f6e3b4"), maxf(deg * 0.025, 1.5), true)
	for l in _dry:
		ci.draw_polyline(l, BED, deg * 0.075, true)
	for l in _wet:
		ci.draw_polyline(l, Color("eaf6ff"), deg * 0.115, true)
	for l in _wet:
		ci.draw_polyline(l, Color("2458c4"), deg * 0.075, true)


## City markers: a leaf when revitalized, glowing blue when open, white otherwise;
## the hovered city's name above it.
func draw_markers(ci: CanvasItem, done: Array, time: float, hover: int) -> void:
	var u := screen.y / 180.0
	var open := Country.unlocked(done)
	for i in Country.CITY_COUNT:
		var p := city_screen(i)
		var pulse := 0.5 + 0.5 * sin(time * 1.8 + i)
		var r := u * 2.6 * (1.2 if hover == i else 1.0)
		if done[i]:
			ci.draw_circle(p, r * 1.35, Color(Icons.INK, 0.85), true, -1.0, true)
			ci.draw_circle(p, r * 1.18, Icons.PAPER, true, -1.0, true)
			Icons.draw(ci, "Leaf", p, r * 1.7)
		elif open[i]:
			ci.draw_circle(p, r * (2.3 + 0.5 * pulse), Color(0.2, 0.45, 0.95, 0.16 + 0.1 * pulse), true, -1.0, true)
			ci.draw_circle(p, r * 1.6, Color(0.9, 0.97, 1.0, 0.45 + 0.25 * pulse), true, -1.0, true)
			ci.draw_circle(p, r * 1.15, Icons.INK, true, -1.0, true)
			ci.draw_circle(p, r * 0.98, Color("3b82f0"), true, -1.0, true)
			ci.draw_circle(p - Vector2(r, r) * 0.3, r * 0.3, Icons.FOAM, true, -1.0, true)
		else:
			ci.draw_circle(p, r * 0.98, Color(Icons.INK, 0.6), true, -1.0, true)
			ci.draw_circle(p, r * 0.78, Color.WHITE, true, -1.0, true)
	if hover != -1:
		var p := city_screen(hover)
		var size := clampf(screen.y / 28.0, 16.0, 34.0)
		var name := Country.city_name(hover)
		var w := Gfx.text_width(name, size)
		var y := p.y - u * 7.0
		Gfx.rect(ci, p.x - w / 2.0 - size * 0.5, y - size * 1.05, w + size, size * 1.45, Color(Icons.INK, 0.85))
		Gfx.text(ci, name, p.x - w / 2.0, y, size, Icons.PAPER)
