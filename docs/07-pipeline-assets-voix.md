# Pipeline assets et voix

## Images

Outil : **Gemini, version web** (pas d'API pour l'instant). La génération est donc manuelle (Benoît) ; tout ce qui suit la génération est scripté.

### Étapes

1. **Ancres** : générer avec le prompt maître, choisir 6 à 10 images ancres. Rangées dans `assets/art/_anchors/` (référence, pas utilisées en jeu).
2. **Style** : créer un style personnalisé **@lectore** dans Gemini à partir des ancres.
3. **Génération** : chaque image = `@lectore` + prompt maître (+ sujet + cadrage). Fond transparent pour objets / UI / personnages.
4. **Dépôt brut** : déposer les images dans `assets/_inbox/` (ignoré par Godot via un `.gdignore`).
5. **Post-traitement** : `python tools/art/postprocess.py assets/_inbox/<fichier> --type decor|objet|perso|ui` applique le grain papier commun et l'étalonnage palette, redimensionne, et range le résultat dans `assets/art/<type>/`.
6. **Validation** : check-list de la [DA](03-direction-artistique.md#génération-des-images), en comparant **aux ancres, jamais à la série précédente**.

### Prompt maître

```
Watercolor painting of [SUJET], [CADRAGE], children's storybook illustration, traditional wet-on-wet watercolor on cold-press paper, visible paper grain, soft bleeding edges, pigment blooms, loose visible brush strokes, unpainted white paper in the highlights, sparse fine sepia ink lines, warm late-afternoon summer light from the left, cool blue-violet shadows, limited palette of warm ochre, linden green, river blue, terracotta and sepia, calm gentle mood, no text
```

À éviter (à ajouter au prompt) :

```
photorealistic, 3D render, CGI, glossy, plastic, digital airbrush, vector art, flat colors, smooth gradients, neon, oversaturated, black shadows, thick outlines, text, letters, watermark, signature, frame, cluttered background
```

### Cadrages

| Type | Cadrage | Format |
|---|---|---|
| Décors | wide landscape view, horizon on lower third | 16:9, avec zone calme pour les mots |
| Objets / textures | front view, isolated on plain paper | carré, fond transparent |
| Personnages | character turnaround, front, side, back | fond transparent |
| UI | flat top view, isolated | fond transparent, **textes toujours ajoutés dans le moteur** |

### Conventions de fichiers

`assets/art/<type>/<lieu_ou_sujet>_<variante>_v<n>.png`, ex. `decors/boulangerie_facade_v2.png`. PNG 8 bits/canal. Import Godot : compression VRAM pour la 3D, sans perte pour l'UI.

### Usage en 3D

Les images servent de textures peintes sur une géométrie simple (façades, sols, éléments découpés en cartes) et de fonds peints pour les plans fixes. La méthode exacte (projection, cartes, matériaux) est fixée par le spike de rendu (P0-03).

### Faces peintes : textures à peindre avec Gemini pour la place (#170)

Le matériau `PaintedFace` (`shaders/painted_face.gdshader`, `scenes/world/painted_face.gd`) pose une peinture par sorte de face sur des volumes simples : projection triplanaire en espace monde, la peinture se répète tous les `tile_size` mètres, sans étirement. Aperçu : `scenes/world/painted_face_preview.tscn`. Le second les peint à la demande (Gemini est manuel). Chaque texture : carré, **sans lettres**, **sans papier détouré** (elle remplit tout le carré), **qui se raccorde sur ses quatre bords** (« seamless tileable »), lumière **neutre** (pas de soleil ni d'ombre peints : le moteur les met), PNG 8 bits, `assets/art/faces/<sorte>_<variante>_v<n>.png`.

| Sorte | Texture | Taille | Répétition (`tile_size`) |
|---|---|---|---|
| `wall` | Mur de maison : enduit chaud (ocre, rose pâle), un seul coup de pinceau large, quelques traces de pierre | 1024² | 3 m |
| `wall` | Mur de pierre / colombages (bureau de poste, boulangerie) | 1024² | 3 m |
| `wall` | Bois peint (volets, cabanon, tronc) | 1024² | 2 m |
| `roof` | Tuiles rondes terre cuite, rangées visibles | 1024² | 2,4 m |
| `roof` | Ardoise bleu-gris, rangées visibles | 1024² | 2,4 m |
| `roof` | Chaume ou bardeaux de bois (un toit par habitant différent) | 1024² | 2,4 m |
| `ground` | Pavés de la place, joints irréguliers | 2048² | 4 m |
| `ground` | Chemin de terre battue et herbe courte | 2048² | 4 m |
| `ground` | Herbe d'aquarelle (grandes masses vertes, deux verts) | 2048² | 4 m |
| `foliage` | Feuillage d'arbre : taches de vert superposées, du clair au sombre | 1024² | 2 m |
| `foliage` | Feuillage fleuri (rose ou jaune) pour les arbres de fête | 1024² | 2 m |

La place (#175) est habillée par `scenes/world/square_dressing.gd` : sol, murs, toits et arbres en `PaintedFace`, avec les textures de Gemini de `assets/art/faces/` (#197) : `KINDS` dans `painted_face.gd` donne la texture par défaut de chaque sorte ; les autres variantes (`wall_stone`, `wall_wood`, `roof_slate`, `roof_shingles`, `ground_path`, `ground_grass`, `foliage_blossom`) se passent en `painting` à `PaintedFace.material` ou par `Building.wall_painting` / `roof_painting`. Peintes en 1024², rendues raccordables sur leurs quatre bords (fondu avec leur copie décalée d'une demi-image).

Les illustrations découpées (personnages, objets, façades) gardent un fond papier repeint exactement de la couleur `paper_color` de `painted_cutout.gdshader` (`#F7F0E1`), pour que le shader le détache ; changer de peinture, c'est changer le fichier, pas le shader (`Building.wall_painting` / `roof_painting` pour un bâtiment).

### Modèles 3D : kit libre Kenney (#212)

Décision du chef (2026-12-26) : le village est construit avec de vrais modèles 3D, plus avec des volumes générés par le code. Base : **Fantasy Town Kit 2.0 de Kenney** (www.kenney.nl), licence **CC0** (domaine public, `assets/models/kenney_fantasy_town/License.txt`), 160 modèles GLB modulaires (murs de pierre et de bois avec portes et fenêtres, toits, cheminées, fontaines, étals, charrettes, lanternes, arbres, haies, clôtures, routes, moulins) et une seule texture partagée `Textures/colormap.png`. Le style aquarelle vient de nos matériaux (`PaintedFace`, textures Gemini de `assets/art/faces/`) posés sur ces modèles, et du post-traitement. Plus tard, quelques pièces vedettes (bureau de poste, maisons des habitants, personnages) seront générées en 3D par IA à partir des illustrations Gemini.

### Pièces vedettes : modèles 3D générés (Meshy)

Le bureau de poste, les maisons des habitants et le reste du village sont des modèles 3D générés par IA avec **Meshy** (offre payante du chef, droits d'usage commercial), rangés dans `assets/models/meshy/` :

| Fichier | Bâtiment | Habitant |
|---|---|---|
| `bureau_de_poste.glb` | bureau de poste | — |
| `boulangerie_mme_farine.glb` | boulangerie | Madame Farine (`HouseA`) |
| `atelier_zoe.glb` | atelier de peintre au bord de la rivière | Zoé (`HouseB`) |
| `maison_papi_gaston.glb` | maison du jardinier | Papi Gaston (`HouseC`) |
| `moulin.glb` | moulin | Basile (`HouseD`) |
| `ferme.glb` | ferme | Rose (`HouseE`) |
| `bibliotheque.glb` | bibliothèque | Mila (`HouseF`) |
| `eglise.glb`, `maison_colombages.glb`, `maison_pierre_rosier.glb`, `maison_tourelle.glb` | le reste du village | — |
| `fontaine.glb`, `pont_pierre.glb`, `muret_rosier.glb` | place, rivière, jardins | — |

Méthode, à reprendre pour toute nouvelle pièce : une illustration de face (Gemini ou génération d'image de Meshy, même style aquarelle, vue trois-quarts, fond uni, sans texte), puis une vue de dos du même bâtiment (image-to-image), puis **multi-image-to-3D** avec les deux vues (géométrie `latest`, remaillage à 10 000 triangles). Une seule vue laisse des trous à l'arrière (928 arêtes ouvertes sur le premier essai) ; avec deux vues, les quatre modèles sont fermés (0 arête ouverte). Captures du tour complet : `docs/captures/meshy/`. Chaque modèle mesure environ 1,5 à 1,9 m de haut à l'import : la scène le met à l'échelle. Les textures sont peintes dans le modèle ; aucun texte n'y figure (invariant 4).

### Volumes habillés de leur peinture (`tools/models/`)

| Dossier | Contenu |
|---|---|
| `assets/models/meshy/nature/` | hortensia, lavande, pots fleuris, moineau |
| `assets/models/meshy/mobilier/` | banc, lampadaire, étal, boîte aux lettres, colis, lanterne de fête |
| `assets/models/meshy/personnages/` | les sept habitants, et trois personnages animés : le facteur (`run`, `stand`, `sit`, `swim`, `float`, `bend`), la villageoise (`walk`, `stand`), Pompon (`run`, `stand`) |
| `assets/models/meshy/animaux/` | canard, poule, escargot, deux grenouilles sur leur nénuphar |

Méthode, à reprendre pour tout ce qui était une peinture à plat :

1. **Le volume nu** : `image_to_3d` de Meshy sur la peinture, géométrie `meshy-t2.5`, sans texture (5 crédits). Un objet peint de trois quarts prend en plus la texture `meshy-n1` (15 crédits) et saute l'étape 2.
2. **La peinture d'origine** projetée dessus : `python3 tools/models/paint_model.py nu.glb peint.glb <nom> face.png --back dos.png --side profil.png`, ou `--all-around` pour un objet pareil de tous les côtés. Effacer d'abord l'ombre peinte sous les pieds, sinon les chaussures deviennent blanches.
3. **Un personnage qui bouge** : squelette et animations de Meshy (`rig_model`, `animate_model`), puis `python3 tools/models/pack_model.py marche.glb personnage.glb walk=marche.glb stand=attente.glb`, qui réunit les animations dans un seul fichier léger.
4. **Un modèle troué** : Meshy oublie parfois un morceau de mur ou de toit. `python3 tools/models/line_model.py brut.glb tools/models/linings/<modèle>.json modele.glb` pose un panneau juste derrière chaque trou, peint avec un carré de la peinture du modèle (`corners` : ses coins dans le modèle ; `painting` : gauche, haut, droite, bas du carré, en part de l'image). `slab_top` retire la dalle de sol grise. Partir du modèle brut, jamais d'un modèle déjà rebouché. `test_solid_models.gd` regarde les maisons et l'église des quatre côtés.
5. **Un modèle avec des miettes** : Meshy laisse parfois des feuilles en l'air, sans tige. `python3 tools/models/keep_body.py brut.glb modele.glb` ne garde que le volume principal (le muret du village).

Ces outils demandent `numpy`, `Pillow` et `scipy`. Les planches de trois vues (`assets/art/perso/*_sheet_v1.png`, `*_turnaround_v1.png`) sont la source de ces modèles : elles restent dans le dépôt, pas dans le jeu exporté. Dans une scène, `PaintedModel` pose un objet à sa hauteur, `PaintedCharacter` un personnage qui se tourne et change de pose, `PaintedGroup` une plante répétée que le vent balance.

Les ailes des oiseaux, des poules et des canards sont faites plume par plume par `BirdFeathers`, avec la plume peinte par le même outil (`assets/art/nature/plume_v1.png`).

Les arbres (tilleul, peuplier, saule, pommier) sont bâtis par `LeafyTree` : un tronc, des branches et des touffes de feuilles peintes par `tools/nature/paint_foliage.py` (`assets/art/nature/feuillage_*_v1.png`, `ecorce_v1.png`), qui peint aussi le blé de la ferme. Une espèce est un dictionnaire : ajouter un arbre, c'est décrire ses touffes.

### Peintures à plat (Meshy, image)

| Dossier | Contenu |
|---|---|
| `assets/art/nature/` | coquelicots des prés, et les peintures d'origine des volumes ci-dessus |
| `assets/art/devinettes/` | « La devinette peinte » : chaque animal seul, sur fond transparent (Meshy) |
| `assets/art/phrases/` | « La phrase vivante » : chaque personnage seul, puis avec (`avoir`) et transformé (`etre`) |
| `assets/art/mots/` | une image par mot de la semaine de départ |

Meshy rend ses images avec un fond transparent dont la couleur cachée est noire : toujours les poser sur le papier **avec** leur transparence. Il efface aussi le fond d'un décor plein cadre : ne pas lui demander d'intérieur ni de paysage.

## Voix

Outil : **ElevenLabs** (Benoît fournit une clé, à utiliser **avec parcimonie**). Godot n'appelle ElevenLabs que depuis l'espace parent, jamais pendant une tournée ([ADR 0003](decisions/0003-voix-depuis-espace-parent.md)).

### Deux familles d'audio

| Famille | Contenu | Quand | Où |
|---|---|---|---|
| **Voix fixes** | Répliques des habitants, consignes, noms de boutons, textes du jeu libre | Une fois, quand le texte est écrit ou modifié | `res://assets/audio/voice/fixed/` (versionné, distribué) |
| **Voix de la semaine** | Les 10 mots (avec et sans déterminant) + quelques phrases de la règle | Au moment de la saisie de la liste | `user://voice/` (machine du parent, jamais dans le dépôt) |

### Cache

- Clé de cache = `sha1(texte normalisé + voice_id + modèle + langue + réglages)` → `<hash>.mp3` (le MP3 d'ElevenLabs, lu tel quel par Godot ; texte normalisé = minuscules, espaces réduits ; formule : sha1 de `texte\nvoice_id\nmodèle\nlangue\nstability=0.50;similarity=0.75`, réglages dans `data/voice.json`). Un même texte n'est **jamais** régénéré.
- Un index `index.json` à côté des fichiers garde `hash → texte, voix, date`.
- Format : OGG Vorbis mono, 44,1 kHz, normalisé en volume.

### Une voix française

L'oiseau bleu, qui lit les mots, les consignes et les adresses, a la voix d'une conteuse française (Mélanie). Chaque habitant a la sienne, d'origine française aussi (`villager_voices` dans `data/voice.json`), générée seulement pour ses propres phrases (`villager_texts`). Toutes utilisent le modèle `eleven_v4` et `language: "fr"`, qui interdit au modèle de deviner la langue d'un mot seul. Une voix étrangère, même avec un modèle multilingue, garde son accent : ne choisir qu'une voix dont le français est la langue d'origine.

Un son ou une lettre seule est souvent mal lu (« t » devient « top ») : `spoken_as`, dans `data/voice.json`, donne ce qu'il faut faire dire à la voix (« t » : « té »). La clé de cache garde le texte du jeu.

### Génération

- **Voix fixes** : `python tools/voices/generate_fixed.py` parcourt `data/contexts/`, `data/characters/`, les textes UI, et génère uniquement ce qui manque dans le cache. Option `--dry-run` qui liste ce qui serait généré et le nombre de caractères (coût).
- **Choisir la voix** (une fois, sur la machine du parent) : `python tools/voices/choose_voice.py` génère 3 extraits de voix candidates (dossier `voice_samples/` à côté du cache) ; après écoute, `python tools/voices/choose_voice.py --choose <voice_id>` écrit le choix dans `data/voice.json`.
- **Une tournée entière** : `python tools/voices/generate_week.py data/week_sample.json` (une seule commande, sur la machine du parent) génère tout ce qui manque pour une semaine : mots (avec et sans déterminant), consignes et répliques des contextes (avec chaque mot), retour de tournée (nombres de tampons, récompenses), phrases du gabarit `parcel_count`, consignes et formes (avec pronom) de `wet_letter`, répliques de `fix_label`, étiquettes des cases de `sort_mail` (première syllabe de chaque mot, sons de `SortMailPlan.SOUNDS`). Elle affiche « N clips générés, M venus du cache » ; relancée, elle ne génère rien.
- **Clips** : `Speech` découpe tout texte lu en phrases (après `. ! ? … :`, le point final est retiré) et joue les clips en file. Si un seul clip manque, tout le texte part en secours (jamais une demi-voix). Le découpage est le même en Python et en GDScript (`tests/fixtures/voice_clips.json`). Un nouveau texte lu en jeu doit venir d'un fichier de `data/` ou d'une constante de `fix_label.gd` que `round_texts` (`tools/voices/voice_cache.py`) lit déjà ; sinon, l'ajouter à `round_texts`.
- **Voix de la semaine** : générées par l'espace parent quand la semaine est enregistrée ([ADR 0003](decisions/0003-voix-depuis-espace-parent.md)) : `RoundTexts.round_texts` (port de `round_texts`, comparé à `tests/fixtures/round_texts.json`) donne les textes, `VoiceGenerator` demande à ElevenLabs, l'un après l'autre, ceux qui manquent dans `user://voice/` (même clé de cache que `Speech.cache_key`). **Uniquement si une clé est présente sur la machine** ; sinon, ou en cas d'échec, la semaine est enregistrée quand même, l'espace parent dit en clair que la voix sera celle du système, et la ligne de commande ci-dessus reste possible. Pour fixer la fixture après un changement des textes : `python3 tools/voices/round_texts_fixture.py`. Compter environ 1 400 clips (34 000 caractères) pour une semaine de 10 mots, la première fois ; les semaines suivantes ne demandent que les mots nouveaux.

- **Voix de Louise, au moulin** : `python3 tools/voices/record_louise.py [réplique…]` enregistre chaque réplique de `data/mill/texts.json` (`played` porte le jeu : souffle, rire, hésitation) dans `res://assets/voice/louise/`, versionné. Il ne refait que les répliques modifiées (`takes.json`).

### Clé API

- Lue depuis la variable d'environnement `ELEVENLABS_API_KEY`, ou depuis un fichier `~/.config/lectore/elevenlabs.key` hors dépôt.
- Jamais dans le dépôt, jamais dans `res://`, jamais dans un export, jamais dans les logs. `.gitignore` couvre `*.key` et `.env`.

### Réglages du LLM (espace parent)

Fournisseur LLM de la construction de semaine (ADR [0003](decisions/0003-llm-espace-parent.md)) : fichier `~/.config/lectore/llm.json` (ou chemin dans `LECTORE_LLM_SETTINGS`), hors dépôt et hors build :

```json
{"provider": "anthropic", "model": "claude-sonnet-5-5", "api_key_env": "ANTHROPIC_API_KEY"}
```

- `provider` : `anthropic` (défaut), `openai` (tout service compatible chat-completions : ajouter `endpoint`, par ex. `"https://api.example.com/v1/chat/completions"`) ou `mock` (réponses d'essai, sans clé).
- `api_key_env` : nom de la variable d'environnement qui porte la clé (défaut `ANTHROPIC_API_KEY` / `OPENAI_API_KEY`). Sinon la clé est lue dans `~/.config/lectore/llm.key`.
- Sans clé, `LlmClient.is_available()` est faux et aucune requête n'est envoyée. Jamais appelé pendant une tournée.

### Secours (pas d'audio en cache)

`Speech` utilise la synthèse vocale du système (`DisplayServer.tts_speak`, voix française de l'OS) si aucun fichier n'existe. Qualité moindre mais l'invariant « l'audio est partout » est tenu. Un mot joué en secours est signalé dans le suivi parent.

### Points d'attention

- Prononciation des mots isolés (homographes, liaisons) : le parent écoute chaque mot à la validation et peut régénérer.
- Lecture syllabe par syllabe : à étudier (générer chaque syllabe ou utiliser les timestamps d'alignement ElevenLabs).
- Steam : les voix générées par IA relèvent aussi de la divulgation IA.

## Sons et musique

Principe : ambiance douce (oiseaux, rivière), retours sonores positifs, **aucun son d'échec agressif**.

Les sons du village sont **synthétisés par le code** au lancement (`scripts/core/sound_synth.gd`, graines fixes, donc toujours les mêmes) : aucun fichier audio à suivre ni à importer. L'autoload `Sound` les joue :

- musique douce en boucle dès le lancement (écran titre et village), sur le bus `Music` ; elle baisse seule (à 25 %, en 0,4 s) tant que `Speech.is_speaking()` ;
- ambiances sur le bus `Ambience` : oiseaux partout dans le village, rivière qui s'entend près de l'eau (`AudioMix.river_gain`) ;
- effets sur le bus `Effects` : `step` (pas du facteur), `pickup` (colis ramassé au tri), `delivered` (livraison finie), `right` (bonne réponse, joyeux), `wrong` (mauvaise réponse : un « boing » drôle qui monte, doux ; jamais de buzzer ni de note grave).

Deux réglages du parent (volume de la musique ; volume des effets, qui règle aussi les ambiances), gardés dans `profile.json` par `GameState`, via `scenes/parent/audio_settings.tscn`. Remplacer un son par un vrai fichier plus tard : changer `SoundSynth.sfx/ambience/music`, rien d'autre.
