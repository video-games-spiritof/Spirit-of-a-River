## Every low-poly object of the valleys, built in code: `Props.mesh("Tree")`.
## One unit is one cell; objects stand on y = 0 and animals face +x.
## A mesh saved as res://assets/models/<Name>.res (or .obj) replaces the built one.
class_name Props
extends RefCounted

const LEAF := [Color("0f8577"), Color("1b9d86"), Color("3fb592")]
const PINE := [Color("0d5f6e"), Color("127483"), Color("1b8a92")]
const CORAL := [Color("d9573f"), Color("e87a52"), Color("f6b27a")]
const FLOWER := [Color("f2c14a"), Color("ffffff"), Color("e2603f")]
const PALM := Color("17907a")
const TRUNK := Color("b07f2c")
const GOLD := Color("dba93a")
const ROCK := Color("cbb48a")
const DEAD := Color("a9885c")
const LAPIS := Color("2450b4")
const INK := Color("3a3230")

## How much each plant sways in the wind.
const SWAY := {
	"Tree": 1.0, "Palm": 1.2, "Pine": 0.6, "Bush": 1.0, "FlowerBush": 1.0, "TallFlowers": 3.0,
	"Reeds": 3.0, "TallReeds": 3.0, "Grass": 3.0, "Crown0": 0.4, "Crown1": 0.4, "Crown2": 0.4,
}

## The temple's terraces: [half width, height of the top].
const TIERS := [[1.55, 0.58], [1.2, 1.1], [0.85, 1.58], [0.5, 2.05]]
const SAND := Color("efe0b8")
const SKIN := Color("d8a070")

static var _cache := {}


static func mesh(name: String) -> Mesh:
	if not _cache.has(name):
		_cache[name] = _load(name)
	return _cache[name]


static func _load(name: String) -> Mesh:
	for ext: String in [".res", ".obj"]:
		var path := "res://assets/models/" + name + ext
		if ResourceLoader.exists(path):
			return load(path)
	var k := MeshKit.new()
	_make(k, name)
	if k.verts.is_empty():
		push_warning("No low-poly model for " + name)
		k.gem(0.1, 0, 0.0, Transform3D(), Color.MAGENTA)
	return k.build()


static func _leaves(k: MeshKit, r: float, col: Color, p: Vector3, squash := 0.88) -> void:
	k.gem(r, 1, 0.13, MeshKit.at(p, Vector3(1.05, squash, 1.05), Vector3(0, r * 9.0, 0)), col)


static func _spin(i: int, step: float, r: float) -> Vector3:
	return Vector3(cos(i * step) * r, 0, sin(i * step) * r)


static func _make(k: MeshKit, name: String) -> void:
	match name:
		"Tree":
			k.cyl(0.08, 0.12, 0.8, 5, MeshKit.at(Vector3(0, 0.4, 0)), TRUNK)
			_leaves(k, 0.62, LEAF[0], Vector3(0, 1.12, 0))
			_leaves(k, 0.42, LEAF[1], Vector3(0.34, 1.4, 0.15))
			_leaves(k, 0.37, LEAF[2], Vector3(-0.22, 1.6, 0.06))
			for i in 5:
				k.gem(0.07, 0, 0.0, MeshKit.at(_spin(i, 1.26, 0.58) + Vector3(0, 1.08 + (i % 2) * 0.25, 0)), GOLD)
		"Pine":
			k.cyl(0.06, 0.1, 0.45, 5, MeshKit.at(Vector3(0, 0.22, 0)), TRUNK)
			for i in 3:
				k.cyl(0.0, 0.6 - 0.14 * i, 0.78 - 0.06 * i, 7, MeshKit.at(Vector3(0, 0.62 + i * 0.41, 0), Vector3.ONE, Vector3(0, i * 0.5, 0)), PINE[i])
		"Palm":
			var x := 0.0
			for i in 5:
				k.cyl(0.065, 0.09, 0.36, 5, MeshKit.at(Vector3(x, 0.17 + i * 0.32, 0), Vector3.ONE, Vector3(0, 0, -0.05 * i)), TRUNK)
				x += 0.022 * i
			for i in 9:
				_frond(k, Vector3(x, 1.68, 0), i * 0.698, 0.84 if i % 2 else 0.98, 0.32, 0.6 if i % 2 else 0.38, PALM.darkened(0.12 - 0.04 * (i % 4)))
			for i in 4:
				k.gem(0.08, 0, 0.0, MeshKit.at(Vector3(x, 1.55, 0) + _spin(i, 1.6, 0.13)), GOLD)
		"Bush":
			_leaves(k, 0.32, LEAF[1], Vector3(0, 0.2, 0), 0.75)
			_leaves(k, 0.23, LEAF[2], Vector3(0.27, 0.15, 0.09), 0.75)
		"FlowerBush":
			_leaves(k, 0.32, LEAF[0], Vector3(0, 0.2, 0), 0.75)
			_leaves(k, 0.22, LEAF[1], Vector3(-0.25, 0.14, 0.1), 0.75)
			for i in 7:
				k.gem(0.07, 0, 0.0, MeshKit.at(_spin(i, 2.4, 0.1 + 0.035 * i) + Vector3(0, 0.46 - 0.035 * i, 0)), FLOWER[i % 3])
		"TallFlowers":
			for i in 5:
				var p := _spin(i, 2.4, 0.1 + 0.06 * i)
				var h := 0.3 + 0.1 * (i % 3)
				k.cyl(0.0, 0.03, h, 3, MeshKit.at(p + Vector3(0, h / 2.0, 0)), LEAF[0])
				k.gem(0.085, 0, 0.0, MeshKit.at(p + Vector3(0, h, 0)), FLOWER[i % 3])
		"Grass":
			for i in 4:
				k.cyl(0.0, 0.04, 0.28 + 0.06 * (i % 2), 3, MeshKit.at(_spin(i, 1.7, 0.08) + Vector3(0, 0.13, 0), Vector3.ONE, Vector3(sin(i * 1.7) * 0.35, 0, -cos(i * 1.7) * 0.35)), LEAF[i % 3])
		"Reeds", "TallReeds":
			var tall := 1.35 if name == "TallReeds" else 1.0
			for i in 6:
				var p := _spin(i, 2.1, 0.05 * i)
				var h := (0.6 + 0.1 * (i % 4)) * tall
				k.cyl(0.0, 0.035, h, 3, MeshKit.at(p + Vector3(0, h / 2.0, 0)), LEAF[i % 2 + 1])
				if i % 2:
					k.cyl(0.04, 0.04, 0.17, 5, MeshKit.at(p + Vector3(0, h, 0)), GOLD)
		"Lily", "LilyFlower":
			var last := Vector3.ZERO
			for i in 9:
				var a := 0.4 + i * 0.7
				var p := Vector3(cos(a), 0.0, sin(a)) * 0.24 + Vector3(0, 0.02, 0)
				if i > 0:
					k.tri(Vector3(0, 0.02, 0), last, p, Vector3.UP, LEAF[1])
				last = p
			if name == "LilyFlower":
				k.gem(0.09, 0, 0.0, MeshKit.at(Vector3(0.05, 0.08, 0)), CORAL[2])
		"Twigs", "Stalks":
			var tall := 0.55 if name == "Stalks" else 0.36
			for i in 5:
				k.cyl(0.0, 0.025, tall, 3, MeshKit.at(_spin(i, 1.7, 0.08) + Vector3(0, tall * 0.45, 0), Vector3.ONE, Vector3(sin(i * 1.7) * 0.4, 0, -cos(i * 1.7) * 0.4)), DEAD)
		"Stump":
			k.cyl(0.15, 0.2, 0.26, 6, MeshKit.at(Vector3(0, 0.13, 0)), DEAD)
			k.cyl(0.11, 0.11, 0.02, 6, MeshKit.at(Vector3(0, 0.27, 0)), Color("e0c394"))
		"DeadTree":
			k.cyl(0.05, 0.12, 1.0, 5, MeshKit.at(Vector3(0, 0.5, 0)), DEAD)
			k.cyl(0.02, 0.05, 0.6, 4, MeshKit.at(Vector3(0.19, 1.05, 0), Vector3.ONE, Vector3(0, 0, -0.7)), DEAD)
			k.cyl(0.02, 0.05, 0.55, 4, MeshKit.at(Vector3(-0.18, 1.0, 0.06), Vector3.ONE, Vector3(0.2, 0, 0.8)), DEAD)
			k.cyl(0.02, 0.05, 0.5, 4, MeshKit.at(Vector3(0, 1.15, -0.1), Vector3.ONE, Vector3(-0.4, 0, 0.1)), DEAD)
		"Boulder":
			k.gem(0.5, 1, 0.16, MeshKit.at(Vector3(0, 0.2, 0), Vector3(1.1, 0.85, 0.95), Vector3(0, 0.4, 0)), ROCK)
			k.gem(0.24, 0, 0.0, MeshKit.at(Vector3(0.42, 0.1, 0.25), Vector3(1, 0.8, 1), Vector3(0, 1, 0)), ROCK.darkened(0.1))
		"Rock":
			k.gem(0.3, 1, 0.18, MeshKit.at(Vector3(0, 0.12, 0), Vector3(1.1, 0.85, 1)), ROCK)
		"Stone":
			k.gem(0.17, 0, 0.1, MeshKit.at(Vector3(0, 0.07, 0), Vector3(1.2, 0.8, 1)), ROCK.lightened(0.1))
		"MossStone":
			k.gem(0.19, 0, 0.1, MeshKit.at(Vector3(0, 0.08, 0), Vector3(1.2, 0.8, 1)), ROCK)
			k.gem(0.13, 0, 0.1, MeshKit.at(Vector3(0, 0.15, 0), Vector3(1.2, 0.6, 1)), LEAF[1])
		"OldTreeBare":
			k.cyl(0.2, 0.36, 1.4, 6, MeshKit.at(Vector3(0, 0.7, 0)), TRUNK.darkened(0.15))
			for b in [[0.42, 1.65, 0.0, 0.0, -0.75], [-0.4, 1.7, 0.0, 0.0, 0.7], [0.0, 1.85, 0.14, 0.4, 0.0], [0.9, 1.95, 0.08, 0.3, -1.2], [-0.86, 2.0, 0.0, 0.0, 1.2]]:
				k.cyl(0.045, 0.13, 1.1, 5, MeshKit.at(Vector3(b[0], b[1], b[2]), Vector3.ONE, Vector3(b[3], 0, b[4])), TRUNK.darkened(0.15))
		"Crown0":
			_leaves(k, 0.98, CORAL[0], Vector3(0, 2.2, 0), 0.75)
		"Crown1":
			_leaves(k, 0.7, CORAL[1], Vector3(0.92, 2.05, 0.22), 0.75)
			_leaves(k, 0.7, CORAL[1], Vector3(-0.84, 2.15, 0.26), 0.75)
		"Crown2":
			_leaves(k, 0.6, CORAL[2], Vector3(0.15, 2.75, 0.15), 0.75)
			_leaves(k, 0.52, CORAL[2], Vector3(-0.15, 2.0, 0.8), 0.75)
		"Cloud":
			for c in [[1.3, 0, 0, 0], [0.95, 1.4, -0.1, 0.2], [0.8, -1.3, -0.15, 0.1]]:
				_leaves(k, c[0], Color("fffdf5"), Vector3(c[1], c[2], c[3]), 0.5)
		"Deer":
			_beast(k, Color("d9a23a"), 0.42, Vector3(0.72, 0.3, 0.26), Vector3(0.15, 0.42, 0.15), 0.24, 0.5, Color("8a5a24"))
		"Buffalo":
			_beast(k, Color("4d4656"), 0.3, Vector3(1.0, 0.5, 0.44), Vector3(0.26, 0.28, 0.24), 0.28, 1.1, Color("f0e3c2"))
		"Bear":
			_beast(k, Color("8a5a34"), 0.24, Vector3(0.9, 0.48, 0.46), Vector3(0.3, 0.26, 0.28), 0.1, 0.4, Color("8a5a34"))
		"Fox":
			_beast(k, Color("e07a38"), 0.18, Vector3(0.5, 0.18, 0.16), Vector3(0.12, 0.16, 0.12), 0.12, 0.2, INK)
			k.cyl(0.02, 0.09, 0.36, 5, MeshKit.at(Vector3(-0.4, 0.3, 0), Vector3.ONE, Vector3(0, 0, 1.1)), Color("fff3df"))
		"Rabbit":
			k.gem(0.15, 0, 0.0, MeshKit.at(Vector3(0, 0.13, 0), Vector3(1.3, 0.9, 0.9)), Color("efe0c4"))
			k.gem(0.09, 0, 0.0, MeshKit.at(Vector3(0.18, 0.24, 0)), Color("efe0c4"))
			for z in [-0.04, 0.04]:
				k.cyl(0.0, 0.035, 0.2, 4, MeshKit.at(Vector3(0.14, 0.4, z), Vector3.ONE, Vector3(0, 0, 0.3)), Color("dcc7a2"))
		"Frog":
			k.gem(0.14, 0, 0.0, MeshKit.at(Vector3(0, 0.08, 0), Vector3(1.2, 0.7, 1)), Color("7ec850"))
			for z in [-0.07, 0.07]:
				k.gem(0.045, 0, 0.0, MeshKit.at(Vector3(0.08, 0.18, z)), GOLD)
		"Fish":
			k.gem(0.15, 0, 0.0, MeshKit.at(Vector3(0, 0.02, 0), Vector3(1.5, 0.5, 0.6)), Color("f08a3c"))
			k.cyl(0.0, 0.1, 0.16, 4, MeshKit.at(Vector3(-0.24, 0.02, 0), Vector3(1, 1, 0.4), Vector3(0, 0, -PI / 2.0)), Color("f6b27a"))
		"Duck":
			_swimmer(k, Color("f3e6c8"), Color("0f7f6c"), GOLD, 0.8)
		"Pelican":
			_swimmer(k, Color.WHITE, Color.WHITE, Color("f2a13a"), 1.25)
		"Heron":
			for z in [-0.05, 0.05]:
				k.cyl(0.015, 0.015, 0.36, 3, MeshKit.at(Vector3(0, 0.18, z)), GOLD)
			k.gem(0.15, 0, 0.0, MeshKit.at(Vector3(0, 0.44, 0), Vector3(1.6, 0.8, 0.8)), Color("e9eef5"))
			k.cyl(0.025, 0.045, 0.34, 4, MeshKit.at(Vector3(0.2, 0.62, 0), Vector3.ONE, Vector3(0, 0, -0.25)), Color("e9eef5"))
			k.gem(0.06, 0, 0.0, MeshKit.at(Vector3(0.25, 0.8, 0)), LAPIS)
			k.cyl(0.0, 0.025, 0.2, 4, MeshKit.at(Vector3(0.38, 0.79, 0), Vector3.ONE, Vector3(0, 0, -PI / 2.0)), GOLD)
		"Wolf":
			_beast(k, Color("8f98ad"), 0.24, Vector3(0.62, 0.22, 0.2), Vector3(0.14, 0.2, 0.14), 0.12, 0.2, INK)
			k.cyl(0.02, 0.07, 0.34, 5, MeshKit.at(Vector3(-0.44, 0.36, 0), Vector3.ONE, Vector3(0, 0, 1.0)), Color("c4cbda"))
		"Fountain", "FountainWet":
			k.cyl(0.46, 0.5, 0.2, 8, MeshKit.at(Vector3(0, 0.1, 0)), SAND)
			k.cyl(0.38, 0.38, 0.02, 8, MeshKit.at(Vector3(0, 0.21, 0)), Color("3474d6") if name == "FountainWet" else Color("b98d55"))
			k.cyl(0.07, 0.11, 0.34, 6, MeshKit.at(Vector3(0, 0.3, 0)), GOLD)
			k.cyl(0.16, 0.08, 0.07, 6, MeshKit.at(Vector3(0, 0.48, 0)), LAPIS)
		"Stele":
			k.box(Vector3(1.3, 0.16, 1.3), MeshKit.at(Vector3(0, 0.08, 0)), SAND)
			k.box(Vector3(0.8, 0.14, 0.6), MeshKit.at(Vector3(0, 0.23, 0)), GOLD)
			k.cyl(0.3, 0.42, 1.2, 4, MeshKit.at(Vector3(0, 0.9, 0), Vector3(1.1, 1, 0.7), Vector3(0, PI / 4.0, 0)), LAPIS)
			k.cyl(0.0, 0.34, 0.26, 4, MeshKit.at(Vector3(0, 1.63, 0), Vector3(1.1, 1, 0.8), Vector3(0, PI / 4.0, 0)), GOLD)
		"Shrine":
			for x in [-0.82, 0.82]:
				k.box(Vector3(0.42, 0.16, 0.42), MeshKit.at(Vector3(x, 0.1, 0)), GOLD)
				k.box(Vector3(0.28, 1.5, 0.28), MeshKit.at(Vector3(x, 0.9, 0)), LAPIS)
				for y in [0.55, 1.15]:
					k.box(Vector3(0.33, 0.07, 0.33), MeshKit.at(Vector3(x, y, 0)), GOLD)
			k.box(Vector3(2.3, 0.22, 0.44), MeshKit.at(Vector3(0, 1.78, 0)), GOLD)
			k.box(Vector3(2.05, 0.2, 0.36), MeshKit.at(Vector3(0, 1.98, 0)), LAPIS)
			for x in [-0.8, -0.4, 0.0, 0.4, 0.8]:
				k.box(Vector3(0.2, 0.16, 0.3), MeshKit.at(Vector3(x, 2.15, 0)), GOLD)
		"Temple":
			_temple(k)
		"Cesar":
			_person(k, Color("d9a23a"), Color("6b4a34"), SKIN, 0.0)
			k.box(Vector3(0.06, 0.62, 0.46), MeshKit.at(Vector3(-0.19, 0.6, 0), Vector3.ONE, Vector3(0, 0, -0.18)), Color("c23b2c"))
			k.gem(0.16, 0, 0.0, MeshKit.at(Vector3(-0.02, 1.14, 0)), GOLD)
			k.box(Vector3(0.34, 0.14, 0.05), MeshKit.at(Vector3(-0.04, 1.32, 0)), Color("c23b2c"))
		"Soldier":
			_person(k, Color("b23a2e"), Color("6b4a34"), SKIN, 0.0)
			k.gem(0.155, 0, 0.0, MeshKit.at(Vector3(-0.02, 1.14, 0)), Color("9aa3b5"))
			k.cyl(0.2, 0.2, 0.05, 8, MeshKit.at(Vector3(0.12, 0.62, -0.26), Vector3.ONE, Vector3(PI / 2.0, 0, 0)), GOLD)
			k.cyl(0.018, 0.018, 1.5, 4, MeshKit.at(Vector3(0.1, 0.75, 0.28)), TRUNK)
			k.cyl(0.0, 0.05, 0.18, 4, MeshKit.at(Vector3(0.1, 1.58, 0.28)), Color("c9d0dd"))
		"Altair":
			_person(k, Color("3a6bd0"), Color("2a3f7a"), SKIN, 0.0)
			k.gem(0.15, 0, 0.0, MeshKit.at(Vector3(-0.03, 1.14, 0)), Color("5a3524"))
		"Samira":
			_person(k, Color("e07a9a"), Color("e07a9a"), SKIN, 0.62)
			k.gem(0.16, 0, 0.0, MeshKit.at(Vector3(-0.04, 1.13, 0)), Color("3a2230"))
			k.box(Vector3(0.09, 0.42, 0.22), MeshKit.at(Vector3(-0.14, 0.9, 0)), Color("3a2230"))
		"Adam":
			_person(k, Color("9a7a3a"), Color("9a7a3a"), SKIN, 0.62)
			k.gem(0.145, 0, 0.0, MeshKit.at(Vector3(-0.04, 1.14, 0)), Color("f3efe6"))
			k.cyl(0.09, 0.0, 0.3, 5, MeshKit.at(Vector3(0.12, 0.88, 0)), Color("f3efe6"))
			k.cyl(0.02, 0.025, 1.3, 4, MeshKit.at(Vector3(0.2, 0.65, 0.26)), Color("6b4a34"))
		"Cain":
			_person(k, Color("1b9d86"), Color("4a3a30"), SKIN, 0.0)
			k.gem(0.15, 0, 0.0, MeshKit.at(Vector3(-0.03, 1.15, 0)), Color("22202c"))
			k.box(Vector3(0.24, 0.07, 0.3), MeshKit.at(Vector3(0, 0.88, 0)), Color("d9412f"))
		"BirdBody":
			k.gem(0.09, 0, 0.0, MeshKit.at(Vector3.ZERO, Vector3(1.9, 0.8, 0.8)), LAPIS)
		"BirdWings":
			_wings(k, 0.42, 0.17, LAPIS)
		"KingfisherBody":
			k.gem(0.08, 0, 0.0, MeshKit.at(Vector3.ZERO, Vector3(1.8, 0.9, 0.9)), Color("f08a3c"))
		"KingfisherWings":
			_wings(k, 0.24, 0.13, Color("28a6d8"))
		"DragonflyBody":
			k.box(Vector3(0.24, 0.03, 0.03), Transform3D(), LAPIS)
		"DragonflyWings":
			_wings(k, 0.2, 0.06, Color("dff1ff"))
		"ButterflyBody", "ButterflyPinkBody":
			k.box(Vector3(0.12, 0.03, 0.03), Transform3D(), INK)
		"ButterflyWings":
			_wings(k, 0.17, 0.13, FLOWER[0])
		"ButterflyPinkWings":
			_wings(k, 0.17, 0.13, CORAL[1])


## A leaf of a palm: a folded blade that arches and droops.
static func _frond(k: MeshKit, o: Vector3, yaw: float, length: float, up: float, drop: float, col: Color) -> void:
	var w := [0.04, 0.15, 0.143, 0.09, 0.0]
	var b := Basis(Vector3.UP, yaw)
	for i in 4:
		var p := []
		for j in [i, i + 1]:
			var t: float = j / 4.0
			var y: float = up * sin(t * 2.2) - drop * t * t
			p.append([Vector3(length * t, y, 0), w[j]])
		for z in [1.0, -1.0]:
			var a0: Vector3 = p[0][0]
			var b0: Vector3 = p[1][0]
			var a1 := a0 + Vector3(0, -p[0][1] * 0.45, z * p[0][1])
			var b1 := b0 + Vector3(0, -p[1][1] * 0.45, z * p[1][1])
			k.sheet(o + b * a0, o + b * b0, o + b * b1, col)
			k.sheet(o + b * a0, o + b * b1, o + b * a1, col)


## A standing person facing +x; `robe` is the height of a long robe, or 0 for legs.
static func _person(k: MeshKit, top: Color, low: Color, skin: Color, robe: float) -> void:
	if robe > 0.0:
		k.cyl(0.13, 0.24, robe, 7, MeshKit.at(Vector3(0, robe / 2.0, 0)), low)
	else:
		for z in [-0.08, 0.08]:
			k.box(Vector3(0.11, 0.4, 0.11), MeshKit.at(Vector3(0, 0.2, z)), low)
		k.cyl(0.15, 0.2, 0.16, 7, MeshKit.at(Vector3(0, 0.44, 0)), top.darkened(0.15))
	k.cyl(0.16, 0.13, 0.42, 7, MeshKit.at(Vector3(0, 0.7, 0), Vector3(0.85, 1, 1.15)), top)
	for z in [-1.0, 1.0]:
		k.box(Vector3(0.08, 0.36, 0.08), MeshKit.at(Vector3(0.04, 0.7, z * 0.22), Vector3.ONE, Vector3(z * -0.2, 0, 0.25)), top.lightened(0.08))
		k.gem(0.05, 0, 0.0, MeshKit.at(Vector3(0.1, 0.52, z * 0.26)), skin)
	k.gem(0.135, 0, 0.0, MeshKit.at(Vector3(0.02, 1.05, 0)), skin)


## The water temple: a ziggurat of glazed brick and gold, its stair facing +z.
static func _temple(k: MeshKit) -> void:
	k.box(Vector3(4.0, 0.14, 4.0), MeshKit.at(Vector3(0, -0.05, 0)), SAND)
	var y := 0.0
	for t in TIERS.size():
		var half: float = TIERS[t][0]
		var top: float = TIERS[t][1]
		k.cyl((half - 0.07) * sqrt(2.0), half * sqrt(2.0), top - y, 4, MeshKit.at(Vector3(0, (top + y) / 2.0, 0), Vector3.ONE, Vector3(0, PI / 4.0, 0)), LAPIS.lightened(0.05 * t))
		k.box(Vector3(half * 2.0 - 0.04, 0.07, half * 2.0 - 0.04), MeshKit.at(Vector3(0, top, 0)), GOLD)
		var teeth := 6 - t
		for i in teeth + 1:
			var u := (half - 0.12) * (2.0 * i / teeth - 1.0)
			for s in [-1.0, 1.0]:
				k.box(Vector3(0.12, 0.11, 0.12), MeshKit.at(Vector3(u, top + 0.08, s * (half - 0.1))), GOLD)
				k.box(Vector3(0.12, 0.11, 0.12), MeshKit.at(Vector3(s * (half - 0.1), top + 0.08, u)), GOLD)
		y = top
	k.box(Vector3(0.36, 0.36, 0.06), MeshKit.at(Vector3(0, 1.77, 0.48)), Color("14265c"))
	var steps := 12
	for i in steps:
		var h := 1.6 * (1.0 - float(i) / steps)
		k.box(Vector3(0.72, h, 0.13), MeshKit.at(Vector3(0, h / 2.0, 0.6 + i * 0.12)), SAND)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.12, 0.14, 2.2), MeshKit.at(Vector3(s * 0.42, 0.88, 1.28), Vector3.ONE, Vector3(atan2(1.6, 1.44), 0, 0)), GOLD)


## A four-legged animal: body, neck, head, ears or horns.
static func _beast(k: MeshKit, col: Color, leg: float, body: Vector3, neck: Vector3, horn: float, spread: float, horn_col: Color) -> void:
	var dark := col.darkened(0.3)
	k.box(body, MeshKit.at(Vector3(0, leg + body.y / 2.0, 0)), col)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			k.box(Vector3(0.08, leg + 0.08, 0.08), MeshKit.at(Vector3(x * body.x * 0.38, leg / 2.0, z * body.z * 0.32)), dark)
	var nx := body.x * 0.5
	if body.y > 0.4:
		# Heavy animals carry their heads low.
		neck.y = 0.1
		leg -= body.y * 0.2
	k.box(neck, MeshKit.at(Vector3(nx, leg + body.y * 0.8 + neck.y * 0.3, 0), Vector3.ONE, Vector3(0, 0, -0.45)), col)
	var head := Vector3(nx + neck.y * 0.35 + 0.08, leg + body.y * 0.8 + neck.y * 0.72, 0)
	k.box(Vector3(neck.x + 0.16, neck.x + 0.02, neck.x + 0.02), MeshKit.at(head), col)
	for z in [-1.0, 1.0]:
		k.cyl(0.0, 0.04, horn, 4, MeshKit.at(head + Vector3(-0.08, 0.08 + horn * 0.4, z * neck.z * 0.5), Vector3.ONE, Vector3(z * spread, 0, 0.3)), horn_col)


static func _swimmer(k: MeshKit, body: Color, head: Color, beak: Color, s: float) -> void:
	k.gem(0.17 * s, 0, 0.0, MeshKit.at(Vector3(0, 0.08, 0) * s, Vector3(1.5, 0.75, 0.9)), body)
	k.cyl(0.035 * s, 0.05 * s, 0.2 * s, 5, MeshKit.at(Vector3(0.17, 0.22, 0) * s), head)
	k.gem(0.08 * s, 0, 0.0, MeshKit.at(Vector3(0.18, 0.34, 0) * s), head)
	k.cyl(0.0, 0.04 * s, 0.16 * s, 4, MeshKit.at(Vector3(0.31, 0.32, 0) * s, Vector3.ONE, Vector3(0, 0, -PI / 2.0)), beak)


## Two wings raised by one unit at their tips: scaling y flaps them.
static func _wings(k: MeshKit, span: float, chord: float, col: Color) -> void:
	for z in [-1.0, 1.0]:
		k.sheet(Vector3(chord * 0.6, 0, 0), Vector3(-chord * 0.6, 0, 0), Vector3(-chord * 0.5, span * 0.7, z * span), col)
