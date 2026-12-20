# Cotisation Familiale : informations, actions et flux UI/UX

19 déc. 2026 · @JM

## Parti pris et contextes d’usage

L’application est un outil de poche pour un seul opérateur (le trésorier), organisé autour de trois questions : qui doit quoi, où va cet argent, que se passe-t-il au 1er du mois. Elle fonctionne en local (Flutter + Drift/SQLite), sans compte ni réseau.

| Contexte | Fréquence | Ce dont l’opérateur a besoin | Conséquence sur l’UI |
| --- | --- | --- | --- |
| Encaisser | Plusieurs fois par semaine, face à la famille, souvent debout | Rapidité et zéro faute de saisie | Versement en 3 étapes depuis une fiche famille, gros chiffres, ventilation visible avant validation |
| Suivre | Chaque semaine ou chaque mois, assis | Savoir qui est en retard et combien il y a en caisse | Accueil de pilotage et liste de familles filtrable |
| Gérer les changements | Quelques fois par mois | Entrées, départs, transferts, corrections | Formulaires guidés avec aperçu de l’effet |
| Piloter la session | Une fois par an | Créer la session, fixer le tarif, reconduire les familles | Assistant en 3 étapes |

Trois principes guident tout le reste :

- Les informations sont groupées par question de l’opérateur, pas par table de la base.
- Chaque action montre son effet avant validation, sous trois formes : un aperçu d’effet (date et nouveau montant), une ventilation (où va chaque ariary) ou une simulation (crédit avant et après).
- Un geste correspond à un formulaire, même quand plusieurs entités sont créées derrière.

## Inventaire des informations

Le modèle compte une cinquantaine d’informations utiles à l’écran, réparties en sept groupes. Chaque groupe répond à une question de l’opérateur. Trois niveaux de visibilité : Toujours (visible sans geste), 1 tap (dépliable) et Détail (écran secondaire). Les informations dérivées ne sont jamais stockées : Drift les calcule par requête.

### G1. Où en est cette famille ?

| Information | Origine | Visibilité |
| --- | --- | --- |
| Nom et statut (active, sortie) | Famille | Toujours |
| Reste dû (arriérés) | Dérivée : somme des (dû net − payé) des mois ouverts | Toujours |
| Crédit | Dérivée : versements − imputations − remboursements | Toujours |
| Cotisation mensuelle courante | Dérivée : effectif au 1er × tarif | Toujours |
| Effectif actuel | Dérivée : membres dont l’effet couvre le 1er du mois | Toujours |
| Frise des mois de la session (soldé, partiel, dû, à venir) | Dérivée : statuts des obligations + échéancier | Toujours |
| Changements à venir (entrées, départs, nouveau tarif) | Dérivée : adhésions et barèmes à effet futur | Toujours, si existe |
| Crédit en attente d’une famille sortie | Dérivée : crédit > 0 et famille sortie | Toujours, si existe |
| Inscription à la session (mois d’effet, fin d’effet) | AdhesionCotisation | 1 tap |

### G2. Que doit-on pour un mois donné ?

| Information | Origine | Visibilité |
| --- | --- | --- |
| Mois, statut du mois (ouvert, à venir) | SessionMois | Toujours |
| Dû net | Dérivée : dû d’origine − ajustements valides | Toujours |
| Payé | Dérivée : somme des imputations valides | Toujours |
| Manque | Dérivée : dû net − payé | Toujours, si > 0 |
| Statut (en attente, partiel, soldé, annulé) | Obligation | Toujours |
| Effectif figé et tarif appliqué | Obligation (effectif, bareme\_id) | 1 tap |
| Dû d’origine | Obligation.montant\_due | 1 tap |
| Ajustements (montant, motif, date, auteur, remboursement lié) | AjustementObligation | 1 tap |
| Versements qui ont servi à payer ce mois | Imputation → Versement | Détail |

### G3. Qui est dans la famille ?

| Information | Origine | Visibilité |
| --- | --- | --- |
| Membres actuels et date d’entrée | AdhesionFamille + Personne | Toujours |
| Date réelle et mois d’effet d’une entrée ou d’un départ | debut / debut\_effet, fin / fin\_effet | 1 tap |
| Prochain effectif et prochain dû | Dérivée | Toujours, si changement prévu |
| Motif de départ | AdhesionFamille.motif\_fin | Détail |
| Anciens membres et familles successives d’une personne | AdhesionFamille | Détail |

### G4. Où est l’argent ?

| Information | Origine | Visibilité |
| --- | --- | --- |
| Versement : date, payeur, montant, référence, statut | Versement | Toujours (liste) |
| Ventilation d’un versement (mois → montant) | Imputation | 1 tap |
| Décaissement : date, motif, montant, bénéficiaires, statut | Decaissement + DecaissementBeneficiaire | Toujours (liste) |
| Écritures annulées et leur remplaçante | statut + remplace\_id | 1 tap |
| Solde de caisse (versements − décaissements) | Dérivée, à confirmer (non défini au README) | Caisse |
| Total des crédits détenus pour les familles | Dérivée : somme des crédits | Accueil |

### G5. Où en est la session ?

| Information | Origine | Visibilité |
| --- | --- | --- |
| Session active : libellé, période, nombre de mois | Session | Toujours |
| Mois en cours : dû total, encaissé, taux | Dérivée | Toujours |
| Familles en retard : nombre, montant, ancienneté | Dérivée | Toujours |
| Changements qui prennent effet au 1er prochain | Dérivée | Toujours, si existe |
| Crédits en attente de familles sorties | Dérivée | Toujours, si existe |
| Tarif courant, tarifs futurs, historique | Barème | 1 tap |
| Mois ouverts et à venir, date d’ouverture | SessionMois | 1 tap |
| Brouillon de session et avancement de la reconduction | Session brouillon + AdhesionCotisation | Toujours, si brouillon |

### G6. Que s’est-il passé ?

| Information | Origine | Visibilité |
| --- | --- | --- |
| Journal d’audit : objet, champ, avant, après, auteur, motif | JournalAudit | Détail |
| Cause d’un refus (solde négatif) et ce qui le débloque | Calculée au moment du refus | À l’écran de refus |

### G7. État de l’application

| Information | Origine | Visibilité |
| --- | --- | --- |
| Mois rattrapés au lancement | SessionMois.ouvert\_le | Accueil, si anomalie |
| Date de la dernière sauvegarde | Réglages locaux | Accueil si ancienne, sinon Réglages |
| Nom de l’opérateur, verrouillage | Réglages locaux | Réglages |

## Catalogue des actions

L’application compte 26 actions réparties en sept familles. Chacune a un point d’entrée précis, une saisie minimale, un aperçu avant validation et des garde-fous qui reprennent les règles du README. Toute action d’écriture s’exécute dans une transaction Drift unique.

### Encaissement

| ID | Action et point d’entrée | Saisie | Aperçu avant validation | Garde-fous |
| --- | --- | --- | --- | --- |
| A1 | Enregistrer un versement (bouton flottant, fiche famille) | Famille, payeur, montant, date, référence facultative | Ventilation : mois soldés, mois partiels, crédit reporté | Montant entier > 0 ; alerte non bloquante sur doublon probable (même famille, montant, date) |
| A2 | Annuler un versement (journal, onglet Argent) | Motif | Imputations annulées, mois qui repassent en attente ou partiel | Refus si le crédit devient négatif, avec bouton de reversement |
| A3 | Annuler et ressaisir un versement | Nouveau montant et date, formulaire prérempli | Ventilation avant et après | Même refus que A2 |

### Famille

| ID | Action et point d’entrée | Saisie | Aperçu avant validation | Garde-fous |
| --- | --- | --- | --- | --- |
| A4 | Créer une famille (liste des familles) | Nom, membres en ajout rapide, inscription à la session active | Mois d’effet, premier mois dû, cotisation mensuelle | Une seule inscription active par famille |
| A5 | Modifier une famille (fiche) | Nom | Aucun | Changement tracé dans le journal d’audit |
| A6 | Résilier une famille (fiche, menu) | Date, motif | Dernier mois dû, arriérés à recouvrer, crédit « en attente » | Effet au 1er du mois suivant ; mois de résiliation dû en entier |
| A7 | Réactiver une famille sortie (fiche) | À définir | À définir | Non tranché (O3) : bouton masqué en attendant |

### Membres

| ID | Action et point d’entrée | Saisie | Aperçu avant validation | Garde-fous |
| --- | --- | --- | --- | --- |
| A8 | Ajouter un membre (fiche, onglet Membres) | Personne existante ou nouvelle, date | « Effet le 1er avril : 30 → 40 Ar par mois » | Recherche d’une personne existante avant création ; une seule appartenance effective à la fois |
| A9 | Retirer un membre (fiche, onglet Membres) | Date, motif | « Compte encore pour mars. Effet le 1er avril : 40 → 30 Ar » | Dernier membre : bascule vers A6 |
| A10 | Transférer un membre de F vers G (fiche, onglet Membres) | Famille de destination, date | Double aperçu F et G, mention « aucun mouvement d’argent » | Une seule opération, un seul mois d’effet |
| A11 | Modifier une personne | Nom et coordonnées | Aucun | Tracé dans le journal d’audit |

### Argent sortant

| ID | Action et point d’entrée | Saisie | Aperçu avant validation | Garde-fous |
| --- | --- | --- | --- | --- |
| A12 | Rembourser le crédit (fiche, bloc Crédit) | Montant, bouton « Tout », date | Crédit avant → après | Refus au-delà du crédit ; session de rattachement : O1 |
| A13 | Rembourser une cotisation (fiche, détail d’un mois, interrupteur « rembourser l’argent ») | Mois, montant X ≤ dû net | Simulation : crédit avant → après libération → après remboursement | Refus si le crédit après libération est inférieur à X ; transaction unique ajustement + décaissement |
| A14 | Décaisser hors remboursement (Caisse, fiche) | Motif obligatoire, montant, date, bénéficiaires facultatifs | Mention « sans effet sur le crédit » | Pas de plafond lié aux versements |
| A15 | Annuler un décaissement (Caisse, onglet Argent) | Motif | Crédit après annulation | Annuler un remboursement de cotisation annule l’ajustement lié ; refus si le crédit devient négatif |

### Correction du dû

| ID | Action et point d’entrée | Saisie | Aperçu avant validation | Garde-fous |
| --- | --- | --- | --- | --- |
| A16 | Corriger le montant d’un mois (fiche, détail d’un mois) | Montant à retirer, motif | Dû net avant → après, excédent libéré vers le crédit | Uniquement à la baisse, jamais au-delà du dû net ; trace permanente |

### Session et tarif

| ID | Action et point d’entrée | Saisie | Aperçu avant validation | Garde-fous |
| --- | --- | --- | --- | --- |
| A17 | Créer une session (Plus, Sessions) | Libellé, 1er mois, durée, tarif par tête | Calendrier des mois généré | Pas de chevauchement de sessions ; début au 1er d’un mois |
| A18 | Modifier le brouillon de session | Dates, tarif | Calendrier mis à jour | Dates figées après validation |
| A19 | Changer le tarif (Sessions, Tarif) | Nouveau montant, « à partir de \[mois\] » | Effet sur le dû mensuel total de la session | Mois à partir du premier mois non ouvert (proposé) ; mois déjà ouverts jamais réécrits |
| A20 | Reconduire les familles (assistant de reconduction) | Familles cochées, ajustement des membres | Récapitulatif : familles, effectif total, dû mensuel estimé | Une inscription active par famille (O4) |
| A21 | Valider la session | Confirmation | « Les dates seront figées » | Irréversible |
| A22 | Clôturer la session | Confirmation (bouton de la vue Sessions) | Récapitulatif : mois ouverts, arriérés, crédits | Acte **manuel** (décision 19/12/2026, saisie des données anciennes) : le dépassement de la date de fin ne clôture rien ; mois d'effet et arriérés conservés |

### Système

| ID | Action et point d’entrée | Saisie | Aperçu avant validation | Garde-fous |
| --- | --- | --- | --- | --- |
| A23 | Ouvrir les mois (rattrapage au lancement) | Aucune | Bannière « Février ouvert : 42 cotisations » | Traitement idempotent ; jamais de mois futur |
| A24 | Partager un reçu ou un export | Destination | Reçu ou fichier | Aucune écriture dans les comptes |
| A25 | Sauvegarder et restaurer la base | Destination ou fichier | Date et taille de la sauvegarde | Restauration : confirmation forte, elle remplace toutes les données |
| A26 | Verrouiller l’application | Code PIN ou biométrie | Aucun | Verrouillage à la mise en veille |

Les gestes de consultation ne modifient rien : chercher une famille, filtrer la liste (en retard, avec crédit, sorties), ouvrir un mois, lire le journal.

## Flux d’action

Dix flux couvrent tous les parcours. Le flux F1 (encaisser) est le plus fréquent et fixe le niveau d’exigence : trois étapes depuis une fiche famille (ouvrir, saisir, enregistrer), quatre depuis n’importe où.

### F1. Encaisser un versement (A1)

1. Point d’entrée : le bouton flottant depuis n’importe quel écran, ou le bouton Versement d’une fiche famille (la famille est alors déjà choisie et l’étape 2 disparaît).
2. Choisir la famille : champ de recherche, avec les raccourcis « Récents » et « En retard ».
3. Saisir le montant au pavé numérique. Des suggestions apparaissent : « Solder 5 » et « 1 mois 30 ».
4. Vérifier le payeur (celui du dernier versement par défaut), la date (aujourd’hui) et la référence facultative.
5. Lire la ventilation calculée en direct : mois soldés, mois partiels, crédit reporté.
6. Enregistrer : une seule transaction crée le versement et ses imputations.
7. Écran de reçu : récapitulatif, bouton Partager, retour à la fiche. En cas d’erreur, la correction passe par le journal (F7), jamais par un « annuler » éphémère.

### F2. Le 1er du mois (A23)

1. Au lancement et à chaque reprise de l’application, elle repère les mois dont le 1er est passé et qui ne sont pas ouverts.
2. Elle les ouvre dans l’ordre : création des obligations, puis imputation du crédit disponible de chaque famille.
3. L’accueil affiche une bannière : « Janvier ouvert : 42 cotisations, 31 déjà soldées par crédit ». Si plusieurs mois ont été rattrapés, la bannière les récapitule.
4. L’opérateur voit « À encaisser ce mois », classé par manque décroissant, et peut ouvrir une famille ou lancer F1.

### F3. Entrée ou départ d’un membre (A8, A9)

1. Fiche famille, onglet Membres, bouton Ajouter ou Retirer.
2. Choisir la personne : la recherche d’une personne existante précède toujours la création, pour éviter les doublons.
3. Saisir la date réelle (et le motif pour un départ).
4. Lire l’aperçu d’effet : « Effet le 1er avril. Mars reste dû en entier. Cotisation : 30 → 40 Ar. » Si le mois est déjà ouvert, l’aperçu annonce le premier mois non ouvert et propose A16 pour régulariser.
5. Valider. Un bandeau « Au 1er avril : +1 membre » apparaît sur la fiche et sur l’accueil.
6. Si le départ concerne le dernier membre, l’application propose directement F5.

### F4. Transférer un membre de F vers G (A10)

1. Fiche de F, onglet Membres, menu du membre, Transférer.
2. Choisir la famille G (recherche).
3. Saisir la date réelle.
4. Lire le double aperçu : F passe de 40 à 30 Ar et G de 30 à 40 Ar le 1er avril, avec la mention « aucun mouvement d’argent ».
5. Valider : une seule transaction clôture chez F et ouvre chez G.
6. Si le membre était le dernier de F, l’application propose F5.

### F5. Résilier une famille (A6)

1. Fiche famille, menu, Résilier (ou proposition venant de F3 ou F4).
2. Saisir la date et le motif.
3. Lire le récapitulatif : dernier mois dû, arriérés à recouvrer, crédit qui restera « en attente ».
4. Valider. La famille passe en statut sortie, reste consultable, et son crédit apparaît dans « Crédits en attente » de l’accueil.
5. Plus tard, le remboursement se fait par F6.

### F6. Rembourser (A12, A13, A14)

Rembourser le crédit :

1. Fiche famille, bloc Crédit, Rembourser.
2. Saisir le montant (plafonné au crédit, bouton « Tout »).
3. Lire « Crédit : 30 → 0 ».
4. Valider.

Rembourser une cotisation :

1. Fiche famille, onglet Mois, ouvrir le mois, Corriger ce mois.
2. Activer « Rembourser l’argent » et saisir le montant X.
3. Lire la simulation en trois lignes : crédit actuel, après libération de l’excédent, après remboursement.
4. Valider : une transaction unique enregistre l’ajustement et le décaissement.

Décaisser un secours ou une entraide : Caisse, bouton +, choisir le motif, saisir le montant et les bénéficiaires facultatifs.

### F7. Corriger une erreur (A2, A3, A15, A16)

1. Versement mal saisi : journal ou onglet Argent, ouvrir le versement, Annuler et ressaisir. Le formulaire revient prérempli et montre la ventilation avant et après.
2. Si la correction rendrait le crédit négatif, l’écran de refus explique la cause (« 20 Ar ont déjà été remboursés ») et propose d’enregistrer le reversement correspondant. Après le reversement, la correction reprend là où elle s’était arrêtée.
3. Mois mal facturé : Corriger ce mois, sans activer le remboursement. Le crédit libéré est conservé.
4. Autre objet (personne, adhésion, brouillon de session) : modification directe, journalisée.

*Diagram: Chaque erreur a son chemin de correction, sans modification en place (correction d'une erreur · 3 chemins, 2 contrôles)*

Un versement erroné s’annule puis se ressaisit ; si le crédit devenait négatif, le reversement guidé débloque la correction. Un mois mal facturé se corrige par ajustement, avec ou sans remboursement. Les autres objets se modifient directement et sont journalisés.

### F8. Changer le tarif en cours de session (A19)

1. Plus, Sessions, Tarif.
2. Saisir le nouveau montant et choisir le mois d’application parmi les mois non ouverts.
3. Lire l’impact : « +120 Ar par mois pour 42 familles ».
4. Valider : un nouvel enregistrement de barème est créé, l’ancien est clos, aucun mois ouvert n’est réécrit.

### F9. Nouvelle session et reconduction (A17, A20, A21)

1. Plus, Sessions, Nouvelle session : un seul formulaire avec libellé, 1er mois, durée et tarif par tête. Le calendrier des mois généré s’affiche pour contrôle, et la session reste en brouillon.
2. Étape Familles : la liste des familles actives de la session précédente, avec « Tout cocher » et un repère sur celles qui ont des arriérés. Pour chaque famille, des boutons +/− ajustent les membres.
3. Étape Récapitulatif : nombre de familles, effectif total, dû mensuel estimé, crédits reportés.
4. Valider la session : une confirmation rappelle que les dates seront figées.
5. Quitter l’assistant à mi-parcours conserve le brouillon et les choix déjà faits.

### F10. Répondre à une question (consultation)

- Qui doit quoi ? Accueil, bloc « En retard », liste filtrée, fiche famille.
- Où va cet argent ? Fiche famille, onglet Argent, versement, ventilation.
- Combien en caisse ? Caisse, en-tête avec le solde et les totaux par période.

## Matrice écrans, informations et actions

L’application tient en 14 écrans et onglets. Chaque information du §Inventaire et chaque action du §Catalogue a au moins un écran d’accueil ; c’est cette table qui guide le dessin des maquettes.

| Écran | Informations (groupes) | Actions | Présentation |
| --- | --- | --- | --- |
| Accueil | G5, G7 (anomalies), total des crédits | A1 par le bouton flottant, ouvrir une famille en retard | Onglet |
| Liste des familles | G1 en résumé : nom, reste dû, crédit, statut | A4, recherche, filtres | Onglet |
| Fiche famille, en-tête | G1 | A1, A6, A12 | Écran |
| Fiche famille, onglet Mois | G1 (frise), G2 | A13, A16 | Onglet de la fiche |
| Détail d’un mois | G2 | A13, A16 | Feuille modale |
| Fiche famille, onglet Membres | G3 | A8, A9, A10 | Onglet de la fiche |
| Fiche famille, onglet Argent | G4 limité à la famille | A2, A3, A12, A14 | Onglet de la fiche |
| Nouveau versement | Résumé G1, ventilation | A1 | Plein écran |
| Reçu | G4 | A24 | Plein écran |
| Caisse | G4 global, filtres par période et motif | A2, A3, A14, A15 | Onglet |
| Sessions et tarif | G5 | A17 à A19 | Sous-écran de Plus |
| Assistant de reconduction | G5, récapitulatif | A20, A21 | Assistant en 3 étapes |
| Journal d’audit | G6 | Aucune | Sous-écran de Plus |
| Réglages | G7 | A25, A26 | Sous-écran de Plus |

Les actions rapides (corriger un mois, ajouter un membre, rembourser le crédit) s’ouvrent en feuille modale pour garder la fiche famille visible derrière. Les formulaires qui demandent de la concentration (versement, session) prennent tout l’écran. L’écran de refus du solde négatif est une feuille modale dédiée, avec une seule action possible : le reversement.

## Principes UI/UX et composants

Le style cible est Material 3 sur Android : barre de navigation basse, bouton flottant, feuilles modales, chips et segmented buttons, avec la couleur dynamique du système (Android 12 et plus) et un mode sombre complet. La modernité vient de la clarté des montants et des statuts, pas de l’ornement.

### Principes

- Le montant est le héros : chiffres tabulaires (largeurs égales, pour que les colonnes s’alignent), 32 à 40 sp pour le chiffre principal d’un écran, unité « Ar » plus petite, séparateur d’espace pour les milliers, jamais de décimale.
- Un statut n’est jamais porté par la couleur seule : chaque état combine couleur, icône et mot (« soldé », « manque 5 »), pour le daltonisme et pour TalkBack.
- Les trois aperçus (effet, ventilation, simulation) sont des composants communs, placés au même endroit dans tous les formulaires, juste au-dessus du bouton de validation.
- Le bouton de validation reprend le résultat : « Enregistrer 60 Ar », « Retirer Jean au 1er avril ». L’opérateur relit l’action en la confirmant.
- Progressive disclosure : trois chiffres en tête de fiche, la frise des mois en dessous, les détails en un tap. Aucune table brute.
- Les actions destructrices n’existent pas : on annule par contre-passation, visible dans l’historique, et jamais par un geste de balayage.
- Mouvement sobre : transition partagée liste vers fiche, pastille de mois qui passe au vert à l’enregistrement d’un versement, compteur de crédit qui s’anime. Retour haptique léger à chaque validation.
- Cibles tactiles de 48 dp minimum, texte qui suit la taille système, mode sombre, libellés prêts pour le français et le malgache (fichiers ARB).

### Sémantique des statuts

| Statut | Couleur | Icône | Texte affiché |
| --- | --- | --- | --- |
| Soldé | Vert | Coche | « soldé » |
| Partiel | Ambre | Demi-cercle | « manque 5 » |
| En attente (rien payé) | Rouge doux | Point plein | « à payer » |
| À venir (mois non ouvert) | Gris, contour pointillé | Calendrier | « avril » |
| Annulé (dû net à 0) | Gris | Trait barré | « annulé » |
| Crédit | Bleu | Plus | « crédit 55 » |
| Famille sortie | Gris | Porte | « sortie » |
| Brouillon | Hachuré | Crayon | « brouillon » |

### Composants réutilisables

| Composant | Rôle | Utilisé dans |
| --- | --- | --- |
| AmountText | Montant en chiffres tabulaires avec unité | Tous les écrans |
| StatusPill | Pastille de statut (couleur, icône, texte) | Listes, frise, fiche |
| MonthStrip | Frise horizontale des mois de la session | Fiche famille, onglet Mois |
| MoneyKeypad | Pavé numérique sans décimale | Versement, remboursement, décaissement |
| ImpactPreview | Aperçu d’effet : date et nouveau montant | Membres, résiliation, tarif, reconduction |
| AllocationPreview | Ventilation mois par mois et crédit reporté | Versement, correction de versement |
| SimulationCard | Crédit avant, après libération, après remboursement | Remboursements, correction d’un mois |
| FamilyTile | Ligne de famille : nom, reste dû, crédit, statut | Liste, recherche, sélection de famille |
| LedgerRow | Ligne d’écriture : versement ou décaissement, statut, lien « remplace » | Caisse, onglet Argent |
| ConfirmSheet | Feuille de confirmation avec récapitulatif des conséquences | Résiliation, validation de session, restauration |

## Spécificités local-first avec Drift

La base vit sur un seul téléphone : cela simplifie les droits d’accès mais déplace trois responsabilités vers l’application (ouvrir les mois, garantir la cohérence, protéger les données).

- Ouverture des mois : pas de tâche serveur, donc le rattrapage se fait au lancement et à la reprise de l’application. Le traitement est idempotent grâce à l’unicité (adhésion, mois) du modèle ; il ne crée jamais un mois dont le 1er est dans le futur.
- Transactions : versement + imputations, ajustement + décaissement, transfert F→G et reconduction en bloc s’exécutent chacun dans une seule transaction Drift, tout ou rien.
- Cohérence : SQLite n’a pas de contrainte d’exclusion. Le non-chevauchement des barèmes, des sessions et des appartenances d’une personne est vérifié dans la même transaction que l’écriture. Les contraintes CHECK (montant > 0, entiers) et UNIQUE restent dans le schéma.
- Écrans réactifs : les listes et fiches s’abonnent à des requêtes Drift (`watch`), si bien qu’un versement met à jour la frise, le crédit et l’accueil sans rafraîchissement manuel. Les dérivés (reste dû, crédit, caisse) sont des requêtes ou des vues, jamais des colonnes.
- Sauvegarde : une base unique sur un téléphone est le principal risque du projet. L’écran Réglages propose l’export du fichier de base (partage vers Drive ou WhatsApp), un rappel hebdomadaire et la restauration.
- Horloge : toutes les dates d’effet dépendent de l’heure du téléphone, au fuseau d’Antananarivo. L’application refuse d’ouvrir un mois futur et signale un retour en arrière de la date système.
- Opérateur : `encaisse_par` et `traite_par` reprennent le nom saisi une fois dans Réglages ; un verrouillage PIN ou biométrique protège l’accès.

## Points ouverts qui touchent l’UI

Neuf points du README restent à trancher et conditionnent des écrans. Pour ne pas bloquer le design, chacun reçoit un comportement par défaut ; il sera réécrit quand la décision tombera.

| Point | Écrans concernés | Comportement par défaut dans les maquettes |
| --- | --- | --- |
| C1 Sens du lien de contre-passation | Journal, onglet Argent | Lien « remplace » affiché depuis l’écriture ressaisie |
| C2 Remboursement alors que la famille a des arriérés | A12, A13 | Autorisé, avec un avertissement visible « 2 mois d’arriérés : 80 Ar » ; à trancher |
| O1 Session de rattachement d’un vieux crédit | A12 | Session active, affichée en lecture seule |
| O2 Événement daté du 1er du mois | Aperçu d’effet | Toujours le mois suivant, écrit en clair dans l’aperçu |
| O3 Retour d’une famille sortie | A7 | Bouton masqué ; créer une nouvelle famille en attendant |
| O4 Reconduction et adhésion active unique | Assistant, liste | Badge « reconduite pour 2027 » sur les familles du brouillon |
| O5 Utilisateurs, unicité de la référence, fuseau | Réglages, A1 | Un seul opérateur ; alerte de doublon non bloquante |
| O6 Ajustement à la hausse | A16 | Non proposé |
| O7 Passage par le FIFO entre ajustement et décaissement | A13 | Transaction atomique, simulation en trois lignes |

L’étude des écrans fait aussi apparaître quatre sujets absents du README :

- La sauvegarde et la restauration de la base, indispensables pour une application locale.
- La définition du solde de caisse (versements valides − décaissements valides), utile à l’accueil et à l’écran Caisse.
- L’alerte de doublon à l’enregistrement d’un versement, rendue nécessaire par une référence de transaction non unique.
- Le choix du mois d’application d’un nouveau tarif : la règle proposée est le premier mois non ouvert.
