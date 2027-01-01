# ADR 0002 : Rendu aquarelle

- Statut : **proposée** (spike P0-03). Passe à *acceptée* quand le chef a comparé la scène aux ancres DA et mesuré les 60 i/s sur son Mac (voir « À valider »).

## Contexte

Direction artistique : carnet aquarelle ([03](../03-direction-artistique.md)). Contrainte absolue : les mots restent nets, l'enfant apprend à les lire (invariant n°3). Il faut donc un rendu peint pour le monde et **aucun** effet sur le texte.

## Décision

Méthode retenue, en trois couches :

1. **Monde 3D dans un `SubViewport`**, affiché par un `SubViewportContainer`. Géométrie simple (boîtes, prismes, plan), éclairage stylisé : un soleil chaud venant de la gauche, **ambiance bleu-violet** (`ambient_light_color`) qui teinte les ombres, tonemap linéaire, fond couleur papier.
2. **Textures peintes** (images générées, sans lettre) : le sol est un plan texturé ; les façades sont des quads portant l'aquarelle, dont le fond papier est détaché par `shaders/painted_cutout.gdshader` (alpha par distance à la couleur papier), posés devant une boîte de volume qui porte les ombres.
3. **Une couche de pigment posée sur le monde** (`shaders/pigment_layer.gdshader`, un quad devant la caméra, comme les traits d'encre) : de larges auréoles d'eau, avec leur bord séché. Elles sont accrochées à la matière (position dans le monde retrouvée par la profondeur) : elles ne glissent pas quand la caméra bouge, et leur taille suit la distance. Dans un même lavis, les pigments se séparent par endroits vers le chaud ou vers le froid (`warm_pigment`, `cool_pigment`, `pigments_part`). L'ombre portée est une couleur, choisie par matière (`shadow_color`) : bleu-vert sur l'herbe et les feuilles, violette sur la pierre et le bois. Les veines d'une pièce de bois suivent sa longueur (`Joinery`, `painted_along_the_grain`) : peintes en travers, elles donnaient un bois tamponné à l'éponge.
4. **Post-traitement par un shader `canvas_item` posé sur le `SubViewportContainer`** (`shaders/watercolor_post.gdshader`) : le détail des textures devient des touches, le pigment s'accumule au bord des lavis et dans les creux du papier. Tout est procédural : aucun asset de plus.
5. *(Pour les textes du village, remplacé par l'[ADR 0004](0004-mots-poses-dans-le-decor.md).)* **Tous les textes hors du pipeline** : `WordLabel` (étiquette de papier `#FFFBF0`, texte `#241C17`, coins arrondis, ombre douce) dans un `CanvasLayer` au-dessus du conteneur. Un `WorldText` (Node3D) ne dessine rien lui-même : il **projette** sa position 3D à l'écran (`Camera3D.unproject_position`) et déplace un `WordLabel` dans la couche UI. Ni `Label3D`, ni shader, ni grain sur le texte.

   Couches du post-traitement, dans l'ordre, et leurs uniforms :

   | Couche | Effet | Uniforms |
   |---|---|---|
   | Main qui tremble | les contours ondulent un peu | `tremble_px`, `tremble_scale` |
   | Touche de pinceau | filtre de Kuwahara à huit secteurs : chaque pixel prend la couleur du voisinage le plus uni ; le détail fond en aplats, les contours restent francs | `brush_px`, `brush_firmness`, `fine_detail` |
   | Ombre en glacis | l'ombre est un lavis bleu transparent, pas un gris | `cool_shadow`, `shadow_glaze` |
   | Dilution | le blanc du papier passe à travers le lavis | `dilution`, `freshness`, `paper_color` |
   | Étendue des tons | les sombres descendent, les clairs redeviennent le blanc du papier : l'image ne reste pas dans les tons moyens | `depth_of_tone`, `paper_reserve` |
   | Bord séché | la couleur se densifie du côté sombre d'une frontière | `dried_edge`, `dried_edge_px` |
   | Granulation | le pigment se dépose dans les creux du papier | `granulation`, `paper_relief` |

   Le pinceau reste fin (`brush_px` sous 5) et le grain du papier plus petit qu'une touche : au-delà, les sombres se marbrent et les bords bavent.

   Le pigment ne s'ajoute pas comme du noir : `with_pigment` assombrit et sature la couleur ensemble, comme une seconde couche d'aquarelle.

   **Pinceau fin** : `CrispWords` dit au filtre où sont les planches écrites, les mots gravés du moulin (groupe `carved_words`) et les visages (`CrispFace`). Là, la main ne tremble pas et le détail reste ; l'encre et le papier d'une planche peinte ne sont pas touchés du tout.

   Coût mesuré sur le Mac M5 au moulin, en 1920×1080 : 2,5 ms pour le filtre, 12 ms pour l'image entière (60 i/s en laissent 16,7). La touche de pinceau lisse déjà les bords : l'anticrénelage est passé de 4× à 2×.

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
- Les paramètres du shader sont des uniforms : on règle au pinceau sur la scène sans toucher au code.

## À valider (partie du chef, après livraison)

- Comparaison de la scène aux ancres DA (`assets/art/test/`, check-list de [03](../03-direction-artistique.md)).
- 60 i/s sur le Mac cible : `godot --path . scenes/world/watercolor_test.tscn`, compteur en haut à gauche (F3 le masque). Le cook n'a pas pu mesurer : pas d'affichage dans son environnement.
- Si les 60 i/s ne tiennent pas : réduire d'abord `RINGS` et `SPOKES` dans la touche de pinceau (le coût est proportionnel au nombre de pixels), puis baisser la taille du `SubViewport`.

## Conséquences

- Tout texte lisible en jeu passe par `WordLabel` / `WorldText` (P1-03).
- Les scènes de décor (P1-04) se composent dans `watercolor_world.tscn`-like, jamais avec du texte dans le monde 3D.
