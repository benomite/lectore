extends GutTest
## #131 : quitter un exercice pendant que la voix lit la consigne ne doit logger aucune erreur
## moteur (« Resumed function '_speak_with_speech()' after await, but script is gone »). Avec une
## vraie voix en cache la lecture dure : on simule une voix qui ne se tait jamais. GUT fait échouer
## le test si une erreur moteur non attendue est loguée.

const SCENES: Array[PackedScene] = [
	preload("res://scenes/exercises/find_address/find_address.tscn"),
	preload("res://scenes/exercises/sort_mail/sort_mail.tscn"),
	preload("res://scenes/exercises/typewriter/typewriter.tscn"),
]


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


func test_freeing_a_screen_while_the_voice_speaks_logs_no_error() -> void:
	for scene: PackedScene in SCENES:
		var node: Node = scene.instantiate()
		get_tree().root.add_child(node)
		for i: int in 5:
			await get_tree().process_frame
		node.free()
		for i: int in 5:
			await get_tree().process_frame
	assert_true(true, "aucune erreur moteur non attendue")
