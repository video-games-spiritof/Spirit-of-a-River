## Story scenes: a few characters who talk once the stream reaches a place on
## their stage. Their names are for the writer only and are never shown.
class_name Story
extends RefCounted

const GAP := 0.7

## Each scene: the stage it plays on, its cast [sprite, dx, dy, flip] (cells
## from the group's corner), its lines [who, text, shout], and who walks away.
const KARBALA := {
	"stage": 0,
	"cast": [["Cesar", 0, 1, false], ["Soldier", 2, 0, true], ["Soldier", 3, 0, true], ["Soldier", 2, 2, true], ["Soldier", 3, 2, true]],
	"lines": [[[0], "Soldiers, we must crush that opposition at all cost.", false], [[1, 2, 3, 4], "YES SIR !", true]],
	"leave": [0, 1, 2, 3, 4],
}
const HILLAH := {
	"stage": 0,
	"cast": [["Altair", 0, 0, false], ["Samira", 1, 0, true]],
	"lines": [[[0], "It's time, my love.", false], [[1], "Be careful, alright ?", false], [[0], "I will.", false]],
	"leave": [0],
}
const KUT := {
	"stage": 0,
	"cast": [["Adam", 0, 0, false], ["Cain", 1, 0, true]],
	"lines": [
		[[0], "My son, please, do not stain your hands with blood.", false],
		[[1], "And let them destroy our culture, everything we have ? I would rather die !", false],
	],
	"leave": [1],
}


static func scene_for(city: int) -> Variant:
	match city:
		4: return KARBALA
		5: return HILLAH
		6: return KUT
	return null


class Actor:
	var sprite: String
	var x: float
	var y: float
	var flip: bool
	var alpha := 1.0
	var jump := 0.0
	var leaving := false

	func lift() -> float:
		return maxf(sin(jump * PI), 0.0) * 3.0


class Scene:
	var def: Dictionary
	var actors: Array = []
	var started := false
	var line := 0
	var t := 0.0
	var done := false

	func stage() -> int:
		return def.stage

	func trigger() -> void:
		started = true

	func update(dt: float) -> void:
		if started and not done:
			t += dt
			var l: Array = def.lines[line]
			if l[2]:
				for k in l[0]:
					actors[k].jump = fmod(t * 2.2, 1.0) * (1.0 if t < 0.95 else 0.0)
			if t >= Story.line_time(l[1]) + Story.GAP:
				for a in actors:
					a.jump = 0.0
				t = 0.0
				line += 1
				if line >= def.lines.size():
					done = true
					for k in def.leave:
						actors[k].leaving = true
		var wm := float(World.W * World.TILE)
		var hm := float(World.H * World.TILE)
		var dir := Vector2(1, 1).normalized()
		for a in actors:
			if a.leaving:
				a.x += dir.x * 9.0 * dt
				a.y += dir.y * 9.0 * dt
				a.flip = false
				var edge := minf(wm - a.x, hm - a.y)
				if edge < 30.0:
					a.alpha = maxf(edge / 30.0, 0.0)

	## [who, text, fade] of the line being said, or null.
	func bubble() -> Variant:
		if not started or done:
			return null
		var l: Array = def.lines[line]
		var shown := Story.line_time(l[1])
		if t > shown:
			return null
		var fade := minf(minf(t / 0.25, 1.0), (shown - t) / 0.35)
		return [l[0], l[1], clampf(fade, 0.0, 1.0)]

	func walking(k: int) -> bool:
		return actors[k].leaving


static func line_time(text: String) -> float:
	return maxf(1.8 + text.length() * 0.07, 2.6)


## Find a quiet spot for the cast (away from places, the spring and rocks) that
## keeps every place reachable, and claim its cells. Null if there's no room.
static func place(def: Dictionary, world: World, seed: int) -> Scene:
	var gw := 1
	var gh := 1
	for c in def.cast:
		gw = maxi(gw, c[1] + 1)
		gh = maxi(gh, c[2] + 1)
	var rng := Rng.new(seed ^ 0x570A7)
	var spots := []
	for x in range(3, World.W - gw - 3):
		for y in range(3, World.H - gh - 3):
			spots.append(Vector2i(x, y))
	for k in range(spots.size() - 1, 0, -1):
		var j := rng.below(k + 1)
		var tmp = spots[k]
		spots[k] = spots[j]
		spots[j] = tmp
	var t := float(World.TILE)
	for s in spots:
		var cells := []
		for dy in gh:
			for dx in gw:
				cells.append(World.idx(s.x + dx, s.y + dy))
		var quiet := true
		for x in range(maxi(s.x - 2, 0), mini(s.x + gw + 2, World.W)):
			for y in range(maxi(s.y - 2, 0), mini(s.y + gh + 2, World.H)):
				var i := World.idx(x, y)
				if world.site_at[i] != World.NO_SITE or i == world.spring or world.rock[i] or world.fountain[i]:
					quiet = false
		if not quiet:
			continue
		for c in cells:
			world.occupied[c] = 1
		if world.all_reachable():
			var sc := Scene.new()
			sc.def = def
			for c in def.cast:
				var a := Actor.new()
				a.sprite = c[0]
				a.x = (s.x + c[1] + 0.5) * t
				a.y = (s.y + c[2] + 0.8) * t
				a.flip = c[3]
				sc.actors.append(a)
			return sc
		for c in cells:
			world.occupied[c] = 0
	return null
