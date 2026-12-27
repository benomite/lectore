class_name LongPress
extends RefCounted

const HOLD_SECONDS: float = 0.8

var _held_seconds: float = 0.0
var _fired: bool = false


func step(held: bool, delta: float) -> bool:
	if not held:
		_held_seconds = 0.0
		_fired = false
		return false
	_held_seconds += delta
	if _held_seconds < HOLD_SECONDS or _fired:
		return false
	_fired = true
	return true
