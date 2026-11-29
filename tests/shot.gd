## Screenshots for checking the look:
## godot --path . res://tests/shot.tscn -- <city|menu|map> <seconds of play> <out.png> [stage]
extends Node

const Auto := preload("res://tests/autoplay.gd")
var main: Control
var frames := 0
var out := "shot.png"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "0"
	var secs := float(args[1]) if args.size() > 1 else 0.0
	out = args[2] if args.size() > 2 else "shot.png"
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	if what == "map":
		main.progress = main.SaveScript.Slot.new(77)
		for i in 5:
			main.progress.done[i] = true
		main.open_country()
	elif what != "menu":
		main.progress = main.SaveScript.Slot.new(77)
		main.start_valley(int(what), false)
		var v: Valley = main.valley
		var t := 0.0
		while t < secs and not v.finished:
			if v.state == Valley.PLAYING:
				Auto.step(v)
				Auto.move_on(v)
			v.update(1.0 / 30.0, main._scr())
			t += 1.0 / 30.0
		if args.size() > 3:
			v.state = Valley.PLAYING
			v.cur = int(args[3])
		v.paint_ground(main._ground_mat, 0.0, true)


func _process(_dt: float) -> void:
	frames += 1
	if frames == 20:
		get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out)
		get_tree().quit()
