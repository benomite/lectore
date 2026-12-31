class_name FingerPost
extends Node3D

const FINGER: Vector3 = Vector3(1.35, 0.3, 0.045)
const LETTERS: float = 0.165
const LOWEST: float = 1.6
const APART: float = 0.36
const POST_RADIUS: float = 0.075


static func planted(written: Dictionary) -> FingerPost:
	var post: FingerPost = FingerPost.new()
	var at: Vector2 = Vector2(written["at"][0], written["at"][1])
	post.position = MillRelief.on_ground(at)
	var fingers: Array = written["fingers"]
	post.add_child(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(Vector3.ZERO, Vector3(0.0, LOWEST + APART * fingers.size(), 0.0), POST_RADIUS).built("Post"))
	for i: int in fingers.size():
		var toward: Vector2 = Vector2(fingers[i][1][0], fingers[i][1][1]) - at
		post._point(fingers[i][0], LOWEST + APART * (fingers.size() - 1 - i), toward.normalized())
	Solids.furniture(post, [Solids.post(POST_RADIUS + 0.04)])
	return post


func _point(place: String, height: float, toward: Vector2) -> void:
	var finger: Node3D = Node3D.new()
	finger.name = "Finger_%s" % place
	finger.position = Vector3(toward.x, 0.0, toward.y) * FINGER.x * 0.42 + Vector3.UP * height
	finger.rotation.y = atan2(-toward.y, toward.x)
	add_child(finger)
	for face: Array in [[VillageSigns.RIGHT, 0.0], [VillageSigns.LEFT, PI]]:
		var board: MeshInstance3D = MillBank.carved(place, FINGER, place, LETTERS, face[0])
		board.rotation.y = face[1]
		board.position = board.basis.z * (POST_RADIUS + FINGER.z * 0.5)
		finger.add_child(board)
