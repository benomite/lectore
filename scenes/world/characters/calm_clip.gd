class_name CalmClip
extends RefCounted


static func of(lively: Animation, composed_at: float, liveliness: float) -> Animation:
	var calm: Animation = lively.duplicate(true)
	for track: int in calm.get_track_count():
		match calm.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				var composed: Quaternion = lively.rotation_track_interpolate(track, composed_at)
				for key: int in calm.track_get_key_count(track):
					calm.track_set_key_value(track, key, composed.slerp(calm.track_get_key_value(track, key), liveliness))
			Animation.TYPE_POSITION_3D:
				var rests_at: Vector3 = lively.position_track_interpolate(track, composed_at)
				for key: int in calm.track_get_key_count(track):
					calm.track_set_key_value(track, key, rests_at.lerp(calm.track_get_key_value(track, key), liveliness))
	return calm
