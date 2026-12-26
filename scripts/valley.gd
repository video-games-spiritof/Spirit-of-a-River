## One valley: one or more stages linked by waterfalls. Each stage has its own
## places, streams, life and creatures; branch points travel with you.
class_name Valley
extends RefCounted

## Seconds of resting the cursor on a waves sign to travel (one per wave).
const HOVER_TRAVEL := 3.0
const TRAVEL_TIME := 1.2
const PAINT_DT := 1.0 / 12.0

enum { PLAYING, TRAVEL, ENDING }


## One level of the valley.
class Stage:
	var world: World
	var river: River
	var life: Life
	var fauna: Fauna
	var img: Image
	var cells: ImageTexture

	func _init(seed: int, layout: World.Layout) -> void:
		world = World.generate(seed, layout)
		river = River.new(world)
		if layout.source == World.Source.POOL:
			river.points = 0 # branches arrive with you through the waterfall
		life = Life.new(world)
		life.refresh(world, river, 0.0)
		fauna = Fauna.new(seed)
		img = Image.create(World.W, World.H, false, Image.FORMAT_RGBA8)
		cells = ImageTexture.create_from_image(img)

	## The waves signs: each waterfall (down) and the plunge pool (up).
	## Each is [top (iso px), to, open, fill].
	func signs() -> Array:
		var out := []
		for f in world.fall_to:
			var s: World.Site = world.sites[f[0]]
			var c := s.center() * World.TILE
			out.append([Gfx.iso(c) - Vector2(0, 30), f[1], s.is_alive(), s.progress()])
		if world.source == World.Source.POOL and world.parent != -1:
			var g := (Vector2(World.cx(world.spring), World.cy(world.spring)) + Vector2(0.5, 0.5)) * World.TILE + Vector2(20, 4)
			out.append([Gfx.iso(g) - Vector2(0, 30), world.parent, true, 0.0])
		return out


var stages: Array = []
var cur := 0
var time := 0.0
var tip := -1
var paused := false
var hover := 0.0
var hover_to := -1
var all_alive_for := 0.0
var last_puff := -10.0
var scene: Story.Scene = null
var state := PLAYING
var travel_t := 0.0
var travel_to := 0
var gift := false
var end_t := 0.0
var end_dist := PackedInt32Array()
var end_reach := 0.0
var _paint_acc := 0.0
## The ending line is on screen (time to save).
var finished := false
## The player is done with this valley (clicked after the ending, map button, or Esc).
var exit := false
## Menu backdrop: an already-alive valley, no input.
var demo := false
var screen := Vector2(1280, 720)


func _init(seed: int, layouts: Array, def: Variant = null) -> void:
	World.set_dims(24, 24)
	for k in layouts.size():
		stages.append(Stage.new(seed + k * 0x51ED, layouts[k]))
	# The puzzle spans the whole valley.
	var total := 0
	for st in stages:
		total += st.world.puzzle_total
	for st in stages:
		st.world.puzzle_total = total
	if def != null and def.stage < stages.size():
		var st: Stage = stages[def.stage]
		scene = Story.place(def, st.world, seed)
		st.life.refresh(st.world, st.river, 0.0)


## A valley that is already fully alive, for the menu backdrop.
static func make_demo(seed: int) -> Valley:
	var g := Valley.new(seed, World.single(World.Biome.PLAINS, seed))
	g.demo = true
	var st: Stage = g.stages[0]
	for s in st.world.sites:
		s.state = World.ALIVE
		s.t = 10.0
	st.life.refresh(st.world, st.river, 0.0)
	st.life.settle()
	for k in st.world.sites.size():
		st.fauna.awaken(st.world, k)
	st.fauna.particles.clear()
	return g


func st() -> Stage:
	return stages[cur]


## Scale and offset that show the whole island, as large as the screen allows.
func fit() -> Array:
	var m := Gfx.canvas()
	var s := minf(screen.x / m.x, screen.y / m.y)
	return [s, (screen - m * s) / 2.0]


## Each stage learns which puzzle points are held on the others, and whether
## the Tigris may be joined (every other place alive).
func _sync_puzzle() -> void:
	var rest_alive := true
	for s in stages:
		for x in s.world.sites:
			if World.is_place(x.kind) and x.kind != World.TIGRIS and not x.is_alive():
				rest_alive = false
	var held := []
	for s in stages:
		s.world.tigris_open = rest_alive
		held.append(s.world.held_here())
	for k in stages.size():
		var other := []
		for j in stages.size():
			if j != k:
				other.append_array(held[j])
		stages[k].world.held_elsewhere = other


func _changed() -> void:
	st().life.refresh(st().world, st().river, time)


## Gentle feedback when the stream can't go somewhere: a puff of dust and a soft tock.
func _refuse(at: Vector2) -> void:
	if time - last_puff > 0.35:
		last_puff = time
		st().fauna.puff(at.x, at.y)
		Sfx.blocked()


# --- HUD layout (screen pixels): undo, drops and leaves top-left (twice as big), map top-right.
func _hud_unit() -> float:
	return maxf(roundf(fit()[0] * 0.75), 1.0)


func undo_rect() -> Rect2:
	var l := 2.0 * _hud_unit()
	return Rect2(3.0 * l, 3.0 * l, 13.0 * l, 13.0 * l)


func home_rect() -> Rect2:
	var u := _hud_unit()
	return Rect2(screen.x - 16.0 * u, 3.0 * u, 13.0 * u, 13.0 * u)


## Can the current stage undo now? A held puzzle point can only be released if
## it's the highest number held anywhere in the valley.
func may_undo() -> bool:
	var s := st()
	if not s.river.can_undo():
		return false
	if s.river.open != -1:
		return true
	var n := s.river.last_held(s.world)
	if n < 0:
		return false
	var top := -1
	for o in stages:
		for h in o.world.held_here():
			top = maxi(top, h)
	return top == n


func _undo(at: Vector2) -> void:
	if may_undo() and st().river.undo(st().world):
		Sfx.undo()
		_changed()
	else:
		_refuse(at)


func _travel(to: int, is_gift: bool) -> void:
	if tip != -1:
		tip = -1
		st().river.end_stroke()
	hover = 0.0
	state = TRAVEL
	travel_t = 0.0
	travel_to = to
	gift = is_gift
	Sfx.splash()


func _cell_center(i: int) -> Vector2:
	return (Vector2(World.cx(i), World.cy(i)) + Vector2(0.5, 0.5)) * World.TILE


func _input(dt: float) -> void:
	var f := fit()
	var sc: float = f[0]
	var off: Vector2 = f[1]
	var mouse := Ctl.mouse
	var mouse_c := (mouse - off) / sc
	var mouse_w := Gfx.uniso(mouse_c)
	var cell := -1
	var c := (mouse_w / World.TILE).floor()
	if c.x >= 0 and c.y >= 0 and c.x < World.W and c.y < World.H:
		cell = World.idx(int(c.x), int(c.y))

	if Ctl.key(KEY_SPACE):
		paused = not paused
	if Ctl.key(KEY_ESCAPE):
		exit = true

	# Corner buttons (mouse-only play).
	var on_ui := undo_rect().has_point(mouse) or home_rect().has_point(mouse)
	if Ctl.pressed and tip == -1:
		if undo_rect().has_point(mouse):
			Ctl.eat()
			_undo(mouse_w)
			return
		if home_rect().has_point(mouse):
			Ctl.eat()
			Sfx.click()
			exit = true
			return

	# Rest the cursor on an open waves sign to travel to the next stage up or down.
	var near: Variant = null
	for sg in st().signs():
		if sg[2] and (mouse_c - (sg[0] + Vector2(0, 5))).length() < 12.0:
			near = sg
			break
	if tip == -1 and near != null:
		if near[1] != hover_to:
			hover_to = near[1]
			hover = 0.0
		hover += dt
		if hover >= HOVER_TRAVEL and near[1] < stages.size():
			_travel(near[1], false)
			return
	else:
		hover = maxf(hover - dt * 2.0, 0.0)

	var s := st()
	if Ctl.pressed and not on_ui and cell != -1:
		var r: Array = s.river.start(s.world, cell)
		if r[1] == River.Block.NONE:
			tip = r[0]
		elif r[1] != River.Block.NOT_WATER:
			_refuse(mouse_w)

	if tip != -1:
		if Ctl.down:
			if cell != -1:
				var r: Array = s.river.step_toward(s.world, tip, cell)
				var new_tip: int = r[0]
				if new_tip != tip:
					Sfx.drip()
					_changed()
				tip = new_tip
				if r[1] == River.Out.CONNECTED:
					tip = -1
					connected(r[2])
				elif r[1] == River.Out.BLOCKED:
					_refuse((_cell_center(new_tip) + mouse_w) / 2.0)
		else:
			s.river.end_stroke()
			tip = -1
			_changed()
	elif Ctl.key(KEY_Z) or Ctl.key(KEY_BACKSPACE):
		_undo(mouse_w)


## A stream reached place `k` on the current stage.
func connected(k: int) -> void:
	var s := st()
	Sfx.connect_sound()
	# The story nearby starts as the stream reaches a place.
	if scene != null and scene.stage() == cur:
		scene.trigger()
	var site: World.Site = s.world.sites[k]
	if World.is_puzzle(site.kind) and site.is_alive():
		# The puzzle is solved: lock it on every stage, and every point lights up.
		for j in stages.size():
			var o: Stage = stages[j]
			var has_puzzle := false
			for x in o.world.sites:
				if World.is_puzzle(x.kind):
					has_puzzle = true
			if j != cur and has_puzzle:
				o.river.solve(o.world)
				o.life.refresh(o.world, o.river, time)
			for p in o.world.sites.size():
				if World.is_puzzle(o.world.sites[p].kind):
					o.fauna.awaken(o.world, p)
		Sfx.awaken()
	_changed()


func all_alive() -> bool:
	for s in stages:
		if not s.world.all_alive():
			return false
	return true


func place_count() -> Vector2i:
	var alive := 0
	var total := 0
	for s in stages:
		for x in s.world.sites:
			if World.is_place(x.kind):
				total += 1
				if x.is_alive():
					alive += 1
	return Vector2i(alive, total)


func update(dt: float, scr: Vector2) -> void:
	screen = scr
	dt = minf(dt, 0.1)
	time += dt
	_sync_puzzle()
	if scene != null:
		scene.update(dt)
	if state == PLAYING and not demo:
		_input(dt)
	var sim_dt := 0.0 if paused else dt

	# Places keep awakening on every stage; creatures live where you are.
	for k in stages.size():
		var s: Stage = stages[k]
		for idx in s.life.update(s.world, s.river, sim_dt, time):
			if s.world.sites[idx].kind == World.FALL:
				var to := -1
				for f in s.world.fall_to:
					if f[0] == idx:
						to = f[1]
				if k == cur and state == PLAYING and to != -1:
					state = TRAVEL
					travel_t = 0.0
					travel_to = to
					gift = true
					Sfx.splash()
			else:
				s.fauna.awaken(s.world, idx)
				if k == cur:
					Sfx.awaken()
	var s := st()
	s.fauna.update(sim_dt, s.world, s.river.water)

	var pc := place_count()
	var has_kind := func(kind: int) -> bool:
		for x in s.world.sites:
			if x.kind == kind and x.is_alive():
				return true
		return false
	var water_cells := maxi(s.river.water.count(1) - 1, 0)
	Sfx.update(dt, ceili(pc.x * 5.0 / maxi(pc.y, 1)), water_cells, has_kind.call(World.GROVE),
		has_kind.call(World.POND) or has_kind.call(World.MARSH), state == ENDING)

	match state:
		PLAYING:
			if all_alive() and tip == -1 and not demo:
				all_alive_for += sim_dt
				if all_alive_for > 3.0:
					end_dist = s.river.water_distance(s.world)
					var mx := 0
					for d in end_dist:
						if d < 1 << 30:
							mx = maxi(mx, d)
					state = ENDING
					end_t = 0.0
					end_reach = mx / 10.0
					Sfx.finale()
		TRAVEL:
			var before := travel_t
			travel_t += dt
			if before < TRAVEL_TIME / 2.0 and travel_t >= TRAVEL_TIME / 2.0:
				# Branch points travel with you; the first descent refunds the waterfall's branch.
				var carried: int = st().river.points + (1 if gift else 0)
				st().river.points = 0
				cur = travel_to
				st().river.points += carried
				_paint_acc = PAINT_DT
			if travel_t >= TRAVEL_TIME:
				state = PLAYING
		ENDING:
			var before := end_t * 10.0
			end_t += dt
			var after := end_t * 10.0
			for i in end_dist.size():
				var d := float(end_dist[i])
				if end_dist[i] < 1 << 30 and d >= before and d < after:
					var p := _cell_center(i)
					for _n in 3:
						st().fauna.sparkle_at(p.x, p.y)
			if end_t > end_reach:
				finished = true
			if end_t > end_reach + 3.0 and (Ctl.pressed or Ctl.key(KEY_ESCAPE)):
				Ctl.eat()
				exit = true


## Upload the current stage's ground data to the shader (a few times a second).
func paint_ground(mat: ShaderMaterial, dt: float, force := false) -> void:
	_paint_acc += dt
	if _paint_acc >= PAINT_DT or force:
		_paint_acc = 0.0
		var s := st()
		Render.ground_params(mat, s.img, s.cells, s.world, s.river, s.life, time)
	mat.set_shader_parameter("time_s", time)


# --- Drawing (the stage layers draw in canvas pixels, the rest in screen pixels) ---
func draw_island(ci: CanvasItem) -> void:
	Render.draw_island(ci, st().world, st().life, time)


func draw_scene(ci: CanvasItem) -> void:
	var s := st()
	var people := []
	if scene != null and scene.stage() == cur:
		for j in scene.actors.size():
			var a: Story.Actor = scene.actors[j]
			# A little bob in the step while walking away.
			var bob := (sin(time * 8.0 + j) * 0.5 + 0.5) * 0.8 if scene.walking(j) else 0.0
			people.append([a.sprite, a.x, a.y, a.flip, a.alpha, a.lift() + bob])
	# The branching glow goes away with the ending.
	Render.draw_scene(ci, s.world, s.river, s.life, s.fauna, time, not demo and state != ENDING, people)
	for sg in s.signs():
		var shown: float = sg[3] if not sg[2] else (hover / HOVER_TRAVEL if sg[1] == hover_to else 0.0)
		Render.draw_waves(ci, sg[0].x, sg[0].y, shown, time)
	if state == ENDING:
		var f := clampf((end_t - end_reach) / 3.0, 0.0, 1.0)
		Gfx.rect(ci, 0, 0, Gfx.canvas().x, Gfx.canvas().y, Color(1.0, 0.95, 0.82, 0.14 * f))


## The space around the island: a calm dusk gradient with a soft glow behind it.
static func draw_backdrop(ci: CanvasItem, scr: Vector2, t: float) -> void:
	var top := Color(0.16, 0.22, 0.30)
	var bottom := Color(0.11, 0.10, 0.18)
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(scr.x, 0), scr, Vector2(0, scr.y)]), PackedColorArray([top, top, bottom, bottom]))
	var c := Vector2(scr.x / 2.0, scr.y * 0.48)
	for k in 24:
		ci.draw_circle(c, maxf(scr.x, scr.y) * (0.12 + k * 0.02), Color(0.95, 0.85, 0.70, 0.007))
	# A few slow mist banks drifting below the island.
	for k in 5:
		var x := fmod(t * (6.0 + k) + k * 300.0, scr.x + 400.0) - 200.0
		Gfx.ellipse(ci, x, scr.y * (0.78 + 0.04 * k), 160.0 + 30.0 * k, 18.0, Color(0.85, 0.88, 0.95, 0.05))


## A speech bubble above `at` (screen pixels), wrapped to a few short lines.
static func draw_bubble(ci: CanvasItem, scr: Vector2, at: Vector2, text: String, fade: float, scale: float) -> void:
	var size := clampf(8.0 * scale, 14.0, 26.0)
	var max_w := size * 13.0
	var lines: Array[String] = []
	var line := ""
	for word in text.split(" "):
		var test := word if line == "" else line + " " + word
		if Gfx.text_width(test, size) > max_w and line != "":
			lines.append(line)
			line = word
		else:
			line = test
	lines.append(line)
	var lh := size * 0.95
	var tw := 0.0
	for l in lines:
		tw = maxf(tw, Gfx.text_width(l, size))
	var pad := size * 0.45
	var bw := tw + pad * 2.0
	var bh := lh * lines.size() + pad * 1.4
	var tail := size * 0.5
	var x := clampf(at.x - bw / 2.0, 4.0, scr.x - bw - 4.0)
	var y := maxf(at.y - bh - tail, 4.0)
	var paper := Color(1.0, 0.98, 0.92, 0.94 * fade)
	var ink := Color(0.16, 0.13, 0.22, fade)
	var r := pad * 0.6
	# Soft shadow, body with rounded corners, tail pointing at the speaker.
	Gfx.rect(ci, x + 2.0, y + 3.0, bw, bh, Color(0.10, 0.09, 0.16, 0.35 * fade))
	Gfx.rect(ci, x + r, y, bw - 2.0 * r, bh, paper)
	Gfx.rect(ci, x, y + r, bw, bh - 2.0 * r, paper)
	for p in [Vector2(x + r, y + r), Vector2(x + bw - r, y + r), Vector2(x + r, y + bh - r), Vector2(x + bw - r, y + bh - r)]:
		ci.draw_circle(p, r, paper)
	var tx := clampf(at.x, x + r * 2.0, x + bw - r * 2.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tx - tail * 0.6, y + bh - 0.5), Vector2(tx + tail * 0.6, y + bh - 0.5), Vector2(at.x, y + bh + tail)]), paper)
	for k in lines.size():
		Gfx.text(ci, lines[k], x + pad, y + pad * 0.7 + lh * (k + 0.8), size, ink)


## Everything drawn over the stage picture: bubbles, the travel fade, the HUD,
## the cursor wisp and the ending line.
func draw_overlay(ci: CanvasItem) -> void:
	var f := fit()
	var s: float = f[0]
	var off: Vector2 = f[1]
	# Speech bubbles, in screen space so the words stay crisp.
	if scene != null and scene.stage() == cur:
		var b: Variant = scene.bubble()
		if b != null:
			# One bubble: above the speaker, or above the middle of a chorus.
			var x := 0.0
			var y := INF
			for k in b[0]:
				var a: Story.Actor = scene.actors[k]
				var head := Gfx.iso(Vector2(a.x - a.lift(), a.y - a.lift())) - Vector2(0, 19)
				x += head.x
				y = minf(y, head.y)
			x /= b[0].size()
			draw_bubble(ci, screen, off + Vector2(x, y) * s, b[1], b[2], s)

	# Travel: a gentle fade through the dusk (no bright flash).
	if state == TRAVEL:
		var x := 1.0 - absf((travel_t / TRAVEL_TIME) * 2.0 - 1.0)
		var a := x * x * (3.0 - 2.0 * x)
		Gfx.rect(ci, 0, 0, screen.x, screen.y, Color(0.11, 0.12, 0.20, a))
		Gfx.rect(ci, 0, 0, screen.x, screen.y, Color(0.45, 0.60, 0.85, 0.08 * a))

	if state == PLAYING and not demo:
		_draw_hud(ci, s)
		# The spirit: a small wisp of light following the cursor.
		var m := Ctl.mouse
		var r := 1.0 + sin(time * 4.0) * 0.5
		var a := 1.0 if tip != -1 else 0.75
		if Stage3D.supports(self):
			Stage3D.draw_wisp(ci, m, s, time)
		else:
			ci.draw_circle(m, (7.0 + r) * s, Color(0.85, 0.97, 1.0, 0.10 * a))
			ci.draw_circle(m, (4.0 + r * 0.5) * s, Color(0.9, 1.0, 1.0, 0.22 * a))
			Gfx.rect(ci, m.x - s, m.y - s, 2.0 * s, 2.0 * s, Color(1, 1, 1, a))
		if paused:
			Gfx.rect(ci, 0, 0, screen.x, screen.y, Color(0.13, 0.12, 0.2, 0.25))

	if state == ENDING and end_t > end_reach:
		var fa := minf((end_t - end_reach) / 3.0, 1.0)
		var tigris := false
		for st2 in stages:
			for x in st2.world.sites:
				if x.kind == World.TIGRIS:
					tigris = true
		var title := "The Tigris flows again." if tigris else "The valley breathes again."
		var ts := roundf(screen.y / 14.0)
		var width := Gfx.text_width(title, ts)
		if width > screen.x * 0.9:
			ts = floorf(ts * screen.x * 0.9 / width)
		width = Gfx.text_width(title, ts)
		var tx := (screen.x - width) / 2.0
		var ty := screen.y * 0.45
		var low := Stage3D.supports(self)
		var shade := Color(1.0, 0.97, 0.88, 0.8 * fa) if low else Color(0.13, 0.12, 0.2, 0.5 * fa)
		Gfx.text(ci, title, tx + 2.0, ty + 2.0, ts, shade)
		Gfx.text(ci, title, tx, ty, ts, Color(0.08, 0.15, 0.36, fa) if low else Color(1.0, 0.98, 0.93, fa))


func _draw_hud(ci: CanvasItem, _s: float) -> void:
	var u := _hud_unit()
	var mouse := Ctl.mouse
	var bg := Color(0.13, 0.12, 0.2, 0.35)
	var can_undo := may_undo() and tip == -1
	for b in [[undo_rect(), "Undo", can_undo, 2.0 * u], [home_rect(), "Home", true, u]]:
		var r: Rect2 = b[0]
		var hov: bool = b[2] and r.has_point(mouse)
		ci.draw_rect(r, Color(0.27, 0.16, 0.24, 0.6) if hov else bg)
		var a := 0.25 if not b[2] else (1.0 if hov else 0.6)
		Gfx.spr_scaled(ci, b[1], r.position.x + 2.0 * b[3], r.position.y + 3.0 * b[3], b[3], Color(1.0, 0.97, 0.88, a))
	var l := 2.0 * u
	var x0 := 19.0 * l
	var leaves := []
	for s in stages:
		for x in s.world.sites:
			if World.is_place(x.kind):
				leaves.append(x.is_alive())
	var points: int = st().river.points
	Gfx.rect(ci, x0, 3.0 * l, (5.0 + leaves.size() * 9.0) * l, 25.0 * l, bg)
	for k in maxi(points, 1):
		Gfx.spr_scaled(ci, "Drop", x0 + (3.0 + k * 9.0) * l, 6.0 * l, l, Color(1, 1, 1, 0.25) if points == 0 else Color.WHITE)
	for k in leaves.size():
		Gfx.spr_scaled(ci, "Leaf", x0 + (3.0 + k * 9.0) * l, 17.0 * l, l, Color.WHITE if leaves[k] else Color(0.35, 0.35, 0.4, 0.8))
