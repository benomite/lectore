extends GutTest
## #61 : la logique du tri du matin (`sort_mail`). Des mots, 2 ou 3 cases (une syllabe de départ ou un
## son), chaque colis dans la seule case qui lui va ; la tournée choisit 4 à 6 mots qui s'y rangent.

const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"

var words: Array = []


func before_each() -> void:
	words = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))["words"]


func _word(id: String) -> Dictionary:
	for w: Dictionary in words:
		if w["id"] == id:
			return w
	return {}


func _words(ids: Array) -> Array:
	var out: Array = []
	for id: String in ids:
		out.append(_word(id))
	return out


func _holes_of(built: Dictionary) -> Array:
	var holes: Array = Array(built["holes"])
	holes.sort()
	return holes


func test_first_syllable_comes_from_the_word_split() -> void:
	assert_eq(SortMailPlan.first_syllable(_word("chapeau")), "cha")
	assert_eq(SortMailPlan.first_syllable("lapin"), Syllabifier.split("lapin")[0].to_lower(), "sans découpage : le découpage automatique")


func test_sounds_are_found_inside_a_syllable_only() -> void:
	var cases: Array = [
		[{"id": "maison", "syllables": ["mai", "son"]}, "on", true],
		[{"id": "ballon", "syllables": ["bal", "lon"]}, "on", true],
		[{"id": "bonne", "syllables": ["bon", "ne"]}, "on", false],  # « bonne » : un « o », pas un « on »
		[{"id": "banane", "syllables": ["ba", "na", "ne"]}, "an", false],  # « an » à cheval sur deux syllabes
		[{"id": "maman", "syllables": ["ma", "man"]}, "an", true],
		[{"id": "main", "syllables": ["main"]}, "in", false],  # « ain » : un autre son
		[{"id": "lapin", "syllables": ["la", "pin"]}, "in", true],
		[{"id": "oiseau", "syllables": ["oi", "seau"]}, "oi", true],
		[{"id": "chapeau", "syllables": ["cha", "peau"]}, "ch", true],
		[{"id": "bateau", "syllables": ["ba", "teau"]}, "ch", false],
	]
	for c: Array in cases:
		assert_eq(SortMailPlan.has_sound(c[0], c[1]), c[2], "%s / %s" % [c[0]["id"], c[1]])


func test_words_sharing_a_first_syllable_are_sorted_by_syllable() -> void:
	var items: Array = [
		{"id": "lapin", "text": "lapin", "syllables": ["la", "pin"]},
		{"id": "lama", "text": "lama", "syllables": ["la", "ma"]},
		{"id": "bateau", "text": "bateau", "syllables": ["ba", "teau"]},
		{"id": "bavard", "text": "bavard", "syllables": ["ba", "vard"]},
	]
	var built: Dictionary = SortMailPlan.build(items, 1)
	assert_eq(built["mode"], SortMailPlan.MODE_SYLLABLE)
	assert_eq(_holes_of(built), ["ba", "la"])
	assert_eq(built["parcels"].size(), 4)
	for parcel: Dictionary in built["parcels"]:
		assert_eq(parcel["hole"], parcel["syllables"][0], "%s va dans la case de sa première syllabe" % parcel["id"])
	assert_eq(built["unplaced"].size(), 0)


func test_words_with_other_first_syllables_are_sorted_by_sound() -> void:
	var built: Dictionary = SortMailPlan.build(_words(["chapeau", "chateau", "jardin", "lapin", "maison"]), 5)
	assert_eq(built["mode"], SortMailPlan.MODE_SOUND)
	assert_eq(_holes_of(built), ["ch", "in", "on"])
	var expected := {"chapeau": "ch", "chateau": "ch", "jardin": "in", "lapin": "in", "maison": "on"}
	assert_eq(built["parcels"].size(), 5)
	for parcel: Dictionary in built["parcels"]:
		assert_eq(parcel["hole"], expected[parcel["id"]], parcel["id"])


func test_every_parcel_goes_in_exactly_one_hole_and_holes_are_two_or_three() -> void:
	for seed: int in 30:
		var chosen: Array = SortMailPlan.select(words, ["gateau", "bateau", "cadeau", "il_faut"], seed)
		var built: Dictionary = SortMailPlan.build(chosen, seed)
		assert_between(built["holes"].size(), SortMailPlan.MIN_HOLES, SortMailPlan.MAX_HOLES, "graine %d" % seed)
		assert_eq(built["unplaced"].size(), 0, "graine %d : tout colis a sa case" % seed)
		for parcel: Dictionary in built["parcels"]:
			assert_has(Array(built["holes"]), parcel["hole"])


func test_build_is_deterministic_per_seed() -> void:
	var items: Array = _words(["chapeau", "chateau", "jardin", "lapin", "maison"])
	assert_eq(SortMailPlan.build(items, 9), SortMailPlan.build(items, 9))


func test_select_gives_four_to_six_parcels_that_fit_in_the_holes() -> void:
	for seed: int in 30:
		var chosen: Array = SortMailPlan.select(words, ["gateau", "bateau", "cadeau", "il_faut"], seed)
		assert_between(chosen.size(), SortMailPlan.MIN_PARCELS, SortMailPlan.MAX_PARCELS, "graine %d" % seed)
		for item: Variant in chosen:
			assert_true(item is Dictionary, "un mot de la semaine, pas un id nu")


func test_select_without_any_common_syllable_or_sound_keeps_the_planned_words() -> void:
	var few: Array = _words(["gateau", "bateau", "cadeau"])
	var chosen: Array = SortMailPlan.select(few, ["gateau", "bateau", "cadeau"], 3)
	assert_eq(chosen.map(func(w: Dictionary) -> String: return w["id"]), ["gateau", "bateau", "cadeau"])


func test_words_that_fit_no_hole_are_reported_not_lost() -> void:
	var items: Array = [
		{"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]},
		{"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]},
		{"id": "cheval", "text": "cheval", "syllables": ["che", "val"]},
		{"id": "jardin", "text": "jardin", "syllables": ["jar", "din"]},
	]
	var built: Dictionary = SortMailPlan.build(items, 2)
	assert_eq(built["parcels"].size() + built["unplaced"].size(), 4, "aucun mot ne disparaît")
	assert_eq(built["unplaced"].size(), 1)
