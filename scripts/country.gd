## The journey across Iraq: cities, how they link, their regions, and the map's
## geography (border and rivers, in longitude/latitude).
class_name Country
extends RefCounted

const CITY_COUNT := 14
## The last city: its valley ends by joining the Tigris.
const FINAL_CITY := CITY_COUNT - 1

## [name, longitude, latitude, cities it leads to]. Four cities in a line, then
## three branches that all lead to Baghdad, two branches that meet again in
## Erbil, and Mosul, where the rivers join the Tigris.
const CITIES := [
	["Nasiriyah", 46.26, 31.05, [1]], # 0
	["Samawah", 45.28, 31.31, [2]], # 1
	["Diwaniyah", 44.92, 31.99, [3]], # 2
	["Najaf", 44.34, 32.03, [4, 5, 6]], # 3
	["Karbala", 44.02, 32.62, [7]], # 4
	["Hillah", 44.42, 32.48, [7]], # 5
	["Kut", 45.82, 32.51, [7]], # 6
	["Baghdad", 44.37, 33.31, [8, 10]], # 7
	["Samarra", 43.87, 34.20, [9]], # 8
	["Kirkuk", 44.39, 35.47, [12]], # 9
	["Baqubah", 44.64, 33.75, [11]], # 10
	["Sulaymaniyah", 45.44, 35.56, [12]], # 11
	["Erbil", 44.01, 36.19, [13]], # 12
	["Mosul", 43.13, 36.34, []], # 13
]

## Simplified border (lon, lat), clockwise from the Turkey–Syria corner.
const BORDER := [
	Vector2(42.36, 37.11), Vector2(42.78, 37.38), Vector2(43.16, 37.37), Vector2(43.94, 37.26), Vector2(44.29, 37.00), Vector2(44.79, 37.15),
	Vector2(45.10, 36.70), Vector2(45.42, 35.98), Vector2(46.08, 35.68), Vector2(46.15, 35.09), Vector2(45.65, 34.75), Vector2(45.42, 33.97),
	Vector2(46.11, 33.02), Vector2(46.75, 32.76), Vector2(47.33, 32.47), Vector2(47.85, 31.71), Vector2(47.68, 30.98), Vector2(48.00, 30.99),
	Vector2(48.01, 30.45), Vector2(48.57, 29.93), Vector2(47.97, 29.98), Vector2(47.30, 30.06), Vector2(46.57, 29.10), Vector2(44.71, 29.18),
	Vector2(42.08, 31.11), Vector2(40.40, 31.89), Vector2(39.20, 32.16), Vector2(38.79, 33.38), Vector2(41.01, 34.42), Vector2(41.38, 35.62),
	Vector2(41.29, 36.36), Vector2(41.84, 36.61),
]
const TIGRIS := [
	Vector2(42.38, 37.08), Vector2(43.13, 36.34), Vector2(43.23, 35.51), Vector2(43.68, 34.60), Vector2(43.87, 34.20), Vector2(44.37, 33.31),
	Vector2(44.58, 33.10), Vector2(45.82, 32.51), Vector2(46.68, 32.46), Vector2(47.14, 31.84), Vector2(47.43, 31.00),
]
const EUPHRATES := [
	Vector2(41.00, 34.42), Vector2(41.05, 34.38), Vector2(42.38, 34.13), Vector2(42.83, 33.64), Vector2(43.30, 33.42), Vector2(43.78, 33.35),
	Vector2(44.10, 32.95), Vector2(44.42, 32.48), Vector2(44.40, 32.03), Vector2(44.92, 31.99), Vector2(45.28, 31.31), Vector2(46.26, 31.05),
	Vector2(47.03, 30.96), Vector2(47.43, 31.00),
]
const SHATT := [Vector2(47.43, 31.00), Vector2(47.81, 30.51), Vector2(48.10, 30.25), Vector2(48.50, 29.96)]


static func city_name(i: int) -> String:
	return CITIES[i][0]


static func next_of(i: int) -> Array:
	return CITIES[i][3]


## How many links a city sits from Nasiriyah (0 for Nasiriyah): it sets how
## many stages its valley has.
static func step(city: int) -> int:
	var d := []
	d.resize(CITY_COUNT)
	d.fill(-1)
	d[0] = 0
	var q := [0]
	while not q.is_empty():
		var c: int = q.pop_front()
		for nx in next_of(c):
			if d[nx] == -1:
				d[nx] = d[c] + 1
				q.append(nx)
	return d[city]


## The region a city lies in, which sets its valley's look.
static func biome(city: int) -> int:
	match city:
		0: return World.Biome.MARSHES # Nasiriyah
		1, 3, 4: return World.Biome.DESERT # Samawah, Najaf, Karbala
		9, 11, 12, 13: return World.Biome.MOUNTAINS # Kirkuk, Sulaymaniyah, Erbil, Mosul
	return World.Biome.PLAINS # Diwaniyah, Hillah, Kut, Baghdad, Samarra, Baqubah


## Which cities can be visited: Nasiriyah, any revitalized city, and any city
## whose every predecessor is revitalized (Baghdad needs all three branches,
## Erbil both).
static func unlocked(done: Array) -> Array:
	var u := []
	u.resize(CITY_COUNT)
	u.fill(false)
	u[0] = true
	for i in CITY_COUNT:
		var preds := []
		for j in CITY_COUNT:
			if next_of(j).has(i):
				preds.append(j)
		var all_done := not preds.is_empty()
		for j in preds:
			if not done[j]:
				all_done = false
		if done[i] or all_done:
			u[i] = true
	return u
