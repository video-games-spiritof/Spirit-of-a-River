## Life spreading over the valley: green along streams, blooms around awakened places.
class_name Life
extends RefCounted

const GROW_RATE := 0.7
## The temple's steps, in cells from its plaza: trees, then flowers, then grass.
const TEMPLE_TREES := 4.0
const TEMPLE_FLOWERS := 8.5
const INF := 1.0e9

## Grass cover per cell, 0..1 (animated).
var green: PackedFloat32Array
## Lushness (flowers, bushes, trees) per cell, 0..1 (animated).
var lush: PackedFloat32Array
## Chebyshev distance to the nearest water cell (capped).
var dwater: PackedInt32Array
## Which awakened site's bloom covers this cell (for themed decor, -1: none).
var near_site: PackedInt32Array
## Cells kept free of trees so every sleeping place stays reachable.
var keep_clear: PackedByteArray
## Cells of a flower field (the temple's second step).
var flowers: PackedByteArray
## Pale grass over the rest of the stage once all its places are alive, 0..1.
var meadow: PackedFloat32Array
var _meadow_start: PackedFloat32Array
var _meadow_on := false
## Per-cell hashes that pick decor (shared with the renderer).
var h1: PackedFloat32Array
var h2: PackedFloat32Array
var _goal_g: PackedFloat32Array
var _goal_l: PackedFloat32Array
var _start: PackedFloat32Array
var _hash: PackedFloat32Array
var _refresh_timer := 0.0


## Distance from a cell centre to a site's rectangle, in cells (0 inside).
static func dist_to_site(i: int, s: World.Site) -> float:
	var px := World.cx(i) + 0.5
	var py := World.cy(i) + 0.5
	var dx := maxf(maxf(s.x - px, 0.0), px - (s.x + s.w))
	var dy := maxf(maxf(s.y - py, 0.0), py - (s.y + s.h))
	return sqrt(dx * dx + dy * dy)


func _init(world: World) -> void:
	var n := World.n()
	green.resize(n)
	lush.resize(n)
	meadow.resize(n)
	_goal_g.resize(n)
	_goal_l.resize(n)
	_start.resize(n)
	_meadow_start.resize(n)
	_meadow_start.fill(INF)
	dwater.resize(n)
	dwater.fill(255)
	near_site.resize(n)
	near_site.fill(-1)
	keep_clear.resize(n)
	flowers.resize(n)
	h1.resize(n)
	h2.resize(n)
	_hash.resize(n)
	var seed := world.seed & 0xFFFFFFFF
	for i in n:
		var x := World.cx(i)
		var y := World.cy(i)
		h1[i] = Rng.hashf(x, y, seed + 31)
		h2[i] = Rng.hashf(x, y, seed + 32)
		_hash[i] = Rng.hashf(x, y, seed ^ 0x11FE)


## Recompute where life should be, scheduling growth as a gentle wave.
func refresh(world: World, river: River, now: float) -> void:
	var n := World.n()
	# Distance to water (8-connected BFS, capped at 6).
	dwater.fill(255)
	var q: Array[int] = []
	for i in n:
		if river.water[i]:
			dwater[i] = 0
			q.append(i)
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		var d := dwater[c]
		if d >= 6:
			continue
		var x := World.cx(c)
		var y := World.cy(c)
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var nx := x + ox
				var ny := y + oy
				if nx < 0 or ny < 0 or nx >= World.W or ny >= World.H:
					continue
				var m := World.idx(nx, ny)
				if dwater[m] > d + 1:
					dwater[m] = d + 1
					q.append(m)

	for i in n:
		var h := _hash[i]
		var g := 0.0
		var l := 0.0
		var delay := 0.2 + h * 0.6
		var near := -1
		var flower := false
		if not river.water[i] and dwater[i] <= 1:
			g = 1.0
		for k in world.sites.size():
			var s: World.Site = world.sites[k]
			var d := dist_to_site(i, s)
			if s.state == World.FILLING:
				if d <= 1.6 * s.progress():
					g = 1.0
					delay = minf(delay, 0.1)
			elif s.state == World.ALIVE and s.kind == World.TEMPLE:
				# The temple awakens its stage in steps: a ring of trees, then a
				# field of flowers, (springs and animals,) then grass everywhere.
				var j := h - 0.5
				if d <= TEMPLE_TREES + j:
					g = 1.0
					l = 1.0
					delay = 0.3 + d * 0.3 + h * 0.3
					near = k
				elif d <= TEMPLE_FLOWERS + j * 1.5:
					g = 1.0
					l = maxf(l, 0.6)
					flower = true
					delay = 4.0 + (d - TEMPLE_TREES) * 0.4 + h * 0.4
					near = k
				elif g == 0.0:
					# Away from the streams, grass comes last.
					g = 1.0
					delay = 12.0 + (d - TEMPLE_FLOWERS) * 0.45 + h * 0.4
			elif s.state == World.ALIVE:
				var r := World.bloom_radius(s.kind) + (h - 0.5) * 1.4
				if d <= r:
					g = 1.0
					delay = d * 0.35 + h * 0.3
					near = k
				if d <= World.lush_radius(s.kind) + (h - 0.5) * 0.8:
					l = 1.0
		if river.water[i]:
			g = 0.0
			l = 0.0
		if g > _goal_g[i] or l > _goal_l[i]:
			_start[i] = now + delay
		if g < _goal_g[i] or l < _goal_l[i]:
			_start[i] = minf(_start[i], now)
		_goal_g[i] = g
		_goal_l[i] = l
		near_site[i] = near
		flowers[i] = 1 if flower else 0
	_corridors(world, river)

	# Every place on this stage is alive: pale grass spreads out from the
	# green land over the rest of the ground.
	if not _meadow_on and world.all_alive():
		_meadow_on = true
		var dist := PackedInt32Array()
		dist.resize(n)
		dist.fill(-1)
		var mq: Array[int] = []
		for i in n:
			if _goal_g[i] > 0.5 or river.water[i]:
				dist[i] = 0
				mq.append(i)
		var mh := 0
		while mh < mq.size():
			var c := mq[mh]
			mh += 1
			for m in World.nbrs4(c):
				if m != World.NONE and dist[m] == -1:
					dist[m] = dist[c] + 1
					mq.append(m)
		for i in n:
			var dd := 12.0 if dist[i] == -1 else float(dist[i])
			_meadow_start[i] = now + 1.5 + dd * 0.3 + _hash[i] * 0.6


## Greenery for a grown cell (`lsh` in 0..1), as an object name ("" for bare grass).
func green_decor(world: World, i: int, lsh: float) -> String:
	var spr := _green_decor_plain(world, i, lsh)
	# Regions: pines in the mountains, few trees in the desert, reeds in the marshes.
	match world.biome:
		World.Biome.MOUNTAINS:
			if spr == "Tree" and h2[i] < 0.75:
				return "Pine"
		World.Biome.DESERT:
			if (spr == "Tree" or spr == "Pine") and h2[i] < 0.6:
				return "Bush"
		World.Biome.MARSHES:
			if spr == "Bush" and h2[i] < 0.5:
				return "Reeds"
	return spr


func _green_decor_plain(world: World, i: int, lsh: float) -> String:
	var h := h1[i]
	var hh := h2[i]
	var near := near_site[i]
	var near_kind: int = world.sites[near].kind if near != -1 else -1
	if flowers[i] and lsh > 0.3:
		if h < 0.14:
			return "FlowerBush"
		return "TallFlowers" if h < 0.5 else ""
	if near_kind == World.TEMPLE and lsh > 0.5:
		# The ring stays airy (30% fewer trees than at first).
		if h < 0.28:
			return "Pine" if hh < 0.3 else "Tree"
		return "Bush" if h < 0.43 else ""
	if (near_kind == World.MARSH or near_kind == World.TIGRIS) and lsh > 0.5:
		if h < 0.16:
			return "TallReeds" if hh < 0.55 else "Reeds"
		return "Bush" if h < 0.22 else ""
	if near_kind == World.GROVE and lsh > 0.5 and h < 0.5:
		return "Pine" if hh < 0.35 else "Tree"
	if dwater[i] == 1 and h < 0.22:
		return "Reeds"
	if lsh > 0.5:
		if h < 0.1:
			return "Tree"
		if h < 0.2:
			return "FlowerBush"
		if h < 0.28:
			return "Bush"
		if h < 0.36:
			return "TallFlowers"
		return ""
	if h < 0.05:
		return "Bush"
	if h < 0.07:
		return "Tree"
	return ""


func would_be_tree(world: World, i: int, lsh: float) -> bool:
	var s := green_decor(world, i, lsh)
	return s == "Tree" or s == "Pine"


func _is_source(world: World, river: River, i: int) -> bool:
	return river.water[i] or (world.site_at[i] != World.NO_SITE and world.sites[world.site_at[i]].is_alive())


## Keep a free corridor from the water to every sleeping place (and the
## waterfall), preferring routes that avoid future trees.
func _corridors(world: World, river: River) -> void:
	var n := World.n()
	keep_clear.fill(0)
	# Cost of stepping on each free cell (a future tree costs a lot).
	var cost := PackedInt32Array()
	cost.resize(n)
	var src := PackedByteArray()
	src.resize(n)
	for i in n:
		src[i] = 1 if _is_source(world, river, i) else 0
		cost[i] = 13 if would_be_tree(world, i, _goal_l[i]) else 1
	for k in world.sites.size():
		var site: World.Site = world.sites[k]
		if site.state != World.DORMANT or not World.takes_stream(site.kind):
			continue
		var dist := PackedInt32Array()
		dist.resize(n)
		dist.fill(1 << 30)
		var prev := PackedInt32Array()
		prev.resize(n)
		prev.fill(-1)
		# Small integer costs: a bucket queue is simple and fast.
		var buckets := {}
		for i in n:
			if src[i]:
				dist[i] = 0
				if not buckets.has(0):
					buckets[0] = []
				buckets[0].append(i)
		var found := -1
		var d := 0
		while found == -1 and not buckets.is_empty():
			if not buckets.has(d):
				d += 1
				if d > 20000:
					break
				continue
			var list: Array = buckets[d]
			buckets.erase(d)
			for c in list:
				if dist[c] < d:
					continue
				if not src[c]:
					var touches := false
					for m in World.nbrs4(c):
						if m != World.NONE and world.site_at[m] == k:
							touches = true
					if touches:
						found = c
						break
				for m in World.nbrs4(c):
					if m == World.NONE or src[m] or world.rock[m] or world.fountain[m] or world.occupied[m] or world.site_at[m] != World.NO_SITE or m == world.spring:
						continue
					var nd := d + cost[m]
					if nd < dist[m]:
						dist[m] = nd
						prev[m] = c
						if not buckets.has(nd):
							buckets[nd] = []
						buckets[nd].append(m)
			d += 1
		var c2 := found
		while c2 != -1 and not src[c2]:
			keep_clear[c2] = 1
			c2 = prev[c2]


## Jump straight to the grown state (menu backdrop).
func settle() -> void:
	green = _goal_g.duplicate()
	lush = _goal_l.duplicate()
	_start.fill(0.0)


## Advance sites and growth. Returns the sites that just came alive.
func update(world: World, river: River, dt: float, now: float) -> Array:
	var awakened := []
	var filling := false
	for k in world.sites.size():
		var s: World.Site = world.sites[k]
		if s.state == World.FILLING:
			s.t += dt
			filling = true
			if s.t >= World.fill_time(s.kind):
				s.state = World.ALIVE
				s.t = 0.0
				# The waterfall refunds its branch on the stage below instead.
				river.points += World.reward(s.kind)
				if s.kind == World.TEMPLE:
					river.points += world.temple_bonus
				awakened.append(k)
		elif s.state == World.ALIVE:
			s.t += dt
	_refresh_timer -= dt
	if not awakened.is_empty() or (filling and _refresh_timer <= 0.0):
		_refresh_timer = 0.25
		refresh(world, river, now)

	var n := World.n()
	var step := dt * GROW_RATE
	if _meadow_on:
		for i in n:
			if now >= _meadow_start[i]:
				meadow[i] = minf(meadow[i] + dt * 0.6, 1.0)
	for i in n:
		if now < _start[i]:
			continue
		green[i] += clampf(_goal_g[i] - green[i], -step * 2.0, step)
		lush[i] += clampf(_goal_l[i] - lush[i], -step * 2.0, step * 0.6)
	# Trees become obstacles as soon as they appear.
	for i in n:
		var t := not keep_clear[i] and not river.water[i] and not world.rock[i] and not world.fountain[i] \
			and not world.occupied[i] and world.site_at[i] == World.NO_SITE and i != world.spring \
			and green[i] > 0.85 and would_be_tree(world, i, lush[i])
		world.tree[i] = 1 if t else 0
	return awakened
