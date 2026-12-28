extends GutTest
## #339 : les aperçus du début de tournée (rendus par l'outil de capture, 30 images après l'ouverture) sont
## déjà à leur moment au bout de 30 images, sans erreur.

const FRAMES_BEFORE_CAPTURE: int = 30
const MOMENTS: Dictionary = {
	"greeting": RoundScene.Phase.WELCOME,
	"move": RoundScene.Phase.WELCOME,
	"interact": RoundScene.Phase.WELCOME,
	"read_aloud": RoundScene.Phase.WELCOME,
	"why_sort": RoundScene.Phase.EXERCISE,
	"first_walk": RoundScene.Phase.WALK,
	"short": RoundScene.Phase.WELCOME,
}


func _round_of(preview: Node) -> RoundScene:
	for child: Node in preview.get_children():
		if child is RoundScene:
			return child as RoundScene
	return null


func test_each_preview_shows_its_moment_by_the_frame_the_capture_is_taken() -> void:
	for moment: String in MOMENTS:
		var preview: Node = (load("res://scenes/main/welcome_%s_preview.tscn" % moment) as PackedScene).instantiate()
		add_child_autofree(preview)
		await wait_physics_frames(FRAMES_BEFORE_CAPTURE)
		var round_scene: RoundScene = _round_of(preview)
		assert_not_null(round_scene, moment)
		assert_eq(round_scene.phase, MOMENTS[moment], "%s : phase" % moment)
		if moment in ["greeting", "move", "interact", "read_aloud", "short"]:
			assert_eq(round_scene.opening_stage, StringName(moment), "%s : phrase dite" % moment)
		assert_ne(round_scene.bubble_text() + round_scene.instruction_text(), "", "%s : un texte à l'écran" % moment)
		preview.queue_free()
		await wait_physics_frames(2)
