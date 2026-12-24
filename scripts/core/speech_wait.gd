class_name SpeechWait
extends RefCounted
## Attend la fin d'une lecture de `Speech` pour le compte d'un écran (#131).
##
## L'attente passe par un Timer enfant de l'écran, pas par `get_tree().process_frame` : si l'écran
## est libéré pendant la lecture (on quitte l'exercice), le Timer part avec lui et l'attente
## s'arrête sans rien reprendre sur un script disparu (« script is gone »).

const POLL_SECONDS: float = 0.05


static func until_done(host: Node, speech: Node, timeout_ms: int) -> void:
	if speech == null or not host.is_inside_tree():
		return
	var poll := Timer.new()
	poll.wait_time = POLL_SECONDS
	host.add_child(poll)
	poll.start()
	var started: int = Time.get_ticks_msec()
	await poll.timeout
	while speech.call(&"is_speaking") and Time.get_ticks_msec() - started < timeout_ms:
		await poll.timeout
	poll.queue_free()
