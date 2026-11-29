## Drawing a stage: the island's cliff, the ground (a GPU shader fed with
## per-cell data), and y-sorted sprites, all in iso canvas pixels.
class_name Render
extends RefCounted

const T := float(World.TILE)
const SHADE := Color(0.13, 0.12, 0.2, 0.28)
const CREAM := Color(1.0, 0.97, 0.88, 1.0)
const GOLD := Color(1.0, 0.9, 0.35, 1.0)

## Dark ground colour of each region (topsoil on the cliff).
static func _dry_dark(biome: int) -> Color:
	match biome:
		World.Biome.MARSHES: return Gfx.c("s").lerp(Gfx.c("e"), 0.65)
		World.Biome.DESERT: return Gfx.c("s").lerp(Gfx.c("S"), 0.15)
		World.Biome.MOUNTAINS: return Gfx.c("B").lerp(Gfx.c("x"), 0.55)
	return Color8(0xcd, 0x94, 0x5c)


static func _shaded(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


# --- Island -------------------------------------------------------------------
## The island's two visible faces: earth and rock layers, a ragged underside,
## and the waterfall pouring down the cliff.
static func draw_island(ci: CanvasItem, world: World, life: Life, time: float) -> void:
	var wn := World.W
	var hn := World.H
	var seed := world.seed & 0xFFFFFFFF
	var segs := [] # [edge, a, b, cell, shade, k]
	for y in hn:
		var a := Vector2(wn * T, y * T)
		segs.append([1, a, a + Vector2(0, T), World.idx(wn - 1, y), 0.78, y])
	for x in wn:
		var a := Vector2(x * T, hn * T)
		segs.append([2, a, a + Vector2(T, 0), World.idx(x, hn - 1), 1.0, x])
	var rocky := world.biome == World.Biome.MOUNTAINS
	var bands := [
		[0.0, 0.12, Gfx.c("B")],
		[0.12, 0.42, Gfx.c("R") if rocky else Gfx.c("B")],
		[0.42, 0.70, Gfx.c("x") if rocky else Gfx.c("b")],
		[0.70, 1.0, Gfx.c("q")],
	]
	for sg in segs:
		var edge: int = sg[0]
		var pa := Gfx.iso(sg[1])
		var pb := Gfx.iso(sg[2])
		var cell: int = sg[3]
		var k: int = sg[5]
		var da := Gfx.ISO_DEPTH - 6.0 + Rng.hashf(k, edge, seed + 91) * 10.0
		var db := Gfx.ISO_DEPTH - 6.0 + Rng.hashf(k + 1, edge, seed + 91) * 10.0
		for n in bands.size():
			var b: Array = bands[n]
			var col: Color = b[2]
			if n == 0:
				# Topsoil follows what grows above.
				col = Gfx.c("d") if life.green[cell] > 0.5 else _dry_dark(world.biome)
			Gfx.quad(ci, pa + Vector2(0, da * b[0]), pb + Vector2(0, db * b[0]), pb + Vector2(0, db * b[1]), pa + Vector2(0, da * b[1]), _shaded(col, sg[4]))
		# A pale lip along the top edge, and a dark line under the rock.
		ci.draw_line(pa, pb, Color(1.0, 0.95, 0.85, 0.25), 1.0)
		ci.draw_line(pa + Vector2(0, da), pb + Vector2(0, db), Color(0.13, 0.12, 0.2, 0.8), 1.0)
		# Roots dangling from greener soil.
		if life.green[cell] > 0.8 and Rng.hashf(k, edge, seed + 93) < 0.4:
			var r := pa.lerp(pb, 0.5)
			ci.draw_line(r + Vector2(0, 3), r + Vector2(1, 9), Color(0.4, 0.27, 0.2, 0.8), 1.0)

	# Waterfalls pour down the cliff (right-front or left-front edge).
	for f in world.sites:
		if f.kind != World.FALL:
			continue
		var p: float = f.progress()
		if p <= 0.0:
			continue
		var a: Vector2
		var b: Vector2
		if f.x + f.w == wn:
			a = Gfx.iso(Vector2(wn * T, f.y * T + 3.0))
			b = Gfx.iso(Vector2(wn * T, (f.y + f.h) * T - 3.0))
		else:
			a = Gfx.iso(Vector2(f.x * T + 3.0, hn * T))
			b = Gfx.iso(Vector2((f.x + f.w) * T - 3.0, hn * T))
		var length := (Gfx.ISO_DEPTH + 30.0) * minf(p, 1.0)
		Gfx.quad(ci, a, b, b + Vector2(0, length), a + Vector2(0, length), Color(0.39, 0.61, 1.0, 0.92))
		for s in 10:
			var q := a.lerp(b, (s + 0.5) / 10.0)
			var off := floorf(fmod(time * 40.0 + s * 7.3, maxf(length, 1.0)))
			Gfx.rect(ci, roundf(q.x), roundf(q.y + off), 1, 3, Color(0.80, 0.86, 0.99, 0.9))
		var ft := a.lerp(b, 0.5) + Vector2(0, length)
		for m in 4:
			var ang := time * 0.9 + m * 1.6
			ci.draw_circle(ft + Vector2(cos(ang) * 5.0, sin(ang * 1.3) * 1.5), 3.0, Color(0.95, 0.98, 1.0, 0.25 * p))


# --- Ground -------------------------------------------------------------------
## The island's top face, drawn with the ground shader (UV 0..1 over the grid).
static func draw_ground(ci: CanvasItem) -> void:
	var wn := World.W * T
	var hn := World.H * T
	var pts := PackedVector2Array([Gfx.iso(Vector2.ZERO), Gfx.iso(Vector2(wn, 0)), Gfx.iso(Vector2(wn, hn)), Gfx.iso(Vector2(0, hn))])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	ci.draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs)


## Feed the ground shader: per-cell life and water, and the places' geometry.
static func ground_params(mat: ShaderMaterial, img: Image, cells: ImageTexture, world: World, river: River, life: Life, time: float) -> void:
	for i in World.n():
		img.set_pixel(World.cx(i), World.cy(i), Color(clampf(life.green[i], 0, 1), clampf(life.lush[i], 0, 1), clampf(life.meadow[i], 0, 1), float(river.water[i])))
	cells.update(img)
	var geom := []
	var info := []
	for s in world.sites:
		var p: float = s.progress()
		var alive := 1.0 if s.is_alive() else 0.0
		match s.kind:
			World.FALL:
				var right: bool = s.x + s.w == World.W
				if right:
					geom.append(Vector4(s.x * T + 3.0, s.y * T + 2.0, (s.x + s.w) * T - 1.0, (s.y + s.h) * T - 2.0))
				else:
					geom.append(Vector4(s.x * T + 2.0, s.y * T + 3.0, (s.x + s.w) * T - 2.0, (s.y + s.h) * T - 1.0))
				info.append(Vector4(s.kind, p, alive, 1.0 if right else 0.0))
			World.TIGRIS:
				geom.append(Vector4(s.x * T, s.y * T, (s.x + s.w) * T, (s.y + s.h) * T))
				info.append(Vector4(s.kind, p, alive, 0.0))
			_:
				var g := Fauna.site_geom(s)
				geom.append(Vector4(g.position.x, g.position.y, g.size.x, g.size.y))
				info.append(Vector4(s.kind, p, alive, 0.0))
	while geom.size() < 12:
		geom.append(Vector4.ZERO)
		info.append(Vector4(-1, 0, 0, 0))
	mat.set_shader_parameter("cells", cells)
	mat.set_shader_parameter("grid", Vector2(World.W, World.H))
	mat.set_shader_parameter("seed", world.seed & 0x7FFFFFFF)
	mat.set_shader_parameter("biome", world.biome)
	mat.set_shader_parameter("time_s", time)
	mat.set_shader_parameter("site_count", mini(world.sites.size(), 12))
	mat.set_shader_parameter("site_geom", geom.slice(0, 12))
	mat.set_shader_parameter("site_info", info.slice(0, 12))


# --- Scene --------------------------------------------------------------------
## One thing to draw, sorted by its foot y: [y, sprite, x, foot_y, flip, color, shadow, temple site or -1].
static func _push(items: Array, spr: String, x: float, y: float, flip := false, col := Color.WHITE, shadow := 0.0) -> void:
	var p := Gfx.iso(Vector2(x, y))
	items.append([p.y, spr, p.x, p.y, flip, col, shadow, -1])


static func _tint(a: float) -> Color:
	return Color(1, 1, 1, a)


## Where a temple or shrine stands (world pixels): down the diagonal from the
## site's centre, so it stays centred on screen and sorts in front of its plaza.
static func monument_foot(s: World.Site) -> Vector2:
	var g := Fauna.site_geom(s)
	var a := s.w * T * 0.32
	return Vector2(g.position.x + a, g.position.y + a)


## `people`: story characters, each [sprite, x, y, flip, alpha, lift].
static func draw_scene(ci: CanvasItem, world: World, river: River, life: Life, fauna: Fauna, time: float, show_exits: bool, people: Array) -> void:
	var seed := world.seed & 0xFFFFFFFF
	var items := []

	# Cell decor: dry litter, or greenery once life arrives.
	for i in World.n():
		if river.water[i] or world.rock[i] or world.fountain[i] or world.occupied[i] or world.site_at[i] != World.NO_SITE or i == world.spring:
			continue
		var x := World.cx(i)
		var y := World.cy(i)
		var h := life.h1[i]
		var h2 := life.h2[i]
		var bx := x * T + 8.0 + (h2 - 0.5) * 6.0
		var by := y * T + 13.0 + (h - 0.5) * 4.0
		var g := life.green[i]
		if g < 0.4:
			var spr := ""
			match world.biome:
				World.Biome.MARSHES:
					if h < 0.09: spr = "Stalks"
				World.Biome.DESERT:
					if h < 0.03: spr = "Stone"
					elif h < 0.04: spr = "Twigs"
				World.Biome.MOUNTAINS:
					if h < 0.06: spr = "Stone"
					elif h < 0.08: spr = "Rock"
				_:
					if h < 0.04: spr = "Twigs"
					elif h < 0.06: spr = "Stump"
					elif h < 0.08: spr = "Stone"
			if spr != "":
				_push(items, spr, bx, by, h2 < 0.5)
		elif g > 0.85:
			var spr := life.green_decor(world, i, life.lush[i])
			# A corridor stays open toward sleeping places: a bush instead of a tree.
			if (spr == "Tree" or spr == "Pine") and not world.tree[i]:
				spr = "Bush"
			if spr != "":
				var shadow := 0.0
				match spr:
					"Tree", "Pine": shadow = 6.0
					"Bush", "FlowerBush": shadow = 5.0
				# New growth fades in and rises a little.
				var a := clampf((g - 0.85) / 0.13, 0.0, 1.0)
				_push(items, spr, bx, by + roundf((1.0 - a) * 3.0), h2 < 0.5, _tint(a), shadow * a)

	# Boulders.
	for i in World.n():
		if world.rock[i]:
			var x := World.cx(i)
			var y := World.cy(i)
			var h := Rng.hashf(x, y, seed + 41)
			var bx := x * T + 8.0 + (h - 0.5) * 3.0
			var by := y * T + 15.0
			if h < 0.7:
				_push(items, "Boulder", bx, by, h < 0.35, Color.WHITE, 7.0)
			else:
				_push(items, "Rock", bx - 3.0, by - 3.0, false, Color.WHITE, 5.0)
				_push(items, "Stone", bx + 4.0, by, true, Color.WHITE, 3.0)

	# The spring (or plunge pool): a ring of mossy stones.
	var scx := World.cx(world.spring) * T + 8.0
	var scy := World.cy(world.spring) * T + 8.0
	var ring := [[-11, 2], [11, 1], [-8, 10], [8, 11], [-12, -6], [12, -7]] if world.source == World.Source.POOL else [[-9, -5], [9, -6], [-8, 9], [8, 9]]
	for k in ring.size():
		_push(items, "MossStone" if k % 2 == 0 else "Stone", scx + ring[k][0], scy + ring[k][1], k % 3 == 1)

	# Places.
	for s in world.sites:
		var gm := Fauna.site_geom(s)
		var cx := gm.position.x
		var cy := gm.position.y
		var rx := gm.size.x
		var ry := gm.size.y
		var p: float = s.progress()
		var alive: bool = s.is_alive()
		var footy: float = (s.y + s.h) * T
		if World.is_puzzle(s.kind):
			# Down the diagonal from the centre, so the ring sits right above it.
			_push(items, "Stele", cx + 5.0, cy + 5.0, false, Color.WHITE, 4.0)
			continue
		match s.kind:
			World.POND:
				var spots := [[-0.95, -0.3], [0.9, 0.45], [0.2, 1.0], [-0.5, -0.95]]
				for n in spots.size():
					var x: float = cx + spots[n][0] * rx
					var y: float = cy + spots[n][1] * ry + 4.0
					_push(items, "Reeds" if alive and n < 3 else "Stone", x, y, n % 2 == 0)
				if p > 0.7:
					var a := minf((p - 0.7) / 0.3, 1.0)
					_push(items, "Lily", cx - 9.0, cy - 2.0, false, _tint(a))
					_push(items, "LilyFlower", cx + 6.0, cy + 4.0, false, _tint(a))
					_push(items, "Lily", cx + 1.0, cy - 5.0, true, _tint(a))
			World.BASIN:
				for n in 9:
					var a := n / 9.0 * TAU + 0.3
					_push(items, "MossStone" if alive and n % 3 != 1 else "Stone", cx + cos(a) * 14.0, cy + sin(a) * 12.0 + 3.0, n % 2 == 0)
			World.GROVE:
				var spots := [[-12, -6], [12, -3], [0, 12]]
				for n in 3:
					var grown := p > (n + 1.0) / 4.0
					var spr := ("Pine" if n == 1 else "Tree") if grown else "DeadTree"
					_push(items, spr, cx + spots[n][0], cy + spots[n][1] + 8.0, n == 2, Color.WHITE, 6.0 if grown else 4.0)
			World.MEADOW:
				var spots := [[-14, -10], [6, -12], [14, 2], [-6, 4], [2, 16], [-16, 14]]
				for n in spots.size():
					var grown := p > (n + 1.0) / 7.0
					_push(items, "TallFlowers" if grown else "Stalks", cx + spots[n][0], cy + spots[n][1] + 6.0, n % 2 == 0)
			World.OLD_TREE:
				_push(items, "OldTreeBare", cx + 1.0, footy - 2.0, false, Color.WHITE, 10.0)
			World.TIGRIS:
				# Reeds along the near bank: dry stubs, then green as it fills.
				var bank: float = (s.y + s.h) * T + 2.0
				var k := 0
				var x: float = s.x * T + 10.0
				while x < (s.x + s.w) * T - 6.0:
					var h := Rng.hashf(k, 3, 977)
					if h < 0.6:
						var grown: bool = p * (s.w * T) > x
						var spr := "Stalks" if not grown else ("Reeds" if h < 0.25 else "TallReeds")
						_push(items, spr, x, bank + h * 6.0, k % 2 == 0)
					x += 14.0 + h * 10.0
					k += 1
			World.MARSH:
				# Reed clumps on the islands: dry stubs asleep, tall green reeds as it fills.
				var spots := [[-0.7, -0.5], [-0.2, -0.85], [0.5, -0.6], [0.85, 0.1], [0.35, 0.55], [-0.4, 0.45], [-0.9, 0.2], [0.05, -0.05], [0.6, 0.85], [-0.6, 0.9]]
				for n in spots.size():
					var grown := p > (n + 1.0) / (spots.size() + 1.0)
					var spr := "Stalks" if not grown else ("Reeds" if n % 3 == 0 else "TallReeds")
					_push(items, spr, cx + spots[n][0] * (rx + 2.0), cy + spots[n][1] * (ry + 2.0) + 4.0, n % 2 == 0)
				if alive:
					_push(items, "Lily", cx - 6.0, cy + 2.0)
					_push(items, "LilyFlower", cx + 10.0, cy - 4.0, true)
			World.SHRINE:
				var f := monument_foot(s)
				_push(items, "Shrine", f.x, f.y, false, Color.WHITE, 10.0)
				if alive:
					var spots := [[-20, 4], [20, -2], [-14, 16], [16, 14]]
					for n in 4:
						_push(items, "FlowerBush" if n % 2 == 0 else "TallFlowers", cx + spots[n][0], cy + spots[n][1], n == 1)
			World.FALL:
				# Boulders framing the edge of the cliff.
				var moss := "MossStone" if alive else "Stone"
				if s.x + s.w == World.W:
					var top: float = s.y * T
					_push(items, "Boulder", cx - 2.0, top + 4.0)
					_push(items, "Rock", cx + 6.0, footy + 3.0, true, Color.WHITE, 4.0)
					_push(items, moss, cx - 10.0, footy + 2.0)
				else:
					var left: float = s.x * T
					var right: float = (s.x + s.w) * T
					_push(items, "Boulder", left + 4.0, cy - 2.0)
					_push(items, "Rock", right + 3.0, cy + 6.0, true, Color.WHITE, 4.0)
					_push(items, moss, right + 2.0, cy - 10.0)

	# Characters of the story, standing among the scenery (a shout's hop lifts them).
	for pe in people:
		_push(items, pe[0], pe[1] - pe[5], pe[2] - pe[5], pe[3], Color(1, 1, 1, pe[4]), 4.0 * pe[4])

	# Ground creatures.
	for cr in fauna.critters:
		var spr := ""
		var shadow := 0.0
		var f0: bool = cr.frame == 0
		match cr.kind:
			Fauna.FROG: spr = "FrogSit" if f0 else "FrogJump"; shadow = 3.0
			Fauna.DEER: spr = "Deer0" if f0 else "Deer1"; shadow = 5.0
			Fauna.BEAR: spr = "Bear0" if f0 else "Bear1"; shadow = 7.0
			Fauna.WOLF: spr = "Wolf0" if f0 else "Wolf1"; shadow = 5.0
			Fauna.FOX: spr = "Fox0" if f0 else "Fox1"; shadow = 4.0
			Fauna.RABBIT: spr = "Rabbit0" if f0 else "Rabbit1"; shadow = 2.5
			Fauna.HERON: spr = "Heron0" if f0 else "Heron1"; shadow = 3.0
			Fauna.DUCK: spr = "Duck"
			Fauna.PELICAN: spr = "Pelican"
			Fauna.BUFFALO: spr = "Buffalo0" if f0 else "Buffalo1"; shadow = 7.0
			_: continue
		var p := Gfx.iso(Vector2(cr.x, cr.y))
		items.append([p.y, spr, p.x, p.y - cr.z, cr.flip, Color.WHITE, shadow, -1])

	# Fish swim under the water surface.
	for cr in fauna.critters:
		if cr.kind == Fauna.FISH:
			var p := Gfx.iso(Vector2(cr.x, cr.y))
			Gfx.spr(ci, "Fish", p.x - 2.0, p.y - 1.0, cr.flip, Color(1, 1, 1, 0.75))

	# The temple is built in isometric blocks, sorted by its front corner.
	for k in world.sites.size():
		var s: World.Site = world.sites[k]
		if s.kind == World.TEMPLE:
			var front := Gfx.iso(Vector2((s.x + s.w) * T, (s.y + s.h) * T))
			items.append([front.y - 6.0, "", 0.0, 0.0, false, Color.WHITE, 0.0, k])

	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		if it[6] > 0.0:
			Gfx.ellipse(ci, roundf(it[2]), roundf(it[0]) - 1.0, it[6], it[6] * 0.45, SHADE)
	# Long soft shadows: a dark silhouette cast down-right (light from the top-left).
	for it in items:
		if it[6] > 0.0:
			Gfx.foot(ci, it[1], it[2] + 3.0, it[3] + 1.0, it[4], Color(0.08, 0.06, 0.16, 0.22 * it[5].a))
	for it in items:
		if it[7] >= 0:
			draw_ziggurat(ci, world.sites[it[7]], time)
			continue
		# Plants sway in the wind: the canopy shifts by a pixel, the trunk stays put.
		var keep := 0.0
		var speed := 0.0
		match it[1]:
			"Tree": keep = 3.0; speed = 1.1
			"Pine": keep = 2.0; speed = 0.9
			"Bush", "FlowerBush": keep = 2.0; speed = 1.4
			"Reeds", "TallFlowers", "TallReeds": keep = 2.0; speed = 1.9
		if speed > 0.0:
			var dx := clampf(roundf(sin(time * speed + it[2] * 0.11 + it[0] * 0.05) * 1.4), -1.0, 1.0)
			Gfx.foot_sway(ci, it[1], it[2], it[3], it[4], it[5], dx, keep)
		else:
			Gfx.foot(ci, it[1], it[2], it[3], it[4], it[5])

	# Blossom crown fades in over the old tree.
	for s in world.sites:
		if s.kind == World.OLD_TREE and s.progress() > 0.0:
			var gm := Fauna.site_geom(s)
			var ft := Gfx.iso(Vector2(gm.position.x + 1.0, (s.y + s.h) * T - 2.0))
			var bare := Gfx.size("OldTreeBare")
			var sway := roundf(sin(time * 0.8) * 0.6)
			Gfx.spr(ci, "Blossom", roundf(ft.x - floorf(bare.x / 2.0)) + sway, roundf(ft.y - bare.y) - 1.0, false, _tint(s.progress()))

	# Water fades in over the shrine's spring; fountain basins around the temple or shrine.
	for s in world.sites:
		if s.kind != World.SHRINE and s.kind != World.TEMPLE:
			continue
		var p: float = s.progress()
		if p > 0.0 and s.kind == World.SHRINE:
			var ft := Gfx.iso(monument_foot(s))
			var sz := Gfx.size("Shrine")
			Gfx.spr(ci, "ShrineWater", roundf(ft.x - floorf(sz.x / 2.0)), roundf(ft.y - sz.y), false, _tint(p))
		for f in Fauna.fountains(world, s):
			var q := Gfx.iso(f)
			var qx := roundf(q.x)
			var qy := roundf(q.y)
			Gfx.ellipse(ci, qx, qy + 1.0, 8.0, 4.0, Gfx.c("b"))
			Gfx.ellipse(ci, qx, qy, 7.0, 3.5, Gfx.c("R"))
			Gfx.ellipse(ci, qx, qy, 5.0, 2.5, Gfx.c("B"))
			# The basins fill once the temple is three-quarters charged.
			var wet := clampf((p - 0.75) / 0.1, 0.0, 1.0)
			if wet > 0.0:
				var wc := Gfx.c("W")
				wc.a = wet
				var fc := Gfx.c("f")
				fc.a = wet
				Gfx.ellipse(ci, qx, qy, 5.0, 2.5, wc)
				Gfx.ellipse(ci, qx - 1.0, qy - 1.0, 2.0, 1.0, fc)

	# Flyers and their shadows.
	for cr in fauna.critters:
		var spr := ""
		var big := false
		var f0: bool = cr.frame == 0
		match cr.kind:
			Fauna.BIRD: spr = "Bird0" if f0 else "Bird1"; big = true
			Fauna.DRAGONFLY: spr = "Fly0" if f0 else "Fly1"
			Fauna.KINGFISHER: spr = "King0" if f0 else "King1"
			Fauna.BUTTERFLY:
				if cr.color == 0:
					spr = "FlyY0" if f0 else "FlyY1"
				else:
					spr = "FlyP0" if f0 else "FlyP1"
			_: continue
		var r := 3.0 if big else 1.5
		var p := Gfx.iso(Vector2(cr.x, cr.y))
		Gfx.ellipse(ci, roundf(p.x), roundf(p.y), r, r * 0.5, SHADE)
		var sz := Gfx.size(spr)
		Gfx.spr(ci, spr, p.x - sz.x / 2.0, p.y - cr.z - sz.y / 2.0, cr.flip)

	# Particles.
	for p in fauna.particles:
		var a: float = 1.0 - p.life / p.max_life
		var q := Gfx.iso(Vector2(p.x, p.y))
		match p.kind:
			Fauna.P.JET:
				var col := Gfx.c("f") if p.life < 0.15 else Color(0.80, 0.86, 0.99, 0.95)
				Gfx.rect(ci, roundf(q.x), roundf(q.y - p.height()), 1, 2, col)
				continue
			Fauna.P.RIPPLE:
				var r := roundf(1.5 + p.life / p.max_life * 5.0)
				Gfx.ellipse_lines(ci, roundf(q.x), roundf(q.y), r, maxf(r * 0.5, 1.0), Color(0.80, 0.86, 0.99, a * 0.55))
				continue
		var col := Color.WHITE
		match p.kind:
			Fauna.P.PETAL:
				col = Color8(0xd7, 0x7b, 0xba) if p.variant == 0 else Color.WHITE
				col.a = minf(a, 0.9)
			Fauna.P.SPARKLE: col = Color(1.0, 0.98, 0.8, a)
			Fauna.P.BUBBLE: col = Color(0.8, 0.95, 1.0, a * 0.9)
			Fauna.P.DUST: col = Color(0.93, 0.84, 0.7, a * 0.8)
		var sz := 2.0 if p.kind == Fauna.P.SPARKLE and a > 0.6 else 1.0
		Gfx.rect(ci, roundf(q.x), roundf(q.y), sz, maxf(1.0, sz - 1.0), col)

	# Spring glow.
	var sp := Gfx.iso(Vector2(scx, scy))
	var pulse := 0.5 + 0.5 * sin(time * 1.6)
	Gfx.ellipse(ci, sp.x, sp.y, 9.0 + pulse * 2.0, 5.0 + pulse, Color(0.85, 0.97, 1.0, 0.12))
	Gfx.ellipse(ci, sp.x, sp.y, 4.0, 2.5, Color(0.95, 1.0, 1.0, 0.35 + 0.2 * pulse))
	if world.source == World.Source.POOL:
		# The cascade falls from the stage above, out of the sky, into the pool.
		var bottom := sp.y - 2.0
		Gfx.rect(ci, sp.x - 5.0, 0, 10, bottom, Color(0.39, 0.61, 1.0, 0.85))
		Gfx.rect(ci, sp.x - 5.0, 0, 1, bottom, Color(0.37, 0.80, 0.89, 0.9))
		Gfx.rect(ci, sp.x + 4.0, 0, 1, bottom, Color(0.37, 0.80, 0.89, 0.9))
		for k in 8:
			var off := floorf(fmod(time * 45.0 + k * 11.7, maxf(bottom, 1.0)))
			Gfx.rect(ci, sp.x - 4.0 + k, off, 1, 4, Color(0.80, 0.86, 0.99, 0.9))
		# Mist where the cascade lands.
		for k in 5:
			var an := time * 0.8 + k * 1.3
			var r := 6.0 + sin(an * 1.7) * 2.0
			ci.draw_circle(Vector2(sp.x + cos(an) * r, sp.y - 2.0 + sin(an * 1.3) * 1.5), 3.0, Color(0.95, 0.98, 1.0, 0.22))

	# A soft glowing line along the banks where a new branch can start:
	# the shared edge between the water and each free cell next to it.
	if show_exits:
		var halo := Color(1.0, 1.0, 0.95, 0.14 + 0.10 * pulse)
		var core := Color(1.0, 1.0, 1.0, 0.55 + 0.30 * pulse)
		for e in river.exits(world):
			var c0: int = e[0]
			var m: int = e[1]
			var p0: Vector2
			var p1: Vector2
			if World.cx(c0) != World.cx(m):
				var x := float(maxi(World.cx(c0), World.cx(m)))
				p0 = Vector2(x, World.cy(c0))
				p1 = Vector2(x, World.cy(c0) + 1)
			else:
				var y := float(maxi(World.cy(c0), World.cy(m)))
				p0 = Vector2(World.cx(c0), y)
				p1 = Vector2(World.cx(c0) + 1, y)
			var a := Gfx.iso(p0 * T)
			var b := Gfx.iso(p1 * T)
			ci.draw_line(a, b, halo, 4.0)
			ci.draw_line(a, b, core, 1.0)

	_draw_rings(ci, world, time)


## Rings over places: faint while asleep, filling while they awaken. Puzzle
## points: white when it's their turn, red while locked, gold when held.
static func _draw_rings(ci: CanvasItem, world: World, time: float) -> void:
	var shade := Color(0.13, 0.12, 0.2, 0.45)
	for s in world.sites:
		if s.kind == World.FALL:
			continue
		var gm := Fauna.site_geom(s)
		var base := Gfx.iso(gm.position)
		var lift := 16.0
		var r := 6.0
		var thick := 2.0
		match s.kind:
			World.OLD_TREE: lift = 34.0
			World.GROVE: lift = 26.0
			World.MARSH: lift = 20.0
			World.TEMPLE: lift = 55.0; r = 12.0; thick = 3.0
			World.SHRINE: lift = 30.0; r = 7.0
		if World.is_puzzle(s.kind):
			lift = 25.0
			r = 11.0
		var cx := base.x
		var y := base.y - lift
		var pulse := 0.5 + 0.5 * sin(time * 1.8 + cx * 0.05)
		var slow := 0.5 + 0.5 * sin(time * 1.1 + cx * 0.05)
		var numeral := Color.TRANSPARENT
		var puzzle := World.is_puzzle(s.kind)
		if s.state == World.DORMANT and puzzle:
			var n := World.puzzle_num(s.kind)
			var col := Color(1.0, 0.97, 0.88, 0.55 + 0.45 * slow) if world.puzzle_ready(n) else Color(0.85, 0.25, 0.25, 0.45 + 0.4 * slow)
			Gfx.arc(ci, cx, y + 0.5, r + 0.5, thick + 1.0, shade)
			Gfx.arc(ci, cx, y, r, thick, col)
			numeral = col
		elif s.state == World.HELD:
			Gfx.arc(ci, cx, y + 0.5, r + 0.5, thick + 1.0, shade)
			Gfx.arc(ci, cx, y, r, thick, GOLD)
			numeral = GOLD
		elif s.state == World.DORMANT and ((s.kind == World.TIGRIS and not world.tigris_open) or s.kind == World.SHRINE):
			# Waiting for the rest of the valley or for the puzzle: a faint ring.
			Gfx.arc(ci, cx, y, r, thick, Color(1.0, 0.97, 0.88, 0.2 + 0.1 * slow))
		elif s.state == World.DORMANT:
			Gfx.arc(ci, cx, y + 0.5, r + 0.5, thick + 1.0, shade)
			Gfx.arc(ci, cx, y, r, thick, Color(1.0, 0.97, 0.88, 0.75 + 0.25 * pulse))
		elif s.state == World.FILLING:
			Gfx.arc(ci, cx, y + 0.5, r + 0.5, thick + 1.0, shade)
			Gfx.arc(ci, cx, y, r, thick, Color(CREAM, 0.5))
			Gfx.arc(ci, cx, y, r, thick, GOLD, -90.0, 360.0 * s.progress())
		elif s.state == World.ALIVE and s.t < 1.6:
			var f: float = s.t / 1.6
			Gfx.arc(ci, cx, y, r + f * r, thick * (1.0 - f) + 0.5, Color(0.75, 1.0, 0.55, 1.0 - f))
			if puzzle:
				numeral = Color(0.75, 1.0, 0.55, 1.0 - f)
		if puzzle and numeral.a > 0.0:
			draw_numeral(ci, World.puzzle_num(s.kind), cx, y, shade, 1.0)
			draw_numeral(ci, World.puzzle_num(s.kind), cx, y, Color(numeral, 1.0), 0.0)


## The water temple: a ziggurat of stacked isometric terraces with a stair up
## its front face. Water runs down the stairs and along the terraces as it charges.
static func draw_ziggurat(ci: CanvasItem, s: World.Site, time: float) -> void:
	var cx := s.center().x * T
	var cy := s.center().y * T
	var half := s.w * T / 2.0
	var p := s.progress()
	# [half-size as a share of the site, bottom height, top height]
	var tiers := [[0.96, 0.0, 8.0], [0.74, 8.0, 17.0], [0.52, 17.0, 26.0], [0.30, 26.0, 36.0]]
	var at := func(x: float, y: float, z: float) -> Vector2:
		var q := Gfx.iso(Vector2(x, y))
		return Vector2(roundf(q.x), roundf(q.y - z))
	var lit := Gfx.c("S")
	var mid := Gfx.c("s")
	var dark := Gfx.c("s").lerp(Gfx.c("B"), 0.55)
	var line := Gfx.c("B")
	var water := Gfx.c("W")
	# Soft contact shadow so it sits on the ground.
	var base := Gfx.iso(Vector2(cx, cy))
	Gfx.ellipse(ci, base.x + 4.0, base.y + 3.0, half * 1.05, half * 0.55, SHADE)
	var n := tiers.size()
	for k in n:
		var r: float = half * tiers[k][0]
		var z0: float = tiers[k][1]
		var z1: float = tiers[k][2]
		var x0 := cx - r
		var x1 := cx + r
		var y0 := cy - r
		var y1 := cy + r
		# Front-left face (facing +y): lit. Front-right face (facing +x): in shade.
		Gfx.quad(ci, at.call(x0, y1, z0), at.call(x1, y1, z0), at.call(x1, y1, z1), at.call(x0, y1, z1), mid)
		Gfx.quad(ci, at.call(x1, y1, z0), at.call(x1, y0, z0), at.call(x1, y0, z1), at.call(x1, y1, z1), dark)
		# Brick courses.
		var z := z0 + 3.0
		while z < z1 - 1.0:
			ci.draw_line(at.call(x0, y1, z), at.call(x1, y1, z), Color(line, 0.45), 1.0)
			ci.draw_line(at.call(x1, y1, z), at.call(x1, y0, z), Color(line, 0.35), 1.0)
			z += 3.0
		# Terrace top, with a lit rim.
		Gfx.quad(ci, at.call(x0, y0, z1), at.call(x1, y0, z1), at.call(x1, y1, z1), at.call(x0, y1, z1), lit)
		ci.draw_line(at.call(x0, y1, z1), at.call(x1, y1, z1), lit, 1.0)
		ci.draw_line(at.call(x1, y1, z1), at.call(x1, y0, z1), line, 1.0)
		# Water along the terrace once it flows.
		if p > 0.0 and k + 1 < n:
			var fill := clampf(p * n - (n - 1 - k), 0.0, 1.0)
			if fill > 0.0:
				var r2: float = half * tiers[k + 1][0]
				var inset := 2.0
				Gfx.quad(ci, at.call(cx - r2 - inset * 2.0, cy + r2 + inset, z1), at.call(cx + r2 + inset, cy + r2 + inset, z1), at.call(cx + r2 + inset, cy + r2 + inset * 2.0, z1), at.call(cx - r2 - inset * 2.0, cy + r2 + inset * 2.0, z1), Color(water, 0.85 * fill))
		# The shrine door on the top terrace.
		if k + 1 == n:
			var d := r * 0.35
			Gfx.quad(ci, at.call(cx - d, y1, z0 + 1.0), at.call(cx + d, y1, z0 + 1.0), at.call(cx + d, y1, z1 - 3.0), at.call(cx - d, y1, z1 - 3.0), Gfx.c("K"))
	# The stair runs straight down the front-left face, from the top terrace to the ground.
	var sw := half * 0.16
	var ztop: float = tiers[n - 1][1]
	var rtop: float = half * tiers[n - 1][0]
	var ybot: float = cy + half * tiers[0][0] + 4.0
	var ytop := cy + rtop
	var steps := 14
	for k in steps:
		var f0 := float(k) / steps
		var f1 := float(k + 1) / steps
		var ya := ybot + (ytop - ybot) * f0
		var yb := ybot + (ytop - ybot) * f1
		var za := ztop * f0
		var zb := ztop * f1
		Gfx.quad(ci, at.call(cx - sw, ya, za), at.call(cx + sw, ya, za), at.call(cx + sw, yb, zb), at.call(cx - sw, yb, zb), Gfx.c("e") if k % 2 == 0 else Gfx.c("s"))
		# Water pours down from the top as the temple charges.
		if p > 0.0 and (1.0 - f0) <= p * 1.15:
			var shimmer := (sin(time * 6.0 - k * 0.9) * 0.5 + 0.5) > 0.7
			Gfx.quad(ci, at.call(cx - sw * 0.7, ya, za + 0.5), at.call(cx + sw * 0.7, ya, za + 0.5), at.call(cx + sw * 0.7, yb, zb + 0.5), at.call(cx - sw * 0.7, yb, zb + 0.5), Gfx.c("f") if shimmer else water)
	# Low walls along the stair.
	for side in [-1.0, 1.0]:
		var x: float = cx + side * sw
		ci.draw_line(at.call(x, ybot, 2.0), at.call(x, ytop, ztop + 2.0), Gfx.c("b"), 1.0)
	# A pool at the foot of the stair.
	if p > 0.0:
		var f := Gfx.iso(Vector2(cx, ybot + 6.0))
		Gfx.ellipse(ci, roundf(f.x), roundf(f.y), 9.0 * minf(p, 1.0) + 1.0, 4.0 * minf(p, 1.0) + 0.5, water)


## A roman numeral (I to IV), centred at (cx, cy), drawn in 2×2 pixel blocks.
static func draw_numeral(ci: CanvasItem, n: int, cx: float, cy: float, col: Color, drop: float) -> void:
	const S := 2.0
	var I := ["###", ".#.", ".#.", ".#.", "###"]
	var V := ["#.#", "#.#", "#.#", "#.#", ".#."]
	var glyphs := [I] if n == 1 else ([I, I] if n == 2 else ([I, I, I] if n == 3 else [I, V]))
	var width := (glyphs.size() * 4.0 - 1.0) * S
	var x0 := roundf(cx - width / 2.0)
	var y0 := roundf(cy - 2.5 * S) + drop
	for k in glyphs.size():
		for ry in 5:
			var row: String = glyphs[k][ry]
			for rx in 3:
				if row[rx] == "#":
					Gfx.rect(ci, x0 + (k * 4 + rx) * S, y0 + ry * S, S, S, col)


## Three stacked waves: the waterfall sign. Waves fill (blue) from the bottom.
static func draw_waves(ci: CanvasItem, cx: float, top: float, progress: float, time: float) -> void:
	var glow := 0.5 + 0.5 * sin(time * 2.0)
	Gfx.rect(ci, cx - 9.0, top - 3.0, 18, 16, Color(0.13, 0.12, 0.2, 0.55))
	Gfx.rect_lines(ci, cx - 9.0, top - 3.0, 18, 16, 1.0, Color(0.39, 0.61, 1.0, 0.4 + 0.3 * glow))
	var empty := Color(1.0, 0.97, 0.88, 0.9)
	var shade := Color(0.13, 0.12, 0.2, 0.55)
	for k in 3:
		var y := top + k * 4.0
		var filled := clampf(progress * 3.0 - (2 - k), 0.0, 1.0)
		for x in 13:
			var dy := roundf(sin(x * 0.9 + time * 2.0 + k) * 1.2)
			var px := roundf(cx - 6.0 + x)
			var py := roundf(y + dy)
			Gfx.rect(ci, px, py + 1.0, 1, 1, shade)
			Gfx.rect(ci, px, py, 1, 1, Color(0.39, 0.61, 1.0, 1.0) if x / 12.0 <= filled else empty)
