extends GutTest
## #325 : la carte trouvée se retourne en grand avec sa phrase sur étiquette, puis part à l'album.

const PARTY_CARD: Dictionary = {"id": "carte_fete_village", "text": "Quelle belle fête au village !", "picture": "res://assets/art/postcards/postcard_fete_village_v1.png"}


func _reveal() -> PostcardReveal:
	var reveal := PostcardReveal.new()
	add_child_autofree(reveal)
	return reveal


func test_a_found_card_flips_into_view_with_its_painting_and_sentence() -> void:
	var reveal: PostcardReveal = _reveal()
	assert_false(reveal.visible)
	reveal.show_card(PARTY_CARD)
	assert_true(reveal.visible)
	assert_eq(reveal.picture_view().texture, PostcardPicture.texture_of(PARTY_CARD))
	assert_eq(reveal.sentence_label().text, PARTY_CARD["text"])
	assert_true(reveal.is_flipping())
	await wait_seconds(PostcardReveal.FLIP_SECONDS + 0.2)
	assert_false(reveal.is_flipping())
	assert_eq(reveal.get_node("PictureHolder").scale, Vector2.ONE)


func test_the_card_goes_to_the_album_and_disappears() -> void:
	var reveal: PostcardReveal = _reveal()
	reveal.show_card(PARTY_CARD)
	reveal.send_to_album()
	await wait_seconds(PostcardReveal.TO_ALBUM_SECONDS + 0.2)
	assert_false(reveal.visible)
	assert_eq(reveal.found_id, "")


func test_the_sentence_is_a_read_aloud_target_on_a_clean_label() -> void:
	var reveal: PostcardReveal = _reveal()
	reveal.show_card(PARTY_CARD)
	assert_true(reveal.sentence_label() is WordLabel)
	assert_ne(reveal.sentence_label().focus_mode, Control.FOCUS_NONE)
