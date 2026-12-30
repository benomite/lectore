# ADR 0007 : Le moulin, un jeu d'exploration qui se lit

- Statut : **acceptée** (demandes de Benoît, 2026-12-30).

## Contexte

Benoît veut « un tout petit morceau qu'on bosse à fond », un jeu calme et poétique dont l'histoire se découvre en lisant, comme dans Outer Wilds, sans jamais de scène coupée. « Ce qui est à entendre, c'est entendu, ce qui est à lire, c'est à lire. » Le jeu est pour lui, tout public, et ne sert plus d'exercice d'orthophonie. La caméra est libre.

## Décision

1. Le moulin et sa rive sont un lieu à part (`scenes/mill/`), dense et petit. Le village et ses tournées restent à côté, inchangés.
2. **Un écrit du monde ne se fait pas lire par une voix.** L'invariant n°2 (audio partout) ne vaut plus que pour le village et l'espace parent. Une parole, elle, sort toujours d'un corps et n'est pas écrite à l'écran.
3. Le lieu est un système : l'eau a un niveau, elle va où les vannes la laissent passer, la roue tourne si l'eau l'atteint et si le frein est lâché (`MillWorks`). Aucun verrou ne dépend de ce qu'on a lu : ce qui manque au joueur est un savoir.
4. Ce qu'on a lu se retrouve dans un carnet, dans l'ordre où on l'a lu, sans conseil ni objectif.
5. Le joueur tourne la caméra (souris ou stick droit). Dans le village, elle reste guidée.
6. L'histoire complète est dans un document à part, marqué « ne pas lire ».

## Conséquences

- Les textes sont dans `data/mill/texts.json`, le plan dans `data/mill/map.json`.
- Un test joue l'histoire du début à la fin.
