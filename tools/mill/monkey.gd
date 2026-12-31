extends SceneTree


func _initialize() -> void:
	root.add_child.call_deferred(load("res://tools/mill/random_player.gd").new())
