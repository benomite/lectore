extends GutTest
## P1-07 : le gabarit `find_address`. Livrer = lire : l'enfant trouve la maison du mot demandé.
## Consigne lue ; une mauvaise maison donne réaction drôle, mot relu, indice, nouvel essai ;
## au bout de 3 essais la bonne maison est montrée, lue, et l'enfant la valide ; le résultat
## part dans la progression du mot.

const SCENE: PackedScene = preload("res://scenes/exercises/find_address/find_address.tscn")
const CHAPEAU: Dictionary = {"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]}
const GATEAU: Dictionary = {"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]}
const CHEVAL: Dictionary = {"id": "cheval", "text": "cheval", "syllables": ["che", "val"]}
const LINES: Dictionary = {
	"intro": "Trouve la maison de : {word}.",
	"hint": "Écoute bien : {word}.",
	"error": ["Oups, c'est la maison du chat !"],
	"success": ["Bravo !"],
}

var exercise: FindAddress
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	exercise = SCENE.instantiate() as FindAddress
	exercise.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(exercise)
	watch_signals(exercise)


func _request(items: Array, decoys: Array = [], help_level: int = 0) -> ExerciseRequest:
	var request := ExerciseRequest.new("find_address", items, help_level, {"lines": LINES}, 7)
	request.decoys = decoys
	return request


func _start_chapeau() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	await wait_process_frames(1)
	spoken.clear()


func test_registered_in_the_registry() -> void:
	var registry := ExerciseRegistry.create_default()
	assert_true(registry.has("find_address"))
	assert_eq(registry.stages_of("find_address"), PackedStringArray(["hear", "recognize"]))
	var instance: Exercise = registry.instantiate("find_address")
	assert_true(instance is FindAddress, "le registre crée le gabarit depuis sa scène")
	instance.free()


func test_instructions_are_read_aloud() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	await wait_process_frames(1)
	assert_eq(spoken, ["Trouve la maison de : chapeau."] as Array[String], "la consigne est lue dès le début")
	assert_eq(exercise.instruction_text(), "Trouve la maison de : chapeau.", "et affichée")
	var reader: Node = get_tree().root.get_node("ReadAloud")
	assert_eq(reader.last_instruction, "Trouve la maison de : chapeau.",
		"le bouton de lecture la relit quand rien n'est visé")
	var addresses := exercise.visible_addresses()
	addresses.sort()
	assert_eq(addresses, PackedStringArray(["chapeau", "cheval", "gâteau"]), "une maison par mot, intrus compris")


func test_default_context_comes_from_the_data() -> void:
	var request := _request([CHAPEAU], [GATEAU])
	request.context = null
	exercise.start(request)
	await wait_process_frames(1)
	assert_false(exercise.lines.is_empty(), "les répliques viennent de data/contexts/poste_adresses.json")
	assert_eq(spoken.size(), 1)
	assert_true(spoken[0].contains("chapeau"), "la consigne du contexte par défaut nomme le mot")


func test_wrong_house_reacts_rereads_hints_and_lets_the_child_try_again() -> void:
	await _start_chapeau()
	await exercise.choose("gâteau")
	assert_eq(spoken, [
		"Oups, c'est la maison du chat !",
		"chapeau",
		"Écoute bien : chapeau.",
	] as Array[String], "réaction drôle, mot relu, indice, dans cet ordre")
	assert_true(exercise.syllables_colored(), "premier indice : syllabes colorées")
	assert_false(exercise.is_finished(), "une erreur ne termine pas l'exercice")

	await exercise.choose("cheval")
	assert_false(exercise.visible_addresses().has("cheval"), "deuxième indice : une maison de moins")
	assert_eq(exercise.current_id, "chapeau", "l'enfant réessaie le même mot")

	await exercise.choose("chapeau")
	assert_true(exercise.is_finished())
	var result: ExerciseResult = exercise.results()[0]
	assert_true(result.success)
	assert_eq(result.attempts, 3)
	assert_eq(result.help_used, ["colored_syllables", "fewer_decoys"] as Array[String])


func test_after_three_tries_the_answer_is_shown_read_and_validated() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	await wait_process_frames(1)
	await exercise.choose("gâteau")
	await exercise.choose("cheval")
	# Le deuxième indice a retiré « cheval » : il ne reste qu'un intrus à choisir.
	spoken.clear()
	await exercise.choose("gâteau")
	assert_eq(exercise.visible_addresses(), PackedStringArray(["chapeau"]), "seule la bonne maison reste")
	assert_eq(spoken[-1], "chapeau", "la bonne réponse est lue")
	assert_signal_emitted_with_parameters(exercise, "house_shown", ["chapeau"])
	assert_false(exercise.is_finished(), "on attend que l'enfant valide lui-même")

	await exercise.choose("chapeau")
	assert_true(exercise.is_finished(), "la manche finit sur une réussite : l'enfant a livré")
	assert_eq(spoken[-1], "Bravo !")
	var result: ExerciseResult = exercise.results()[0]
	assert_false(result.success, "réponse montrée : pas réussi seul")
	assert_eq(result.attempts, 3)
	assert_true(result.help_used.has(RetryFlow.ANSWER_SHOWN))


func test_each_item_is_found_in_turn() -> void:
	exercise.start(_request([CHAPEAU, GATEAU]))
	await wait_process_frames(1)
	await exercise.choose("chapeau")
	assert_eq(exercise.current_id, "gateau")
	assert_eq(spoken[-1], "Trouve la maison de : gâteau.", "la consigne suivante est lue")
	await exercise.choose("gâteau")
	assert_signal_emitted(exercise, "finished")
	assert_eq(get_signal_parameters(exercise, "finished")[0].size(), 2, "un résultat par item")


func test_the_result_is_recorded_in_the_word_progress() -> void:
	await _start_chapeau()
	await exercise.choose("gâteau")
	await exercise.choose("chapeau")
	var progress: Node = load("res://scripts/core/progress.gd").new()
	add_child_autofree(progress)
	progress.apply_results(exercise.results(), "find_address", "2026-12-21", "42")
	var record: Dictionary = progress.get_record("chapeau")
	assert_eq(record["history"].size(), 1, "la manche est écrite dans la fiche du mot visé (son id)")
	assert_eq(record["history"][0], {"date": "2026-12-21", "template": "find_address", "success": true, "attempts": 2, "wrong": ["gâteau"]})
	assert_true(progress.get_record("gateau").is_empty(), "l'intrus choisi par erreur n'a pas de fiche")


func test_same_seed_same_street() -> void:
	exercise.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	var other: FindAddress = SCENE.instantiate() as FindAddress
	other.speaker = func(_text: String) -> void: pass
	add_child_autofree(other)
	other.start(_request([CHAPEAU], [GATEAU, CHEVAL]))
	assert_eq(other.visible_addresses(), exercise.visible_addresses())
