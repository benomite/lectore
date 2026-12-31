extends GutTest

const POSTMAN: PackedScene = preload("res://scenes/player/postman.tscn")
const FACES_AHEAD_WITHIN: float = 0.5


func test_the_postman_at_rest_keeps_facing_the_way_he_was_turned() -> void:
	var postman: Postman = POSTMAN.instantiate() as Postman
	add_child_autofree(postman)
	var skeleton: Skeleton3D = postman.character().skeleton()
	var hips: int = skeleton.find_bone("mixamorig_Hips")
	var rest: Basis = skeleton.get_bone_global_rest(hips).basis.orthonormalized().inverse()
	var clips: AnimationPlayer = postman.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for tenth: int in 40:
		clips.play(&"stand")
		clips.seek(tenth * 0.1, true)
		var yaw: float = (skeleton.get_bone_global_pose(hips).basis.orthonormalized() * rest).get_euler().y
		assert_lt(absf(yaw), FACES_AHEAD_WITHIN, "after %.1f s" % (tenth * 0.1))
