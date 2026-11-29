## Save slots and settings, in user://save.cfg (Godot picks the right folder on
## each platform; on the web it's the browser's storage).
extends Node

const SLOTS := 3
const PATH := "user://save.cfg"

var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(PATH)


## A slot: the seed of its valleys and which cities are revitalized.
class Slot:
	var seed := 0
	var done: Array[bool] = []

	func _init(s := 0) -> void:
		seed = s
		done.resize(Country.CITY_COUNT)
		done.fill(false)

	func count() -> int:
		return done.count(true)


func load_slot(i: int) -> Slot:
	if not _cfg.has_section_key("slot%d" % i, "seed"):
		return null
	var s := Slot.new(_cfg.get_value("slot%d" % i, "seed"))
	for c in _cfg.get_value("slot%d" % i, "done", []):
		if c >= 0 and c < Country.CITY_COUNT:
			s.done[c] = true
	return s


func save_slot(i: int, slot: Slot) -> void:
	var done := []
	for c in slot.done.size():
		if slot.done[c]:
			done.append(c)
	_cfg.set_value("slot%d" % i, "seed", slot.seed)
	_cfg.set_value("slot%d" % i, "done", done)
	_cfg.save(PATH)


func volume() -> float:
	return clampf(_cfg.get_value("settings", "volume", 0.8), 0.0, 1.0)


func set_volume(v: float) -> void:
	_cfg.set_value("settings", "volume", clampf(v, 0.0, 1.0))
	_cfg.save(PATH)
