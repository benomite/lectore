# ADR 0005 : Les voix et les colis sont dans le monde

- Statut : **acceptée** (demande de Benoît, 2026-12-30).

## Contexte

« Je dois livrer un colis ? mais j'ai pas de colis en main. » « J'aime pas la voix off parce qu'elle sort de nulle part, elle est incohérente dans le monde. » Une seule voix disait tout, y compris des consignes que personne ne prononçait, et le colis n'existait que dans la phrase.

## Décision

1. Le facteur prend une pile de colis devant la Poste et la porte. L'adresse est écrite sur le colis du dessus : elle remplace la consigne à l'écran et la phrase qui la disait.
2. À la porte, l'habitant est là en entier, face au facteur. Le colis passe de l'un à l'autre.
3. Chaque habitant a sa voix, et ne dit que ses phrases. L'oiseau bleu, qui sait lire, a celle de tout le reste.
4. Une phrase que personne dans le village ne peut dire est supprimée.

## Conséquences

- L'invariant n°2 tient : tout texte a une voix, celle de l'habitant ou celle de l'oiseau.
- `Speech` garde un clip par voix : le même texte dit par deux habitants fait deux clips.
- `round_texts` devient l'union de `reader_texts` et de `villager_texts`, en Python et en GDScript.
- La lettre dictée et la leçon gardent le portrait peint : leur page occupe l'écran.

## Écarté

- Une voix de narrateur plus discrète : elle resterait sans corps.
- Une flèche ou une consigne pour rappeler la destination : l'enfant n'aurait plus à lire l'adresse.
