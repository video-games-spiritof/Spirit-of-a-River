## A canvas layer whose drawing is done by someone else (`painter(self)`).
extends Node2D

var painter: Callable


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
