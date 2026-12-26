## One stage in 3D: a floating low-poly island seen by a fixed camera that
## matches the 2D isometric projection (Gfx.iso), so input, rings and signs line up.
## It only reads the game's state; the rules live in World, River and Life.
class_name Stage3D
extends Node3D

## Canvas pixels per unit (one unit = one cell) for the 2:1 view at 30 degrees.
const PX := 11.3137
## Hills beyond the back edges, outside the playable grid.
const MARGIN := 2.6
## Shore map texels per cell.
const RES := 4
const FAR := 1.5
const FLOW := 0.35
const N := 24
## The middle of the Tigris, along the back edge of Mosul.
const TIGRIS_Z := 1.1

const PALETTES := {
	World.Biome.MARSHES: ["9c8163", "8b7053", "b09676", "6b523d"],
	World.Biome.PLAINS: ["d9b680", "cfa56c", "e3c799", "a87c49"],
	World.Biome.DESERT: ["dfc79a", "d5b985", "e8d6b2", "b8925f"],
	World.Biome.MOUNTAINS: ["b9b3a6", "a9a297", "c9c4b8", "85796c"],
}
const MARSH_REEDS := [[-0.7, -0.5], [-0.2, -0.85], [0.5, -0.6], [0.85, 0.1], [0.35, 0.55], [-0.4, 0.45], [-0.9, 0.2], [0.05, -0.05], [0.6, 0.85], [-0.6, 0.9]]

var camera := Camera3D.new()
var _sun := DirectionalLight3D.new()
var _land := MeshInstance3D.new()
var _water := MeshInstance3D.new()
## Built with the stage: rocks, falls, plazas.
var _extras := []
## Falling water: [material, place it follows or null].
var _falls := []
var _actors := {}
var _land_mat := ShaderMaterial.new()
var _water_mat := ShaderMaterial.new()
var _prop_mat := ShaderMaterial.new()
var _clouds := []

var _stage: Valley.Stage
var _seed := 0
## Shore map, four floats per texel (see lapis.gdshaderinc).
var _shore := PackedFloat32Array()
var _shore_tex: ImageTexture
var _shore_key := 0
var _flow := 1.0
var _cells: ImageTexture
## Objects standing now: key -> [kind, position, yaw, size, birth].
var _items := {}
var _dying := []
var _multi := {}
var _critters := {}
var _slow := 0.0


func _init() -> void:
	_land_mat.shader = preload("res://shaders/land.gdshader")
	_water_mat.shader = preload("res://shaders/water.gdshader")
	_prop_mat.shader = preload("res://shaders/prop.gdshader")
	for p in [["live_a", "2fa58c"], ["live_b", "48b894"], ["live_c", "8acca0"], ["pale", "98c9a8"]]:
		_land_mat.set_shader_parameter(p[0], Color(p[1]))
	_paint_lapis(_water_mat)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 1.0
	camera.far = 110.0
	add_child(camera)
	_sun.light_color = Color("fff3da")
	_sun.light_energy = 0.7
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 100.0
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 2.0
	add_child(_sun)
	_sun.look_at_from_position(Vector3(9, 17, 3), Vector3.ZERO)
	for m in [_land, _water]:
		add_child(m)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.mesh = _water_mesh()
	_water.material_override = _water_mat
	for k in 3:
		var c := _instance("Cloud")
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_clouds.append(c)


static func _paint_lapis(m: ShaderMaterial) -> void:
	for p in [["deep", "1a49b0"], ["light", "3474d6"], ["foam", "eaf6ff"]]:
		m.set_shader_parameter(p[0], Color(p[1]))


func _instance(kind: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Props.mesh(kind)
	m.material_override = _prop_mat
	add_child(m)
	return m


# --- Per frame ----------------------------------------------------------------
## Show `stage`; `view` is the picture's size in canvas pixels, whose middle is
## the canvas's middle.
func show_stage(stage: Valley.Stage, view: Vector2, time: float, dt: float, actors := []) -> void:
	var fresh := stage != _stage
	if fresh:
		_stage = stage
		_rebuild(time)
	# Aim so that canvas pixels fall exactly where Gfx.iso puts them.
	var mid := Gfx.uniso(Gfx.canvas() / 2.0) / World.TILE
	var target := Vector3(mid.x, 0, mid.y)
	var back := Vector3(cos(PI / 6.0) * sqrt(0.5), sin(PI / 6.0), cos(PI / 6.0) * sqrt(0.5))
	camera.look_at_from_position(target + back * 50.0, target)
	camera.size = view.y / PX

	_flow = minf(_flow + dt / FLOW, 1.0)
	var key := hash(stage.river.water)
	if key != _shore_key:
		_shore_key = key
		_paint_streams(false)
	var eased := _flow * _flow * (3.0 - 2.0 * _flow)
	for m in [_land_mat, _water_mat]:
		m.set_shader_parameter("shore_mix", eased)
	_water_mat.set_shader_parameter("now", time)
	_prop_mat.set_shader_parameter("now", time)
	var fill := PackedFloat32Array()
	fill.resize(12)
	var tigris := 0
	for k in stage.world.sites.size():
		fill[k + 1] = stage.world.sites[k].progress()
		if stage.world.sites[k].kind == World.TIGRIS:
			tigris = k + 1
	_water_mat.set_shader_parameter("tigris", tigris)
	for f in _falls:
		f[0].set_shader_parameter("now", time)
		f[0].set_shader_parameter("progress", 1.0 if f[1] == null else f[1].progress())
	_water_mat.set_shader_parameter("fill", fill)

	_slow -= dt
	if _slow <= 0.0 or fresh:
		_slow = 0.1
		_paint_cells()
		_plant(time, fresh)
	_move_critters(time, dt)
	_move_actors(actors, time)
	for k in 3:
		var side: Array = [[-16.5, -7.0], [16.0, -7.5], [18.5, 4.0]][k]
		_clouds[k].position = target + camera.basis.x * (side[0] + sin(time * 0.05 + k * 2.0) * 0.8) + camera.basis.y * side[1] + camera.basis.z * 20.0


# --- Island -------------------------------------------------------------------
func _rebuild(time: float) -> void:
	var w := _stage.world
	_seed = w.seed & 0xFFFFFFFF
	var pal: Array = PALETTES[w.biome]
	for k in 4:
		_land_mat.set_shader_parameter(["dry_a", "dry_b", "dry_c", "bed"][k], Color(pal[k]))
	_items.clear()
	_dying.clear()
	for m in _multi.values():
		m.queue_free()
	_multi.clear()
	for c in _critters.values():
		for n in c.nodes:
			n.queue_free()
	_critters.clear()
	for n in _extras:
		n.queue_free()
	_extras.clear()
	_falls.clear()
	for a in _actors.values():
		a.queue_free()
	_actors.clear()
	_shore_tex = null
	_shore_key = hash(_stage.river.water)
	_paint_basins()
	_paint_streams(true)
	_cells = null
	_land.mesh = _land_mesh()
	_land.material_override = _land_mat
	_build_extras()


## Height of the land before any carving.
func _land_y(x: float, z: float) -> float:
	var y := Rng.value_noise(x * 0.5 + 9.0, z * 0.5 + 3.0, _seed) * 0.22 - 0.06
	# Hills rise behind the two back edges, with a gap where the spring flows in.
	var out := maxf(-x, -z)
	if out > 0.0:
		var rise := out / MARGIN
		var tall := 0.4 + 2.0 * Rng.value_noise(x * 0.33 + 40.0, z * 0.33 + 7.0, _seed) + 0.5 * clampf(1.0 - (x + z + 5.2) / 7.0, 0.0, 1.0)
		if _stage.world.biome == World.Biome.MOUNTAINS:
			tall *= 1.2
		for s in _sources():
			if x < 0.0:
				tall *= clampf(absf(z - s) / 1.6, 0.12, 1.0)
		y += rise * rise * (3.0 - 2.0 * rise) * tall
	return y


func _ground_y(x: float, z: float) -> float:
	var i := (clampi(int(z * RES), 0, N * RES - 1) * N * RES + clampi(int(x * RES), 0, N * RES - 1)) * 4
	return lerpf(-0.52, _land_y(x, z), smoothstep(0.28, 0.66, minf(_shore[i], _shore[i + 1])))


func _land_mesh() -> ArrayMesh:
	var n := 72
	var u := (N + MARGIN) / n
	var pts := PackedVector3Array()
	for j in n + 1:
		for i in n + 1:
			var edge := i == 0 or j == 0 or i == n or j == n
			var jx := 0.0 if edge else (Rng.hashf(i, j, 501) - 0.5) * 0.6
			var jz := 0.0 if edge else (Rng.hashf(i, j, 502) - 0.5) * 0.6
			var x := -MARGIN + (i + jx) * u
			var z := -MARGIN + (j + jz) * u
			pts.append(Vector3(x, _land_y(x, z), z))
	var v := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	for j in n:
		for i in n:
			var q := [j * (n + 1) + i, (j + 1) * (n + 1) + i, (j + 1) * (n + 1) + i + 1, j * (n + 1) + i + 1]
			var faces := [[0, 1, 3], [1, 2, 3]] if (i + j) % 2 else [[0, 1, 2], [0, 2, 3]]
			for f in 2:
				var a := pts[q[faces[f][0]]]
				var b := pts[q[faces[f][1]]]
				var c := pts[q[faces[f][2]]]
				var m := (a + b + c) / 3.0
				var r := Rng.hashf(i * 2 + f, j, 503)
				v.append_array([a, b, c])
				nor.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
				for _k in 3:
					uv.append(Vector2(m.x, m.z))
					uv2.append(Vector2(1.0, r))
					col.append(Color.WHITE)
	# The two front cliffs: a gold band over lapis rock with a ragged underside.
	var rim := []
	for i in n + 1:
		rim.append(pts[n * (n + 1) + i])
	for j in range(n - 1, -1, -1):
		rim.append(pts[j * (n + 1) + n])
	var bands := [[0.95, 0.0, "dba93a"], [2.0, 0.03, "2f62d0"], [3.0, 0.1, "2450b4"], [4.0, 0.24, "1c4099"]]
	var centre := Vector3(N / 2.0 - 1.3, 0, N / 2.0 - 1.3)
	var row := rim
	for b in bands.size():
		var next := []
		for i in rim.size():
			var p: Vector3 = rim[i]
			var wob := Rng.value_noise(i * 0.22 + b * 9.0, b * 3.1, _seed)
			var inset: float = bands[b][1] * (0.4 + 1.2 * wob)
			var q := p.lerp(centre, inset)
			q.y = -bands[b][0] - (0.0 if b == 0 else (wob - 0.4) * 0.45 * b + Rng.hashf(i, b, 504) * 0.22)
			next.append(q)
		for i in rim.size() - 1:
			var k := 0.92 + 0.16 * Rng.hashf(i, b, 505)
			var base := Color(bands[b][2])
			var cc := Color(base.r * k, base.g * k, base.b * k)
			for p in [[row[i], 1], [next[i], 0], [next[i + 1], 0], [row[i], 1], [next[i + 1], 0], [row[i + 1], 1]]:
				v.append(p[0])
				uv.append(Vector2.ZERO)
				uv2.append(Vector2(1.0 if b == 0 and p[1] == 1 else 0.0, -1.0))
				col.append(cc)
				nor.append(Vector3.BACK if i < n else Vector3.RIGHT)
		row = next
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	# Only used to offset shadows: the shader finds each facet's real normal.
	arr[Mesh.ARRAY_NORMAL] = nor
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _water_mesh() -> ArrayMesh:
	var n := 60
	var u := (N + 1.0) / n
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for j in n:
		for i in n:
			var p := [Vector3(i, 0, j), Vector3(i, 0, j + 1), Vector3(i + 1, 0, j + 1), Vector3(i + 1, 0, j)]
			for f in 2:
				var m := Vector3.ZERO
				for k in ([0, 1, 2] if f == 0 else [0, 2, 3]):
					var q: Vector3 = p[k] * u - Vector3(1, 0, 1)
					q.x = minf(q.x, N - 0.01)
					q.z = minf(q.z, N - 0.01)
					v.append(q)
					m += q / 3.0
				for _k in 3:
					uv.append(Vector2(m.x, m.z))
					uv2.append(Vector2(0, Rng.hashf(i * 2 + f, j, 506)))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# Vertices move in the shader.
	mesh.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(N + 1, 2, N + 1))
	return mesh


# --- Rocks, falls and buildings --------------------------------------------------------
## Rows (z) where water flows in from the hills on the left.
func _sources() -> Array:
	var out := []
	if _stage.world.source == World.Source.SPRING:
		out.append(World.cy(_stage.world.spring) + 0.5)
	if _stage.world.find_kind(World.TIGRIS) != null:
		out.append(TIGRIS_Z)
	return out


func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	add_child(m)
	_extras.append(m)
	return m


func _build_extras() -> void:
	var w := _stage.world
	var grey := w.biome == World.Biome.MOUNTAINS
	var rock := Color("a7acb8") if grey else Props.ROCK
	if w.source == World.Source.SPRING:
		_cascade(World.cy(w.spring) + 0.5, rock, null, 0.42)
	else:
		# The stage above pours down out of the sky.
		var p := _mid(w.spring)
		var path := PackedVector3Array()
		for i in 13:
			path.append(Vector3(p.x, 14.0 - i * 1.18, p.y))
		_ribbon(path, Vector3(0.36, 0, -0.36), null, 0.0, 0.0)
	for s in w.sites:
		var c: Vector2 = s.center()
		match s.kind:
			World.FALL:
				var right: bool = s.x + s.w == N
				var out := Vector3.RIGHT if right else Vector3.BACK
				var o := Vector3(N, 0, c.y) if right else Vector3(c.x, 0, N)
				var path := PackedVector3Array([o - out * 0.05 + Vector3(0, -0.17, 0), o + out * 0.22 + Vector3(0, -0.24, 0), o + out * 0.36 + Vector3(0, -0.7, 0)])
				for i in 9:
					path.append(o + out * 0.4 + Vector3(0, -1.5 - i * 2.2, 0))
				_ribbon(path, Vector3(0, 0, 0.74) if right else Vector3(0.74, 0, 0), s, 0.35, 1.0)
				var k := MeshKit.new()
				for side: float in [-1.0, 1.0]:
					var at := o - out * 0.45 + (Vector3(0, 0, 1.2) if right else Vector3(1.2, 0, 0)) * side
					k.gem(0.42, 1, 0.16, MeshKit.at(at + Vector3(0, 0.15, 0), Vector3(1, 0.95, 1)), rock)
					k.gem(0.24, 0, 0.1, MeshKit.at(at - out * 0.55 + Vector3(0, 0.1, 0)), rock.darkened(0.08))
				_add(k.build(), _prop_mat)
			World.TIGRIS:
				_cascade(TIGRIS_Z, rock, s, 0.6)
				_ribbon(PackedVector3Array([Vector3(23.95, -0.17, TIGRIS_Z), Vector3(24.22, -0.24, TIGRIS_Z), Vector3(24.36, -0.7, TIGRIS_Z), Vector3(24.4, -3, TIGRIS_Z), Vector3(24.4, -6, TIGRIS_Z), Vector3(24.4, -10, TIGRIS_Z), Vector3(24.4, -15, TIGRIS_Z), Vector3(24.4, -21, TIGRIS_Z)]), Vector3(0, 0, 0.6), s, 0.92, 1.0)
			World.TEMPLE:
				var o := Vector3(c.x, 0.12, c.y)
				_add(Props.mesh("Temple"), _prop_mat).position = o
				# Water: down the stair, then along each terrace.
				_ribbon(PackedVector3Array([o + Vector3(0, 1.7, 0.5), o + Vector3(0, 1.64, 0.62), o + Vector3(0, 1.1, 1.08), o + Vector3(0, 0.56, 1.54), o + Vector3(0, 0.03, 2.0)]), Vector3(0.24, 0, 0), s, 0.02, 0.45)
				for t in 3:
					var y: float = Props.TIERS[t][1] + 0.05
					var z: float = (Props.TIERS[t][0] + Props.TIERS[t + 1][0]) / 2.0 - 0.02
					var x: float = Props.TIERS[t][0] - 0.12
					for side: float in [-1.0, 1.0]:
						_ribbon(PackedVector3Array([o + Vector3(side * 0.4, y, z), o + Vector3(side * x, y, z)]), Vector3(0, 0, 0.09), s, 0.75 - t * 0.14, 0.85 - t * 0.14)
			World.SHRINE:
				_add(Props.mesh("Shrine"), _prop_mat).transform = Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(c.x, 0.02, c.y))
				_ribbon(PackedVector3Array([Vector3(c.x, 1.72, c.y), Vector3(c.x, 1.2, c.y), Vector3(c.x, 0.6, c.y), Vector3(c.x, -0.16, c.y)]), Vector3(0.24, 0, -0.24), s, 0.3, 0.9)
			_:
				if World.is_puzzle(s.kind):
					_add(Props.mesh("Stele"), _prop_mat).transform = Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(c.x, 0.02, c.y))


## Rocks on the left hills with water falling from them at row `z`.
func _cascade(z: float, rock: Color, site: World.Site, half: float) -> void:
	var k := MeshKit.new()
	var side := half + 0.53
	for r in [[-1.5, 0.75, -side, 0.85], [-1.6, 0.7, side, 0.8], [-2.0, 1.2, 0.0, 0.95], [-0.7, 0.2, -side, 0.42], [-0.6, 0.2, side - 0.05, 0.38]]:
		k.gem(r[3], 1, 0.15, MeshKit.at(Vector3(r[0], r[1], z + r[2]), Vector3(1, 1.05, 1.0 + maxf(half - 0.42, 0.0))), rock)
	_add(k.build(), _prop_mat)
	_ribbon(PackedVector3Array([Vector3(-1.5, 1.6, z), Vector3(-1.0, 1.5, z), Vector3(-0.72, 0.9, z), Vector3(-0.6, -0.14, z), Vector3(0.05, -0.15, z)]), Vector3(0, 0, half), site, 0.0, 0.06)


## A ribbon of falling water along `path`, `half` to each side. It appears as
## its place's progress goes from `from` to `to` (always there without a place).
func _ribbon(path: PackedVector3Array, half: Vector3, site: World.Site, from: float, to: float) -> void:
	const COLS := 6
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var along := 0.0
	for i in path.size() - 1:
		var next := along + path[i].distance_to(path[i + 1])
		var shows := lerpf(from, to, float(i) / (path.size() - 1))
		for j in COLS:
			var a := -1.0 + 2.0 * j / COLS
			var b := -1.0 + 2.0 * (j + 1) / COLS
			var r := Rng.hashf(j, i / 4, 507)
			for q in [[i, a], [i + 1, a], [i + 1, b], [i, a], [i + 1, b], [i, b]]:
				v.append(path[q[0]] + half * q[1])
				uv.append(Vector2(q[1], along if q[0] == i else next))
				uv2.append(Vector2(shows, r))
		along = next
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fall.gdshader")
	_paint_lapis(mat)
	_add(mesh, mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_falls.append([mat, site])


# --- Shore map ----------------------------------------------------------------
func _paint_basins() -> void:
	var n := N * RES
	_shore.resize(n * n * 4)
	_shore.fill(FAR)
	for i in n * n:
		_shore[i * 4 + 2] = 0.0
	for k in _stage.world.sites.size():
		var s: World.Site = _stage.world.sites[k]
		if not [World.POND, World.BASIN, World.MARSH, World.SHRINE, World.FALL, World.TIGRIS].has(s.kind):
			continue
		var c := s.center()
		var r := Vector2(s.w / 2.0 - 0.1, s.h / 2.0 - 0.1)
		if s.kind == World.SHRINE:
			r = Vector2(0.95, 0.95)
		for j in range(maxi(int((s.y - 2) * RES), 0), mini((s.y + s.h + 2) * RES, n)):
			for i in range(maxi(int((s.x - 2) * RES), 0), mini((s.x + s.w + 2) * RES, n)):
				var p := Vector2(i + 0.5, j + 0.5) / RES
				var e := (p - c) / r
				var d := (e.length() - 1.0) * minf(r.x, r.y)
				if s.kind == World.TIGRIS:
					# A wide bed from the hills to the island's right edge.
					d = absf(p.y - TIGRIS_Z - 0.05 * sin(p.x * 0.9)) - 0.6
				elif s.kind == World.FALL:
					# A short channel that opens on the island's edge.
					var edge := Vector2(N + 1, c.y) if s.x + s.w == N else Vector2(c.x, N + 1)
					d = p.distance_to(Geometry2D.get_closest_point_to_segment(p, c, edge)) - 0.74
				elif s.kind == World.MARSH:
					# Reed beds stand as islets between the channels.
					for m in range(0, MARSH_REEDS.size(), 2):
						var o := c + Vector2(MARSH_REEDS[m][0], MARSH_REEDS[m][1]) * r
						d = maxf(d, 0.42 - p.distance_to(o))
				var at := (j * n + i) * 4
				_shore[at + 1] = clampf(d + 0.45, 0.0, FAR)
				_shore[at + 2] = k + 1.0


## Redraw the streams, keeping the previous ones to blend from.
func _paint_streams(instant: bool) -> void:
	var n := N * RES
	var mix := _flow * _flow * (3.0 - 2.0 * _flow)
	for i in range(0, _shore.size(), 4):
		_shore[i + 3] = lerpf(_shore[i + 3], _shore[i], mix)
		_shore[i] = FAR
	var sp := _mid(_stage.world.spring)
	if _stage.world.source == World.Source.SPRING:
		_segment(Vector2(0.0, sp.y), sp)
	else:
		# The plunge pool under the fall from the stage above.
		_segment(sp, sp, 0.4)
	for b in _stage.river.branches:
		var pts := PackedVector2Array([_mid(b.origin)])
		for c in b.cells:
			pts.append(_mid(c))
		pts = _soften(pts)
		for i in range(1, pts.size()):
			_segment(pts[i - 1], pts[i])
	if instant:
		for i in range(0, _shore.size(), 4):
			_shore[i + 3] = _shore[i]
	_flow = 1.0 if instant else 0.0
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBAF, _shore.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	if _shore_tex == null:
		_shore_tex = ImageTexture.create_from_image(img)
		_land_mat.set_shader_parameter("shores", _shore_tex)
		_water_mat.set_shader_parameter("shores", _shore_tex)
	else:
		_shore_tex.update(img)


## Round the corners of a cell path into a meandering line.
static func _soften(pts: PackedVector2Array) -> PackedVector2Array:
	for _k in 3:
		var out := pts.duplicate()
		for i in range(1, pts.size() - 1):
			out[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) / 4.0
		pts = out
	return pts


static func _mid(i: int) -> Vector2:
	return Vector2(World.cx(i) + 0.5, World.cy(i) + 0.5)


## Stamp a stretch of water, `wide` cells wider than a stream on each side.
func _segment(a: Vector2, b: Vector2, wide := 0.0) -> void:
	var n := N * RES
	var lo := (a.min(b) - Vector2.ONE * (1.2 + wide)) * RES
	var hi := (a.max(b) + Vector2.ONE * (1.2 + wide)) * RES
	for j in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, n)):
		for i in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, n)):
			var p := Vector2(i + 0.5, j + 0.5) / RES
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) - wide
			var at := (j * n + i) * 4
			if d < _shore[at]:
				_shore[at] = maxf(d, 0.0)


func _paint_cells() -> void:
	var life := _stage.life
	var img := _stage.img
	for i in World.n():
		var g := life.green[i]
		if _stage.river.water[i]:
			g = 1.0 # the banks beside a stream are alive
		img.set_pixel(World.cx(i), World.cy(i), Color(clampf(g, 0, 1), clampf(life.lush[i], 0, 1), clampf(life.meadow[i], 0, 1), 1.0))
	if _cells == null:
		_cells = ImageTexture.create_from_image(img)
		_land_mat.set_shader_parameter("cells", _cells)
	else:
		_cells.update(img)


# --- Plants and stones -----------------------------------------------------------
## Compare what should stand now with what does: new things grow, old ones shrink.
func _plant(time: float, instant: bool) -> void:
	var want := _wanted()
	var dirty := {}
	for key in _items.keys():
		var it: Array = _items[key]
		if not want.has(key) or want[key][0] != it[0]:
			_dying.append([it, time])
			dirty[it[0]] = true
			_items.erase(key)
	for key in want:
		if not _items.has(key):
			var it: Array = want[key]
			it.append(-10.0 if instant else time + Rng.hashf(hash(key) & 0xFFFF, 1, 9) * 0.3)
			_items[key] = it
			dirty[it[0]] = true
	_dying = _dying.filter(func(d):
		if time - d[1] < 0.4 and not instant:
			return true
		dirty[d[0][0]] = true
		return false)
	if dirty.is_empty():
		return
	var lists := {}
	for kind in dirty:
		lists[kind] = []
	for it in _items.values():
		if lists.has(it[0]):
			lists[it[0]].append([it, 0.0])
	for d in _dying:
		if lists.has(d[0][0]):
			lists[d[0][0]].append(d)
	for kind in lists:
		_fill_multi(kind, lists[kind])


func _fill_multi(kind: String, list: Array) -> void:
	if not _multi.has(kind):
		var node := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = Props.mesh(kind)
		mm.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(N + 3, 8, N + 3))
		node.multimesh = mm
		node.material_override = _prop_mat
		if kind in ["Grass", "Lily", "LilyFlower", "Twigs"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_multi[kind] = node
	var m: MultiMesh = _multi[kind].multimesh
	m.instance_count = list.size()
	var sway: float = Props.SWAY.get(kind, 0.0)
	# Grey stone in the mountains.
	var tint := Color.WHITE
	if _stage.world.biome == World.Biome.MOUNTAINS and kind in ["Boulder", "Rock", "Stone"]:
		tint = Color(0.8, 0.9, 1.25)
	for k in list.size():
		var it: Array = list[k][0]
		m.set_instance_transform(k, Transform3D(Basis(Vector3.UP, it[2]).scaled(Vector3.ONE * it[3]), it[1]))
		m.set_instance_color(k, tint)
		m.set_instance_custom_data(k, Color(it[4], list[k][1], 1.0, sway))


## Everything that should stand on the island: key -> [kind, position, yaw, size].
func _wanted() -> Dictionary:
	var out := {}
	var w := _stage.world
	var life := _stage.life
	var river := _stage.river
	# With a `yaw`, the object stands exactly so; without one, it varies.
	var put := func(key, kind: String, x: float, z: float, size := 1.0, y := 99.0, yaw := 99.0):
		var h := Rng.hashf(hash(key) & 0xFFFFFF, 3, 11)
		out[key] = [kind, Vector3(x, (_ground_y(x, z) - 0.03) if y == 99.0 else y, z), h * TAU if yaw == 99.0 else yaw, size * ((0.88 + 0.24 * h) if yaw == 99.0 else 1.0)]

	for i in World.n():
		var x := World.cx(i)
		var y := World.cy(i)
		if w.rock[i]:
			var h := Rng.hashf(x, y, _seed + 41)
			put.call(i, "Boulder" if h < 0.7 else "Rock", x + 0.5, y + 0.5)
			continue
		if w.fountain[i]:
			var t := w.find_kind(World.TEMPLE)
			put.call(i, "FountainWet" if t != null and t.progress() > 0.78 else "Fountain", x + 0.5, y + 0.5, 1.0, _land_y(x + 0.5, y + 0.5), 0.0)
			continue
		if river.water[i] or w.occupied[i] or w.site_at[i] != World.NO_SITE or i == w.spring:
			continue
		var kind := _decor(i)
		if kind != "":
			put.call(i, kind, x + 0.5 + (life.h2[i] - 0.5) * 0.35, y + 0.5 + (life.h1[i] * 7.0 - floorf(life.h1[i] * 7.0) - 0.5) * 0.35)
		elif maxf(life.green[i], life.meadow[i]) > 0.7 and life.h2[i] < 0.5:
			put.call(i, "Grass", x + 0.25 + life.h2[i], y + 0.25 + life.h1[i] * 0.5)

	# The hills behind: pines and stones that wake with the land in front of them.
	for k in 46:
		var t := Rng.hashf(k, 1, _seed + 60) * (N + MARGIN) - MARGIN
		var o := -0.5 - Rng.hashf(k, 2, _seed + 60) * (MARGIN - 0.9)
		var x := t if k % 2 else o
		var z := o if k % 2 else t
		if x < 0.5 and _sources().any(func(s): return absf(z - s) < 2.0):
			continue
		var near := World.idx(clampi(int(x), 0, N - 1), clampi(int(z), 0, N - 1))
		var alive := life.green[near] > 0.5 or life.meadow[near] > 0.5 + 0.4 * life.h2[near]
		var kind := _hill_plant(k) if alive else "DeadTree"
		if k % 5 == 0:
			kind = "Boulder"
		elif not alive and k % 3:
			kind = "Twigs"
		put.call("hill%d" % k, kind, x, z, 1.05)

	if w.source == World.Source.POOL:
		var sp := _mid(w.spring)
		for n in 8:
			var a := n / 8.0 * TAU + 0.3
			put.call("pool%d" % n, "MossStone" if n % 3 else "Rock", sp.x + cos(a) * 1.12, sp.y + sin(a) * 1.12, 1.1)
	for k in w.sites.size():
		_site_decor(w.sites[k], k, put)
	return out


## Trees of the hills: pines, but palms and bushes over the desert dunes.
func _hill_plant(k: int) -> String:
	if _stage.world.biome == World.Biome.DESERT:
		return "Palm" if k % 3 == 0 else "Bush"
	return "Pine"


## The object on a free cell. Trees match Life's obstacles exactly.
func _decor(i: int) -> String:
	var w := _stage.world
	var life := _stage.life
	var h := life.h1[i]
	if life.green[i] < 0.4:
		if life.meadow[i] > 0.6:
			return ""
		match w.biome:
			World.Biome.MARSHES: return "Stalks" if h < 0.09 else ("DeadTree" if h > 0.985 else "")
			World.Biome.DESERT: return "Stone" if h < 0.03 else ("Twigs" if h < 0.05 else "")
			World.Biome.MOUNTAINS: return "Stone" if h < 0.06 else ("Rock" if h < 0.08 else "")
		return "Twigs" if h < 0.04 else ("Stump" if h < 0.06 else ("Stone" if h < 0.08 else ""))
	if life.green[i] <= 0.85:
		return ""
	var kind := life.green_decor(w, i, life.lush[i])
	if kind == "Tree" or kind == "Pine":
		if not w.tree[i]:
			return "Bush"
		# Date palms by the southern marshes, the plains and the desert.
		if kind == "Tree" and w.biome != World.Biome.MOUNTAINS and fmod(life.h2[i] * 13.0, 1.0) < 0.55:
			return "Palm"
	return kind


func _site_decor(s: World.Site, k: int, put: Callable) -> void:
	var c := s.center()
	var r := Vector2(s.w / 2.0, s.h / 2.0)
	var p := s.progress()
	var alive := s.is_alive()
	var id := "site%d_" % k
	match s.kind:
		World.POND:
			for n in 9:
				var a := n * 0.7 + 0.2
				put.call(id + str(n), ("Reeds" if n % 3 else "MossStone") if alive else "Stone", c.x + cos(a) * r.x * 1.05, c.y + sin(a) * r.y * 1.08, 0.9)
			if p > 0.7:
				put.call(id + "l0", "Lily", c.x - 0.6, c.y - 0.1, 1.0, -0.15)
				put.call(id + "l1", "LilyFlower", c.x + 0.45, c.y + 0.25, 1.0, -0.15)
				put.call(id + "l2", "Lily", c.x + 0.1, c.y - 0.35, 1.0, -0.15)
		World.BASIN:
			for n in 9:
				var a := n / 9.0 * TAU + 0.3
				put.call(id + str(n), "MossStone" if alive and n % 3 != 1 else "Stone", c.x + cos(a) * 1.0, c.y + sin(a) * 1.0, 1.35)
		World.GROVE:
			var spots := [[-0.8, -0.5], [0.8, -0.3], [0.0, 0.75]]
			for n in 3:
				var grown := p > (n + 1.0) / 4.0
				put.call(id + str(n), ("Pine" if n == 1 else "Tree") if grown else "DeadTree", c.x + spots[n][0], c.y + spots[n][1], 1.15)
		World.MEADOW:
			for n in 9:
				var grown := p > (n + 1.0) / 10.0
				put.call(id + str(n), "TallFlowers" if grown else "Stalks", c.x + (n % 3 - 1) * 0.95 + 0.2 * sin(n * 5.0), c.y + (n / 3 - 1) * 0.95 + 0.2 * cos(n * 3.0), 1.1)
		World.OLD_TREE:
			put.call(id + "t", "OldTreeBare", c.x, c.y)
			for n in 3:
				if p > 0.25 + n * 0.28:
					put.call(id + "t" + "c".repeat(n + 1), "Crown%d" % n, c.x, c.y)
		World.SHRINE:
			for n in 8:
				var a := n / 8.0 * TAU + 0.4
				put.call(id + str(n), ("MossStone" if n % 2 else "FlowerBush") if alive else "Stone", c.x + cos(a) * 1.25, c.y + sin(a) * 1.25)
			for f in Fauna.fountains(_stage.world, s):
				var q: Vector2 = f / World.TILE
				put.call(id + str(q), "FountainWet" if alive else "Fountain", q.x, q.y, 0.85, _land_y(q.x, q.y), 0.0)
		World.TEMPLE:
			# Hanging gardens: the terraces turn green one after the other.
			var n := 0
			for t in 3:
				var e: float = Props.TIERS[t][0] - 0.16
				for q in [[1.0, 0.9], [1.0, -0.9], [1.0, 0.0], [-0.9, 1.0], [0.75, 1.0], [-0.5, 1.0]]:
					n += 1
					if p > 0.4 + t * 0.15 + 0.02 * (n % 6):
						put.call(id + str(n), "Bush", c.x + q[0] * e, c.y + q[1] * e, 0.55, Props.TIERS[t][1] + 0.12)
		World.TIGRIS:
			for n in 26:
				var h := Rng.hashf(n, 3, 977)
				var x := 0.7 + n * 0.88 + h * 0.4
				if x < 23.3:
					var grown := p * N > x
					put.call(id + str(n), ("Reeds" if h < 0.4 else "TallReeds") if grown else "Stalks", x, 2.12 + h * 0.35)
		World.MARSH:
			for n in MARSH_REEDS.size():
				var grown := p > (n + 1.0) / (MARSH_REEDS.size() + 1.0)
				var kind := "Stalks" if not grown else ("Reeds" if n % 3 == 0 else "TallReeds")
				put.call(id + str(n), kind, c.x + MARSH_REEDS[n][0] * (r.x - 0.1), c.y + MARSH_REEDS[n][1] * (r.y - 0.1), 1.05)
			if alive:
				put.call(id + "l0", "Lily", c.x - 0.45, c.y + 0.1, 1.0, -0.15)
				put.call(id + "l1", "LilyFlower", c.x + 0.7, c.y - 0.1, 1.0, -0.15)


# --- Animals ------------------------------------------------------------------
const MODELS := {
	Fauna.FROG: "Frog", Fauna.DEER: "Deer", Fauna.BEAR: "Bear", Fauna.FOX: "Fox", Fauna.RABBIT: "Rabbit",
	Fauna.DUCK: "Duck", Fauna.PELICAN: "Pelican", Fauna.BUFFALO: "Buffalo", Fauna.FISH: "Fish",
	Fauna.HERON: "Heron", Fauna.WOLF: "Wolf",
	Fauna.BIRD: "Bird", Fauna.KINGFISHER: "Kingfisher", Fauna.DRAGONFLY: "Dragonfly", Fauna.BUTTERFLY: "Butterfly",
}
const FLYERS := [Fauna.BIRD, Fauna.KINGFISHER, Fauna.DRAGONFLY, Fauna.BUTTERFLY]
const SWIMMERS := [Fauna.DUCK, Fauna.PELICAN, Fauna.FISH]


func _move_critters(time: float, dt: float) -> void:
	for c in _stage.fauna.critters:
		if not MODELS.has(c.kind):
			continue
		var here := Vector2(c.x, c.y) / World.TILE
		var id: int = c.get_instance_id()
		if not _critters.has(id):
			var name: String = MODELS[c.kind]
			if c.kind == Fauna.BUTTERFLY and c.color == 1:
				name += "Pink"
			var nodes := []
			for part in (["Body", "Wings"] if c.kind in FLYERS else [""]):
				nodes.append(_instance(name + part))
			_critters[id] = {"nodes": nodes, "at": here, "yaw": c.phase, "born": time}
		var m: Dictionary = _critters[id]
		var step: Vector2 = here - m.at
		m.at = here
		var moving := step.length() > 0.002 * dt * 60.0
		if moving:
			m.yaw = lerp_angle(m.yaw, atan2(-step.y, step.x), minf(dt * 7.0, 1.0))
		var y: float = c.z / 9.8
		if c.kind in SWIMMERS:
			y = -0.17 + sin(time * 1.7 + c.phase) * 0.015
		elif c.kind in FLYERS:
			y += 0.5 if c.kind != Fauna.BIRD else 1.6
		else:
			y += _ground_y(here.x, here.y)
			if c.kind != Fauna.FROG and c.kind != Fauna.RABBIT and moving:
				y += absf(sin(time * 7.0 + c.phase)) * 0.04
		var size := clampf((time - m.born) / 0.8, 0.01, 1.0)
		for k in m.nodes.size():
			var flap := 1.0
			if k == 1:
				flap = sin(time * (9.0 if c.kind == Fauna.BIRD else 22.0) + c.phase) * 0.9 + 0.25
				flap = signf(flap) * maxf(absf(flap), 0.05)
			m.nodes[k].transform = Transform3D(Basis(Vector3.UP, m.yaw) * Basis.from_scale(Vector3(size, size * flap, size)), Vector3(here.x, y, here.y))


## The story's characters: they face each other, hop when they shout, and fade
## as they leave the island.
func _move_actors(actors: Array, time: float) -> void:
	for k in actors.size():
		var a: Story.Actor = actors[k]
		if not _actors.has(k):
			var m := _instance(a.sprite)
			m.material_override = _prop_mat.duplicate()
			_actors[k] = m
		var node: MeshInstance3D = _actors[k]
		var x := a.x / World.TILE
		var z := a.y / World.TILE
		# Facing right on screen, left, or walking off toward the front corner.
		var yaw := -PI / 4.0 if a.leaving else (-PI * 0.42 if a.flip else -PI * 0.08)
		var step := absf(sin(time * 8.0 + k)) * 0.05 if a.leaving else 0.0
		node.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, _ground_y(clampf(x, 0, N - 0.01), clampf(z, 0, N - 0.01)) + a.lift() / 9.8 + step, z))
		node.material_override.set_shader_parameter("fade", a.alpha)


# --- Marks over the picture (drawn in canvas pixels, at screen resolution) -----------
static func draw_marks(ci: CanvasItem, stage: Valley.Stage, time: float, show_exits: bool) -> void:
	var ink := Color(0.08, 0.15, 0.36)
	var t := float(World.TILE)
	for p in stage.fauna.particles:
		var a: float = 1.0 - p.life / p.max_life
		var q := Gfx.iso(Vector2(p.x, p.y))
		match p.kind:
			Fauna.P.RIPPLE:
				var r: float = 1.0 + p.life / p.max_life * 3.0
				Gfx.ellipse_lines(ci, q.x, q.y + 1.5, r, r * 0.5, Color(0.92, 0.97, 1.0, a * 0.5))
			Fauna.P.PETAL: _diamond(ci, q, 1.1, Color(Props.CORAL[1] if p.variant == 0 else Color.WHITE, minf(a * 1.5, 0.95)))
			Fauna.P.SPARKLE: _diamond(ci, q, 1.3 * a + 0.3, Color(1.0, 0.86, 0.4, a))
			Fauna.P.BUBBLE: ci.draw_circle(q, 0.7, Color(0.92, 0.98, 1.0, a * 0.9))
			Fauna.P.JET: ci.draw_circle(q - Vector2(0, p.height() + 5.0), 0.75, Color(0.9, 0.97, 1.0, 0.95))
			Fauna.P.DUST: _diamond(ci, q, 1.2, Color(0.98, 0.93, 0.82, a * 0.9))

	# A soft line along the banks where a new branch can start.
	if show_exits:
		var pulse := 0.5 + 0.5 * sin(time * 1.6)
		for e in stage.river.exits(stage.world):
			var c := _mid(e[0])
			var m := _mid(e[1])
			var side := (m - c).orthogonal() * 0.5
			var edge := (c + m) / 2.0
			var a := Gfx.iso((edge - side) * t)
			var b := Gfx.iso((edge + side) * t)
			ci.draw_line(a, b, Color(ink, 0.28 + 0.12 * pulse), 2.6, true)
			ci.draw_line(a, b, Color(1, 1, 1, 0.65 + 0.35 * pulse), 1.2, true)

	# Rings: white while asleep, gold as they fill. Steles carry their number:
	# white when it's their turn, red while locked, gold when held.
	for s in stage.world.sites:
		if s.kind == World.FALL:
			continue
		var q := Gfx.iso(s.center() * t)
		var lift := 20.0
		var r := 6.5
		match s.kind:
			World.OLD_TREE: lift = 40.0
			World.GROVE: lift = 30.0
			World.MARSH: lift = 24.0
			World.TEMPLE: lift = 43.0; r = 10.0
			World.SHRINE: lift = 31.0; r = 7.0
		var num := World.puzzle_num(s.kind)
		if num > 0:
			lift = 29.0
			r = 10.0
		q.y -= lift
		var glow := 0.75 + 0.25 * sin(time * 1.8 + q.x * 0.05)
		if s.state == World.ALIVE:
			if s.t < 1.6:
				var f: float = s.t / 1.6
				ci.draw_arc(q, r + f * 7.0, 0, TAU, 48, Color(1.0, 0.86, 0.4, 1.0 - f), 1.6 * (1.0 - f) + 0.4, true)
				if num > 0:
					Icons.numeral(ci, num, q, Color(1.0, 0.86, 0.4, 1.0 - f))
			continue
		if s.state == World.DORMANT and (s.kind == World.SHRINE or (s.kind == World.TIGRIS and not stage.world.tigris_open)):
			# Waiting for the puzzle or the rest of the valley: a faint ring.
			ci.draw_arc(q, r, 0, TAU, 48, Color(ink, 0.25), 2.6, true)
			ci.draw_arc(q, r, 0, TAU, 48, Color(1, 1, 1, 0.4 * glow), 1.2, true)
			continue
		var col := Color(1, 1, 1, glow if s.state == World.DORMANT else 0.35)
		if num > 0:
			if s.state == World.HELD:
				col = Icons.GOLD
			elif not stage.world.puzzle_ready(num):
				col = Color(1.0, 0.36, 0.28, 0.7 + 0.3 * glow)
			ci.draw_circle(q, r, Color(ink, 0.8), true, -1.0, true)
			Icons.numeral(ci, num, q, Color(col, 1.0))
		ci.draw_arc(q, r, 0, TAU, 48, Color(ink, 0.75), 3.4, true)
		ci.draw_arc(q, r, 0, TAU, 48, col, 1.8, true)
		if s.state == World.FILLING:
			ci.draw_arc(q, r, -PI / 2.0, -PI / 2.0 + TAU * s.progress(), 48, Icons.GOLD, 2.0, true)


static func _diamond(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([p - Vector2(0, r), p + Vector2(r * 0.8, 0), p + Vector2(0, r), p - Vector2(r * 0.8, 0)]), col)


## The warm, pale sky behind the island.
static func draw_sky(ci: CanvasItem, scr: Vector2) -> void:
	var top := Color("f0d9a4")
	var bottom := Color("fbf1d8")
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(scr.x, 0), scr, Vector2(0, scr.y)]), PackedColorArray([top, top, bottom, bottom]))


## The spirit, as a cursor that reads on pale sand as well as on grass.
static func draw_wisp(ci: CanvasItem, at: Vector2, s: float, time: float) -> void:
	var r := 1.0 + sin(time * 4.0) * 0.5
	ci.draw_circle(at, (4.6 + r) * s, Color(0.14, 0.34, 0.8, 0.16), true, -1.0, true)
	ci.draw_circle(at, (2.8 + r * 0.4) * s, Color(0.14, 0.34, 0.8, 0.4), true, -1.0, true)
	ci.draw_circle(at, 1.6 * s, Color.WHITE, true, -1.0, true)
