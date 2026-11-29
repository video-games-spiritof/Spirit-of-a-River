## The valley: a small grid with a spring, rocks, and dormant places to awaken.
class_name World
extends RefCounted

# --- Grid ---------------------------------------------------------------
## Valley size in cells (stages are square islands, 24 by 24).
static var W := 24
static var H := 24
const TILE := 16
const NONE := -1
const NO_SITE := -1


static func set_dims(w: int, h: int) -> void:
	W = w
	H = h


static func n() -> int:
	return W * H


static func idx(x: int, y: int) -> int:
	return y * W + x


static func cx(i: int) -> int:
	return i % W


static func cy(i: int) -> int:
	return i / W


## 4-neighbours (up, down, left, right); out-of-bounds entries are NONE.
static func nbrs4(i: int) -> Array[int]:
	var x := i % W
	var y := i / W
	return [i - W if y > 0 else NONE, i + W if y + 1 < H else NONE, i - 1 if x > 0 else NONE, i + 1 if x + 1 < W else NONE]


# --- Places ----------------------------------------------------------------
## Kinds of site. Puzzle points are PUZZLE + their number (I = 101, II = 102…).
enum { POND, GROVE, MEADOW, OLD_TREE, BASIN, MARSH, FALL, TEMPLE, SHRINE, TIGRIS, PUZZLE = 100 }

enum { DORMANT, FILLING, ALIVE, HELD }

enum Source { SPRING, POOL }

## Regions of Iraq.
enum Biome { MARSHES, PLAINS, DESERT, MOUNTAINS }


static func is_puzzle(k: int) -> bool:
	return k > PUZZLE


static func puzzle_num(k: int) -> int:
	return k - PUZZLE if k > PUZZLE else 0


static func kind_name(k: int) -> String:
	if is_puzzle(k):
		return "Puzzle%d" % puzzle_num(k)
	return ["Pond", "Grove", "Meadow", "OldTree", "Basin", "Marsh", "Fall", "Temple", "Shrine", "Tigris"][k]


static func size_of(k: int) -> Vector2i:
	if is_puzzle(k):
		return Vector2i(2, 2)
	match k:
		POND: return Vector2i(3, 2)
		GROVE, MEADOW, SHRINE: return Vector2i(3, 3)
		TEMPLE: return Vector2i(4, 4)
		MARSH: return Vector2i(4, 3)
		TIGRIS: return Vector2i(W, 2)
	return Vector2i(2, 2) # old tree, basin, fall


## Places count for the ending and have a leaf in the HUD.
static func is_place(k: int) -> bool:
	return k != FALL and not is_puzzle(k)


## Can a stream connect to it?
static func takes_stream(k: int) -> bool:
	return k != SHRINE


## Branch points given when it comes alive.
static func reward(k: int) -> int:
	if k == FALL or k == TIGRIS or is_puzzle(k):
		return 0
	if k == TEMPLE:
		return 2 # its own branch back, plus one more
	return 1 # (the shrine too: in Mosul it's the branch that joins the Tigris)


## Seconds of resting while the place comes alive.
static func fill_time(k: int) -> float:
	if is_puzzle(k):
		return 0.0
	match k:
		POND, MEADOW: return 10.0
		GROVE, MARSH: return 12.0
		FALL: return 6.0 # three waves, two seconds each
		TEMPLE: return 30.0
		TIGRIS: return 14.0
		SHRINE: return 6.0
	return 8.0 # old tree, basin


## How far (in cells) life spreads once awake.
static func bloom_radius(k: int) -> float:
	if is_puzzle(k):
		return 2.0
	match k:
		POND, TIGRIS: return 4.0
		MARSH: return 4.6
		GROVE, MEADOW: return 4.2
		FALL: return 2.0
		TEMPLE: return 34.0 # the whole stage
		SHRINE: return 9.0
	return 3.6 # old tree, basin


## How far (in cells) flowers, bushes and trees grow once awake.
static func lush_radius(k: int) -> float:
	return 5.5 if k == TEMPLE else bloom_radius(k) * 0.6


class Site:
	var kind: int
	var x: int
	var y: int
	var w: int
	var h: int
	var state := DORMANT
	## Seconds filling, or seconds alive.
	var t := 0.0

	func _init(k: int, px: int, py: int) -> void:
		kind = k
		x = px
		y = py
		var s := World.size_of(k)
		w = s.x
		h = s.y

	## Centre in cell units.
	func center() -> Vector2:
		return Vector2(x + w / 2.0, y + h / 2.0)

	func progress() -> float:
		match state:
			FILLING: return minf(t / World.fill_time(kind), 1.0)
			ALIVE, HELD: return 1.0
		return 0.0

	func is_alive() -> bool:
		return state == ALIVE

	func cells() -> Array[int]:
		var out: Array[int] = []
		for yy in range(y, y + h):
			for xx in range(x, x + w):
				out.append(World.idx(xx, yy))
		return out


# --- Regions and layouts ------------------------------------------------------
## Places that fit a region; the first one always appears.
static func biome_places(b: int) -> Array:
	match b:
		Biome.MARSHES: return [MARSH, POND, MEADOW, GROVE, BASIN]
		Biome.DESERT: return [BASIN, OLD_TREE, POND, MEADOW, GROVE]
		Biome.MOUNTAINS: return [GROVE, BASIN, MEADOW, OLD_TREE, POND]
	return [MEADOW, POND, GROVE, OLD_TREE, BASIN]


## How many boulder clusters, relative to the plains.
static func rockiness(b: int) -> float:
	match b:
		Biome.MARSHES: return 0.5
		Biome.DESERT: return 0.7
		Biome.MOUNTAINS: return 2.2
	return 1.0


## What one stage holds.
class Layout:
	var source: int
	var kinds: Array
	var biome: int
	## The stage each waterfall leads to, in the order the falls appear in `kinds`.
	## The first fall sits on the right-front edge, the second on the left-front edge.
	var falls: Array = []
	## The stage the plunge pool's sign leads back up to (-1: none).
	var parent := -1
	## Extra branches the temple gives, beyond its own branch and one more.
	var temple_bonus := 0

	func _init(s: int, k: Array, b: int) -> void:
		source = s
		kinds = k
		biome = b


## The region's places in a random order, its signature place first.
static func _kinds(biome: int, rng: Rng) -> Array:
	var v := biome_places(biome)
	var first = v.pop_front()
	rng.shuffle(v)
	v.push_front(first)
	return v


## Link stages in a chain: each stage's fall leads to the next one.
static func _chain(v: Array) -> Array:
	for k in v.size():
		if k + 1 < v.size():
			v[k].falls = [k + 1]
		if k > 0:
			v[k].parent = k - 1
	return v


## A single-stage valley: three places.
static func single(biome: int, seed: int) -> Array:
	var rng := Rng.new(seed ^ 0x5717)
	var kinds := _kinds(biome, rng)
	kinds.resize(3)
	return [Layout.new(Source.SPRING, kinds, biome)]


## Two stages linked by a waterfall: three places above, two below.
static func two_stages(biome: int, seed: int) -> Array:
	var rng := Rng.new(seed ^ 0x2577)
	var k := _kinds(biome, rng)
	return _chain([Layout.new(Source.SPRING, [k[0], k[1], k[2], FALL], biome), Layout.new(Source.POOL, [k[3], k[4]], biome)])


## Three stages: two places above; the water temple in the middle; a
## two-point puzzle below that awakens the shrine.
static func three_stages(biome: int, seed: int) -> Array:
	var rng := Rng.new(seed ^ 0x3577)
	var k := _kinds(biome, rng)
	return _chain([
		Layout.new(Source.SPRING, [k[0], k[1], FALL], biome),
		Layout.new(Source.POOL, [TEMPLE, FALL], biome),
		Layout.new(Source.POOL, [SHRINE, PUZZLE + 1, PUZZLE + 2], biome),
	])


## Four stages. The main stage has two waterfalls: the right one leads to the
## temple, whose own fall leads to puzzle point I; the left one leads to a stage
## with a place, points II and III, and the shrine. The temple gives two extra
## branches here: the three points need three.
static func four_stages(biome: int, seed: int) -> Array:
	var rng := Rng.new(seed ^ 0x4577)
	var k := _kinds(biome, rng)
	var main := Layout.new(Source.SPRING, [k[0], k[1], FALL, FALL], biome)
	main.falls = [1, 3]
	var temple := Layout.new(Source.POOL, [TEMPLE, FALL], biome)
	temple.falls = [2]
	temple.parent = 0
	temple.temple_bonus = 1
	var first := Layout.new(Source.POOL, [PUZZLE + 1], biome)
	first.parent = 1
	var last := Layout.new(Source.POOL, [k[2], SHRINE, PUZZLE + 2, PUZZLE + 3], biome)
	last.parent = 0
	return [main, temple, first, last]


## The stages of a city's valley, by how far it sits from the start.
static func for_city(step: int, biome: int, seed: int) -> Array:
	match step:
		0: return single(biome, seed)
		1: return two_stages(biome, seed)
		2: return three_stages(biome, seed)
	return four_stages(biome, seed)


# --- A generated stage -------------------------------------------------------------
var seed := 0
var biome := Biome.PLAINS
var source := Source.SPRING
var rock: PackedByteArray
## Grown trees (set by Life as they appear). Streams must go around them.
var tree: PackedByteArray
## Fountains around a water temple: small stone basins that block streams.
var fountain: PackedByteArray
## Ground where characters stand: streams and trees keep away from it.
var occupied: PackedByteArray
var site_at: PackedInt32Array
var sites: Array = []
var spring := 0
## Each waterfall: [site index, stage it leads to].
var fall_to: Array = []
## The stage the plunge pool leads back up to (-1: none).
var parent := -1
var temple_bonus := 0
## Puzzle points held on the valley's other stages (kept up to date by the game).
var held_elsewhere: Array = []
## How many puzzle points the whole valley has.
var puzzle_total := 0
## Everything else in the valley is alive: the Tigris may be joined.
var tigris_open := false


static func generate(p_seed: int, layout: Layout) -> World:
	var attempt := 0
	while true:
		var w := _try_generate(p_seed + attempt * 7919, layout)
		if w != null:
			w.seed = p_seed
			return w
		attempt += 1
	return null


static func _try_generate(p_seed: int, layout: Layout) -> World:
	var rng := Rng.new(p_seed)
	var w := World.new()
	w.biome = layout.biome
	w.source = layout.source
	w.parent = layout.parent
	w.temple_bonus = layout.temple_bonus
	w.rock.resize(n())
	w.tree.resize(n())
	w.fountain.resize(n())
	w.occupied.resize(n())
	w.site_at.resize(n())
	w.site_at.fill(NO_SITE)
	if layout.source == Source.SPRING:
		w.spring = idx(1, 3 + rng.below(H - 6))
	else:
		w.spring = idx(W / 3 + rng.below(W / 3), 1)
	var sx := cx(w.spring) + 0.5
	var sy := cy(w.spring) + 0.5

	# Few places, spread out so the island breathes.
	var spacing := 0.30 * sqrt(n() * 16.0 / 9.0)
	var falls_placed := 0
	for kind in layout.kinds:
		var sz := size_of(kind)
		var placed := false
		for _a in 600:
			var x: int
			var y: int
			if kind == FALL and falls_placed == 1:
				# A second fall sits flush against the left-front edge.
				x = 2 + rng.below(W - sz.x - 3)
				y = H - sz.y
			elif kind == FALL:
				# The first sits flush against the right-front edge.
				x = W - sz.x
				y = 2 + rng.below(H - sz.y - 3)
			elif kind == TEMPLE:
				# The temple always stands in the middle of its stage.
				x = (W - sz.x) / 2
				y = (H - sz.y) / 2
			elif kind == TIGRIS:
				x = 0
				y = 0
			else:
				x = 2 + rng.below(W - sz.x - 3)
				y = 2 + rng.below(H - sz.y - 3)
			var c := Vector2(x + sz.x / 2.0, y + sz.y / 2.0)
			var ok := c.distance_to(Vector2(sx, sy)) > spacing
			for s in w.sites:
				if s.kind != TIGRIS and c.distance_to(s.center()) <= spacing:
					ok = false
			if ok or kind == TEMPLE or kind == TIGRIS:
				var site := Site.new(kind, x, y)
				w.sites.append(site)
				if kind == FALL:
					falls_placed += 1
				for cell in site.cells():
					w.site_at[cell] = w.sites.size() - 1
				placed = true
				break
		if not placed:
			return null

	# Boulder clusters, kept clear of the spring and the sites' surroundings.
	var clusters := int(roundf((n() / 120 + rng.below(3)) * rockiness(layout.biome)))
	for _c in clusters:
		var c := idx(1 + rng.below(W - 2), 1 + rng.below(H - 2))
		for _s in 1 + rng.below(3):
			if w._clear(c):
				w.rock[c] = 1
			var nb: int = nbrs4(c)[rng.below(4)]
			if nb != NONE:
				c = nb

	# Fountains for a temple: scattered over the stage, away from it and each other.
	var temple = w.find_kind(TEMPLE)
	if temple != null:
		var tc: Vector2 = temple.center()
		var placed_f: Array[Vector2] = []
		for _f in 400:
			if placed_f.size() == 5:
				break
			var x := 2 + rng.below(W - 4)
			var y := 2 + rng.below(H - 4)
			var fp := Vector2(x + 0.5, y + 0.5)
			var spaced := true
			for o in placed_f:
				if fp.distance_to(o) < 5.0:
					spaced = false
			var i := idx(x, y)
			if fp.distance_to(tc) >= 6.0 and spaced and w._clear(i) and not w.rock[i]:
				w.fountain[i] = 1
				placed_f.append(fp)

	var fi := 0
	for k in w.sites.size():
		if w.sites[k].kind == FALL and fi < layout.falls.size():
			w.fall_to.append([k, layout.falls[fi]])
			fi += 1
		if is_puzzle(w.sites[k].kind):
			w.puzzle_total += 1
	return w if w.all_reachable() else null


## No site or spring within one cell.
func _clear(i: int) -> bool:
	var x := cx(i)
	var y := cy(i)
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var nx := x + ox
			var ny := y + oy
			if nx < 0 or ny < 0 or nx >= W or ny >= H:
				continue
			var j := idx(nx, ny)
			if site_at[j] != NO_SITE or j == spring:
				return false
	return true


func find_kind(k: int) -> Site:
	for s in sites:
		if s.kind == k:
			return s
	return null


func passable(i: int) -> bool:
	return not rock[i] and not fountain[i] and not occupied[i] and site_at[i] == NO_SITE and i != spring


## Every site must be reachable from the spring through free cells.
func all_reachable() -> bool:
	var seen := PackedByteArray()
	seen.resize(n())
	var stack: Array[int] = []
	for nb in nbrs4(spring):
		if nb != NONE and passable(nb):
			seen[nb] = 1
			stack.append(nb)
	while not stack.is_empty():
		var c: int = stack.pop_back()
		for nb in nbrs4(c):
			if nb != NONE and not seen[nb] and passable(nb):
				seen[nb] = 1
				stack.append(nb)
	for s in sites:
		var ok := false
		for c in s.cells():
			for nb in nbrs4(c):
				if nb != NONE and seen[nb]:
					ok = true
		if not ok:
			return false
	return true


## Every place (not the waterfall) is alive.
func all_alive() -> bool:
	for s in sites:
		if is_place(s.kind) and not s.is_alive():
			return false
	return true


## Puzzle numbers held on this stage.
func held_here() -> Array:
	var out := []
	for s in sites:
		if is_puzzle(s.kind) and s.state == HELD:
			out.append(puzzle_num(s.kind))
	return out


func _is_held(k: int) -> bool:
	return held_here().has(k) or held_elsewhere.has(k)


## Puzzle point `k` can be joined once every lower number is held,
## on this stage or another one.
func puzzle_ready(k: int) -> bool:
	for m in range(1, k):
		if not _is_held(m):
			return false
	return true


## Every puzzle point of the valley is held (and there is a puzzle).
func puzzle_complete() -> bool:
	if puzzle_total == 0:
		return false
	for m in range(1, puzzle_total + 1):
		if not _is_held(m):
			return false
	return true
