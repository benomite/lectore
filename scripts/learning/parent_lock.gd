class_name ParentLock
extends RefCounted
## Le petit verrou de l'espace parent (docs/06 « Accès ») : « écris quarante-sept en chiffres ».
## Rien à retenir pour un adulte, trop de lecture pour être ouvert par hasard par l'enfant.

const NUMBERS: Dictionary = {
	29: "vingt-neuf",
	36: "trente-six",
	47: "quarante-sept",
	58: "cinquante-huit",
	63: "soixante-trois",
	74: "soixante-quatorze",
	81: "quatre-vingt-un",
	92: "quatre-vingt-douze",
}


## Le nombre à écrire, tiré de `seed`.
static func number_for(seed: int) -> int:
	var keys: Array = NUMBERS.keys()
	return keys[absi(seed) % keys.size()]


## La question posée.
static func question(number: int) -> String:
	return "Pour entrer, écris « %s » en chiffres." % NUMBERS[number]


## La réponse ouvre-t-elle l'espace parent ? (espaces autour permis)
static func accepts(number: int, answer: String) -> bool:
	return answer.strip_edges() == str(number)
