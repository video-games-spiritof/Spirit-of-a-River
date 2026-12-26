## The app: menus over a living valley, save slots, options, the map of Iraq,
## and the valleys themselves.
extends Control

const SaveScript := preload("res://scripts/save.gd")
const Layer := preload("res://scripts/layer.gd")
const CREAM := Color(1.0, 0.97, 0.88, 1.0)
const INK := Color(0.13, 0.12, 0.2, 1.0)

## Tallest 3D picture, in pixels.
const MAX_LINES := 1080.0

enum Screen { MENU, SLOTS, OPTIONS, COUNTRY, VALLEY }

var screen := Screen.MENU
var new_game := true
var confirm := -1
var demo: Valley = null
var valley: Valley = null
var slot := 0
var progress = SaveScript.Slot.new(0)
var city := 0
var replay := false
var saved := false
var map: CountryMap = null
var map_hover := -1
var slots := []
var time := 0.0
## Widgets of this frame, drawn by the overlay: [kind, ...].
var _ui := []

var _viewport: SubViewport
var _ground_mat: ShaderMaterial
var _post_mat: ShaderMaterial
var _picture: TextureRect
## The low-poly renderer (see scripts/lowpoly/stage3d.gd).
var _viewport3d: SubViewport
var _stage3d: Stage3D
var _marks: Node2D
var _show_fps := false
var _layers := []


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_refresh_slots()
	Sfx.set_master(Saves.volume())

	var back := _layer(self, _draw_backdrop)
	back.name = "Backdrop"
	# The stage is drawn small, in canvas pixels, then scaled up with lighting.
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_layer(_viewport, func(ci): if _view(): _view().draw_island(ci))
	var ground := _layer(_viewport, func(ci): if _view(): Render.draw_ground(ci))
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = preload("res://shaders/ground.gdshader")
	ground.material = _ground_mat
	_layer(_viewport, func(ci): if _view(): _view().draw_scene(ci))

	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = preload("res://shaders/post.gdshader")
	_picture.material = _post_mat
	add_child(_picture)
	_viewport3d = SubViewport.new()
	_viewport3d.transparent_bg = true
	_viewport3d.own_world_3d = true
	_viewport3d.msaa_3d = Viewport.MSAA_2X
	_viewport3d.positional_shadow_atlas_size = 0
	_viewport3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport3d)
	_stage3d = Stage3D.new()
	_viewport3d.add_child(_stage3d)
	_marks = _layer(self, func(ci): if _low(): Stage3D.draw_marks(ci, _view().st(), _view().time, not _view().demo and _view().state != Valley.ENDING))
	_layer(self, _draw_overlay)


func _layer(parent: Node, painter: Callable) -> Node2D:
	var l: Node2D = Layer.new()
	l.painter = painter
	parent.add_child(l)
	_layers.append(l)
	return l


## The valley on screen (the game, or the menu's backdrop).
func _view() -> Valley:
	if screen == Screen.VALLEY:
		return valley
	if screen == Screen.COUNTRY:
		return null
	return demo


## Is the valley on screen drawn in 3D?
func _low() -> bool:
	return Stage3D.supports(_view())


func _scr() -> Vector2:
	return get_viewport_rect().size


static func font_size(scr: Vector2) -> float:
	return roundf(clampf(scr.y / 22.0, 18.0, 44.0))


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	time += dt
	Ctl.poll(get_viewport())
	if Ctl.key(KEY_F) or Ctl.key(KEY_F11):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if Ctl.key(KEY_F3):
		_show_fps = not _show_fps
	_ui.clear()
	match screen:
		Screen.VALLEY: _valley_frame(dt)
		Screen.COUNTRY: _country_frame(dt)
		_: _menu_frame(dt)
	_place_picture(dt)
	for l in _layers:
		l.queue_redraw()


## Show the stage (or the map) on screen, as large as fits, with lighting.
func _place_picture(dt: float) -> void:
	var v := _view()
	var low := _low()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if low else SubViewport.UPDATE_ALWAYS
	_viewport3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if low else SubViewport.UPDATE_DISABLED
	_picture.material = null if low else _post_mat
	_picture.modulate = Gfx.day_tint(time) if low else Color.WHITE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if low else CanvasItem.TEXTURE_FILTER_NEAREST
	if low:
		var scr := _scr()
		var f := v.fit()
		# Never more than MAX_LINES tall, so high-density screens stay light.
		_viewport3d.size = Vector2i(scr * minf(1.0, MAX_LINES / scr.y))
		_stage3d.show_stage(v.st(), scr / f[0], v.time, dt)
		_picture.texture = _viewport3d.get_texture()
		_picture.position = Vector2.ZERO
		_picture.size = scr
		_picture.visible = true
		_marks.position = f[1]
		_marks.scale = Vector2.ONE * f[0]
		return
	_post_mat.set_shader_parameter("time_s", time)
	_post_mat.set_shader_parameter("tint", Gfx.day_tint(time))
	if v != null:
		var canvas := Gfx.canvas()
		_viewport.size = Vector2i(canvas)
		v.paint_ground(_ground_mat, dt)
		var f := v.fit()
		_picture.texture = _viewport.get_texture()
		_picture.position = f[1]
		_picture.size = canvas * f[0]
		_post_mat.set_shader_parameter("canvas", canvas)
		_post_mat.set_shader_parameter("glow", 1.0)
		_post_mat.set_shader_parameter("clouds", 1.0)
	elif map != null:
		_picture.texture = map.texture
		_picture.position = Vector2.ZERO
		_picture.size = map.screen
		_post_mat.set_shader_parameter("canvas", map.img_size)
		_post_mat.set_shader_parameter("glow", 0.6)
		_post_mat.set_shader_parameter("clouds", 0.7)
	_picture.visible = v != null or map != null


# --- Widgets ----------------------------------------------------------------------
## A button (immediate mode: drawn this frame, true when clicked).
func _button_at(label: String, r: Rect2, enabled := true) -> bool:
	var hover := enabled and r.has_point(Ctl.mouse)
	_ui.append(["button", label, r, enabled, hover])
	if hover and Ctl.pressed:
		Ctl.eat()
		Sfx.click()
		return true
	return false


## A button centred at height `cy`.
func _button(label: String, cy: float, enabled := true) -> bool:
	var scr := _scr()
	var size := font_size(scr)
	var w := maxf(Gfx.text_width(label, size) + size * 2.0, scr.x * 0.3)
	var h := size * 1.7
	return _button_at(label, Rect2((scr.x - w) / 2.0, cy - h / 2.0, w, h), enabled)


func _text_centered(text: String, cy: float, size: float, col := CREAM) -> void:
	_ui.append(["text", text, cy, size, col])


# --- Screens ----------------------------------------------------------------------
func _refresh_slots() -> void:
	slots.clear()
	for i in SaveScript.SLOTS:
		slots.append(Saves.load_slot(i))


static func new_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) & 0x7FFFFFFFFFFF


func start_valley(c: int, is_replay: bool) -> void:
	demo = null
	city = c
	replay = is_replay
	saved = false
	var seed: int = new_seed() if is_replay else progress.seed ^ Rng.mul32(c + 1, 0x9E3779B9)
	# Stages grow with the distance from Nasiriyah; the look follows the region;
	# Mosul ends the journey at the Tigris.
	var layouts := World.for_city(Country.step(c), Country.biome(c), seed)
	if c == Country.FINAL_CITY:
		layouts[0].kinds.insert(0, World.TIGRIS)
	valley = Valley.new(seed, layouts, Story.scene_for(c))
	valley.screen = _scr()
	screen = Screen.VALLEY
	_place_picture(0.0)
	valley.paint_ground(_ground_mat, 0.0, true)


func open_country() -> void:
	map = CountryMap.new(progress.done, progress.seed & 0xFFFFFFF, _scr())
	screen = Screen.COUNTRY


func open_slot(i: int, fresh: bool) -> void:
	slot = i
	if fresh or slots[i] == null:
		progress = SaveScript.Slot.new(new_seed())
		Saves.save_slot(i, progress)
	else:
		progress = slots[i]
	_refresh_slots()
	if progress.done[0]:
		open_country()
	else:
		start_valley(0, false)


func _valley_frame(dt: float) -> void:
	valley.update(dt, _scr())
	if valley.finished and not saved:
		saved = true
		if not replay:
			progress.done[city] = true
			Saves.save_slot(slot, progress)
			_refresh_slots()
	if valley.exit:
		valley = null
		if progress.done[0]:
			open_country()
		else:
			screen = Screen.MENU


func _country_frame(dt: float) -> void:
	var scr := _scr()
	if map == null or map.stale(scr):
		map = CountryMap.new(progress.done, progress.seed & 0xFFFFFFF, scr)
	var done: int = progress.count()
	Sfx.update(dt, ceili(done * 5.0 / Country.CITY_COUNT), 30, done > 6, done > 2, false)
	if done == Country.CITY_COUNT:
		_text_centered("The land breathes again.", scr.y * 0.08, font_size(scr) * 1.4)
	var size := font_size(scr)
	if _button_at("Menu", Rect2(scr.x - size * 5.5, size * 0.5, size * 5.0, size * 1.6)) or Ctl.key(KEY_ESCAPE):
		screen = Screen.MENU
		map = null
		return
	map_hover = map.hovered(Ctl.mouse)
	if map_hover != -1 and Country.unlocked(progress.done)[map_hover] and Ctl.pressed:
		Ctl.eat()
		Sfx.connect_sound()
		start_valley(map_hover, progress.done[map_hover])


func _menu_frame(dt: float) -> void:
	if demo == null:
		demo = Valley.make_demo(new_seed())
	demo.update(dt, _scr())
	_ui.append(["dim"])
	var scr := _scr()
	var sh := scr.y
	var fs := font_size(scr)
	var gap := fs * 2.3
	match screen:
		Screen.MENU:
			_text_centered("Spirit of a River", sh * 0.28, fs * 2.4)
			var any := false
			for s in slots:
				if s != null:
					any = true
			var y0 := sh * 0.48
			if _button("New game", y0):
				screen = Screen.SLOTS
				new_game = true
				confirm = -1
			if _button("Continue", y0 + gap, any):
				screen = Screen.SLOTS
				new_game = false
				confirm = -1
			if _button("Options", y0 + gap * 2.0):
				screen = Screen.OPTIONS
			if _button("Quit", y0 + gap * 3.0):
				get_tree().quit()
		Screen.SLOTS:
			if confirm != -1:
				_text_centered("Erase journey %d and start again?" % (confirm + 1), sh * 0.4, fs * 1.2)
				if _button("Erase and start", sh * 0.55):
					open_slot(confirm, true)
				elif _button("Cancel", sh * 0.55 + gap) or Ctl.key(KEY_ESCAPE):
					confirm = -1
				return
			_text_centered("New game" if new_game else "Continue", sh * 0.2, fs * 1.8)
			for i in SaveScript.SLOTS:
				var s = slots[i]
				var label := "Journey %d  -  %d / %d cities" % [i + 1, s.count(), Country.CITY_COUNT] if s != null else "Journey %d  -  empty" % (i + 1)
				if _button(label, sh * 0.36 + gap * i, new_game or s != null):
					if not new_game:
						open_slot(i, false)
					elif s != null:
						confirm = i
					else:
						open_slot(i, true)
					return
			if _button("Back", sh * 0.36 + gap * 3.4) or Ctl.key(KEY_ESCAPE):
				screen = Screen.MENU
		Screen.OPTIONS:
			_text_centered("Options", sh * 0.22, fs * 1.8)
			_text_centered("Sound", sh * 0.4, fs)
			# Volume slider with - / + buttons.
			var bw := scr.x * 0.36
			var bar := Rect2((scr.x - bw) / 2.0, sh * 0.47, bw, fs * 0.7)
			var v := Sfx.master
			var grab := Rect2(bar.position.x, bar.position.y - fs * 0.5, bar.size.x, bar.size.y + fs)
			if Ctl.down and grab.has_point(Ctl.mouse):
				v = clampf((Ctl.mouse.x - bar.position.x) / bar.size.x, 0.0, 1.0)
			var side := fs * 1.7
			var mid := bar.position.y + bar.size.y / 2.0 - side / 2.0
			if _button_at("-", Rect2(bar.position.x - side * 1.4, mid, side, side)):
				v = maxf(roundf(v * 10.0) - 1.0, 0.0) / 10.0
			if _button_at("+", Rect2(bar.end.x + side * 0.4, mid, side, side)):
				v = minf(roundf(v * 10.0) + 1.0, 10.0) / 10.0
			_ui.append(["slider", bar, v])
			_text_centered("%d%%" % roundi(v * 100.0), sh * 0.47 + fs * 2.4, fs)
			if absf(v - Sfx.master) > 0.001:
				Sfx.set_master(v)
				Saves.set_volume(v)
			if _button("Back", sh * 0.72) or Ctl.key(KEY_ESCAPE):
				screen = Screen.MENU


# --- Drawing ------------------------------------------------------------------------
func _draw_backdrop(ci: CanvasItem) -> void:
	var scr := _scr()
	if screen == Screen.COUNTRY:
		ci.draw_rect(Rect2(Vector2.ZERO, scr), Color(0.13, 0.12, 0.2))
	elif _low():
		Stage3D.draw_sky(ci, scr)
	else:
		Valley.draw_backdrop(ci, scr, time)


func _draw_overlay(ci: CanvasItem) -> void:
	var scr := _scr()
	var fs := font_size(scr)
	if screen == Screen.VALLEY and valley != null:
		valley.draw_overlay(ci)
	elif screen == Screen.COUNTRY and map != null:
		map.draw_markers(ci, progress.done, time, map_hover)
	for w in _ui:
		match w[0]:
			"dim":
				ci.draw_rect(Rect2(Vector2.ZERO, scr), Color(0.13, 0.12, 0.2, 0.35))
			"text":
				var x := (scr.x - Gfx.text_width(w[1], w[3])) / 2.0
				var col: Color = w[4]
				Gfx.text(ci, w[1], x + 2.0, w[2] + 2.0, w[3], Color(INK, 0.6 * col.a))
				Gfx.text(ci, w[1], x, w[2], w[3], col)
			"button":
				var r: Rect2 = w[2]
				var enabled: bool = w[3]
				ci.draw_rect(r, Color(0.27, 0.16, 0.24, 0.85) if w[4] else Color(0.13, 0.12, 0.2, 0.72))
				var edge := 0.25 if not enabled else (1.0 if w[4] else 0.6)
				Gfx.rect_lines(ci, r.position.x, r.position.y, r.size.x, r.size.y, 2.0, Color(CREAM, edge))
				var tw := Gfx.text_width(w[1], fs)
				var asc := Gfx.font().get_ascent(int(fs))
				Gfx.text(ci, w[1], r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y / 2.0 + asc * 0.4, fs, Color(CREAM, 1.0 if enabled else 0.35))
			"slider":
				var bar: Rect2 = w[1]
				ci.draw_rect(bar, Color(0.13, 0.12, 0.2, 0.75))
				ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * w[2], bar.size.y)), Color(0.42, 0.75, 0.19))
				Gfx.rect_lines(ci, bar.position.x, bar.position.y, bar.size.x, bar.size.y, 2.0, Color(CREAM, 0.7))
	if _show_fps:
		Gfx.text(ci, "%d fps" % Engine.get_frames_per_second(), scr.x * 0.5, fs * 1.4, fs, Color.BLACK)
	# The spirit wisp is the cursor everywhere (the valley draws its own).
	if screen != Screen.VALLEY:
		var m := Ctl.mouse
		var s := maxf(scr.y / 180.0, 2.0)
		if _low():
			Stage3D.draw_wisp(ci, m, s * 0.7, time)
			return
		var r := 1.0 + sin(time * 4.0) * 0.5
		ci.draw_circle(m, (6.0 + r) * s, Color(0.85, 0.97, 1.0, 0.10))
		ci.draw_circle(m, (3.0 + r * 0.5) * s, Color(0.9, 1.0, 1.0, 0.25))
		Gfx.rect(ci, m.x - s, m.y - s, 2.0 * s, 2.0 * s, Color.WHITE)
