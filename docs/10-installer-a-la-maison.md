# Lectore à la maison (Mac) : installer, saisir la semaine, lancer une tournée

Une page pour le parent. Aucune ligne de code à toucher ; trois commandes à coller une seule fois.

## 1. Installer le jeu (une fois)

1. Sur GitHub : onglet **Actions** › **Playtest build** › **Run workflow** (ou le dernier run vert). En bas de la page du run, télécharger **Lectore-mac**. Pour une version taguée (`v…`), le même fichier est dans **Releases**.
2. Double-cliquer le fichier téléchargé, puis le `Lectore.zip` qu'il contient : **Lectore.app** apparaît. Le glisser dans **Applications**.
3. Premier lancement : double-cliquer **Lectore**. Le Mac dit qu'il ne peut pas vérifier l'application (elle n'est pas signée par Apple) : ouvrir **Réglages Système › Confidentialité et sécurité**, descendre jusqu'à « Lectore a été bloqué » et cliquer **Ouvrir quand même** (sur un macOS plus ancien que 15 : clic droit sur Lectore › **Ouvrir**). Ensuite, un double clic suffit : le jeu s'ouvre sur l'écran titre.

## 2. Les clés, sur ce Mac seulement (une fois)

Les clés ne sont jamais dans le jeu ni dans le dépôt. Ouvrir **Terminal**, puis :

```sh
mkdir -p ~/.config/lectore
echo '{"provider": "anthropic", "model": "claude-sonnet-5-5"}' > ~/.config/lectore/llm.json
```

Copier la clé ElevenLabs (la voix), puis : `pbpaste > ~/.config/lectore/elevenlabs.key`.
Copier la clé de l'assistant (Anthropic), puis : `pbpaste > ~/.config/lectore/llm.key`.

Un jeu ouvert d'un double clic ne voit pas les variables d'environnement du Terminal : ce sont ces fichiers qu'il lit. Détails et autres fournisseurs : [07](07-pipeline-assets-voix.md#clé-api).

## 3. Saisir la semaine (moins de 2 minutes)

1. À l'écran titre, cliquer le petit lien **Espace parent**, écrire le nombre demandé en chiffres, **Ouvrir**.
2. **Parler à l'assistant**, puis écrire en une fois, par exemple : « Cette semaine : chapeau, gâteau, bateau, oiseau, château, cadeau, maison, jardin, lapin, cheval. Et la règle : être et avoir au présent. » › **Envoyer**.
3. Relire le brouillon : chaque mot coupé en syllabes, la règle **Être et avoir au présent**. Pour corriger, l'écrire (« pas cheval, mets cerise ») ; si c'est juste, **C'est bon (ok)**.
4. La semaine est enregistrée. Laisser la page ouverte pendant « Voix : 12 sur 600… » : les voix de la semaine se font une seule fois, avec la clé du Mac (quelques minutes la première fois, presque rien les semaines suivantes). « Les voix sont prêtes » : **Retour**.

Sans clé d'assistant, la page le dit : **Liste à taper** › coller les 10 mots, choisir la règle dans la liste, **Préparer**, **Valider**. Sans clé de voix, le jeu lit avec la voix du Mac.

## 4. Lancer une tournée (l'enfant)

À l'écran titre, **Partir en tournée** (bouton d'action). Une tournée dure 10 à 15 minutes et finit sur la carte de tampons. Manette ou clavier : stick ou flèches pour marcher, **A** ou Espace pour agir, **Y** ou **R** pour faire lire à voix haute n'importe quel texte.

Trois tournées par semaine, chacune différente. Le jeu peut être fermé entre deux : la semaine et les progrès restent sur le Mac (`~/Library/Application Support/Godot/app_userdata/Lectore`). Une tournée quittée en route reprend au même point de la semaine. Le lundi suivant, refaire l'étape 3 avec la nouvelle liste.
