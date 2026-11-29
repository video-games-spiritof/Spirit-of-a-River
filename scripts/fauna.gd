## Creatures and particles. All positions are in world pixels.
class_name Fauna
extends RefCounted

enum { FROG, BIRD, BUTTERFLY, DEER, FISH, BEAR, WOLF, FOX, RABBIT, DUCK, HERON, DRAGONFLY, BUFFALO, PELICAN, KINGFISHER }

enum P { PETAL, SPARKLE, BUBBLE, DUST, RIPPLE, JET }

const GRAVITY := 70.0
const TILE := 16.0


class Critter:
	var kind: int
	## Butterfly colour (0: yellow, 1: pink).
	var color := 0
	var x: float
	var y: float
	## Height above ground (jumping frogs, flying birds).
	var z := 0.0
	var flip := false
	var frame := 0
	var tx: float
	var ty: float
	var home: Vector2
	var radius: Vector2
	var timer := 0.0
	var phase := 0.0
	var speed := 1.0


class Particle:
	var kind: int
	## Petal colour (0: pink, 1: white).
	var variant := 0
	var x: float
	var y: float
	var vx := 0.0
	var vy := 0.0
	var life := 0.0
	var max_life := 1.0
	var phase := 0.0

	## Height above the ground of a fountain drop (phase keeps v0 + life).
	func height() -> float:
		var v0 := phase - life
		return maxf(v0 * life - GRAVITY * 0.5 * life * life, 0.0)


var critters: Array = []
var particles: Array = []
var _rng: Rng
var _emit := PackedFloat32Array()
var _ripple_acc := 0.0
var _jet_acc := 0.0
## The temple's animals arrive at its third step.
var _temple_animals := false


## Walking speed (pixels per second) of animals that roam on foot.
static func walk_speed(k: int) -> float:
	match k:
		BEAR: return 6.0
		WOLF: return 13.0
		FOX: return 11.0
		HERON: return 4.0
		BUFFALO: return 4.5
	return 9.0


## Pixel geometry of a site: centre and radii of its pond/bloom ellipse.
static func site_geom(s: World.Site) -> Rect2:
	var c := s.center() * TILE
	return Rect2(c.x, c.y, s.w * TILE / 2.0 - 2.0, s.h * TILE / 2.0 - 2.0) # (cx, cy, rx, ry)


## Turn a creature to face where it's going on screen (isometric view:
## screen x follows world x − y). Sprites face right; tiny moves keep the facing.
static func face(c: Critter, dx: float, dy: float) -> void:
	var sx := dx - dy
	if absf(sx) > 0.3:
		c.flip = sx < 0.0


func _init(seed: int) -> void:
	_rng = Rng.new(seed ^ 0xFA)
	_emit.resize(8)


## A spot on dry land some distance away, inside the island (world pixels).
func _roam_target(x: float, y: float, near: float, far: float, world: World, water: PackedByteArray) -> Vector2:
	var wm := World.W * TILE
	var hm := World.H * TILE
	for _i in 10:
		var a := _rng.range_f(0.0, TAU)
		var d := _rng.range_f(near, far)
		var tx := x + cos(a) * d
		var ty := y + sin(a) * d
		if tx < TILE or ty < TILE or tx > wm - TILE or ty > hm - TILE:
			continue
		var i := World.idx(int(tx / TILE), int(ty / TILE))
		if not water[i] and world.passable(i):
			return Vector2(tx, ty)
	return Vector2(x, y)


func _critter(kind: int, home: Vector2, radius: Vector2, x: float, y: float, color := 0) -> void:
	var c := Critter.new()
	c.kind = kind
	c.color = color
	c.x = x
	c.y = y
	c.tx = x
	c.ty = y
	c.flip = _rng.f() < 0.5
	c.home = home
	c.radius = radius
	c.timer = _rng.range_f(0.5, 3.0)
	c.phase = _rng.range_f(0.0, TAU)
	c.speed = _rng.range_f(0.8, 1.2)
	critters.append(c)


func _particle(kind: int, x: float, y: float, vx: float, vy: float, max_life: float, phase := 0.0, variant := 0) -> void:
	var p := Particle.new()
	p.kind = kind
	p.x = x
	p.y = y
	p.vx = vx
	p.vy = vy
	p.max_life = max_life
	p.phase = phase
	p.variant = variant
	particles.append(p)


## Bring the creatures of a newly awakened place, with a burst of light.
func awaken(world: World, k: int) -> void:
	var s: World.Site = world.sites[k]
	var g := site_geom(s)
	for _i in 48:
		var a := _rng.range_f(0.0, TAU)
		var v := _rng.range_f(10.0, 40.0)
		_particle(P.SPARKLE, g.position.x, g.position.y, cos(a) * v, sin(a) * v - 10.0, _rng.range_f(1.0, 2.0))
	if s.kind != World.TEMPLE:
		_species(world, k)


## The creatures a place brings to life.
func _species(world: World, k: int) -> void:
	var s: World.Site = world.sites[k]
	var g := site_geom(s)
	var cx := g.position.x
	var cy := g.position.y
	var rx := g.size.x
	var ry := g.size.y
	match s.kind:
		World.POND:
			for _i in 3:
				var a := _rng.range_f(0.0, TAU)
				_critter(FROG, Vector2(cx, cy), Vector2(rx * 1.08, ry * 1.12), cx + cos(a) * rx * 1.08, cy + sin(a) * ry * 1.12)
			for _i in 2:
				_critter(FISH, Vector2(cx, cy), Vector2(rx * 0.6, ry * 0.5), cx, cy)
			for _i in 2:
				_critter(DUCK, Vector2(cx, cy), Vector2(rx * 0.7, ry * 0.55), cx, cy)
		World.GROVE:
			for _i in 4:
				var r := _rng.range_f(24.0, 42.0)
				_critter(BIRD, Vector2(cx, cy), Vector2(r, r * 0.7), cx, cy)
			# A bear wanders the edge of the wood.
			_critter(BEAR, Vector2(cx, cy + 12.0), Vector2(46.0, 32.0), cx + 30.0, cy + 30.0)
		World.MEADOW:
			for n in 4:
				_critter(BUTTERFLY, Vector2(cx, cy), Vector2(38.0, 30.0), cx, cy, n % 2)
			for _i in 2:
				_critter(DEER, Vector2(cx, cy + 6.0), Vector2(50.0, 34.0), cx + _rng.range_f(-20.0, 20.0), cy + 20.0)
			for _i in 3:
				var a := _rng.range_f(0.0, TAU)
				_critter(RABBIT, Vector2(cx, cy + 8.0), Vector2(34.0, 24.0), cx + cos(a) * 34.0, cy + 8.0 + sin(a) * 24.0)
		World.OLD_TREE:
			for _i in 2:
				_critter(BUTTERFLY, Vector2(cx, cy), Vector2(30.0, 26.0), cx, cy, 1)
			# A fox dens under the old roots.
			_critter(FOX, Vector2(cx, cy + 14.0), Vector2(40.0, 28.0), cx - 20.0, cy + 24.0)
		World.MARSH:
			# Water buffalo wade through the reeds; pelicans swim in the channels.
			for n in 2:
				_critter(BUFFALO, Vector2(cx, cy + 4.0), Vector2(rx * 1.3, ry * 1.2), cx + (n - 0.5) * rx, cy + ry)
			for _i in 2:
				_critter(PELICAN, Vector2(cx, cy), Vector2(rx * 0.6, ry * 0.5), cx, cy)
			for _i in 2:
				_critter(KINGFISHER, Vector2(cx, cy), Vector2(rx * 1.2, ry * 1.2), cx, cy)
		World.TIGRIS:
			# The great river: fish, pelicans, herons on the bank, kingfishers.
			for n in 4:
				var x := cx + (n - 1.5) * rx * 0.45
				_critter(FISH, Vector2(x, cy), Vector2(rx * 0.2, ry * 0.4), x, cy)
			for n in 2:
				var x := cx + (n - 0.5) * rx * 0.8
				_critter(PELICAN, Vector2(x, cy), Vector2(rx * 0.25, ry * 0.4), x, cy)
				_critter(HERON, Vector2(x + 30.0, cy + ry + 6.0), Vector2(14.0, 6.0), x + 30.0, cy + ry + 6.0)
				_critter(KINGFISHER, Vector2(x, cy + 10.0), Vector2(60.0, 20.0), x, cy + 10.0)
		World.BASIN:
			_critter(FISH, Vector2(cx, cy), Vector2(rx * 0.45, ry * 0.45), cx, cy)
			for _i in 3:
				_critter(DRAGONFLY, Vector2(cx, cy), Vector2(30.0, 22.0), cx, cy)
		World.TEMPLE:
			for _i in 4:
				var r := _rng.range_f(40.0, 70.0)
				_critter(BIRD, Vector2(cx, cy), Vector2(r, r * 0.7), cx, cy)
			for n in 4:
				_critter(BUTTERFLY, Vector2(cx, cy + 30.0), Vector2(70.0, 50.0), cx, cy + 30.0, n % 2)
			# Herons wade by the fountains; dragonflies hover over the water.
			var fs := fountains(world, s)
			for f in fs.slice(0, 2):
				_critter(HERON, f + Vector2(0, 6), Vector2(14.0, 10.0), f.x + 8.0, f.y + 8.0)
			for _i in 3:
				_critter(DRAGONFLY, Vector2(cx, cy + 20.0), Vector2(50.0, 36.0), cx, cy + 20.0)
		World.SHRINE:
			for _i in 2:
				_critter(DEER, Vector2(cx, cy + 20.0), Vector2(70.0, 46.0), cx + _rng.range_f(-40.0, 40.0), cy + 40.0)
			# A small wolf pack roams the wild land around the sacred spring.
			for n in 3:
				_critter(WOLF, Vector2(cx - 30.0, cy + 30.0), Vector2(60.0, 40.0), cx - 60.0 + n * 10.0, cy + 50.0)
			for _i in 3:
				var r := _rng.range_f(30.0, 60.0)
				_critter(BIRD, Vector2(cx, cy), Vector2(r, r * 0.7), cx, cy)
			for n in 6:
				_critter(BUTTERFLY, Vector2(cx, cy + 10.0), Vector2(60.0, 44.0), cx, cy, n % 2)


## Fountain points of a temple or shrine (world pixels).
static func fountains(world: World, s: World.Site) -> Array:
	var out := []
	var g := site_geom(s)
	if s.kind == World.TEMPLE:
		for i in World.n():
			if world.fountain[i]:
				out.append(Vector2((World.cx(i) + 0.5) * TILE, (World.cy(i) + 0.5) * TILE))
	elif s.kind == World.SHRINE:
		out.append(Vector2(g.position.x - 2.0 * TILE, g.position.y + 1.6 * TILE))
		out.append(Vector2(g.position.x + 1.6 * TILE, g.position.y - 2.0 * TILE))
	return out


func _jet(x: float, y: float, v0: float) -> void:
	var a := _rng.range_f(0.0, TAU)
	var spread := _rng.range_f(2.0, 9.0)
	_particle(P.JET, x, y, cos(a) * spread, sin(a) * spread * 0.7, 2.0 * v0 / GRAVITY, v0)


func update(dt: float, world: World, water: PackedByteArray) -> void:
	# Ripples: a few rings at a time on random river cells.
	var wet := water.count(1)
	_ripple_acc += dt * minf(wet * 0.03, 2.5)
	while _ripple_acc >= 1.0:
		_ripple_acc -= 1.0
		for _i in 12:
			var i := _rng.below(water.size())
			if water[i]:
				var x := (World.cx(i) + _rng.range_f(0.25, 0.75)) * TILE
				var y := (World.cy(i) + _rng.range_f(0.25, 0.75)) * TILE
				_particle(P.RIPPLE, x, y, 0, 0, _rng.range_f(1.2, 1.8))
				break

	for c in critters:
		_move(c, dt, world, water)

	# Emitters: petals, bubbles, and rising light while a place fills.
	for k in world.sites.size():
		if k >= _emit.size():
			break
		var s: World.Site = world.sites[k]
		var g := site_geom(s)
		var rate := 0.0
		if s.state == World.FILLING:
			rate = 10.0
		elif s.state == World.ALIVE:
			match s.kind:
				World.OLD_TREE: rate = 1.6
				World.BASIN: rate = 3.0
				World.FALL: rate = 6.0
		if rate == 0.0:
			continue
		_emit[k] += dt * rate
		while _emit[k] >= 1.0:
			_emit[k] -= 1.0
			if s.state == World.FILLING:
				_particle(P.SPARKLE, g.position.x + _rng.range_f(-g.size.x, g.size.x), g.position.y + _rng.range_f(-g.size.y, g.size.y), 0, -_rng.range_f(8.0, 16.0), _rng.range_f(0.8, 1.6))
			elif s.kind == World.OLD_TREE:
				_particle(P.PETAL, g.position.x + _rng.range_f(-16.0, 16.0), g.position.y - 26.0 + _rng.range_f(-6.0, 6.0), _rng.range_f(2.0, 6.0), _rng.range_f(5.0, 9.0), _rng.range_f(4.0, 7.0), _rng.range_f(0.0, TAU), 1 if _rng.f() < 0.3 else 0)
			else:
				_particle(P.BUBBLE, g.position.x + _rng.range_f(-3.0, 3.0), g.position.y + _rng.range_f(-2.0, 2.0), 0, -_rng.range_f(3.0, 7.0), _rng.range_f(0.6, 1.2))

	# Fountains around a living temple or shrine; springs bursting out of
	# the ground as their flood of life sweeps the stage.
	var jets := []
	for k in world.sites.size():
		var s: World.Site = world.sites[k]
		if s.state != World.ALIVE or (s.kind != World.TEMPLE and s.kind != World.SHRINE):
			continue
		var t := s.t
		# (start, end, first radius, cells per second) of the springs bursting out.
		var from := 8.0 if s.kind == World.TEMPLE else 0.0
		var to := 22.0 if s.kind == World.TEMPLE else 12.0
		var r0 := 6.0 if s.kind == World.TEMPLE else 0.0
		var spd := 1.9 if s.kind == World.TEMPLE else 1.0 / 0.35
		if s.kind == World.TEMPLE and t >= 8.0 and not _temple_animals:
			_temple_animals = true
			_species(world, k)
		# Fountains start with the first step.
		for f in fountains(world, s):
			jets.append([f.x, f.y, 7.0])
		if t >= from and t < to:
			var tt := t - from
			var r := (r0 + tt * spd) * TILE
			var g := site_geom(s)
			var fade := 1.0 - tt / (to - from)
			for _i in 6:
				var a := _rng.range_f(0.0, TAU)
				var x := g.position.x + cos(a) * r
				var y := g.position.y + sin(a) * r
				if x > 8.0 and y > 8.0 and x < World.W * TILE - 8.0 and y < World.H * TILE - 8.0:
					jets.append([x, y, 5.0 * fade])
	for j in jets:
		_jet_acc += dt * j[2]
		while _jet_acc >= 1.0:
			_jet_acc -= 1.0
			_jet(j[0], j[1], _rng.range_f(26.0, 38.0))

	for p in particles:
		p.life += dt
		p.phase += dt
		match p.kind:
			P.PETAL:
				p.x += (p.vx + sin(p.phase * 2.0) * 8.0) * dt
				p.y += p.vy * dt
			P.SPARKLE:
				p.vx *= 1.0 - dt * 2.0
				p.vy *= 1.0 - dt * 1.0
				p.x += p.vx * dt
				p.y += p.vy * dt
			P.BUBBLE:
				p.y += p.vy * dt
			P.JET:
				p.x += p.vx * dt
				p.y += p.vy * dt
			P.DUST:
				p.vx *= 1.0 - dt * 4.0
				p.vy *= 1.0 - dt * 4.0
				p.x += p.vx * dt
				p.y += p.vy * dt
	particles = particles.filter(func(p): return p.life < p.max_life)


func _move(c: Critter, dt: float, world: World, water: PackedByteArray) -> void:
	c.phase += dt
	match c.kind:
		FROG, RABBIT:
			c.timer -= dt
			if c.timer <= 0.0 and c.z == 0.0 and c.frame == 0:
				if c.kind == RABBIT:
					# Rabbits hop off across the land.
					var t := _roam_target(c.x, c.y, 14.0, 34.0, world, water)
					c.tx = t.x
					c.ty = t.y
				else:
					# Frogs hop to a nearby spot on the rim.
					var a := atan2(c.y - c.home.y, c.x - c.home.x) + _rng.range_f(-0.7, 0.7)
					c.tx = c.home.x + cos(a) * c.radius.x
					c.ty = c.home.y + sin(a) * c.radius.y
				face(c, c.tx - c.x, c.ty - c.y)
				c.frame = 1
				c.timer = 0.0
			if c.frame == 1:
				c.timer += dt
				var t := minf(c.timer / 0.45, 1.0)
				c.x += (c.tx - c.x) * minf(dt * 6.0, 1.0)
				c.y += (c.ty - c.y) * minf(dt * 6.0, 1.0)
				c.z = sin(t * PI) * 5.0
				if t >= 1.0:
					c.frame = 0
					c.z = 0.0
					c.timer = _rng.range_f(2.0, 7.0)
		BIRD:
			var a := c.phase * 0.7 * c.speed
			var nx := c.home.x + cos(a) * c.radius.x + sin(a * 2.3) * 6.0
			var ny := c.home.y + sin(a) * c.radius.y
			face(c, nx - c.x, ny - c.y)
			c.x = nx
			c.y = ny
			c.z = 14.0 + sin(a * 1.7) * 3.0
			c.frame = int(c.phase * 5.0) % 2
		BUTTERFLY, DRAGONFLY, KINGFISHER:
			var fast := 2.4 if c.kind == DRAGONFLY else (3.0 if c.kind == KINGFISHER else 1.0)
			var dx := c.tx - c.x
			var dy := c.ty - c.y
			if Vector2(dx, dy).length() < 3.0:
				c.tx = c.home.x + _rng.range_f(-1.0, 1.0) * c.radius.x
				c.ty = c.home.y + _rng.range_f(-1.0, 1.0) * c.radius.y
			var d := maxf(Vector2(dx, dy).length(), 0.01)
			c.x += dx / d * 14.0 * fast * c.speed * dt + sin(c.phase * 7.0) * 0.3
			c.y += dy / d * 14.0 * fast * c.speed * dt + cos(c.phase * 9.0) * 0.3
			c.z = 6.0 + sin(c.phase * 4.0) * 2.0
			c.frame = int(c.phase * 9.0 * fast) % 2
			face(c, dx, dy)
		DEER, BEAR, WOLF, FOX, HERON, BUFFALO:
			var dx := c.tx - c.x
			var dy := c.ty - c.y
			var d := Vector2(dx, dy).length()
			if d < 1.0:
				# Resting: the deer grazes, the heron fishes, the others stand.
				if c.kind == DEER:
					c.frame = 1
				elif c.kind == HERON:
					c.frame = int(c.phase * 0.4) % 2
				else:
					c.frame = 0
				c.timer -= dt
				if c.timer <= 0.0:
					if c.kind == HERON:
						# Herons keep to their water.
						c.tx = c.home.x + _rng.range_f(-1.0, 1.0) * c.radius.x
						c.ty = c.home.y + _rng.range_f(-1.0, 1.0) * c.radius.y
					else:
						# Others roam the valley, a stretch at a time.
						var t := _roam_target(c.x, c.y, 40.0, 110.0, world, water)
						c.tx = t.x
						c.ty = t.y
					c.timer = _rng.range_f(2.0, 6.0)
			else:
				# Walking: legs alternate (the deer keeps its head up).
				c.frame = 0 if (c.kind == DEER or c.kind == HERON) else int(c.phase * 5.0) % 2
				face(c, dx, dy)
				var v := minf(walk_speed(c.kind) * c.speed * dt, d)
				c.x += dx / d * v
				c.y += dy / d * v
		FISH, DUCK, PELICAN:
			var dx := c.tx - c.x
			var dy := c.ty - c.y
			var d := Vector2(dx, dy).length()
			if d < 2.0:
				var a := _rng.range_f(0.0, TAU)
				var r := _rng.range_f(0.2, 1.0)
				c.tx = c.home.x + cos(a) * c.radius.x * r
				c.ty = c.home.y + sin(a) * c.radius.y * r
			else:
				face(c, dx, dy)
				var v := 7.0 * c.speed * dt
				c.x += dx / d * v
				c.y += dy / d * v


## A soft puff of dust: the stream can't go this way.
func puff(x: float, y: float) -> void:
	for _i in 8:
		var a := _rng.range_f(0.0, TAU)
		var v := _rng.range_f(8.0, 20.0)
		_particle(P.DUST, x, y, cos(a) * v, sin(a) * v - 4.0, _rng.range_f(0.4, 0.8))


## A shimmer travelling along a cell (used by the ending wave).
func sparkle_at(x: float, y: float) -> void:
	_particle(P.SPARKLE, x, y, _rng.range_f(-4.0, 4.0), -_rng.range_f(6.0, 14.0), _rng.range_f(0.8, 1.5))
