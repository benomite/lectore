class_name TypewriterLogic
extends RefCounted
## Logique pure du gabarit `typewriter` (docs/02) : le mot tapé contre le mot dicté, les indices,
## et le clavier (quelle touche le stick montre). Aucun nœud ici : tout se teste sans scène.

const LETTERS: PackedStringArray = [
	"a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m",
	"n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z",
]
## Le deuxième clavier, derrière le bouton des accents (et le trait d'union, l'apostrophe).
const ACCENTS: PackedStringArray = [
	"é", "è", "ê", "ë", "à", "â", "î", "ï", "ô", "ù", "û", "ü", "ç", "œ", "-", "'",
]
## En dessous de cette poussée du stick (0 à 1), aucune lettre n'est montrée.
const DEADZONE: float = 0.5
const HINT_FIRST_LETTER: String = "first_letter"
const HINT_MORE_LETTERS: String = "more_letters"


## Le mot tapé est-il le mot dicté ? Les accents comptent (c'est de l'orthographe) ;
## la casse et les espaces autour non.
static func matches(typed: String, expected: String) -> bool:
	return _clean(typed) == _clean(expected)


## Combien de lettres du début sont justes.
static func common_prefix(typed: String, expected: String) -> int:
	var a: String = _clean(typed)
	var b: String = _clean(expected)
	var n: int = 0
	while n < a.length() and n < b.length() and a[n] == b[n]:
		n += 1
	return n


## Le papier : les lettres tapées, puis un blanc par lettre qui reste (« c h _ _ _ _ »).
static func slots_text(typed: String, expected: String) -> String:
	var parts := PackedStringArray()
	var length: int = _clean(expected).length()
	for i: int in maxi(length, typed.length()):
		parts.append(typed[i] if i < typed.length() else "_")
	return " ".join(parts)


## L'indice : les `revealed` premières lettres du mot, le reste en blancs (« c _ _ _ _ _ _ »).
static func hint_pattern(expected: String, revealed: int) -> String:
	var word: String = _clean(expected)
	var parts := PackedStringArray()
	for i: int in word.length():
		parts.append(word[i] if i < revealed else "_")
	return " ".join(parts)


## Combien de lettres l'indice dévoile après `attempt` essais ratés : la première lettre d'abord,
## ensuite les lettres justes de l'enfant plus la suivante. Jamais le mot entier (il reste à écrire).
static func revealed_for(typed: String, expected: String, attempt: int) -> int:
	var word_length: int = _clean(expected).length()
	var wanted: int = 1 if attempt <= 1 else maxi(2, common_prefix(typed, expected) + 1)
	return clampi(wanted, 1, maxi(1, word_length - 1))


## Le nom de l'aide donnée (pour `help_used`).
static func hint_name(attempt: int) -> String:
	return HINT_FIRST_LETTER if attempt <= 1 else HINT_MORE_LETTERS


## Le sens que le stick pousse (`x` vers la droite, `y` vers le bas) : l'axe le plus poussé, un cran
## de -1 ou 1 ; (0, 0) sans poussée.
static func direction_of(stick: Vector2) -> Vector2i:
	if stick.length() < DEADZONE:
		return Vector2i.ZERO
	if absf(stick.x) >= absf(stick.y):
		return Vector2i(int(signf(stick.x)), 0)
	return Vector2i(0, int(signf(stick.y)))


## Un cran de plus (+1) ou de moins (-1) sur le clavier, en bouclant.
static func step(index: int, delta: int, count: int) -> int:
	if count <= 0:
		return 0
	return posmod(index + delta, count)


## La touche où l'on arrive en poussant dans le sens `direction` depuis `index`, sur un clavier de
## `count` touches rangées par lignes de `columns`. De côté on passe à la touche voisine ; en haut
## ou en bas, à la même colonne, et le bord reboucle sur la colonne du bord opposé.
static func move(index: int, direction: Vector2i, count: int, columns: int) -> int:
	if direction.x != 0:
		return step(index, direction.x, count)
	if direction.y == 0 or count <= 0:
		return index
	var target: int = index + direction.y * columns
	if target >= 0 and target < count:
		return target
	var column: int = index % columns
	if direction.y > 0:
		return column
	var bottom: int = floori(float(count - 1) / columns) * columns + column
	return bottom if bottom < count else bottom - columns


static func _clean(text: String) -> String:
	return text.strip_edges().to_lower()
