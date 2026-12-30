# ADR 0002 : Rendu aquarelle

- Statut : **proposée** (spike P0-03). Passe à *acceptée* quand le chef a comparé la scène aux ancres DA et mesuré les 60 i/s sur son Mac (voir « À valider »).

## Contexte

Direction artistique : carnet aquarelle ([03](../03-direction-artistique.md)). Contrainte absolue : les mots restent nets, l'enfant apprend à les lire (invariant n°3). Il faut donc un rendu peint pour le monde et **aucun** effet sur le texte.

## Décision

Méthode retenue, en trois couches :

1. **Monde 3D dans un `SubViewport`**, affiché par un `SubViewportContainer`. Géométrie simple (boîtes, prismes, plan), éclairage stylisé : un soleil chaud venant de la gauche, **ambiance bleu-violet** (`ambient_light_color`) qui teinte les ombres, tonemap linéaire, fond couleur papier.
2. **Textures peintes** (images générées, sans lettre) : le sol est un plan texturé ; les façades sont des quads portant l'aquarelle, dont le fond papier est détaché par `shaders/painted_cutout.gdshader` (alpha par distance à la couleur papier), posés devant une boîte de volume qui porte les ombres.
3. **Post-traitement par un shader `canvas_item` posé sur le `SubViewportContainer`** (`shaders/watercolor_post.gdshader`) : bavures (distorsion par bruit), bords foncés irréguliers (Sobel sur la luminance), quantification douce, lavis vers le papier, grain papier multiplicatif. Tout est procédural : aucun asset de plus.
4. *(Pour les textes du village, remplacé par l'[ADR 0004](0004-mots-poses-dans-le-decor.md).)* **Tous les textes hors du pipeline** : `WordLabel` (étiquette de papier `#FFFBF0`, texte `#241C17`, coins arrondis, ombre douce) dans un `CanvasLayer` au-dessus du conteneur. Un `WorldText` (Node3D) ne dessine rien lui-même : il **projette** sa position 3D à l'écran (`Camera3D.unproject_position`) et déplace un `WordLabel` dans la couche UI. Ni `Label3D`, ni shader, ni grain sur le texte.

   Couches du post-traitement (une seule passe, #171) et leurs uniforms :

   | Couche | Effet | Uniforms |
   |---|---|---|
   | Bavure de forme | distorsion basse fréquence | `bleed_px`, `bleed_scale` |
   | Bords humides | près d'un bord, la couleur coule vers la moyenne de ses voisins (réutilise les 8 lectures du Sobel) | `wet_bleed` |
   | Bords / pigment aux bords | Sobel irrégulier ; le pigment s'y concentre (plus foncé, sépia) | `edge_strength`, `edge_width_px`, `edge_color`, `pool_edge` |
   | Flaques dans les aplats | le pigment s'assombrit en taches là où l'image est plate | `pool_flat`, `pool_scale` |
   | Quantification + palette | paliers doux, puis attraction vers ocre / sauge / terracotta / bleu doux (le papier est épargné) | `quantize_levels`, `quantize_mix`, `palette_ochre`, `palette_sage`, `palette_terracotta`, `palette_blue`, `palette_mix` |
   | Lavis | le papier transparaît | `wash`, `paper_color` |
   | Grain du papier | bruit fin + fibres, plus marqué dans le pigment (granulation) | `grain_strength`, `grain_scale`, `grain_pigment` |

   Coût : une passe, 9 lectures de texture (inchangé), 5 fbm de 3 octaves (15 vnoise, contre 16 avant) + 3 vnoise et 4 distances de palette : du même ordre que l'ancienne version. Non mesuré sur Mac (pas d'affichage côté cook) : voir « À valider ».

Fichiers : `scenes/world/watercolor_test.tscn` (scène du spike), `scenes/world/watercolor_world.tscn` (le monde), `scenes/ui/word_label.tscn`, `scenes/ui/world_text.tscn`, `shaders/`.

## Pourquoi pas autre chose

| Piste | Pourquoi pas |
|---|---|
| `CompositorEffect` | Plus puissant (profondeur, normales) mais code GLSL compute, plus lourd à maintenir ; inutile tant qu'un post-traitement couleur suffit. À reprendre si le spike montre qu'il faut des bords tirés de la profondeur. |
| Shader plein écran sur un quad dans la scène 3D / `hint_screen_texture` | Le texte rendu après dans le même viewport serait filtré, ou l'ordre de rendu devient fragile. Le `SubViewport` sépare physiquement le monde du texte. |
| `Label3D` / texte 3D | Passe par le pipeline 3D : filtré, flouté en perspective. Interdit pour tout texte à lire. |
| Tout peindre en 2D | Perd la 3D et les zones de caméra prévues. |

## Garde-fou

`tests/unit/test_watercolor_text.gd` : les `WordLabel` de l'écran n'ont, eux et leurs ancêtres, aucun matériau ni `use_parent_material`, et sont dans un `CanvasLayer` au-dessus du conteneur aquarelle ; le filtre connaît la place de chaque feuille du village et les couleurs du papier et de l'encre.

## Limites connues

- Le `SubViewport` est à la résolution du canvas (1920×1080) puis étiré : le monde est donc légèrement adouci sur un écran plus grand, ce qui sert le rendu peint ; le texte, lui, est rendu à la résolution native de la fenêtre.
- Le sol répète une seule texture (2×1,2) : des raccords peuvent se voir. En production, prévoir des textures de sol qui se raccordent ou des *decals*.
- Les frontières des quads de façade (bavures de l'image) sont détachées par seuil de distance au papier : un papier non uniforme peut laisser un liseré.
- Les paramètres du shader (`bleed_px`, `edge_strength`, `quantize_*`, `wash`, `grain_*`) sont des uniforms : on règle au pinceau sur la scène sans toucher au code.

## À valider (partie du chef, après livraison)

- Comparaison de la scène aux ancres DA (`assets/art/test/`, check-list de [03](../03-direction-artistique.md)).
- 60 i/s sur le Mac cible : `godot --path . scenes/world/watercolor_test.tscn`, compteur en haut à gauche (F3 le masque). Le cook n'a pas pu mesurer : pas d'affichage dans son environnement.
- Si les 60 i/s ne tiennent pas : réduire d'abord les itérations `fbm` et les 8 lectures Sobel du shader (le coût est proportionnel au nombre de pixels), puis baisser la taille du `SubViewport`.

## Conséquences

- Tout texte lisible en jeu passe par `WordLabel` / `WorldText` (P1-03).
- Les scènes de décor (P1-04) se composent dans `watercolor_world.tscn`-like, jamais avec du texte dans le monde 3D.
