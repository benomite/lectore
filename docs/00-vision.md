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

Mise à jour le 2026-12-27, décision du chef : **avancer au plus vite vers une première vraie semaine d'apprentissage**, jouée par l'enfant, sur la conjugaison des verbes **être et avoir**. Le village en 3D est assez beau pour jouer ; la priorité passe du monde au contenu d'apprentissage.

### Prochains jalons

1. **Semaine « être et avoir »** : la règle « être et avoir au présent » est au catalogue, jouée par plusieurs exercices différents dans les tournées (la phrase vivante, la devinette peinte, le mot envolé), avec sa voix ; le parent la choisit dans la conversation de la semaine ; trois tournées dans la semaine se jouent sans se répéter.
2. **Première semaine jouée par l'enfant** : un build installé, une liste de 10 mots et la règle saisies par le parent, trois tournées jouées ; ses retours font la suite.

### Hors périmètre

À décider avec le chef ; rien n'est écarté pour l'instant.
