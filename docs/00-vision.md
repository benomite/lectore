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

Mise à jour le 2026-12-28, après le test du chef : le build « fini » ne tenait pas la promesse. L'enfant ne comprend pas quoi faire ni pourquoi, n'apprend pas la règle, les textes ne sont pas intégrés au style, et le village est une rue plate vue de côté. **On arrête d'empiler des fonctionnalités : on refonde, dans cet ordre.**

### Prochains jalons

1. **Comprendre et apprendre** :
   - un vrai début de partie (le facteur, sa mission, les contrôles) ;
   - une mini-leçon de la règle de la semaine, dite et montrée avant de jouer ;
   - les mots de la semaine présentés avec leur sens ;
   - des erreurs qui rappellent la règle ;
   - chaque exercice a une raison dans l'histoire ;
   - des contrôles évidents (on voit ce qu'on tient, rien ne bouge sous la main).
2. **Le style** :
   - les textes deviennent des étiquettes de papier peintes, intégrées à l'aquarelle, et restent parfaitement nettes ;
   - un filtre aquarelle plus léger ;
   - les couleurs des croquis validés.
3. **Le monde, vu de haut** (décision du chef, 2026-12-28) : un village-maquette en 3D vu d'un peu de haut, avec une place, des rues en profondeur et des coins à découvrir. La caméra suit le facteur de haut, toujours guidée. L'esprit est celui de *Dordogne*.
4. **Première semaine jouée par l'enfant** : un build installé, la liste et la règle saisies par le parent, trois tournées jouées. Ses retours font la suite.

### Comment on juge

Un ticket qui passe ses critères ne prouve pas que le jeu est bon. Avant chaque build donné au chef, le second joue le vrai jeu depuis l'écran titre avec une sauvegarde neuve, comme un enfant de 8 ans. Il répond par écrit à quatre questions :
- est-ce que je comprends quoi faire et pourquoi ?
- qu'ai-je appris sur la règle et les mots ?
- est-ce beau et fidèle aux croquis ?
- ai-je envie d'explorer ?

### Hors périmètre

À décider avec le chef ; rien n'est écarté pour l'instant.
