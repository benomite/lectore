extends GutTest
## P1-14 : la carte de l'habitant montre son portrait (ou un rond de sa couleur tant que l'art
## manque) et son nom sur étiquette, et réagit sans jamais bloquer. #260 : il réagit avec ses visages
## peints, ravi à une bonne réponse, perplexe et drôle à une erreur.

const SCENE: PackedScene = preload("res://scenes/ui/inhabitant_card.tscn")
const CHARACTER: Dictionary = {
	"id": "test", "name": "Madame Test", "portrait": "res://assets/art/perso/n_existe_pas.png", "color": "#7FA7C9"
}

var card: InhabitantCard


func before_each() -> void:
	card = SCENE.instantiate() as InhabitantCard
	add_child_autofree(card)
	await wait_process_frames(1)


func test_hidden_until_an_inhabitant_is_shown() -> void:
	assert_false(card.visible)
	assert_eq(card.name_text(), "")
	card.celebrate()
	assert_eq(card.happy_count, 0, "personne à réjouir")


func test_opened_alone_as_the_root_scene_it_previews_an_inhabitant() -> void:
	var alone := SCENE.instantiate() as InhabitantCard
	get_tree().root.add_child(alone)
	await wait_process_frames(1)
	assert_true(alone.visible, "seule, la carte montre un habitant (aperçu, capture)")
	assert_ne(alone.name_text(), "")
	alone.queue_free()


func test_a_long_name_wraps_so_the_card_never_grows_wider_than_its_portrait() -> void:
	var long_name: Dictionary = CHARACTER.duplicate()
	long_name["name"] = "Madame Marguerite de la Boulangerie du Village"
	card.show_inhabitant(long_name)
	await wait_process_frames(2)
	assert_lte((card.get_node("Frame") as Control).size.x, InhabitantCard.PORTRAIT_SIZE.x)


func test_shows_the_name_on_a_read_aloud_label_and_a_placeholder_without_art() -> void:
	card.show_inhabitant(CHARACTER)
	assert_true(card.visible)
	assert_eq(card.name_text(), "Madame Test")
	assert_false(card.has_portrait_art(), "pas d'image : le rond de remplacement")
	var label: WordLabel = card.get_node("Name") as WordLabel
	assert_true(label.is_in_group(WordLabel.TARGET_GROUP), "le nom se lit à voix haute")


func test_shows_the_real_portrait_when_the_image_exists() -> void:
	var data: Dictionary = CHARACTER.duplicate()
	data["portrait"] = "res://assets/art/perso/facteur_turnaround_v1.png"
	card.show_inhabitant(data)
	assert_true(card.has_portrait_art())


func test_celebrate_hops_and_comes_back_to_rest() -> void:
	card.show_inhabitant(CHARACTER)
	card.celebrate()
	assert_eq(card.happy_count, 1)
	await wait_seconds(1.0)
	var body: Control = card.get_node("Frame/Body") as Control
	assert_eq(body.position.y, 0.0, "il retombe sur ses pieds")
	assert_eq(body.scale, Vector2.ONE)


func test_wobble_is_a_gentle_tilt_that_returns_to_straight() -> void:
	card.show_inhabitant(CHARACTER)
	card.wobble()
	assert_eq(card.puzzled_count, 1)
	await wait_seconds(0.8)
	assert_eq((card.get_node("Frame/Body") as Control).rotation, 0.0)


## #260 : chaque habitant a trois visages peints, différents et bien rangés : neutre, ravi, perplexe.
func test_every_inhabitant_has_three_painted_faces() -> void:
	var characters: Dictionary = ContextPicker.load_characters()
	assert_eq(characters.size(), 7, "Mme Farine, Zoé, Papi Gaston, Léon, Basile, Rose et Mila")
	for id: String in characters:
		for expression: StringName in [InhabitantLook.NEUTRAL, InhabitantLook.HAPPY, InhabitantLook.PUZZLED]:
			var path: String = InhabitantLook.face_path(characters[id], expression)
			assert_eq(path, "res://assets/art/perso/%s_%s_v1.png" % [id, "portrait" if expression == InhabitantLook.NEUTRAL else String(expression)])
			assert_not_null(InhabitantLook.face(characters[id], expression), "%s : le visage %s est peint (assets/art/perso/)" % [id, expression])


func test_the_real_inhabitants_are_recognisable_from_one_another() -> void:
	var characters: Dictionary = ContextPicker.load_characters()
	var seen: Array[String] = []
	for id: String in characters:
		var path: String = InhabitantLook.face_path(characters[id], InhabitantLook.NEUTRAL)
		assert_false(seen.has(path), "%s a son propre portrait" % id)
		seen.append(path)


func test_a_right_answer_shows_the_happy_face_then_the_neutral_one() -> void:
	var farine: Dictionary = ContextPicker.load_characters()["mme_farine"]
	card.show_inhabitant(farine)
	assert_true(card.has_portrait_art(), "le vrai portrait, pas un rond de couleur")
	assert_eq(card.expression, InhabitantLook.NEUTRAL)
	assert_eq(card.face_texture(), InhabitantLook.face(farine, InhabitantLook.NEUTRAL))
	card.celebrate()
	assert_eq(card.expression, InhabitantLook.HAPPY)
	assert_eq(card.face_texture(), InhabitantLook.face(farine, InhabitantLook.HAPPY), "son visage ravi")
	await wait_seconds(InhabitantCard.REACTION_SECONDS + 1.0)
	assert_eq(card.expression, InhabitantLook.NEUTRAL, "puis elle reprend son visage neutre")
	assert_eq(card.face_texture(), InhabitantLook.face(farine, InhabitantLook.NEUTRAL))


func test_a_wrong_answer_shows_the_puzzled_face_then_the_neutral_one() -> void:
	var gaston: Dictionary = ContextPicker.load_characters()["papi_gaston"]
	card.show_inhabitant(gaston)
	card.wobble()
	assert_eq(card.expression, InhabitantLook.PUZZLED)
	assert_eq(card.face_texture(), InhabitantLook.face(gaston, InhabitantLook.PUZZLED), "sa tête perplexe et drôle")
	await wait_seconds(InhabitantCard.REACTION_SECONDS + 1.0)
	assert_eq(card.expression, InhabitantLook.NEUTRAL)


func test_a_new_answer_replaces_the_face_of_the_last_one() -> void:
	var zoe: Dictionary = ContextPicker.load_characters()["zoe_peintre"]
	card.show_inhabitant(zoe)
	card.wobble()
	card.celebrate()
	assert_eq(card.face_texture(), InhabitantLook.face(zoe, InhabitantLook.HAPPY))
	card.show_inhabitant(zoe)
	assert_eq(card.expression, InhabitantLook.NEUTRAL, "un nouvel arrivant commence avec son visage neutre")


func test_without_reaction_faces_the_portrait_stays() -> void:
	var data: Dictionary = CHARACTER.duplicate()
	data["portrait"] = "res://assets/art/perso/facteur_turnaround_v1.png"
	card.show_inhabitant(data)
	var portrait: Texture2D = card.face_texture()
	card.wobble()
	assert_eq(card.face_texture(), portrait, "pas de visage perplexe peint : le portrait reste, il hoche la tête")
	assert_eq(card.expression, InhabitantLook.NEUTRAL)


func test_hide_card_and_empty_dictionary_remove_the_inhabitant() -> void:
	card.show_inhabitant(CHARACTER)
	card.hide_card()
	assert_false(card.visible)
	card.show_inhabitant(CHARACTER)
	card.show_inhabitant({})
	assert_false(card.visible)
