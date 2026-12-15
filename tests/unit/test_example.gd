extends GutTest
## Test exemple : sert de modèle pour les tests de la logique pure.


func test_assert_equal() -> void:
	assert_eq(1 + 1, 2, "l'addition fonctionne")


func test_syllables_rebuild_word() -> void:
	var syllables: PackedStringArray = ["cha", "peau"]
	assert_eq("".join(syllables), "chapeau")
