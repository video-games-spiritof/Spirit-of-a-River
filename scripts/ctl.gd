## Mouse and keyboard state for this frame (filled in by Main), so the game
## code can ask "was it just pressed?" without input actions.
class_name Ctl
extends RefCounted

static var mouse := Vector2.ZERO
static var pressed := false
static var down := false
static var _keys := {}
static var _prev := {}
static var _was_down := false


static func poll(vp: Viewport) -> void:
	mouse = vp.get_mouse_position()
	down = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	pressed = down and not _was_down
	_was_down = down
	_prev = _keys.duplicate()
	for k in [KEY_SPACE, KEY_ESCAPE, KEY_Z, KEY_BACKSPACE, KEY_F, KEY_F11]:
		_keys[k] = Input.is_key_pressed(k)


static func key(k: int) -> bool:
	return _keys.get(k, false) and not _prev.get(k, false)


## Consume this frame's click (so one click doesn't act twice).
static func eat() -> void:
	pressed = false
