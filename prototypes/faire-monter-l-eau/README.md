# Essai : faire monter l'eau

Un petit projet Godot à part, sans lien avec le code du jeu ni du moulin. Il répond à une question : **est-ce amusant de faire monter l'eau à sa façon, et comprend-on quoi faire sans un mot à l'écran ?** Pas d'histoire, pas de décor.

- Concept : [Le jardin d'en haut](https://claude.ai/artifact/MQZiALKUehP3qDF4WXXq8L).
- Commandes : ZQSD ou flèches pour marcher, souris pour regarder, clic gauche ou Espace pour prendre et poser, clic droit pour annuler ou lâcher, Échap pour libérer la souris puis quitter. Manette : sticks, A, B.
- `works/` : l'eau et les forces (`waterworks.gd`), sans une image, puis leurs dessins. `player/hands.gd` : ce qu'on prend et où ça se pose. `land/` : la colline (`tools/sculpt.py` écrit `hill.json`) et ce qui attend le joueur (`start.gd`).
- Réglages à toucher en premier : `WHEEL_FORCE`, `BUCKET_FLOW` (waterworks), `GUTTER_REACH`, `ROPE_REACH`, `ARMFUL` (piece), la soif des jardins (start).

```
godot --headless --path . --import
godot --headless --path . -s res://tests/solve.gd                     # trois machines différentes arrosent la terrasse 2
godot --headless --path . --fixed-fps 60 -s res://tests/play.gd       # une partie jouée par la vraie boucle
godot --headless --path . --export-release macOS build/essai-de-l-eau.zip
```

Rien ici n'est destiné à rejoindre le jeu tel quel : si l'essai plaît, `waterworks.gd` est la seule partie à reprendre.
