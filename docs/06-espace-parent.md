# Espace parent

Objectif : le lundi, **moins de 2 minutes** pour saisir la semaine, sans toucher au code.

## Accès

- Depuis l'écran titre, entrée discrète « Espace parent ».
- Protégé par un petit verrou adapté (ex. maintenir deux gâchettes 3 secondes, ou une question type « écris 47 en chiffres »). Pas de mot de passe à retenir.
- Utilisable au clavier + souris (c'est le parent qui saisit).

## Écran « Nouvelle semaine »

1. Champ texte multi-ligne : coller ou taper les 10 mots (format [saisie rapide](05-donnees.md#saisie-rapide-texte)).
2. Liste déroulante : la règle de la semaine (catalogue), avec une phrase d'explication.
3. Bouton **Préparer** : le jeu découpe en syllabes, calcule le passage difficile et les intrus, puis génère les voix manquantes (si la clé ElevenLabs est configurée).
4. Écran de vérification : pour chaque mot, syllabes (cliquables pour corriger la coupure), bouton ▶ pour écouter, bouton ⟳ pour régénérer la voix.
5. **Valider** : écrit `user://weeks/<semaine>.json`. La semaine repart en tournée 1.

## Écran « Suivi »

- Mots acquis / en cours / qui résistent, pour la semaine et les semaines passées.
- Temps joué par semaine, nombre de tournées.
- Pour chaque mot : étape, dernières réussites, erreurs typiques (ex. « chapo » choisi 2 fois).

## Réglages

- Nombre d'essais avant de montrer la réponse (défaut 3).
- Plafond du temps libre (désactivé pour l'instant).
- Son : volume de la musique et volume des effets (curseurs, `scenes/parent/audio_settings.tscn`, gardés par `GameState`). Accès provisoire, en attendant l'espace parent complet : la touche **F10** dans le jeu (F10 ou Échap pour refermer), sans bouton visible pour l'enfant (`scenes/main/main.gd`).
- Syllabes colorées : auto / toujours / jamais.
- Police (si plusieurs proposées), taille du texte.
- Clé ElevenLabs : **pas saisie dans le jeu** pour l'instant, lue depuis l'environnement (voir [07](07-pipeline-assets-voix.md#clé-api)).

## Découpage syllabique automatique

Module pur `scripts/learning/syllabifier.gd`, testé :

- Règles du découpage écrit scolaire (coupure entre deux consonnes, consonne + l/r inséparables, digrammes et trigrammes : ch, ph, gn, ou, on, an, ain, eau…, double consonne coupée : « bal-lon »).
- Le e muet final forme sa syllabe écrite (« mai-son », « por-te ») selon la convention scolaire ; à confirmer avec le cahier de l'enfant.
- Le parent corrige toujours en un clic : l'automatique n'a pas besoin d'être parfait.
