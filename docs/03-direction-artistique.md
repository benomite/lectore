# Direction artistique

Décisions au 15/12/2026. Moodboard et charte : https://claude.ai/artifact/RfGVXswHDcJ8CosSSSE51W

## Choix

- **Carnet aquarelle** (piste C). Référence n°1 : *Dordogne*. Aussi : *Season: A Letter to the Future*, *Child of Light*.
- Monde peint à l'aquarelle (papier visible, bords mouillés, pinceau visible).
- **Les mots restent nets**, sur étiquettes de papier peint à l'écran (`#FFFBF0`) et sur les planches du village peintes à la chaux (`#F5E8CC`), à l'encre `#241C17`, jamais affectés par le filtre peinture.
- Caméra plutôt guidée (plans cadrés), adaptée au rendu peint et à un enfant qui découvre la manette.

## Palette

### Peintures (le monde)

| Nom | Hex |
|---|---|
| Papier | `#F7F0E1` |
| Ocre soleil | `#E9B96E` |
| Vert tilleul | `#A7C47A` |
| Bleu rivière | `#7FA7C9` |
| Terracotta | `#D9826B` |
| Sépia | `#4A3B32` |

### Réservé au jeu (jamais dans les peintures)

| Usage | Hex |
|---|---|
| Étiquettes (papier des mots) | `#FFFBF0` |
| Planches du village (peinture à la chaux) | `#F5E8CC` |
| Texte | `#241C17` |
| Syllabe A (alternance) | `#2E6B3A` (vert) |
| Syllabe B (alternance) | `#A4492F` (rouille) |

Ces couleurs sont réservées pour que les mots ressortent toujours du décor. Elles sont définies une seule fois dans le thème Godot (`ui/theme/lectore_theme.tres`) et dans `scripts/core/palette.gd`.

## Les 5 piliers

1. Le papier se voit (grain + blancs réservés).
2. Bords mouillés, aucun dégradé lisse.
3. Pinceau visible, détail seulement au point d'intérêt.
4. Ombres bleu-violet, soleil chaud de fin d'après-midi venant de la gauche.
5. Encre sépia légère, jamais de contour épais.

## Les mots

- Police : **Andika** (SIL, licence OFL, conçue pour l'apprentissage de la lecture ; lettres bien distinctes b/d/p/q, I/l). Fichiers et licence dans `assets/fonts/`, police par défaut du thème du projet (`assets/theme/lectore_theme.tres`) : toutes les étiquettes l'utilisent, avec les mêmes tailles qu'avant. La question de la cursive reste dans [09](09-questions-ouvertes.md).
- Taille minimale à l'écran : équivalent 32 px en 1080p pour un mot à lire, 28 px pour une phrase.
- **Étiquettes clouées sur du bois** : à l'écran, un mot à lire ou à choisir est écrit sur un papier chaud `#FFFBF0` toujours opaque, posé sur une planche du même bois que les panneaux des rues (`PaintedPlank`, bois peint par `tools/ui/paint_plank.py`). La planche visée s'épaissit et rougit, sans pousser ses voisines. Les consignes, les indices et ce que disent les habitants gardent le papier déchiré au bord lavé (`DeckledPaper`).
- **L'écran-titre est une feuille de papier** : les mots sont écrits à l'encre directement sur le papier nu `#FFFBF0`, sans cadre, et un trait de pinceau souligne le choix visé. À côté, une aquarelle vivante se peint lentement : le vrai moulin, tel que l'enfant l'a laissé, ou le vrai village. Viser un autre choix lave le tableau et peint l'autre lieu. Partir, c'est entrer dans le tableau : il gagne toute la feuille. Les mots ne touchent jamais la peinture, et aucune voix ne parle sans qu'on la demande.
- **Étiquettes de papier peint** : papier chaud `#FFFBF0`, toujours opaque, bord lavé semi-transparent (lavis sépia de 3 px), petite ombre portée douce. Une forme par usage : étiquette de colis (côté gauche très arrondi), lettre (coins presque droits), enseigne, bulle et note de tournée (feuille au bord déchiré et halo de lavis, `DeckledPaper` ; le lavis de la bulle prend la couleur de l'habitant qui parle). Ce qu'on dit s'écrit en bas de l'écran, la consigne en haut à gauche : jamais devant le facteur. Dans le village, toutes les planches ont le même bois taillé à la main, en pointe du côté où elles mènent (`SignPlank`), la même peinture à la chaux aux coups de brosse visibles et la même écriture (`VillageSigns.written_board`) : la peinture est posée dans la scène, en perspective, et ce qui passe devant la cache. Le papier appartient au monde ; les lettres restent nettes : encre `#241C17`, contraste au moins égal à l'ancien noir sur blanc, jamais de shader, de filtre ni de grain sur le texte.
- **Syllabes colorées** (aide activable par mot) : alternance vert `#2E6B3A` / rouille `#A4492F`, lettres muettes éventuellement grisées (à tester).
- Un mot visé par `read_aloud` est mis en évidence (soulignement ou léger agrandissement) pendant la lecture, syllabe par syllabe si l'audio le permet.

## Rendu dans Godot (principe)

Le rendu technique est détaillé dans [04](04-architecture-godot.md#rendu-aquarelle). En résumé :

- Village en 3D : bâtiments, pont et fontaine modelés et peints (Meshy), arbres bâtis feuille à feuille (`LeafyTree`), plantes, mobilier, habitants et animaux en volume, habillés de leur aquarelle d'origine (`tools/models/`), collines et ciel peints au loin ; éclairage stylisé (pas de PBR réaliste).
- Rien ne disparaît pour montrer le facteur : c'est la caméra qui change de place (`GuidedCamera.STANCES`).
- Un sol en relief (`VillageRelief`) : collines, vallon de l'étang, berges et lit de rivière. L'eau (`VillageWater`) est une surface peinte au-dessus du lit, avec des ronds autour de ce qui y bouge.
- **Rien ne flotte** : sous chaque bâtiment et chaque muret, le sol est aplani à la forme exacte de son pied (`BuildingPlot`), au niveau de sa porte. Une maison nouvelle donne son emprise (`footprint`) dans `data/village_map.json`.
- **Un corps ne s'étire jamais** : ni pour respirer, ni pour parler, ni pour voler. Un habitant sans squelette tourne et hoche la tête, passe d'un pied sur l'autre et respire par la poitrine (`StandingBody`). Un oiseau ouvre de vraies ailes de plumes, les bat, plane, puis les replie en se posant (`BirdWings`). Un tableau d'exercice se peint de bas en haut, il ne s'écrase pas pour changer.
- Un plan sans angle droit (`data/village_map.json`, lu par `VillagePlan`) : place aux bords arrondis, rues courbes, rivière qui serpente, maisons tournées chacune à sa façon.
- Jamais d'image plate debout dans le village. Deux exceptions qui sont plates dans la vraie vie : les fanions de la fête et la peinture posée sur le chevalet des énigmes (`MagicEasel`). Les fleurs des prés sont des touffes de trois plans croisés.
- Les exercices se jouent devant la vraie maison livrée (`Doorstep`), jamais dans un décor à part.
- Effet aquarelle en post-traitement **du seul monde 3D** (touches de pinceau, auréoles, bords séchés, granulation dans les creux du papier).
- Tous les textes sont dessinés **après** et **par-dessus** ce post-traitement.

## Génération des images

Pipeline complet (Gemini, style `@lectore`, prompt maître, post-traitement, validation) : [07](07-pipeline-assets-voix.md#images).

### Check-list de validation (un seul « non » = on refait)

- Grain papier visible ?
- ≤ 6 couleurs de la palette ?
- Lumière gauche, chaude, ombres bleu-violet ?
- Bords qui bavent ?
- Aucun texte ?
- Même artiste que les ancres ?
- Zone calme pour un mot (décors) ?

## Steam

Contenu généré par IA visible par le joueur → à déclarer (formulaire de divulgation IA de Steam). Le code écrit avec Claude n'est pas concerné.
