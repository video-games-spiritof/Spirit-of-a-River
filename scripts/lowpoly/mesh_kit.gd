## Builds low-poly meshes from simple flat-shaded parts with painted vertices.
class_name MeshKit
extends RefCounted

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()

static var _icos := {}


## One triangle facing `out`.
func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	if n.dot(out) < 0.0:
		n = -n
	else:
		# Godot's front faces are clockwise.
		var t := b
		b = c
		c = t
	verts.append_array([a, b, c])
	normals.append_array([n, n, n])
	# A little variety from facet to facet.
	var k := 1.0 + (Rng.hashf(verts.size(), 5, 77) - 0.5) * 0.1
	var cc := Color(col.r * k, col.g * k, col.b * k)
	colors.append_array([cc, cc, cc])


## A thin sheet seen from both sides.
func sheet(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	tri(a, b, c, Vector3.UP, col)
	tri(a, b, c, Vector3.DOWN, col)


static func at(p: Vector3, scale := Vector3.ONE, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn) * Basis.from_scale(scale), p)


func _convex(tris: PackedVector3Array, xf: Transform3D, col: Color) -> void:
	for i in range(0, tris.size(), 3):
		var a := xf * tris[i]
		var b := xf * tris[i + 1]
		var c := xf * tris[i + 2]
		tri(a, b, c, (a + b + c) / 3.0 - xf.origin, col)


func box(size: Vector3, xf: Transform3D, col: Color) -> void:
	var h := size / 2.0
	var t := PackedVector3Array()
	for ax in 3:
		for s in [-1.0, 1.0]:
			var q := []
			for uv in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var v := Vector3.ZERO
				v[ax] = s * h[ax]
				v[(ax + 1) % 3] = uv[0] * h[(ax + 1) % 3]
				v[(ax + 2) % 3] = uv[1] * h[(ax + 2) % 3]
				q.append(v)
			t.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	_convex(t, xf, col)


## A cylinder or cone, centred on its middle.
func cyl(top: float, bottom: float, height: float, sides: int, xf: Transform3D, col: Color) -> void:
	var t := PackedVector3Array()
	var hh := height / 2.0
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var a0 := Vector3(cos(a) * bottom, -hh, sin(a) * bottom)
		var b0 := Vector3(cos(b) * bottom, -hh, sin(b) * bottom)
		var a1 := Vector3(cos(a) * top, hh, sin(a) * top)
		var b1 := Vector3(cos(b) * top, hh, sin(b) * top)
		t.append_array([a0, b0, b1, a0, b1, a1, a1, b1, Vector3(0, hh, 0), a0, b0, Vector3(0, -hh, 0)])
	_convex(t, xf, col)


static func _ico(detail: int) -> PackedVector3Array:
	if _icos.has(detail):
		return _icos[detail]
	var g := (1.0 + sqrt(5.0)) / 2.0
	var v := [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var t := PackedVector3Array()
	for i in f:
		t.append(v[i].normalized())
	for _d in detail:
		var o := PackedVector3Array()
		for i in range(0, t.size(), 3):
			var a := t[i]
			var b := t[i + 1]
			var c := t[i + 2]
			var ab := (a + b).normalized()
			var bc := (b + c).normalized()
			var ca := (c + a).normalized()
			o.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
		t = o
	_icos[detail] = t
	return t


## A cut stone or a ball of leaves; `rough` pushes its corners in and out.
func gem(r: float, detail: int, rough: float, xf: Transform3D, col: Color) -> void:
	var t := PackedVector3Array()
	var s := int(xf.origin.x * 70.0) * 31 + int(xf.origin.y * 70.0) * 17 + int(xf.origin.z * 70.0)
	for p in _ico(detail):
		var h := Rng.hashf(roundi(p.x * 50.0) * 3 + roundi(p.y * 50.0) * 101, roundi(p.z * 50.0), s)
		t.append(p * r * (1.0 + (h - 0.5) * 2.0 * rough))
	_convex(t, xf, col)


func build() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
