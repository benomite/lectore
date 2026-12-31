# ADR 0007 : Le moulin, un jeu d'exploration qui se lit

- Statut : **acceptée** (demandes de Benoît, 2026-12-30).

## Contexte

Benoît veut « un tout petit morceau qu'on bosse à fond », un jeu calme et poétique dont l'histoire se découvre en lisant, comme dans Outer Wilds, sans jamais de scène coupée. « Ce qui est à entendre, c'est entendu, ce qui est à lire, c'est à lire. » Le jeu est pour lui, tout public, et ne sert plus d'exercice d'orthophonie. La caméra est libre.

## Décision

1. Le moulin et sa rive sont un lieu à part (`scenes/mill/`), dense et petit. Le village et ses tournées restent à côté, inchangés.
2. **Un écrit du monde ne se fait pas lire par une voix.** L'invariant n°2 (audio partout) ne vaut plus que pour le village et l'espace parent. Une parole, elle, sort toujours d'un corps et n'est pas écrite à l'écran.
3. Le lieu est un système : l'eau a un niveau, elle va où les vannes la laissent passer, la roue tourne si l'eau l'atteint et si le frein est lâché (`MillWorks`). Aucun verrou ne dépend de ce qu'on a lu : ce qui manque au joueur est un savoir.
4. **On répare, on ne fabrique pas** : le plan se lit dans le lieu, on manipule de vrais objets, sans menu ni recette, et ce qu'on remet en marche continue de tourner.
5. Ce qu'on a lu se retrouve dans un carnet, dans l'ordre où on l'a lu, sans conseil ni objectif. Le carnet est dans la besace du facteur, avec les objets trouvés : on l'ouvre, on voit ce qu'elle contient, et on en sort soi-même ce qu'on veut poser.
6. Le joueur tourne la caméra (souris ou stick droit). Dans le village, elle reste guidée.
7. **Le moulin est le premier chapitre** (« ok donc le moulin c'est le tuto ») : il apprend la règle du jeu sans la dire (lire, comprendre, réparer, voir le lieu revivre), sa petite histoire est complète, et il laisse une question ouverte vers la zone suivante.
8. Le jour avance avec l'histoire (`MillDaylight`), jamais avec une horloge : personne n'est pressé.
9. **On guide sans sortir du monde** (essai des enfants, 2026-12-31 : « ils ont pas trop compris où ils devaient aller ») : chaque mot nomme clairement le lieu du suivant, des poteaux fléchés le montrent, un ruban rouge marque chaque cachette, et l'habitante, quand on lui parle, dit le prochain pas (`MillStory.the_way_on`). Ni flèche à l'écran, ni liste d'objectifs.
10. L'arrivée se joue sans rien savoir : le moulin sort du papier, la caméra se rapproche, le facteur tient la lettre à la main, et l'habitante la prend toute seule si on reste près d'elle sans appuyer.
11. Ce qui se voit plein est plein : tout gros volume est sur la couche `WALLS`, qui arrête le facteur et la caméra. Un pas ne franchit jamais plus de 60 cm de dénivelé (`Postman.HIGHEST_STEP`).
12. **Rien ne coupe la présence** (essai de Benoît, 2026-12-31) : on pousse la porte et on entre, on monte l'escalier marche par marche, sans fondu. Aucun objet ne porte son nom écrit : ce qui se touche se devine.
13. L'habitante a une voix enregistrée à l'avance, une émotion par réplique (`tools/voices/record_louise.py`), et ces clips sont dans le jeu : jamais de voix de synthèse au moulin.
14. **Jouer avec le lieu donne de vrais résultats** (question de Benoît, 2026-12-31 : « est-ce qu'on est vraiment libres ? ») : cailloux, pommes, bâtons et fleurs se ramassent, se portent, se lancent là où regarde la caméra, ou se posent quand on regarde ses pieds, avec le même bouton d'action. Un caillou coule ou ricoche ; le reste flotte et suit l'eau du moment (`MillCurrents`) : par la petite vanne et le pré, ou par-dessus la roue si elle tourne, puis la rivière. Les habitants du lieu y répondent. Rien à gagner, rien d'expliqué. Une lettre ou une vanne à portée passe toujours avant le jeu.
15. L'histoire complète est dans un document à part, marqué « ne pas lire ».

## Conséquences

- Les textes sont dans `data/mill/texts.json`, le plan dans `data/mill/map.json`.
- La construction libre n'entre pas au moulin ; elle pourra venir dans une zone suivante.
- L'écran titre propose deux lieux, chacun avec sa promesse : « Le moulin » (une histoire à découvrir), puis « Le village » (la tournée et les mots de la semaine).
- Un test joue l'histoire du début à la fin.
