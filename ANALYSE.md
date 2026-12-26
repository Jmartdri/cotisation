# ANALYSE — Juger l'app comme opérateur, puis la réinventer

> Écrite le 26/12/2026 à la demande du partenaire, dans le rôle : **opérateur et manager d'une association à cotisations (fokampiasa / tontina / aumônerie), 20 ans de gestion de terrain, et pratique des logiciels de cotisation**.
> Ce document est un **avis de conception**, pas un engagement de code. Il se lit avec `RETOURS.md` (les 9 retours terrain y restent consignés ; R9 est le verrou technique, ce document explique pourquoi il a été possible).
> Les jugements 1/2/3/4 suivent exactement les quatre questions posées.

---

## 0 — Le changement de rôle qui change tout

Le logiciel actuel est un **excellent système de comptabilité de cotisations** : il écrit juste, il trace tout, il ne ment pas sur les chiffres. C'est un moteur de livres.

Mais un gestionnaire de cotisations ne « fait de la comptabilité » qu'une demi-heure par semaine. Son vrai travail est **relationnel** :

1. **Qui n'a pas payé, et qu'est-ce que je lui dis ?** (relance, pas tableau)
2. **Qui passe me voir ce dimanche ?** (encaissement au moment où l'argent change de main)
3. **Qui risque de décrocher ?** (prévention de l'abandon — le vrai sujet de trésorerie)
4. **Est-ce que ma caisse est saine, et qu'est-ce que je vais annoncer à l'assemblée ?** (pilotage)
5. **Est-ce que je suis capable de rendre des comptes ?** (confiance — l'actif n°1 d'une association)

L'app actuelle est construite autour de l'objet (mois, famille, écriture, journal). Elle devrait être construite autour de **l'action du jour**. Tous les points 1-4 en découlent.

---

## 1 — Le process est-il correct ?

### Ce qui est fort (à garder jalousement)

- **L'exactitude** : un franc est une écriture, chaque écriture est tracée avec auteur et motif (règle 31), les baisses de mois sont transactionnelles. Un trésorier exige ça.
- **L'anti-fraude** : journal inaltérable, décaissements audités, résiliations tracées. Rare dans les tableurs concurrents ; c'est l'argument « assemblée générale ».
- **Le mois-facture** : un mois = une dette égale pour tous, calculée sur l'effectif *figé* au 1ᵉʳ. C'est exactement le règle 12, et c'est le cœur du système.
- **La famille comme unité de cotisation** (tête qui paie, membres qui comptent) : conforme à la réalité malgache du fokampiasa.
- **L'archivage plutôt que la suppression** (D19) : le passé reste.
- **Le PIN à chaque ouverture** : la caisse est un coffre, pas une app.

### Ce qui est structurellement faux (les vraies causes des retours R1-R9)

**a) La machine commande, l'écran ne dit rien.**
Le moteur a une règle invisible : *un mois ne s'ouvre que si un barème couvre son 1ᵉʳ* (`ouverture_mois_service.dart`). Cette règle, **personne ne l'a demandée à l'écran**. Elle a produit : la validation qui ne facture rien (R9), les mois qui restent « à venir » sans explication (R4/R8), les versements qui partent en crédit en silence (R1), et un accueil qui **se tait** au lieu d'avertir. Un système de cotisations ne doit jamais avoir d'état bloquant silencieux : **tout blocage doit être nommé à l'écran le jour où il commence à exister.**

**b) Le barème est un bon modèle — mal honoré par la machine.** (Correction du 26/12 après précision du partenaire : le barème est bien l'objet central, le paramétrage global « pour la session X, la cotisation est de K Ar par tête », et son versionnement sert exactement à changer le montant en cours de session ou à préparer la session suivante.) Le défaut n'est donc **pas l'objet**, il est dans deux comportements qui trahissent ce modèle :
  1. le tarif saisi **à la validation** prend sa date d'effet au **jour de validation**, alors que c'est le tarif *de la session* : il devrait couvrir le **1ᵉʳ mois de la session** — d'où R9 (juillet-décembre découverts, ouverture bloquée en silence) ;
  2. la règle d'ouverture « le barème couvre-t-il ce mois ? » est une question de détail là où la règle de session est : **« la session a-t-elle un tarif ? »** — oui (obligatoire à la validation) → **tous ses mois sont couverts par construction**, le mois « en attente de barème » ne devrait jamais exister.

**c) La chronologie d'inscription est un angle mort (R5).**
Le système sait calculer « effet au 1ᵉʳ du mois courant » mais ignore la question : *« ce mois est-il dans la session que j'ai sous les yeux ? »*. Une famille inscrite en janvier 2027 dans une session qui finit en juin 2026 est un non-sens accepté par le moteur. La règle simple : **on ne peut inscrire une famille que dans une fenêtre d'effet réelle de sa session, sinon l'écran le refuse et le dit.**

**d) La famille « existe » sans être nulle part (R2/R6).**
Une famille sans adhésion est invisible partout. Un gestionnaire ne conçoit pas : dans un registre, toute famille a un *état* (en cours / hors cadre / ancienne), visible et réglable.

**e) Les flux d'à-venir et d'à-côté sont absents, et c'est ce qui manque le plus au terrain :**
- pas de **promesse de paiement** (engagements / promesses) — le gestionnaire passe son temps à noter « Paul paiera dimanche » ;
- pas de **cotisation par avance volontaire** (la spéculation d'avance tombe en crédit malgré elle, sans être un choix) ;
- pas de **campagne** hors session (collecte ponctuelle : toiture, fête, secours — ce qui mobilise réellement les gens) ;
- pas d'**accusé de réception** : le reçu est un écran, pas une trace envoyée. En contexte mobile money, le SMS de reçu est le premier facteur de confiance et de lutte contre la « caisse noire » (soupçon classique dans les tontinas).

**Conclusion 1** : le *process financier* est correct et robuste. Le *process de gestion* (inscrire, relancer, encaisser, annoncer, prouver) ne l'est pas : il est incomplet et partiellement muet. L'app est un trésorier exact sans assistant de trésorier.

---

## 2 — Ce qui n'est pas nécessaire, pas logique : enlever

| # | Ce qu'il faut retirer | Pourquoi |
|---|----------------------|----------|
| 1 | **Le bouton « Ouvrir le mois »** (S20) et la commande manuelle | Décision déjà tranchée le 26/12 (R8) : l'ouverture est un automate. Une commande pour une mécanique = porte d'erreur + mensonge (« c'est à moi d'ouvrir ? »). |
| 2 | **L'« échéancier » comme écran** | 12 mois figés d'avance ne sont pas un besoin — c'est une fuite du modèle. Ce que le gestionnaire veut : *le mois en cours, et le suivant*. Le reste est de l'historique (déjà ailleurs). |
| 3 | **Le bloc « Mois ouverts » muet de l'accueil** | Taire le statut, c'est mentir par omission (R8). |
| 4 | **La liste des 4 onglets de bas de page** | Un opérateur a une page : « aujourd'hui ». Les 5 autres sont des bibliothèques. |
| 5 | **L'écran « Sessions » comme écran de travail** | Une session est un cadre annuel, pas un écran quotidien. Il doit devenir une **fiche paramétrable** (année en cours, clôture, tarifs), consultée 4 fois par an. |
| 6 | **Le vocabulaire technique** | « Venue à terme », « adhésion cotisation », « imputations », « rattrapage » : aucun gestionnaire ne parle comme ça. Traduire : *ancienne année, inscription, paiement réparti, mise à jour automatique*. (**Le barème garde son nom** — objet central du paramétrage : « pour la session X, la cotisation est de K Ar par tête » ; c'est le vocabulaire des états, pas celui du paramétrage, qui doit être traduit.) |
| 7 | **Les écrans qui affichent zéro quand il n'y a rien** | Le bloc « Mois en cours » qui disparaît (R9) est un anti-pattern connu : l'absence doit être un message, jamais du vide. |
| 8 | **Le PIN sans session de reprise ni code de secours** (D35, 6.3) | Le PIN à chaque ouverture est juste. Sans *reset par question secrète ou code du responsable*, il crée des gens bloqués dehors un dimanche matin. Ajouter au minimum une procédure de récupération. |

---

## 3 — Ce qui manque : les fonctionnalités qui transformeraient la gestion

Classées par **Impact / Effort** (I et E de 1 à 5 ; Priorité = I−E).

### 🏆 Premier échelon — le geste quotidien (I:5, E:1-2 → à faire tout de suite)

1. **Flux « Encaisser la famille » en une main** *(I5/E1)*. Le parcours roi actuel : recherche famille → montant → pavé → validation → reçu. Le flux de terrain doit être : **famille → montant suggéré (son dû) → un tap**. Avec « Solder » et « Payer d'avance » explicites (la différence entre crédit subi et avance choisie). C'est le logiciel utilisé 30 fois par dimanche : chaque tap compte.
2. **Relance — l'écran qui manque** *(I5/E2)*. Demain : « 9 familles doivent depuis plus d'un mois. Taper pour voir la liste, copier le message poli, appeler ». Modèles de messages courts, ton amiable, *aucun* automatisme d'envoi : la relance reste humaine, l'app ne fait que la préparer.
3. **Reçu par SMS / WhatsApp** *(I5/E2)*. Le reçu part, horodaté, avec montant et mois couvert. C'est le ticket de caisse de l'association : il tue la rumeur de caisse noire et il rappelle doucement à la famille qu'elle cotise. Le destinataire est déjà dans la fiche (il faut juste un champ téléphone).
4. **Le mois de collecte « campagne simple »** *(I4/E2)*. Au-delà de la cotisation mensuelle : *une* collecte ponctuelle (nom, objectif, échéance, liste des donneurs). 80 % de la vie associative réelle est là (fête, toiture, secours), et le modèle actuel ne sait pas la nommer.
5. **Le poste de caisse du dimanche** *(I5/E2)*. Mode spécial : liste des familles (par ordre de passage / par zone), encaissement rapide, et **provision « autres dons »** (l'enveloppe anonyme de la quête). Fin de séance : *comptage croisé* — deux personnes saisissent, l'app compare, écart signalé. Clôture : total de la séance, reçu global. C'est exactement ce que font les trésoriers, en pire sur cahier.

### 🥈 Deuxième échelon — prévenir au lieu de compter (I:4-5, E:2-3)

6. **Alerte décrochage (famille à risque)** *(I5/E2)*. Une famille qui saute 2 mois d'affilée sans explication → pastille « à voir ». La donnée existe déjà (le FIFO voit tout). En association, récupérer une famille avant le 3ᵉ mois raté vaut plus que 10 relances du trimestre suivant.
7. **Engagements / promesses** *(I4/E2)*. « Rakoto promet 10 000 Ar avant Pâques » — date + montant attendus, suivis (« attendu », « tenu », « oublié »). Le gestionnaire vit avec ; le logiciel actuel ignore ce concept.
8. **Absences & effectifs prévisionnels** *(I3/E1)*. La cotisation dépend de la tête présente au 1ᵉʳ. Un pointage rapide (qui était là ce dimanche) nourrit *le même* effectif, sans double saisie.
9. **Rattachement famille↔session + familles hors session (R2/R6)** *(I5/E1)*. Consigné RETOURS, et c'est aussi un manque produit : la liste « 0 familles » alors que 40 familles existent.
10. **Transfert de famille vers la nouvelle session par reconduction guidée** *(I4/E2)*. La reconduction existe au moteur (6.4) mais son écran n'est pas *l'événement de début d'année* qu'il devrait être : trier d'un coup qui reprend, qui part, qui doit une année précédente.

### 🥉 Troisième échelon — piloter et prouver (I:4, E:3)

11. **Tableau de bord de rentrée** *(I5/E3)*. Cette année vs l'an dernier à même époque (encaissé, retard, effectif, meilleur/pire mois), en 3 chiffres + 1 courbe. L'outil du conseil d'administration.
12. **Rapport d'assemblée imprimable / PDF** *(I4/E2)*. Une page : situation au 1ᵉʳ du mois, top retards anonymisés ou non, crédits en attente. C'est le document qu'on distribue ; il valide la gestion.
13. **Rapprochement mobile money** *(I4/E3)*. Le versement arrive par MVola/Orange Money : l'app enregistre le numéro de transaction du récépissé, et le reçu est envoyé au numéro du payeur. Pas d'intégration API (coûteuse) : le *référence* saisie suffit à rendre chaque écriture prouvable.
14. **Rapport de passage de caisse (démission du trésorier)** *(I5/E2)*. Export : adhésions actives + arriérés + crédits + 2 ans d'écritures. Le moment de vérité de toute association — le logiciel qui le fait proprement gagne.
15. **Multi-caisses / pochettes** *(I3/E3)*. Caisse cotisation / caisse secours / caisse fête, avec virements tracés entre pochettes. Très demandé dès que l'association grossit.

### 🔭 Quatrième échelon — ce qui serait « révolutionnaire » pour ce public (I:3-5, E:4 → après la stable)

16. **Le portail famille (self-service)** *(I5/E4)*. C'est LE tournant des logiciels de dons : chez Pushpay, Tithe.ly, Breeze/Tithely, SecureGive, la collecte ne se fait plus dans le logiciel du trésorier mais **sur le téléphone du membre** : lien de don, paiement récurrent, historique, reçu automatique. Le trésorier ne saisit plus : il **vérifie**. En contexte malgache : un lien web léger (pas une app à installer par 200 personnes) où la famille voit sa cotisation due, paie par mobile money, et reçoit son reçu.
17. **Le bot WhatsApp de rappel** *(I4/E4)*. Au Maroc comme au Kenya, le canal qui atteint tout le monde est WhatsApp (les alternatives USSD/SMS restent valables hors smartphone). Le bot ne fait que trois choses : « vous devez X pour le mois Y », « confirmez votre paiement par votre code », « recevez votre reçu ». La relance devient conversation, pas tableau.
18. **Kiosque / borne de collecte** *(I3/E4)*. Le modèle des kiosques d'église (Pushpay, Donatefy : on tape sa carte, l'écriture entre seule) transpose : à la porte de la réunion, une tablette où la famille confirme sa cotisation et le collecteur valide. Réservé aux structures équipées.
19. **Tontine à parts variables** *(I3/E4)*. Le monde susu/ROSCA gère le partage de cagnotte à tour de rôle. Hors périmètre de la cotisation d'association, mais si l'association veut le faire un jour, le socle écritures est prêt.

> **Ce que le monde a inventé, et qui est pertinent ici** : la *prélèvement programmé* (recurring) ne marche pas sans compte bancaire lié — à Madagascar, il prend la forme **d'engagement + SMS de rappel**, pas de prélèvement automatique. En revanche, trois choses ont fait la preuve du don en ligne chez les églises et sont transposables : **le reçu automatique** (confiance), **le paiement d'avance programmé** (trésorerie lissée), **le rapport mensuel au donateur** (lien entretenu). Notre app sait déjà faire 2 des 3 en interne — il leur manque un destinataire.

---

## 4 — Les écrans qu'il faut proposer (carte cible)

**Principe de refonte** : le menu bas de page passe de 5 à **4 destinations**, nommées en gestes, et l'accueil devient *la tâche du jour*.

### Écran 1 — **Aujourd'hui** (accueil)
```
┌──────────────────────────────┐
│ Décembre 2025 · année 2025-26│
│  Restes à encaisser  640 000 │
│  ▓▓▓▓▓▓░░░░  68 %            │
│  [ Encaisser ]  [ Relancer 9]│  ← les deux gros boutons du jour
│ ─ Ce qui attend ──────────── │
│  3 familles n'ont payé aucun │  ← alerte décrochage
│  mois depuis septembre       │
│  Rakoto a promis 10 000 Ar   │  ← échéance d'engagement atteinte
│  Année 2026-27 : 12 familles │  ← reconduction du mois prochain
│  restent à reprendre         │
│ ─ Nouvelles du jour ──────── │
│  hier : 6 versements, 40 000 │
└──────────────────────────────┘
```
Tout est actionnable ; rien n'est décoratif ; plus aucun mois fantôme ni compteur muet.

### Écran 2 — **Familles**
- Recherche (nom **et** membre) ; chips : *Toutes · En retard · À voir · Hors session · Sorties* ;
- tuile = nom · cotisation mensuelle · reste dû · pastille « à voir » après 2 mois ratés ;
- **fiche famille = dossier** : entête chiffrée (déjà bien née en 6.5), puis trois actions en bas *vers le geste* : **Encaisser** · **Relancer** · **Reçu du dernier**, et les onglets (Mois · Argent · Personnes) actuels qui sont bons.

### Écran 3 — **Encaisser** (le flux roi, plein écran)
1. Famille (ou « quête du jour » pour la caisse anonyme) ;
2. pavé avec **dû réel suggéré** : « Solder 20 000 » / « Un mois 5 000 » / « Avance (choisie) » ;
3. validation → reçu **envoyé** (SMS/WhatsApp) + écriture tracée.
Trois écrans, quatre taps. (Le S13 actuel a de bonnes idées — suggestions, ventilation, reçu — mais son parcours doit être raccourci et le reçu doit *partir*.)

### Écran 4 — **Relancer** (nouvel écran central)
Liste des familles en retard triée par ancienneté du manque, avec : depuis combien de mois, montant, téléphone, **message prêt à copier** (ton amiable, « votre cotisation de tel mois »), case « vue au téléphone », et bascule vers l'encaissement immédiat si la personne paie devant nous.

### Bibliothèque (menu ⋯ ou deuxième rang) — ce qui reste, mais rangé
- **Année** (ex-Sessions) : l'année en cours, sa clôture, son tarif, la **reconduction** ;
- **Collectes** (nouveau) : les campagnes ponctuelles ;
- **Journal** (tel quel, il est bon — seul le vocabulaire change) ;
- **Rapports** : tableau de bord de rentrée, rapport d'assemblée (1 page), export de passation, historique par famille ;
- **Réglages** (PIN, téléphone de l'association, modèles de messages).

### Suppressions / fusions actées
« Mois ouverts » (fondu dans Aujourd'hui), « Échéancier » (supprimé), bouton « Ouvrir le mois » (supprimé), écran Sessions comme écran de premier rang (rétrogradé en fiche Année).

---

## 5 — État de l'art : comment le monde transforme ces besoins en logiciel

| Acteur | Ce qui est pertinent pour nous | Leçon |
|---|---|---|
| **Pushpay / Tithe.ly / SecureGive / Breeze (Tithely)** — collecte d'Église | Don sur le téléphone du donateur, récurrent, reçu immédiat, kiosque du dimanche, rapport au donateur | La collecte se déplace **côté membre** ; le trésorier bascule du rôle de saisisseur à vérificateur. Le reçu automatique est le premier argument d'adoption. |
| **SUSU Circles et les apps de tontine (susu, ROSCA)** | Cycles fixes, parts égales, tour de rôle, rappels | La collecte **cyclique et communautaire** se gère avec un cycle + un tour de rôle nommés dans le logiciel. Notre « mois » est déjà ce cycle — il lui manque la dimension « événement partagé » (annonces, campagne). |
| **Mobile money + WhatsApp (Kenya/Madagascar)** | USSD/SMS pour les non-smartphones, WhatsApp pour tous ; le rappel se fait **par conversation** | Ne pas viser le prélèvement automatique (infrastructure bancaire absente) : viser **l'engagement + le rappel + la preuve**. La notification est le prélèvement des pays sans carte. |
| **ChMS généralistes (Planning Center, ChurchTrac)** | Modules : membres, présences, dons, compta — mais *l'arithmétique de cotisation* (effectif au 1ᵉʳ, FIFO inter-sessions, crédit en attente) y est faible ou absente | **Notre socle est meilleur qu'eux sur la règle métier.** Notre retard n'est pas le moteur : c'est l'usage quotidien (relance, reçu envoyé, prévision, rapports). |
| **Kiosques d'église (Donatefy, Pushpay kiosk)** | Tap → écriture → reçu, sans opérateur | À terme : la tablette à la porte. Pour l'instant, le « poste de caisse du dimanche » (point 2.5) en est l'équivalent sans matériel. |

---

## 6 — Ce qui est à faire en premier (ma recommandation)

1. **Verrou R9 + effet d'inscription R5 + rattachement R2/R6** : sans ces trois-là, l'app ne facture pas la réalité — rien d'UX n'aura de sens tant que le moteur bloque en silence (lot 6.6 prévu dans RETOURS.md, inchangé).
2. **Le flux « Encaisser » raccourci + reçu envoyé + écran Relancer + poste de caisse du dimanche** : c'est la refonte *quotidienne*, sans nouveau concept de données.
3. **Aujourd'hui** (accueil-actions) remplace l'accueil-tableau, et le vocabulaire est traduit partout.
4. **Rapports (rentrée, assemblée, passation)** : ce qui donne au logiciel son autorité devant l'assemblée.
5. **Alors seulement** : les chantiers à plus long souffle (campagnes nommées, pochettes, portail famille, WhatsApp).

Et une règle pour tout le reste : **plus jamais d'état bloquant silencieux.** Chaque fois que le moteur décide seul (ouvrir un mois, refuser un effet, envoyer en crédit), l'écran du jour doit le dire en français, avec le geste qui débloque.

---

## Annexe — sources consultées (26/12/2026)

- Comparatifs et fonctionnalités de logiciels de dons d'Église : Planning Center vs Breeze (planningcenter.com), revue Breeze/Tithely (reddit r/churchtech), Best church giving platforms 2025-2026 (mypocketchurch.com, churchtechtoday.com), kiosques et lecteurs de cartes (pushpay.com/blog, donatefy.org), don récurrent et appli (securegive.com, onlinegiving.org, thefaithapp.com).
- Tontines / ROSCA : Susu — Wikipedia, SUSU Circles (App Store), susus et finance informelle (naasika.com, nonprofitquarterly.org, scholarworks.wmich.edu), mobile money × ROSCA (integrallc.com).
- Canaux de rappel en Afrique : USSD vs app vs WhatsApp (mctaba.com), WhatsApp chatbots vs USSD (theexchange.africa), adoption smartphone (GSMA Intelligence), WhatsApp comme canal grand public (wearevuka.com, bfaglobal.com, PMC8248753).
