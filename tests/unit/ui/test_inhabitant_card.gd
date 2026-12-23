extends GutTest
## P1-14 : la carte de l'habitant montre son portrait (ou un rond de sa couleur tant que l'art
## manque) et son nom sur étiquette, et réagit sans jamais bloquer.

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


func test_hide_card_and_empty_dictionary_remove_the_inhabitant() -> void:
	card.show_inhabitant(CHARACTER)
	card.hide_card()
	assert_false(card.visible)
	card.show_inhabitant(CHARACTER)
	card.show_inhabitant({})
	assert_false(card.visible)
