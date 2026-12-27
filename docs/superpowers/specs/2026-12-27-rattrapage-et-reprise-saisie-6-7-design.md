# Lot 6.7 — Dates d'effet explicites, rattrapage de facturation, reprise de la saisie

**Date :** 27/12/2026 · **Prédécesseur :** lot 6.6 (`067852b`, 1.5.0+6) clos.
**Sources :** `docs/TEST-EMULATEUR-2026-12-27.md` (test émulateur 1.4.0+5, trié à HEAD),
`RETOURS.md`, arbitrages utilisateur 27/12 (ce document), builder-check 27/12 (corrections
intégrées, marquées « choix contrôleur »).

## 1. Pourquoi

L'évaluation du 27/12 sur émulateur confirme que le moteur de session tient (validation
rétroactive → 12 mois ouverts, tarif couvrant, accueil bavard) mais que le **peuplement**
échoue : impossible d'inscrire une famille rétroactivement, aucun moyen de dater une
arrivée de membre, et plusieurs écrans se taisent ou perdent le travail de l'opérateur.

Le besoin racine, dit par l'opérateur (27/12) : reconstituer l'année passée, avec la
vérité des dates. D'où la règle fondatrice de ce lot, qui **remplace** les règles 5/6/7 du
README dans le modèle des effets (le README sera mis à jour, §5 E0) :

> **Toute participation a une date d'effet explicite saisie par l'opérateur.** Famille →
> session : date d'entrée ; personne → famille : date de rejoindre ; sortie : date de
> sortie. Le mois de la date compte. Il n'existe plus AUCUNE règle « au 1ᵉʳ du mois
> suivant » et aucune qualification (fondateur ou autre) : une personne membre d'une
> famille inscrite compte dans les échéances à partir du mois de sa date de rejoindre
> inclus, jusqu'au mois de sa sortie inclus.

## 2. Buts

1. **E0 — modèle d'effet unique.** Une adhésion de famille et chaque rattachement de
   membre portent une date explicite (défaut : aujourd'hui, modifiable à la saisie).
   Effectif d'un mois M pour une famille = personnes dont
   `mois(rejoindre) ≤ M ≤ mois(sortir)` (sortie absente = toujours là). Le mois de
   l'événement compte, dans les deux sens : entrée le 15/07/2025 → compte en juillet ;
   sortie le 20/01/2026 → compte jusqu'en janvier inclus.
2. **E1 — réconciliation de facturation.** Une seule opération de domaine,
   `reconcilierFacturationFamille(sessionId, familleId, depuisMois)`, exécutée **dans la
   même transaction** que l'écriture qui la déclenche (inscription de famille, ajout de
   membre daté, sortie datée) : pour chaque **mois ouvert** de la session entre
   `depuisMois` et aujourd'hui, la base est alignée sur la vérité des têtes —
   obligation **créée** si absente et effectif > 0 (au tarif couvrant le 1ᵉʳ du mois :
   `appliquantAu` sinon tarif actif, règle T2/6.6), obligation **re-tarifée**
   (`effectif` et `montantDuNet` ajustés au tarif du mois) si l'effectif vrai a changé,
   obligation **annulée** si l'effectif vrai est tombé à 0 et qu'aucun paiement ne l'a
   touchée. **Les versements et imputations ne sont jamais modifiés** : seul le dû change,
   le statut se recalcule (une obligation soldée peut redevenir partielle — c'est la
   vérité, pas une réécriture de l'argent). Une réconciliation sur des données déjà
   justes n'écrit rien (idempotence prouvée par test : rejouer la réconciliation, la
   passe, et l'automate ne crée ni ne change jamais rien de plus).
3. **E2 — crédit imputé.** Après création ou re-tarifage, le crédit existant de la
   famille s'impute par le **chemin FIFO existant** (`VersementService.imputerCredit`,
   déclencheur b en Dart de service — pas un trigger SQL, vérifié), ciblé sur la famille
   rattrapée via une extraction `imputerCreditDeFamille(familleId)` à sémantique
   identique. L'automate du démarrage suivant ne consomme jamais deux fois (pin : solde
   après relance).
4. **E3 — dates d'entrée et de rejoindre à l'écran.**
   - Formulaire famille (S06) et feuille « Inscrire à la session » : champ **date
     d'entrée** (défaut aujourd'hui), borné à la session — antérieure au début → refus
     **au service, partagé par les deux chemins** (le garde `_sessionValide` actuel ne
     couvre que `creerFamille` ; la feuille n'était gardée nulle part — correction du
     builder-check), avec la borne affichée inline (§1.7). Postérieure à `dateFin` d'une
     session **active** : accepté (arbitrage 26/12). Les membres de création reçoivent
     cette même date.
   - Ajout d'un membre à une famille (fiche famille) : champ **date de rejoindre**
     (défaut aujourd'hui), idem pour la sortie (date de sortie à l'enregistrement de la
     sortie si l'écran existe en saisie ; sinon la date d'aujourd'hui reste valeur par
     défaut — pas d'écran nouveau inventé).
   - La date saisie est **verrouillée après coup** : ce lot ne permet pas de redater une
     adhésion ou un rattachement existant (geste de correction à concevoir avec le
     retour terrain — écart connu, dit).
5. **E4 — aperçu honnête.** La carte d'aperçu (création avec inscription, feuille
   d'inscription) annonce ce que la réconciliation va écrire, **calculé par la même
   fonction en mode lecture** (pas de formule recopiée) : « Première facture : {mois} »
   et, si rattrapage/re-tarifage : « Cette famille devra rattraper {n} mois
   ({premier}–{dernier}), total {montant} Ar — le crédit existant s'imputera
   automatiquement. » (montant **brut**, decision utilisateur « a » ; total = Σ tarif du
   mois × effectif du mois ; les mois à effectif nul sont exclus du compte, comme à
   l'ouverture). Le test rejoue le total annoncé contre la somme relue en base.
6. **E5 — écrans qui mentent → écrans qui parlent.**
   - S06 : valider sans aucun membre choisi **dit pourquoi** (erreur inline sous le champ
     membres). Le premier test de la tâche rejoue nom + 0 membre (message) puis nom +
     membre (création) — il clos aussi le doute du rapport émulateur sur son bug n° 1.
   - S02 sans session active : la page reste vivante — les familles **hors session**
     rendues (population réelle, compteur, recherche), bannière « Aucune session » avec
     les actions « Créer une session » et création de famille ; plus de centrage muet
     qui cache les familles existantes. Les chips retard/crédit disparaissent avec la
     session.
   - L'annulation du sélecteur système (export S26) ne déclenche plus le verrouillage
     immédiat : au retour au premier plan, la décision se prend sur le **délai écoulé**,
     jamais sur l'événement de cycle de vie (choix contrôleur — pas de porte ouverte).
7. **E6 — dates en français.** `flutter_localizations` + `intl`, `MaterialApp` en locale
   `fr` : sélecteurs de date en français, format `jj/MM/aaaa` **indiqué** (hint
   « Ex : 01/07/2025 »), la saisie manuelle **remplace** le contenu au lieu de
   l'additionner, bouton désactivé avec la **cause affichée** si date invalide,
   `firstEntryDate` reculées (≈ 5 ans). Vérifié : zéro `intl` dans `lib/`, formats
   manuels en dur → la locale ne peut pas altérer `AppFormats`/journal ; à re-pinner
   quand même (test de format d'un mois). **La traduction malgache reste hors lot**
   (refonte i18n complète — écart connu documenté).
8. **E7 — robustesse de saisie.**
   - Le formulaire en cours de saisie **survit** au verrouillage : cause établie par le
     builder-check (`GardeGlobal` remplace tout le sous-arbre routeur par la page de
     verrou → State détruit). Correctif retenu (choix contrôleur) : monter le verrou
     **par-dessus** l'arbre vivant (`Offstage`/`IgnorePointer` + absorbeur, ou couche
     au-dessus du router) — l'arbre sous-jacent reste monté mais **totalement
     inatteignable** : le test pinnent les deux (valeurs présentes après déverrouillage
     ET aucun champ joignable porte fermée). Le PIN n'est jamais contourné.
   - Focus : taper dans un champ lui donne le focus (confirmation PIN S27,
     recherche-membre S06) — `FocusNode` explicites ; test widget tap → `isFocused`.
   - « Continuer la reconduction » reprend à l'étape atteinte si restaurable sans
     nouveau contrat ; sinon écart documenté.
9. **E8 — cohérences.** Libellé unique « Annuaire des personnes » (menu + écran) ;
   l'écran « Changer le PIN » est titré sur son objet ; ⚙ S20 a un tooltip ; montants
   d'audit formatés « 10 000 Ar » ; chips de motif (S17) seulement sur le segment
   concerné ; Entrées/Sorties caisse avec signe (§1.2) ; l'étape ② de la reconduction
   sans famille propose « Créer une famille » (§1.8).

## 3. Non-buts

- **Reçus / SMS / relance / poste de caisse / rapports** : hors produit (arbitrage 26/12).
- **Traduction malgache** : projet i18n à part (seule la locale `fr` est posée ici).
- **Redater une adhésion ou un rattachement existant** : non (voir E3).
- **Suppression de famille** : non demandée, non faite.
- **Horodatage fin du journal** (l'audit stocke des dates, pas des heures) : autre lot.
- Pas de migration de schéma attendue (v5 couvre : dates et statuts existent) ; si la
  réconciliation révèle un besoin de colonne, la tâche qui le découvre s'arrête et le
  remonte au contrôleur au lieu d'ajouter une migration en douce.

## 4. Contraintes

- Suite verte à chaque tâche, compteur **monotone** (base 641) ; assertions héritées
  adaptées **une par une justifiées** (tout test qui pinnait « mois suivant » pour une
  inscription de famille ou un ajout de membre porte la règle remplacée E0 — ils
  concernent `famille_service_test`, `polissage_64`, `inscription_effet_66`, les tests
  membres S08-S10, et seront listés dans le rapport de tâche).
- Règle 31 : écritures tracées dans la transaction de leur effet (la réconciliation et
  son audit résument en **une ligne** : « Réconciliation {famille} : {n} échéances créées,
  {m} re-tarifées ({premier}–{dernier}) », auteur opérateur).
- Aucun versement/imputation jamais modifié ni supprimé ; statut des obligations
  recalculé depuis dû/payé. Les obligations `annulee` restent telles quelles et ne sont
  jamais re-créées par une réconciliation (clé applicative **(famille, mois)** :
  l'index unique existant est par adhésion, il ne protège pas la paire — le garde
  applicatif est obligatoire, avec test famille **résiliée puis réinscrite** dans la
  même session : pas de doublon sur les mois déjà portés par l'ancienne adhésion).
- Chiffres affichés = lectures SQL ; loading → `SizedBox.shrink` dans les widgets testés.
- UI 100 % française, libellés dans `AppTexts` ; pièges fake-async (semis dans le corps
  du test, coque déverrouillée, `runAsync` pour relectures, registrants hors commits) ;
  aucun artefact `pub get` / `generated_plugin_registrant.*` / `pubspec.lock` commité.
- La **transaction est une** : preuve par test d'injection d'erreur — si la
  réconciliation échoue (erreur forcée en test), l'inscription de famille est annulée
  aussi, aucune échéance orpheline en base.
- APK fin de lot : `1.6.0+7`, arm64, `app-release-1.6.0.apk`.

## 5. Le comment, par décision

- **E0 — formule.** `FamilleService._inscrire` : `debutEffet = premierDuMois(dateDebut)`
  (remplace `moisSuivant` de T3/6.6 — D1quater est **abrogée**). `AdhesionFamille.entree`
  et l'ajout de membre à la création : effet = date de la participation (le membre de
  création porte la date d'entrée de la famille). L'ajout ultérieur passe par
  `membership_service` : la date de rejoindre saisie devient `debutEffet` (la formule
  `max(1ᵉʳ du mois suivant, premier non ouvert)` de `_moisEffet` est supprimée pour ce
  chemin). Les sorties : `finEffet` au 1ᵉʳ du mois de sortie **et** l'effectif du mois de
  sortie compte (la borne est inclusive — attention aux comparaisons strictes dans
  `effectifAu`, à vérifier et pinner). Les chemins non concernés et vérifiés indépendants
  par le builder-check : reconduction (`AdhesionCotisation.inscrire` direct), clôture de
  sortie (`_clorePourSortie`).
- **E1 — où vit la réconciliation.** `facturation_famille_service.dart` (nouveau service
  de domaine) avec mode sec (`apercu`) et mode écriture (`appliquer`) partageant le même
  calcul par mois ; appelé par `creerFamille` (avec inscription),
  `inscrireFamilleDansSession`, ajout/sortie de membre datés, dans la transaction de
  l'appelant. L'ouverture de mois (`ouverture_mois_service`) reste ce qu'elle est (crée
  les obligations à l'ouverture) — la réconciliation n'ouvre jamais un mois.
- **E1 — re-tarifage.** Seuls `effectif` et `montantDuNet` bougent, au tarif couvrant le
  mois ; l'audit résume ; `statut` recalculé (dû vs payé). Reprise du crédit : le
  re-tarifage vers le haut rend une partie → `E2` impute ; vers le bas, un trop-imputé
  ne se « désimpute » pas (le FIFO est historique) — le solde de crédit/redû se corrige
  par les écritures d'ajustement existantes de la caisse, hors mécanisme automatique.
  Cas rare, documenté, un test d'illustration suffit.
- **E3 — garde partagé.** Le refus « entrée antérieure au début de la session » vit dans
  une fonction de garde appelée par **les deux** chemins d'inscription (`creerFamille`,
  `inscrireFamilleDansSession`), erreur typée, message nommant la borne.
- **E4 — provider.** `apercuRattrapageProvider = FutureProvider.family` sur
  `(sessionId, familleId?, effet)` → rendu du mode sec. Une requête tarif par mois
  (≤ 12 mois), pas de N+1 côté UI.
- **E7 — verrou.** Le sous-arbre applicatif sous le verrou reste monté mais hors
  interaction ; `GardeGlobal` affiche la page de verrou en couche supérieure. Test
  croisé exigé : porte fermée = tap sur les champs préservés sans aucun effet (pas de
  focus clavier, pas d'écriture possible).
- **README.md** : règles 5/6/7 réécrites au texte du §1 (dates explicites, mois de
  l'événement compté, réconciliation autorisée sur mois ouverts **sur demande explicite
  datée**, jamais de modification silencieuse) dans le commit final de docs — le README
  reste la source du métier, c'est l'arbitrage utilisateur du 27/12 qui le modifie, pas
  le code.

## 6. Ce qui reste au constructeur

- Découpage des tâches et de leurs commits, noms des fichiers de test (préfixe `67`).
- Mécanique exacte de la couche de verrouillage (Overlay vs Offstage) — les deux tests
  (survie + inatteignabilité) décident.
- Comment obtenir le remplacement (et non l'append) de la saisie manuelle du date-picker
  (controller + parse, ou mode saisie alternative).
- Le lieu exact du champ date de rejoindre dans la fiche famille (feuille d'ajout de
  membre existante) — l'aperçu et la réconciliation s'en moquent.

## 7. Focus de revue (ce qui prouvera que le lot tient)

1. **Idempotence triple** : réconciliation rejouée + passe d'automate + redémarrage ne
   créent ni ne modifient plus rien (et le crédit n'est pas consommé deux fois — solde
   relu après relance).
2. **Crédit** : famille crédit 8 000 Ar, rattrapage 3 × 5 000 ⇒ imputation chronologique
   FIFO, résiduel dû exact, trace d'imputation unique.
3. **E0 ne casse rien d'autre** : les tests reconduction, transfert F→G, règle 12
   (solidarité) restent verts tels quels ; seuls les tests nommés en §4 sont adaptés,
   justifiés un par un.
4. **Transaction une** : erreur injectée dans la réconciliation ⇒ inscription annulée,
   zéro obligation orpheline.
5. **Aperçu = vérité** : total annoncé (avec effectifs) = somme relue en base après
   écriture, dans le même test.
6. **Sécurité** : PIN jamais contourné ; arbre préservé mais inatteignable porte fermée ;
   retour d'export jugé sur délai écoulé.
7. **Doublons** : famille résiliée puis réinscrite dans la même session ⇒ aucun mois
   porteur de deux obligations actives (garde applicatif famille-mois).
