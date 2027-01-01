# Vision

## Pitch

Tu es le facteur d'un petit village peint à l'aquarelle : pour livrer le courrier, il faut lire. Chaque tournée de 10 à 15 minutes enchaîne quelques livraisons, et chaque livraison est une petite aventure dans une maison, une boutique ou au bord de la rivière.

## Intention

Double :

1. **Faire progresser l'enfant** en lecture (déchiffrage), en orthographe (les mots de la semaine) et en grammaire (la règle de la semaine).
2. **Lui faire aimer les beaux jeux vidéo**, ceux qu'on explore et qu'on regarde (références : *Dordogne*, *Season*, *Child of Light*).

La lecture est la mécanique principale du jeu : **on ne lit pas pour ouvrir une porte vers le jeu, on lit pour jouer.**

## Public

- **Premier joueur** : un enfant de 8 ans, en CE2, avec des difficultés de déchiffrage **et** d'orthographe. Joue régulièrement à la Switch (surtout FIFA) : la manette n'est pas un obstacle. Écrire au clavier est une corvée.
- **Le parent** : saisit la liste de la semaine en moins de 2 minutes, sans toucher au code, et consulte un suivi simple.
- **À terme** : d'autres familles via Steam, avec des listes de mots fournies par niveau scolaire.

## Contraintes

| Sujet | Contrainte |
|---|---|
| Rythme | ~3 sessions par semaine, 10 à 15 min chacune |
| Contenu | 10 mots isolés par semaine + règles de conjugaison et grammaire en cours + lecture générale |
| Variété | Les exercices changent d'une session, d'une semaine et d'un mois à l'autre, sans que le parent les écrive |
| Plateformes | PC (Windows) et Mac, manette d'abord, Steam |
| Moteur | Godot 4 (voir [ADR 0001](decisions/0001-moteur-godot.md)) |
| Équipe | Benoît : producteur / directeur technique. Le code est écrit par des agents IA (Claude). |

## Le moulin, premier chapitre

Depuis le 2026-12-30, Lectore contient aussi un jeu d'exploration calme et tout public, qui commence au **moulin** : un seul lieu, très travaillé, dont l'histoire ne se découvre qu'en lisant. On lit, on comprend, on répare, et le lieu revit. Il ne porte aucun exercice. Ses règles sont dans l'[ADR 0007](decisions/0007-moulin-jeu-d-exploration.md) ; les principes 1 et 2 ci-dessous ne valent que pour le village et ses tournées.

## Principes non négociables

1. **L'audio est disponible partout** : tout mot, toute phrase se lit à voix haute d'un bouton.
2. **La syllabe est l'unité de base** de l'affichage et des exercices.
3. **Une erreur n'est jamais punie** : l'habitant réagit avec humour, l'enfant réentend, reçoit un indice et réessaie.
4. **Les mots restent nets** : le monde est aquarelle, les mots jamais.
5. **Sessions courtes** et **contrôles minimalistes** au début.
6. **La lecture est la mécanique**, y compris dans le jeu libre : rien d'important ne passe uniquement par une icône.
7. **Écrire sans corvée d'écriture** : on se rappelle l'orthographe en choisissant des morceaux et en tamponnant des lettres, le clavier n'arrive qu'à la fin de la semaine.
8. **Liste hebdo en moins de 2 minutes**, sans toucher au code.

## Ce que Lectore n'est pas

- Un logiciel d'exercices habillé en jeu (« fais 10 exercices, gagne 2 minutes de jeu »).
- Un jeu compétitif : pas de score, pas de chrono, pas de classement.
- Un jeu qui demande de taper beaucoup.

## Direction

Mise à jour le 2027-01-01, décision de Benoît : **Lectore ne sert plus à travailler des exercices précis, c'est un jeu où la lecture a une place importante.** La semaine « être et avoir » n'est plus un objectif. Un écrit du jeu ne se fait pas lire à voix haute : s'il est trop difficile, on l'écrit mieux.

Le moulin porte cette direction. Ce que deviennent le village, ses tournées et leurs exercices reste à décider ; les sections ci-dessus qui en parlent décrivent ce qui existe.
