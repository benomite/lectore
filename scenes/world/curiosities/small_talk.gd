class_name SmallTalk
extends RefCounted

var _lines: Array
var _next: int = 0


func _init(lines: Array) -> void:
	_lines = lines


func next_line() -> String:
	var line: String = str(_lines[_next])
	_next = (_next + 1) % _lines.size()
	return line
