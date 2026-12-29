# Moteur d'exercices

La variété vient de la combinaison de **trois couches indépendantes** :

| Couche | Ce que c'est | Qui la fournit |
|---|---|---|
| **Contenu** | Les 10 mots et la règle de la semaine, plus les mots en révision | Le parent (liste hebdo) + le catalogue de règles |
| **Gabarit** | La mécanique d'exercice (recoller l'étiquette, tampons…) | Le code, ~15 gabarits |
| **Contexte** | La scène de mission chez un habitant (qui, où, quoi, répliques) | Des fichiers de données, ~30 contextes |

Chaque session, le jeu tire une combinaison nouvelle, sans que le parent écrive d'exercice.

## Gabarits

| ID | Gabarit | Compétence | Étapes du mot visées | Exemple en mission | Prototype |
|---|---|---|---|---|---|
| `find_address` | Trouver l'adresse | Déchiffrage | entendre, reconnaître | Lire les noms sur les boîtes aux lettres pour trouver « M. Chapuis » | ✅ |
| `sort_mail` | Trier au bureau | Déchiffrage, sons | entendre, reconnaître | Ranger les colis par syllabe de départ ou par son (« on », « an ») | ✅ |
| `fix_label` | Recoller l'étiquette | Syllabes | reconnaître, recomposer | L'étiquette s'est déchirée sous la pluie : remettre « cha » et « peau » dans l'ordre | ✅ |
| `odd_one_out` | Le bon mot parmi les intrus | Orthographe | reconnaître | Le bon colis porte « chapeau », pas « chapo » ni « chapaux » | ✅ |
| `tricky_part` | Le piège seul | Orthographe | recomposer | chap _ _ _ : choisir le bon morceau parmi 3 (eau, o, aux) | ✅ |
| `letter_stamps` | Le tampon à lettres | Orthographe | recomposer, écrire seul | Composer le mot lettre par lettre pour tamponner le bordereau | ✅ |
| `syllable_typewriter` | La machine à écrire à syllabes | Orthographe | recomposer, écrire seul | Une lettre d'habitant a un blanc : écrire le mot syllabe par syllabe (« teau » parmi « to », « tô », « tau »), puis finir avec quelques lettres seules (lettres muettes) | ✅ |
| `typewriter` | Écrire seul (machine à écrire) | Orthographe | écrire seul | Compléter l'adresse ou la carte postale sous la dictée de l'habitant | |
| `parcel_count` | Un ou plusieurs colis | Pluriel, accords | règle | « des chats » : livrer le bon nombre de colis et choisir la bonne terminaison | ✅ |
| `wet_letter` | La lettre mouillée | Conjugaison | règle | Le verbe a coulé : choisir « nous finissions » ou « nous finissaient » (règle `imparfait_2e_groupe`) | ✅ |
| `living_sentence` | La phrase vivante | Conjugaison (être / avoir) | règle | Le personnage devient ce que l'enfant écrit : « Elle a un gâteau. » ou « Elle est un gâteau. » ; une erreur joue la scène drôle, puis l'indice (règle `etre_avoir_present`, ouvre la première tournée de la semaine) | ✅ |
| `riddle` | La devinette peinte | Conjugaison (être / avoir) | règle | Un animal caché dans l'encre se décrit : « J'ai des moustaches. », « Je suis très doux. » ; chaque bon verbe fait remonter ses couleurs, puis l'enfant devine : « C'est le chat. » (règle `etre_avoir_present`, deux devinettes par livraison, aucune ne revient avant les huit) | ✅ |
| `missing_word` | Le mot envolé | Conjugaison, homophones | règle | Un mot manque dans la lettre d'un habitant : « Papi Gaston ___ un grand potager. » (a / est, a / à, est / et ; règle `etre_avoir_present`) | ✅ |
| `scrambled_sentence` | La phrase en vrac | Grammaire, lecture | règle, lecture | Les mots d'un télégramme sont mélangés : les remettre dans l'ordre | |
| `follow_instruction` | Suivre la consigne | Compréhension | lecture | « Pose le colis derrière le pot de fleurs bleu » | |
| `shopping_list` | La liste de courses | Lecture rapide | reconnaître, lecture | Ramasser au marché les objets écrits sur la liste | |
| `village_paper` | Le journal du village | Lecture suivie | lecture | Une courte histoire par semaine, écrite avec les mots de la semaine | |

### Contrat d'un gabarit

Chaque gabarit est une scène Godot (`scenes/exercises/<id>/`) avec un script qui implémente l'interface `Exercise` ([04](04-architecture-godot.md#exercices)) :

- **Entrée** : un `ExerciseRequest` (gabarit, item(s) de contenu, niveau d'aide, contexte).
- **Sortie** : un `ExerciseResult` par item (réussi oui/non, nombre d'essais, aides utilisées, durée).
- **Obligations** : lecture à voix haute de toute consigne et de tout mot affiché, gestion de l'erreur non punitive (voir [01](01-game-design.md#lerreur)), aucune pression de temps.
- **Paramètres de difficulté** que le gabarit doit savoir appliquer (selon pertinence) : nombre d'intrus, proximité des intrus (orthographique ou non), syllabes colorées oui/non, audio automatique oui/non, première lettre donnée oui/non.

### Génération des intrus

Pour l'orthographe, les intrus sont **plausibles** (erreurs phonétiquement justes) : `chapeau` → `chapo`, `chapaux`, `chapau`. Générés par règles simples (graphies concurrentes d'un même son : o/au/eau, an/en, s/ss/c/ç, é/er/ez…), avec possibilité de les surcharger dans la liste hebdo.

## Écrire sans corvée d'écriture

Le but est de se rappeler l'orthographe, pas de taper. L'écriture monte en trois marches :

1. **Le piège seul** (`tricky_part`) : le mot est presque écrit, seul le passage difficile manque. Choix parmi 3.
2. **Les tampons** (`letter_stamps`) : un présentoir de tampons avec les lettres du mot + 3 ou 4 intrus. On sélectionne au stick, on tamponne au bouton.
3. **Le clavier virtuel** (`typewriter`) : réservé à la grande livraison de fin de semaine, clavier à l'écran habillé en machine à écrire de la poste. Clavier physique : option à étudier.

Le « passage difficile » d'un mot est déduit automatiquement (graphie ambiguë) ou fixé par le parent (`tricky` dans la liste hebdo, voir [05](05-donnees.md)).

## Progression par mot

Chaque mot a sa fiche de progression. Étapes :

| Étape | Code | L'enfant sait… | Gabarits typiques |
|---|---|---|---|
| 0 | `hear` | entendre le mot et le relier à son sens | `find_address`, `sort_mail` |
| 1 | `recognize` | le reconnaître parmi d'autres | `odd_one_out`, `shopping_list`, `fix_label` |
| 2 | `rebuild` | le recomposer (syllabes, morceau, tampons) | `fix_label`, `tricky_part`, `letter_stamps` |
| 3 | `write` | l'écrire seul | `letter_stamps` sans intrus proches, `typewriter` |
| 4 | `mastered` | acquis : ne revient qu'en révision espacée | tous |

Règles (valeurs initiales, à ajuster après playtest) :

- **Monter d'étape** : 2 réussites du premier coup à l'étape courante, dans 2 sessions différentes.
- **Raté** : le mot revient plus tôt (répétition espacée de type Leitner : boîte −1), l'aide augmente d'un cran.
- **Niveau d'aide** (0 à 3) ajusté par mot : audio automatique, nombre d'intrus, syllabes colorées, première lettre.
- **Révision** : les mots des semaines passées reviennent selon leur boîte (1, 3, 7, 14, 30 jours).
- Un mot n'est jamais présenté plus de 3 fois dans la même tournée.

## Composer une tournée

Algorithme (pseudo-code) du `SessionPlanner` :

```
entrée : liste de la semaine, progression des mots, historique des tournées, catalogue de contextes
1. Déterminer le rôle de la tournée : découvrir / s'entraîner / réussir / révision (voir rythme)
2. Choisir les items :
   - mots de la semaine selon le rôle (tous en découverte, les moins avancés ensuite)
   - + 1 à 3 mots en révision dont l'échéance est passée
   - + la règle de la semaine : 1 livraison sur 3 à chaque tournée, la tournée 1 comprise (la grande livraison la joue avant la lettre). Son gabarit est le moins joué de la semaine, puis pas celui de la dernière fois, puis le premier du champ `templates` : « être et avoir » s'ouvre sur la phrase vivante et la devinette, puis alterne avec le mot envolé. Une livraison de règle ne reprend jamais un item déjà joué dans la semaine tant qu'il en reste d'autres, et fait d'abord passer les formes conjuguées que la semaine n'a pas encore rencontrées ; les phrases vivantes de la semaine font rencontrer chaque personne des deux verbes
3. Pas de tri du matin : la tournée part du bureau de poste et va droit à la première livraison (le gabarit `sort_mail` reste au catalogue, sans servir)
4. Pour chaque livraison (3) :
   - gabarit compatible avec l'étape du mot visé ET le rôle de la tournée
   - contexte compatible avec le gabarit, non vu depuis au moins 3 tournées
   - pas deux fois le même gabarit dans la tournée. En découverte, un mot encore à « entendre » n'a que `find_address` ; une fois `find_address` pris, il reconnaît avec un gabarit « reconnaître » qui n'est pas d'orthographe (`fix_label`), car `odd_one_out`, `tricky_part` et `letter_stamps` n'entrent qu'en tournée 2. La tournée 1 d'« être et avoir » joue donc `find_address`, `fix_label` et la lettre mouillée
   - **variété d'une tournée à l'autre** : un mot (ou une règle) ne reçoit jamais le gabarit de sa dernière apparition (dernière entrée de son `history`) tant qu'un autre gabarit est permis pour son étape ; s'il n'y en a qu'un, il le reprend plutôt que de ne pas être livré. Parmi les gabarits permis, on préfère ceux que le mot n'a pas encore rencontrés, et ceux que le moins de mots viennent d'avoir. Sur la semaine (découverte → entraînement → grande livraison → révision), chaque mot vise au moins 3 gabarits différents, jamais plus durs que son étape. Chaque mot est livré à chaque tournée, et à étape égale on sert d'abord les mots qui ont rencontré le moins de gabarits. Exception : si le registre n'a qu'un gabarit pour l'étape (la règle n'a que `parcel_count`), il se répète.
5. Retour : choisir la récompense et, si besoin, la lettre de suite d'histoire
sortie : un `SessionPlan` sérialisable (rejouable à l'identique avec la même graine)
```

Le tirage est **déterministe à graine** (seed stockée dans le plan) pour pouvoir reproduire une tournée en test.

## Rythme de la semaine

Chaque semaine suit trois tournées qui font passer les mots de « je les découvre » à « je les écris seul ».

| Session | Rôle | Ce qui domine |
|---|---|---|
| Tournée 1 | `discover` | Entendre et reconnaître les 10 mots, première rencontre avec la règle |
| Tournée 2 | `practice` | Recomposer les mots, appliquer la règle, revoir les mots ratés |
| Tournée 3 | `succeed` | Une livraison de la règle, puis la « grande livraison » : écrire seul les mots dans une lettre (équivalent de la dictée), sans pression de temps |

- Plus de 3 tournées dans la semaine : les suivantes sont de la **révision**.
- Tournée sautée : le jeu reprend là où il en était (le rôle dépend des tournées jouées, pas du jour).
- Nouvelle liste saisie : la semaine repart en tournée 1 ; les mots de l'ancienne liste passent en révision.

## Rythme du mois

Un mois = un **chapitre** du village : une petite histoire de fond (la fête du village qui se prépare, un colis mystère qui circule), un nouveau quartier qui s'ouvre, et une tournée de révision avec les mots du mois.

## Contextes de mission

Un contexte décrit la scène autour de l'exercice : habitant, lieu, objet livré, répliques (intro, réussite, erreur drôle, indice), gabarits compatibles. Format dans [05](05-donnees.md#contextes-de-mission). Les répliques peuvent contenir des emplacements (`{mot}`, `{nombre}`) remplis par le contenu.

Contrainte d'écriture : phrases courtes (≤ 10 mots pour une bulle), vocabulaire de CE2, humour bienveillant, jamais moqueur envers l'enfant.
