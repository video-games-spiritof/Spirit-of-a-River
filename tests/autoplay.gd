## A simple player for tests and screenshots: it finds a stream path to the
## next place it may join and draws it, then waits for the place to awaken.
extends RefCounted


## Path (list of cells, from a water cell) to site `k`, or [].
static func plan(world: World, river: River, k: int) -> Array:
	var parent := {}
	var q := []
	for c in World.n():
		if river.is_source(world, c):
			parent[c] = -1
			q.append(c)
	var head := 0
	while head < q.size():
		var c: int = q[head]
		head += 1
		for nb in World.nbrs4(c):
			if nb == World.NONE or parent.has(nb):
				continue
			var r: Array = river.check(world, c, nb)
			if r[0] == River.Out.CONNECTED and r[1] == k:
				var path := [nb]
				var p := c
				while p != -1:
					path.push_front(p)
					p = parent[p]
				return path
			if r[0] == River.Out.NONE:
				# Keep clear of the path so far (streams can't run side by side).
				var ok := true
				var p2: int = parent[c]
				for m in World.nbrs4(nb):
					if m != World.NONE and m != c and m == p2:
						ok = false
				if ok:
					parent[nb] = c
					q.append(nb)
	return []


## Draw one stream on the current stage, if a place is waiting. True if it did.
static func step(v: Valley) -> bool:
	var s: Valley.Stage = v.st()
	if s.river.open != -1 or s.river.points == 0:
		return false
	for k in s.world.sites.size():
		var site: World.Site = s.world.sites[k]
		if site.state != World.DORMANT or not World.takes_stream(site.kind):
			continue
		var path := plan(s.world, s.river, k)
		if path.is_empty():
			continue
		var r: Array = s.river.start(s.world, path[0])
		if r[1] != River.Block.NONE:
			return false
		var tip: int = r[0]
		for c in path.slice(1):
			var o: Array = s.river.step_toward(s.world, tip, c)
			tip = o[0]
			if o[1] == River.Out.CONNECTED:
				v.connected(o[2])
				break
			if o[1] == River.Out.BLOCKED:
				break
		s.river.end_stroke()
		s.life.refresh(s.world, s.river, v.time)
		return true
	return false


## Go toward a stage that still has sleeping places, once this one rests
## (nothing filling, nothing left to join here).
static func move_on(v: Valley) -> void:
	if v.state != Valley.PLAYING:
		return
	var here: Valley.Stage = v.st()
	for x in here.world.sites:
		if x.state == World.FILLING:
			return
	if not _done(here):
		return
	# Breadth-first over the open signs, to the nearest unfinished stage.
	var prev := {v.cur: -1}
	var q := [v.cur]
	while not q.is_empty():
		var k: int = q.pop_front()
		if k != v.cur and not _done(v.stages[k]):
			while prev[k] != v.cur:
				k = prev[k]
			v._travel(k, false)
			return
		for sg in v.stages[k].signs():
			if sg[2] and sg[1] < v.stages.size() and not prev.has(sg[1]):
				prev[sg[1]] = k
				q.append(sg[1])


static func _done(s: Valley.Stage) -> bool:
	for x in s.world.sites:
		if x.state == World.DORMANT:
			return false
	return true
