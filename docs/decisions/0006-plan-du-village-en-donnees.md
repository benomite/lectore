# ADR 0006 : Le village se dessine en 2D avant de se bâtir en 3D

- Statut : **acceptée** (demande de Benoît, 2026-12-30).

## Contexte

« De manière générale la map manque de cohérence, je pense qu'il faudrait commencer par la tracer en 2D pour la rendre plausible et intéressante en termes de gaming et ensuite la travailler en 3D. » Les lieux étaient écrits à la main dans une dizaine de scripts et de scènes : personne ne voyait le village d'un coup d'œil, et la rivière ne pouvait qu'aller tout droit.

## Décision

1. `data/village_map.json` est le seul plan du village : contour, place, rivière, ponts et gué, lieux, maisons, rues, panneaux, collines, champs, bois, arbres, fleurs, bancs, lampadaires, bêtes et cachettes.
2. `tools/village/draw_map.py` le peint vu du dessus, avec les temps de marche depuis la Poste (`docs/plans/village.png`). La même peinture, sans un mot, est la carte du jeu.
3. Le village 3D se bâtit en lisant ce fichier (`VillagePlan`). Déplacer un lieu se fait dans le plan, jamais dans un script.

## Conséquences

- Des tests gardent ce qui rend le plan plausible et amusant : aucune rue en impasse, aucune maison dans l'eau, une rue ne passe la rivière que par un pont ou un gué, chaque porte est à moins de 20 secondes de la Poste.
- La rivière suit une ligne libre (`RiverCourse`). Le relief est sculpté sur plusieurs processeurs pour ne pas allonger le démarrage.
- Après un changement du plan, il faut repeindre la carte : un test compare la peinture à la rivière et aux rues.
