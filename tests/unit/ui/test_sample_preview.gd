extends GutTest
## #81 : ouvert seul (sans tournée), chaque écran se remplit avec la semaine d'exemple, pour que la
## revue en capture montre des mots lisibles ; dans une vraie tournée, il montre les données de la
## tournée, jamais l'exemple.

const FIX_LABEL: PackedScene = preload("res://scenes/exercises/fix_label/fix_label.tscn")
const FIND_ADDRESS: PackedScene = preload("res://scenes/exercises/find_address/find_address.tscn")
const PARCEL_COUNT: PackedScene = preload("res://scenes/exercises/parcel_count/parcel_count.tscn")
const ROUND_RETURN: PackedScene = preload("res://scenes/ui/round_return.tscn")


var _opened: Array[Node] = []


## Les écrans ouverts seuls sont libérés tout de suite : un focus qui traîne fausserait les
## tests suivants (le bouton de lecture lit l'étiquette focalisée).
func after_each() -> void:
	for node: Node in _opened:
		if is_instance_valid(node):
			node.free()
	_opened.clear()
	get_viewport().gui_release_focus()


## Lance la scène seule : enfant direct de la racine, comme le fait l'outil de capture.
func _open_alone(scene: PackedScene) -> Node:
	var node: Node = scene.instantiate()
	get_tree().root.add_child(node)
	_opened.append(node)
	for i: int in 3:
		await get_tree().process_frame
	return node


## Lance la scène comme dans une tournée : sous un hôte, qui n'est pas la racine.
func _open_in_round(scene: PackedScene) -> Node:
	var host := Control.new()
	get_tree().root.add_child(host)
	_opened.append(host)
	var node: Node = scene.instantiate()
	host.add_child(node)
	for i: int in 3:
		await get_tree().process_frame
	return node


func _texts(container: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in container.get_children():
		if child is WordLabel and not child.is_queued_for_deletion():
			out.append((child as WordLabel).text)
	return out


func test_sample_week_has_words_with_syllables() -> void:
	var words: Array[Dictionary] = SampleWeek.words()
	assert_gt(words.size(), 0)
	for word: Dictionary in words:
		assert_gt((word["syllables"] as Array).size(), 0, "chaque mot d'exemple est découpé en syllabes")


func test_fix_label_alone_shows_a_torn_label() -> void:
	var node: FixLabel = await _open_alone(FIX_LABEL) as FixLabel
	assert_gt(node.slot_texts().size(), 0, "les cases de l'étiquette déchirée sont là")
	assert_gt(node.piece_texts().size(), 0, "les morceaux à recoller sont là")
	for piece: String in node.piece_texts():
		assert_ne(piece, "", "chaque morceau montre des lettres")


func test_find_address_alone_shows_the_street() -> void:
	var node: FindAddress = await _open_alone(FIND_ADDRESS) as FindAddress
	var houses: PackedStringArray = _texts(node.get_node("Layout/Street"))
	assert_eq(houses.size(), 3, "trois maisons avec leur adresse")
	assert_true(houses.has("chapeau"))


func test_parcel_count_alone_shows_parcels_and_choices() -> void:
	var node: Node = await _open_alone(PARCEL_COUNT)
	assert_gt(node.call(&"parcel_count"), 0)
	assert_gt((node.call(&"choice_texts") as PackedStringArray).size(), 1)


func test_round_return_alone_shows_a_stamp_and_a_reward() -> void:
	var node: RoundReturn = await _open_alone(ROUND_RETURN) as RoundReturn
	assert_ne(node.title_text(), "")
	assert_ne(node.stamp_text(), "")
	assert_ne(node.reward_line_text(), "", "une récompense d'exemple")
	assert_eq(node.filled_slots(), 3)


func test_in_a_round_the_sample_is_never_shown() -> void:
	var fix: FixLabel = await _open_in_round(FIX_LABEL) as FixLabel
	assert_null(fix.request, "fix_label attend la demande de la tournée")
	assert_eq(fix.slot_texts().size(), 0)
	var address: FindAddress = await _open_in_round(FIND_ADDRESS) as FindAddress
	assert_null(address.request)
	assert_eq(_texts(address.get_node("Layout/Street")).size(), 0)
	var back: RoundReturn = await _open_in_round(ROUND_RETURN) as RoundReturn
	assert_eq(back.stamps, 0, "le retour attend le bilan de la tournée")
	assert_eq(back.title_text(), "")


func test_round_data_wins_over_the_sample() -> void:
	var node: RoundReturn = await _open_alone(ROUND_RETURN) as RoundReturn
	node.open({"stamps": 1, "reward": {"text": "un vrai cadeau"}}, SampleWeek.round_lines())
	assert_eq(node.stamps, 1)
	assert_string_contains(node.reward_line_text(), "un vrai cadeau")
