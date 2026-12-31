class_name RowingBody
extends SkeletonModifier3D

const BACK: Dictionary = {"mixamorig_Hips": 0.25, "mixamorig_Spine": 0.6, "mixamorig_Spine1": 0.85, "mixamorig_Spine2": 1.0, "mixamorig_Neck": 0.55, "mixamorig_Head": 0.1}
const SIDES: Dictionary = {"Left": 1.0, "Right": -1.0}
const ELBOWS: Vector3 = Vector3(0.45, -1.0, -0.35)
const KNEES: Vector3 = Vector3(0.25, 1.0, 0.3)
const FINGERS: Vector3 = Vector3(-0.1, -0.35, 1.0)
const TOES: Vector3 = Vector3(0.1, 0.45, 1.0)
const PALM: float = 0.075

var share: float = 0.0
var lean: float = 0.0
var glance: float = 0.0
var hips: Vector3
var grips: Dictionary = {}
var feet: Dictionary = {}


static func of(skeleton: Skeleton3D) -> RowingBody:
	var body: RowingBody = RowingBody.new()
	body.name = "RowingBody"
	skeleton.add_child(body)
	return body


func _process_modification() -> void:
	if share <= 0.0:
		return
	_sit()
	_open_the_back()
	for side: String in SIDES:
		_plant_the_foot(side)
		_take_the_oar(side)


func _sit() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var bone: int = skeleton.find_bone("mixamorig_Hips")
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.origin = pose.origin.lerp(skeleton.to_local(hips), share)
	skeleton.set_bone_global_pose(bone, pose)


func _open_the_back() -> void:
	for bone_name: String in BACK:
		var turned: Basis = Basis(Vector3.RIGHT, lean * float(BACK[bone_name]))
		if bone_name == "mixamorig_Head":
			turned = Basis(Vector3.UP, glance) * turned
		Limb.hold(get_skeleton(), bone_name, turned, share)


func _plant_the_foot(side: String) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var outward: Vector3 = Vector3(SIDES[side], 1.0, 1.0)
	Limb.reach(skeleton, ["mixamorig_%sUpLeg" % side, "mixamorig_%sLeg" % side, "mixamorig_%sFoot" % side], skeleton.to_local(feet[side]), KNEES * outward, share)
	Limb.point(skeleton, "mixamorig_%sFoot" % side, "mixamorig_%sToeBase" % side, TOES * outward, share)


func _take_the_oar(side: String) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var outward: Vector3 = Vector3(SIDES[side], 1.0, 1.0)
	var fingers: Vector3 = FINGERS * outward
	var wrist: Vector3 = skeleton.to_local(grips[side]) - fingers.normalized() * PALM / skeleton.global_basis.get_scale().x
	Limb.reach(skeleton, ["mixamorig_%sArm" % side, "mixamorig_%sForeArm" % side, "mixamorig_%sHand" % side], wrist, ELBOWS * outward, share)
	Limb.point(skeleton, "mixamorig_%sHand" % side, "mixamorig_%sHandMiddle4" % side, fingers, share)
