## Deterministic random numbers and value noise, so a valley is the same
## every time for the same seed.
class_name Rng
extends RefCounted

var _r := RandomNumberGenerator.new()


func _init(seed: int) -> void:
	_r.seed = seed


## Uniform in [0, 1).
func f() -> float:
	return _r.randf()


func range_f(a: float, b: float) -> float:
	return a + (b - a) * _r.randf()


func below(n: int) -> int:
	return _r.randi() % maxi(n, 1)


## Shuffle an array in place.
func shuffle(v: Array) -> void:
	for i in range(v.size() - 1, 0, -1):
		var j := below(i + 1)
		var t = v[i]
		v[i] = v[j]
		v[j] = t


const M32 := 0xFFFFFFFF


## 32-bit multiply without overflowing GDScript's 64-bit ints.
static func mul32(a: int, b: int) -> int:
	a &= M32
	b &= M32
	var lo := (a * (b & 0xFFFF)) & M32
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & M32


static func hash2(x: int, y: int, seed: int) -> int:
	var h := mul32(x, 374761393) ^ mul32(y, 668265263) ^ mul32(seed, 2246822519)
	h = mul32(h ^ (h >> 13), 1274126177)
	return (h ^ (h >> 16)) & M32


## Hash to [0, 1].
static func hashf(x: int, y: int, seed: int) -> float:
	return float(hash2(x, y, seed)) / 4294967295.0


static func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


## Smooth value noise in [0, 1].
static func value_noise(x: float, y: float, seed: int) -> float:
	var x0 := floorf(x)
	var y0 := floorf(y)
	var tx := _smooth(x - x0)
	var ty := _smooth(y - y0)
	var ix := int(x0)
	var iy := int(y0)
	var a := hashf(ix, iy, seed)
	var b := hashf(ix + 1, iy, seed)
	var c := hashf(ix, iy + 1, seed)
	var d := hashf(ix + 1, iy + 1, seed)
	var top := a + (b - a) * tx
	var bot := c + (d - c) * tx
	return top + (bot - top) * ty


## Fractal noise in [0, 1].
static func fbm(x: float, y: float, seed: int, octaves: int) -> float:
	var sum := 0.0
	var amp := 1.0
	var freq := 1.0
	var norm := 0.0
	for o in octaves:
		sum += amp * value_noise(x * freq, y * freq, (seed + o * 1013) & M32)
		norm += amp
		amp *= 0.5
		freq *= 2.0
	return sum / norm
