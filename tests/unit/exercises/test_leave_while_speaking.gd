extends GutTest
## #131 : quitter un exercice pendant que la voix lit la consigne ne doit logger aucune erreur
## moteur (« Resumed function '_speak_with_speech()' after await, but script is gone »). Avec une
## vraie voix en cache la lecture dure : on simule une voix qui ne se tait jamais. GUT fait échouer
## le test si une erreur moteur non attendue est loguée.

const SCENES: Dictionary = {
	"find_address": preload("res://scenes/exercises/find_address/find_address.tscn"),
	"sort_mail": preload("res://scenes/exercises/sort_mail/sort_mail.tscn"),
	"typewriter": preload("res://scenes/exercises/typewriter/typewriter.tscn"),
}


class EndlessVoice:
	extends Node
	var spoken: Array[String] = []

	func speak(text: String) -> void:
		spoken.append(text)

	func is_speaking() -> bool:
		return true


var _real: Node
var _fake: EndlessVoice


func before_each() -> void:
	_real = get_tree().root.get_node("Speech")
	_real.name = "SpeechReal"
	_fake = EndlessVoice.new()
	_fake.name = "Speech"
	get_tree().root.add_child(_fake)


func after_each() -> void:
	_fake.free()
	_real.name = "Speech"


func _open(template_id: String) -> Exercise:
	var node: Exercise = (SCENES[template_id] as PackedScene).instantiate()
	get_tree().root.add_child(node)
	node.start(SampleWeek.request_for(template_id, 3))
	return node


func test_freeing_a_screen_while_the_voice_speaks_logs_no_error() -> void:
	for template_id: String in SCENES:
		_fake.spoken.clear()
		var node: Exercise = _open(template_id)
		for i: int in 5:
			await get_tree().process_frame
		assert_gt(_fake.spoken.size(), 0, "%s : la voix a bien commencé à lire" % template_id)
		node.free()
		for i: int in 5:
			await get_tree().process_frame
		# L'écran suivant joue normalement.
		_fake.spoken.clear()
		var next_node: Exercise = _open(template_id)
		for i: int in 5:
			await get_tree().process_frame
		assert_gt(_fake.spoken.size(), 0, "%s : l'écran suivant lit aussi" % template_id)
		next_node.free()
		for i: int in 5:
			await get_tree().process_frame
