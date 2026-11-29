## Music, ambience and sound effects. The sounds were synthesized by code
## (see assets/audio/README.md) and saved as WAV files.
extends Node

const DIR := "res://assets/audio/"

var _layers: Array[AudioStreamPlayer] = []
var _vol := [0.0, 0.0, 0.0, 0.0]
## Player's volume setting, 0..1.
var master := 1.0
var _rng := Rng.new(0xA0D10)
var _bird_t := 3.0
var _frog_t := 5.0
var _drip_t := 0.0
## Seconds until the next burst of bubbles, and the bubbles still due in this one.
var _bubble_t := 4.0
var _bubble_queue: Array[float] = []
var _cache := {}
var _pool: Array[AudioStreamPlayer] = []


func _stream(name: String) -> AudioStream:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".wav")
	return _cache[name]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Pad, melody, wind and water loop forever; their volumes follow the valley.
	for name in ["pad", "melody", "wind", "water"]:
		var s: AudioStreamWAV = _stream(name).duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_layers.append(p)
	for _i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func _once(name: String, volume: float) -> void:
	for p in _pool:
		if not p.playing:
			p.stream = _stream(name)
			p.volume_db = linear_to_db(maxf(volume * master, 0.0001))
			p.play()
			return


## Ease the ambient layers toward their targets, and voice the creatures.
func update(dt: float, alive: int, water_cells: int, grove: bool, pond: bool, ending: bool) -> void:
	var a := float(alive)
	var target := [
		0.32 + 0.04 * a, # pad
		0.55 if ending else minf(0.09 * a, 0.45), # melody grows with each awakening
		maxf(0.45 - 0.06 * a, 0.15), # wind fades as life returns
		minf(water_cells / 50.0, 1.0) * 0.4, # water follows the streams
	]
	for k in 4:
		_vol[k] += (target[k] - _vol[k]) * minf(dt * 0.6, 1.0)
		_layers[k].volume_db = linear_to_db(maxf(_vol[k] * master, 0.0001))
	_drip_t -= dt
	# Bubbles: once a place lives, a burst of 1 to 3 every few seconds.
	if alive > 0 and water_cells > 0 and not ending:
		_bubble_t -= dt
		if _bubble_t <= 0.0 and _bubble_queue.is_empty():
			_bubble_t = _rng.range_f(3.0, 8.0)
			var at := 0.0
			for _i in 1 + _rng.below(3):
				_bubble_queue.append(at)
				at += _rng.range_f(0.18, 0.45)
	for k in _bubble_queue.size():
		_bubble_queue[k] -= dt
	while not _bubble_queue.is_empty() and _bubble_queue.min() <= 0.0:
		_bubble_queue.remove_at(_bubble_queue.find(_bubble_queue.min()))
		_once("bubble%d" % _rng.below(4), 0.18)
	if grove:
		_bird_t -= dt
		if _bird_t <= 0.0:
			_bird_t = _rng.range_f(3.0, 8.0)
			_once("bird%d" % _rng.below(4), 0.22)
	if pond:
		_frog_t -= dt
		if _frog_t <= 0.0:
			_frog_t = _rng.range_f(4.0, 11.0)
			_once("frog", 0.3)


func set_master(v: float) -> void:
	master = clampf(v, 0.0, 1.0)


## A soft click for menus.
func click() -> void:
	_once("drip1", 0.3)


## A stream grew by a cell (throttled so fast strokes stay gentle).
func drip() -> void:
	if _drip_t <= 0.0:
		_drip_t = 0.09
		_once("drip%d" % _rng.below(4), 0.22)


func blocked() -> void:
	if _drip_t <= 0.0:
		_drip_t = 0.35
		_once("tock", 0.3)


func connect_sound() -> void:
	_once("connect", 0.5)


func awaken() -> void:
	_once("awaken", 0.55)


func undo() -> void:
	_once("undo", 0.35)


func splash() -> void:
	_once("splash", 0.5)


func finale() -> void:
	_once("finale", 0.6)
