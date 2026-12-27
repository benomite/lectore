class_name WordKinship
extends RefCounted
## La parenté de deux mots : même nature (mot seul ou expression), puis même fin.
## Sert à choisir, parmi des mots, ceux de la famille d'un mot demandé.

const SAME_KIND: int = 100


## Les `count` mots de `pool` les plus proches de `target` ; à égalité, l'ordre de `pool` décide.
static func closest(target: Variant, pool: Array, count: int) -> Array:
	var ranked: Array = pool.duplicate()
	ranked.sort_custom(func(a: Variant, b: Variant) -> bool: return between(a, target) > between(b, target))
	return ranked.slice(0, count)


static func between(word: Variant, target: Variant) -> int:
	var text: String = _text_of(word)
	var target_text: String = _text_of(target)
	var score: int = _common_ending(text, target_text)
	if text.contains(" ") == target_text.contains(" "):
		score += SAME_KIND
	return score


static func _text_of(word: Variant) -> String:
	return str(word.get("text", "")) if word is Dictionary else str(word)


static func _common_ending(a: String, b: String) -> int:
	var length: int = 0
	while length < mini(a.length(), b.length()) and a[a.length() - 1 - length] == b[b.length() - 1 - length]:
		length += 1
	return length
