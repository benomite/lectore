extends Control
## Scène du spike P0-03 (ADR 0002) : monde 3D aquarelle dans un SubViewport, textes au-dessus.
## Pour mesurer les i/s : `godot --path . scenes/world/watercolor_test.tscn`, compteur en haut à gauche
## (F3 le masque). Debug seulement : ce texte n'est pas un texte de jeu.

@onready var _fps: Label = $TextLayer/Fps


func _process(_delta: float) -> void:
	_fps.text = "%d i/s" % Engine.get_frames_per_second()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_F3:
		_fps.visible = not _fps.visible
