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

## Écran « Parler à l'assistant » (la semaine par la conversation)

Seconde voie vers la même semaine, depuis « Nouvelle semaine » (`ParentSpace.Page.CHAT`), derrière le même verrou. Le parent décrit sa semaine en phrases (« cette semaine : chapeau, gâteau… », « les pluriels en -au, -eau, -aux », « les verbes du 2e groupe à l'imparfait »).

- **Le fil** : ce que dit le parent, la réponse de l'assistant. Avec une réponse qui contient un brouillon, la page montre **chaque mot coupé en syllabes** (`cha · peau`), **la règle** (titre, explication, quelques exemples) et demande si c'est juste.
- **Hors catalogue, en toutes lettres** : une règle nouvelle est signalée par une phrase (« cette règle n'est pas dans le catalogue du jeu, elle a été rédigée par l'assistant : relis-la ») et le nombre d'exemples qui viennent de l'assistant. Une règle du catalogue n'est pas signalée.
- **Corriger** : le parent écrit (« pas celui-là, mets oiseaux »). Toute la conversation repart au LLM ; le brouillon corrigé remplace l'ancien. Une réponse qui sort des formats du jeu est redemandée au LLM sans que le parent la voie ; après trois échecs, la page rend la main (« tu peux écrire les mots toi-même »).
- **« ok »** (ou le bouton « C'est bon ») : n'est pas envoyé au LLM. Dans cet ordre : la règle nouvelle est enregistrée sur la machine du parent (`user://rules/`, `RuleCatalog.save`), la semaine est enregistrée par `WordBank.save_week` et repart en tournée 1, puis les voix manquantes sont générées (`VoiceGenerator`, ADR 0003) avec leur progression en texte (« Voix : 3 sur 40… »). Aucune ligne de commande.
- **États** (`ChatState`) : `IDLE` (rien en cours), `WAITING` (requête partie), `DRAFT` (brouillon proposé), `CORRECTION` (correction partie, le brouillon reste affiché), `ACCEPTED` (semaine enregistrée), `NO_KEY`, `ERROR` (« Réessayer » renvoie la même conversation).
- **En tâche de fond** : la requête part de l'espace parent seulement ; l'écran reste vivant pendant l'attente, l'enfant ne voit jamais cette page, et aucune tournée n'attend le LLM.
- **Sans clé LLM** : la page le dit en mots simples et renvoie vers « Liste à taper », l'écran de saisie ci-dessus, qui marche sans changement. Fournisseur et clé : hors dépôt (`~/.config/lectore/llm.json`, voir [07](07-pipeline-assets-voix.md)).

## Écran « Suivi »

- Mots acquis / en cours / qui résistent, pour la semaine et les semaines passées.
- Temps joué par semaine, nombre de tournées.
- Pour chaque mot : étape, dernières réussites, erreurs typiques (ex. « chapo » choisi 2 fois).
- La règle de conjugaison jouée dans la semaine : les formes trouvées du premier coup (« nous sommes », « Zoé est contente. ») et celles trouvées après un indice (`ParentReport.rule_report`).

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
