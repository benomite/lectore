# ADR 0004 : Les mots du village sont posés dans le décor

- Statut : **acceptée** (demande de Benoît, 2026-12-30).

## Contexte

L'[ADR 0002](0002-rendu-aquarelle.md) affichait les textes du village dans une couche au-dessus de la 3D, pour que le filtre aquarelle ne les touche pas. Ils flottaient : pas de perspective, une taille à part, une planche vide dès qu'on s'éloignait.

## Décision

1. Un `WorldText` est une vraie feuille (`paper_sheet.gdshader`, opaque) et ses lettres (`Label3D`, police du thème), clouées sur leur planche. La perspective et ce qui passe devant viennent du moteur.
2. `CrispWords`, sur le `SubViewportContainer`, projette à chaque image les quatre coins des feuilles visibles et les donne à `watercolor_post.gdshader`.
3. Dans une feuille, un pixel dont la couleur est entre l'encre et le papier est recopié tel quel. Une branche ou le facteur devant la feuille, d'une autre couleur, reste peint.

4. (2026-12-30, demande de Benoît : « les textes sont toujours pas dans le reste de la DA ») Sur les planches, la feuille blanche devient une peinture à la chaux crème `#F5E8CC` (`Palette.SIGN_PAINT`), opaque, aux bords de coups de brosse. Ses nuances vont du crème vers l'encre, jamais vers une autre couleur : le filtre reconnaît toujours les mots. L'étiquette d'un colis suit la même règle.

5. (2026-12-31, demande de Benoît : « les textes je les trouve toujours pas bien intégrés ») La peinture n'est plus une bande collée sur la planche : elle en épouse la forme, pointe de flèche comprise, s'écaille le long du fil du bois et porte un filet terracotta. Elle reçoit l'ombre portée et la couleur du jour (`daylight_on_words`, global partagé avec le filtre, qui reconnaît donc encore l'encre et la peinture le soir). Les écailles et le filet s'arrêtent autour des mots. Les lettres sont en Andika grasse, comme sur une vraie enseigne.

6. (2026-12-31, demande de Benoît : « on voit bien qu'ils sont ajoutés, j'aimerais qu'ils soient intégrés totalement ») **Au moulin, les mots sont gravés dans le bois ou la pierre**, sans fond peint, et prennent la lumière avec la planche. Leur contraste dépend donc du bois : en échange, chaque écrit du moulin s'ouvre en page nette, encre sur papier, quand on le touche. Le village, où l'on apprend à lire, garde ses planches peintes.

## Conséquences

- L'invariant n°3 tient : aucune lettre n'est déformée, bavée ni granulée. Au moulin, la lecture nette est celle de la page.
- Toutes les planches partagent bois, peinture et taille d'écriture (`VillageSigns.written_board`).
- Le filtre connaît 32 feuilles au plus à la fois (`CrispWords.MOST_SHEETS`).
- La police Andika a des mipmaps, pour rester lisible de loin.

## Écarté

- Un second `SubViewport` pour les textes seuls : il faudrait y redessiner tout le décor pour savoir ce qui les cache.
