# Game design

## Univers

Un village d'été au bord d'une rivière, dans le style carnet aquarelle façon *Dordogne* ([DA](03-direction-artistique.md)). Lieux du départ : bureau de poste, boulangerie, moulin, ferme, bibliothèque, ponton de pêche. Le village s'agrandit au fil des mois : nouveaux quartiers, lieux qui s'ouvrent.

## Personnages

- **Le facteur** (l'avatar, que le parent nomme du prénom de l'enfant dans l'espace parent ; sans prénom, « le facteur », `{prenom}` dans les données) : un enfant du village, gai, enjoué et joueur, toujours positif, même quand il se trompe. À pied au début, puis à vélo, avec une sacoche qu'on personnalise.
- **Les habitants** : une douzaine de personnages récurrents, chacun avec un caractère et un lieu. Ils envoient et reçoivent le courrier, réagissent aux erreurs avec humour (« Mais je n'ai pas commandé trois chats ! ») et donnent des petites quêtes.
- **Le bureau de poste** : la base. On y trie le courrier en début de tournée, on y range timbres et cartes postales, on le décore avec ses récompenses.

## Les mots dans le monde

Étiquettes de colis, noms sur les boîtes aux lettres, panneaux de rue, enseignes, lettres et cartes postales. L'adresse de la prochaine livraison est sur le colis que le facteur porte : il n'y a pas de consigne écrite à l'écran pendant la marche. Tous sont nets, sur fond blanc, et se lisent à voix haute d'un bouton. Voir le rendu dans [la DA](03-direction-artistique.md#les-mots).

## Boucle de jeu : la tournée

Une session est une **tournée** : un tri, trois livraisons, un retour au bureau, puis du temps libre si on veut. 10 à 15 minutes.

| Étape | Durée | Contenu |
|---|---|---|
| 1. Le tri du matin | ~2 min | Au bureau de poste, ranger colis et lettres dans les bons casiers. Échauffement : on découvre ou revoit les mots du jour. |
| 2. La tournée | 3 livraisons × 2 à 4 min | Le facteur prend sa pile de colis devant la Poste et la porte dans ses bras. Pour chaque livraison : trouver la bonne maison en lisant les adresses, puis vivre une petite scène chez l'habitant, avec un exercice au cœur de la scène. Le colis passe des bras du facteur à ceux de l'habitant. |
| 3. Le retour | ~1 min | Tampon sur la carte de tournée, récompense (timbre, objet de déco, pièce pour le vélo), parfois une nouvelle lettre qui annonce la suite d'une histoire. |
| 4. Le temps libre | optionnel | Se balader, explorer, chercher des cartes postales cachées. Illimité pour l'instant, plafond réglable prévu plus tard. |

**Durée des trajets** (poste → porte, au pas normal du facteur, 3,5 m/s ; le test `tests/unit/world/test_village_paths.gd` mesure le temps de jeu écoulé, exige 0,9 × distance / vitesse ≤ durée ≤ 20 s, et affiche la durée mesurée dans le log) :

| Trajet | Distance | Durée minimale (distance / vitesse) |
|---|---|---|
| Poste → boulangerie (HouseA) | 9 m | 2,6 s |
| Poste → rive (HouseB, par le pont) | 17 m | 4,9 s |
| Poste → jardin (HouseC) | 26 m | 7,4 s |

Les trois allers et les retours à la poste (le détour du pont compris) tiennent en moins de 1,5 minute sur les 10 à 15 de la tournée.

### L'erreur

Une erreur ne fait jamais perdre. Séquence type :

1. L'habitant réagit (réplique drôle, animation).
2. Le mot visé est relu à voix haute.
3. Un indice est donné (syllabes colorées, moins d'intrus, première lettre…), selon le niveau d'aide du mot.
4. L'enfant réessaie. Au bout de N essais (réglable, 3 par défaut), la bonne réponse est montrée, lue, et l'enfant la valide lui-même : on termine toujours sur une réussite.

L'erreur est enregistrée dans la progression du mot ([02](02-moteur-exercices.md#progression-par-mot)).

## Jeu libre

Le jeu libre est ce qui donne envie de revenir : un beau village où l'on se repère et où l'on trouve des choses. Il fait lire sans en avoir l'air.

- **Se repérer** : une carte peinte du village (rivière, rues, maisons, sans noms), que l'enfant complète en livrant, des panneaux de rue à lire, des raccourcis à découvrir.
- **Des lieux qui ouvrent** : certains lieux sont fermés au départ (clôture, barrière, panneau « Fermé… pour l'instant ! ») et s'ouvrent au fil des tournées, comme l'étang du coin sud-ouest du village ; une fois ouvert, son nom se lit sur un panneau et il paraît sur la carte. Un lieu fermé n'est jamais sur un trajet de livraison.
- **Tout se touche** : ce que l'enfant voit répond au bouton d'action. Aucune aide de bouton à l'écran : le facteur tourne la tête vers ce qu'il peut toucher. On peut s'asseoir sur les bancs, frapper aux portes, secouer les arbres, sentir les fleurs, allumer les lampadaires, sonner la cloche, caresser Pompon, les poules, les canards, les escargots et les grenouilles, lire les panneaux, parler à chaque habitant.
- **Montrer plutôt que dire** : chaque chose répond par un geste et au plus un bruit, jamais par un commentaire. Pompon ronronne et fait le dos rond, un lampadaire s'allume en silence. La voix ne parle que pour l'histoire, les exercices, une personne à qui l'on parle ou un panneau que l'enfant demande à entendre.
- **Une voix a toujours un corps** : chaque habitant parle avec sa voix, depuis l'endroit où il se tient, et sa bulle est au-dessus de sa tête. Tout ce qu'un habitant ne dit pas (un mot, une consigne, une adresse) est lu par l'oiseau bleu, qui sait lire et se pose sur la casquette du facteur. Aucune phrase ne vient de nulle part ([ADR 0005](decisions/0005-voix-et-colis-dans-le-monde.md)).
- **Un village qui se tient** : le village est né dans une boucle de la rivière, et se dessine d'abord en 2D ([plan](plans/village.png), [ADR 0006](decisions/0006-plan-du-village-en-donnees.md)). Au milieu, la place, la Poste, le pain et les livres ; sur la colline, l'église, qu'on voit de partout. À l'est, le moulin au bord de l'eau et l'atelier de Zoé derrière le Vieux Pont. À l'ouest, la ferme entre les blés et le verger. Au sud, le jardin de Papi Gaston et l'étang derrière le Petit Pont. Aucune rue en impasse : trois boucles se croisent sur la place, et le gué est un raccourci. Des cachettes attendent hors des chemins : derrière l'église, sous le saule, au bout des blés. Les rues suivent le relief sans jamais pencher de côté.
- **Pompon a sa vie** : il flâne et dort près de la poste. Quand on le caresse, il ronronne, puis il accompagne le facteur un moment avant de retourner à ses affaires.
- **Un vrai lieu** : on se cogne aux objets, aux arbres et aux gens au lieu de les traverser ; dans la rivière et dans l'étang, le facteur patauge puis nage, le corps dans l'eau. Le village monte et descend : les collines entourent le bourg, l'étang est au creux d'un vallon.
- **Un guide discret** : pendant une livraison, un oiseau bleu vole devant le facteur par le bon chemin, puis se pose sur l'enseigne de la bonne maison. Le nom de la maison reste écrit, sur le colis et sur l'enseigne : c'est lui que l'enfant doit lire. En temps libre, l'oiseau raconte sa devinette sur le tableau des cartes à qui s'approche.
- **Collectionner** : timbres, cartes postales cachées dans le décor (chacune avec une phrase courte à lire), pièces pour le vélo et la sacoche.
- **Décorer** : le bureau de poste se remplit des récompenses gagnées.
- **Le vélo** : débloqué après quelques tournées. Le plaisir de manette : vitesse, sonnette, petits sauts sur les bosses.
- **Lire pour jouer, même en liberté** : panneaux en mots (pas de pictos), cartes postales trouvées grâce à une devinette écrite (« Je dors sous le vieux pont »), bulles courtes des habitants croisés avec de petites demandes, objets de la boutique de vélo étiquetés.

## Contrôles

Manette d'abord (profil Xbox / Switch Pro / DualSense via le mapping Godot). Clavier + souris en secours.

| Action (InputMap) | Manette | Clavier | Disponible |
|---|---|---|---|
| `move` | Stick gauche | ZQSD / flèches | Dès le début |
| `interact` | A / Croix (bas) | Espace / Entrée | Dès le début |
| `read_aloud` | Y / Triangle (haut) | R | Dès le début, partout, tout le temps |
| `cancel` | B / Rond (droite) | Échap | Introduit au besoin |
| `bell` | X / Carré | B | Avec le vélo |
| `map` | Select / − | Tab | Avec la carte |
| `pause` | Start / + | Échap (long) | Toujours |

Règles :

- `read_aloud` lit le mot ou la phrase **visé** (sous le curseur, ou l'élément textuel le plus proche de la direction du regard). Sans cible, il relit la dernière consigne.
- Chaque nouveau bouton est introduit en jeu par un habitant, une seule fois, avec le libellé du bouton lu à voix haute.
- Au moulin, le joueur tourne aussi la caméra (souris ou stick droit), le clic vaut `interact`, `map` ouvre le carnet et `cancel` la carte de pause ([ADR 0007](decisions/0007-moulin-jeu-d-exploration.md)).
- Glyphes de boutons adaptés à la manette détectée.

## Caméra

Au moulin, elle est libre. Dans le village, guidée, avec des plans cadrés, cohérente avec le rendu aquarelle : l'enfant ne gère que son personnage. Pas de stick droit pour la caméra au départ. Caméra par zones (rails / points de vue fixes avec interpolation) plutôt qu'orbitale libre.

## Récompenses et progression méta

- Par tournée : un tampon sur la carte de tournée + une récompense.
- Par semaine : la « grande livraison » réussie débloque un objet notable.
- Par mois : un chapitre (histoire de fond, nouveau quartier), voir [02](02-moteur-exercices.md#rythme-du-mois).
- Les récompenses ne dépendent jamais du nombre d'erreurs : on récompense le fait de finir la tournée.
