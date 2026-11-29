## The river as a set of branches. Each new branch costs one branch point.
## The open branch can be extended or undone; once it reaches a dormant place it
## locks forever, and the place starts filling.
class_name River
extends RefCounted

## Why a stream can't go somewhere.
enum Block { NONE, ROCK, TREE, CROWDED, NO_POINTS, BUSY, TAKEN, NOT_WATER, LOCKED }

## The result of growing a stream: nothing special, blocked, or connected to a site.
enum Out { NONE, BLOCKED, CONNECTED }


class Branch:
	## Cell the branch grew from (water or an awakened place).
	var origin: int
	var cells: Array[int] = []
	## Index into `cells` where each stroke began.
	var strokes: Array[int] = [0]
	var locked := false

	func _init(o: int) -> void:
		origin = o

	func tip() -> int:
		return cells.back() if not cells.is_empty() else origin


var water: PackedByteArray
var branches: Array = []
var points := 1
## The branch being drawn (-1: none).
var open := -1
## Branches holding puzzle points, in the order they were joined.
var held: Array[int] = []


func _init(world: World) -> void:
	water.resize(World.n())
	water[world.spring] = 1


static func _chebyshev(a: int, b: int) -> int:
	return maxi(absi(World.cx(a) - World.cx(b)), absi(World.cy(a) - World.cy(b)))


func is_source(world: World, i: int) -> bool:
	if water[i]:
		return true
	var s := world.site_at[i]
	return s != World.NO_SITE and world.sites[s].is_alive()


## Where a new branch could start right now: [source cell, first free cell] pairs.
## Empty while a stream is open or without a branch point.
func exits(world: World) -> Array:
	var out := []
	if open != -1 or points == 0:
		return out
	for c in World.n():
		if not is_source(world, c):
			continue
		for m in World.nbrs4(c):
			if m == World.NONE or world.site_at[m] != World.NO_SITE:
				continue
			if check(world, c, m)[0] == Out.NONE:
				out.append([c, m])
	return out


## Begin a stroke near cell `at`. Returns [tip, Block.NONE] or [-1, block].
func start(world: World, at: int) -> Array:
	if open != -1:
		var tip: int = branches[open].tip()
		if _chebyshev(at, tip) <= 1:
			branches[open].strokes.append(branches[open].cells.size())
			return [tip, Block.NONE]
		return [-1, Block.BUSY]
	# Nearest source within one cell.
	var x := World.cx(at)
	var y := World.cy(at)
	var best_d := 99
	var origin := -1
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var nx := x + ox
			var ny := y + oy
			if nx < 0 or ny < 0 or nx >= World.W or ny >= World.H:
				continue
			var c := World.idx(nx, ny)
			if is_source(world, c) and ox * ox + oy * oy < best_d:
				best_d = ox * ox + oy * oy
				origin = c
	if origin == -1:
		return [-1, Block.NOT_WATER]
	if points == 0:
		return [-1, Block.NO_POINTS]
	points -= 1
	branches.append(Branch.new(origin))
	open = branches.size() - 1
	return [origin, Block.NONE]


## Can the open branch grow from `tip` into `c`? Returns [Out, value].
func check(world: World, tip: int, c: int) -> Array:
	var s := world.site_at[c]
	if s != World.NO_SITE:
		var site: World.Site = world.sites[s]
		if site.state == World.DORMANT:
			if World.is_puzzle(site.kind) and not world.puzzle_ready(World.puzzle_num(site.kind)):
				return [Out.BLOCKED, Block.LOCKED]
			if site.kind == World.TIGRIS and not world.tigris_open:
				return [Out.BLOCKED, Block.LOCKED]
			if World.takes_stream(site.kind):
				return [Out.CONNECTED, s]
		return [Out.BLOCKED, Block.TAKEN]
	if world.rock[c] or world.fountain[c] or world.occupied[c]:
		return [Out.BLOCKED, Block.ROCK]
	if world.tree[c]:
		return [Out.BLOCKED, Block.TREE]
	if water[c] or c == world.spring:
		return [Out.BLOCKED, Block.CROWDED]
	for nb in World.nbrs4(c):
		if nb != World.NONE and nb != tip and water[nb]:
			return [Out.BLOCKED, Block.CROWDED]
	return [Out.NONE, 0]


## Grow the open branch from `tip` toward `target`, 4-connected.
## Returns [new tip, Out, value].
func step_toward(world: World, tip: int, target: int) -> Array:
	if open == -1:
		return [tip, Out.NONE, 0]
	var b: int = open
	var last := [Out.NONE, 0]
	for _i in 32:
		if tip == target:
			break
		var dx := World.cx(target) - World.cx(tip)
		var dy := World.cy(target) - World.cy(tip)
		var hcell := (tip + 1 if dx > 0 else tip - 1) if dx != 0 else -1
		var vcell := (tip + World.W if dy > 0 else tip - World.W) if dy != 0 else -1
		var order := [hcell, vcell] if absi(dx) >= absi(dy) else [vcell, hcell]
		var moved := false
		for c in order:
			if c == -1:
				continue
			var r := check(world, tip, c)
			if r[0] == Out.NONE:
				water[c] = 1
				branches[b].cells.append(c)
				tip = c
				moved = true
				last = [Out.NONE, 0]
				break
			elif r[0] == Out.CONNECTED:
				var s: int = r[1]
				# Let the water flow one cell into the place.
				water[c] = 1
				branches[b].cells.append(c)
				open = -1
				if World.is_puzzle(world.sites[s].kind):
					# Held until the whole puzzle is joined.
					world.sites[s].state = World.HELD
					held.append(b)
					if world.puzzle_complete():
						solve(world)
				else:
					branches[b].locked = true
					world.sites[s].state = World.FILLING
					world.sites[s].t = 0.0
				return [c, Out.CONNECTED, s]
			else:
				last = r
		if not moved:
			return [tip, last[0], last[1]]
	return [tip, last[0], last[1]]


## End the current stroke; an open branch with no cells is cancelled.
func end_stroke() -> void:
	if open == -1:
		return
	var br: Branch = branches[open]
	if br.strokes.size() > 1 and br.strokes.back() == br.cells.size():
		br.strokes.pop_back()
	if br.cells.is_empty():
		branches.pop_back()
		open = -1
		points += 1


## Every puzzle point is joined: lock their streams and awaken the shrine.
func solve(world: World) -> void:
	for b in held:
		branches[b].locked = true
	held.clear()
	for s in world.sites:
		if World.is_puzzle(s.kind):
			s.state = World.ALIVE
			s.t = 0.0
		elif s.kind == World.SHRINE:
			s.state = World.FILLING
			s.t = 0.0


## Something to undo: the open stream, or the last held puzzle stream.
func can_undo() -> bool:
	return open != -1 or not held.is_empty()


## The puzzle number held by this stage's most recent held stream (0: none).
func last_held(world: World) -> int:
	if held.is_empty():
		return 0
	var br: Branch = branches[held.back()]
	if br.cells.is_empty():
		return 0
	var s := world.site_at[br.cells.back()]
	if s == World.NO_SITE:
		return 0
	return World.puzzle_num(world.sites[s].kind)


## Undo the last stroke of the open branch, or else release the last held
## puzzle point. Locked branches never undo.
func undo(world: World) -> bool:
	if open == -1:
		if held.is_empty():
			return false
		var hb: int = held.pop_back()
		var br: Branch = branches[hb]
		branches.remove_at(hb)
		for c in br.cells:
			water[c] = 0
			var s := world.site_at[c]
			if s != World.NO_SITE:
				world.sites[s].state = World.DORMANT
		for k in held.size():
			if held[k] > hb:
				held[k] -= 1
		points += 1
		return true
	var ob: Branch = branches[open]
	var from: int = ob.strokes.pop_back() if not ob.strokes.is_empty() else 0
	for k in range(from, ob.cells.size()):
		water[ob.cells[k]] = 0
	ob.cells.resize(from)
	if ob.strokes.is_empty() or ob.cells.is_empty():
		branches.pop_back()
		open = -1
		points += 1
	return true


## Distance (in cells, along water) from the spring, for the ending wave.
func water_distance(world: World) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(World.n())
	d.fill(1 << 30)
	d[world.spring] = 0
	var q: Array[int] = [world.spring]
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		for nb in World.nbrs4(c):
			if nb != World.NONE and water[nb] and d[nb] == 1 << 30:
				d[nb] = d[c] + 1
				q.append(nb)
	return d
