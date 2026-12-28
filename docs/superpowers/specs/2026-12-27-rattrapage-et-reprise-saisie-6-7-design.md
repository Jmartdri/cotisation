# Lot 6.7 — Vérité des dates, factures par personne, rattrapage, reprise de la saisie

**Date :** 27-28/12/2026 · **Prédécesseur :** lot 6.6 (`067852b`, 1.5.0+6) clos.
**Sources :** `docs/TEST-EMULATEUR-2026-12-27.md` (deux passes : 1.4.0+5 puis re-test
1.5.0+6 §5, captures `docs/screens/v2-*.png`), `RETOURS.md`, arbitrages utilisateur
27-28/12 (ce document, seul le commanditaire tranche l'argent — tout §marqué
« arbitrage » vient de lui), builder-check ×2 (points techniques intégrés, marqués
« choix contrôleur »). Le réserve du re-test v2 ① (première facture hors session sur
session entièrement passée) est **résolue par E2+E4** : date d'entrée saisie +
réconciliation facturent les mois ouverts de la session passée.

## 1. Le modèle, décidé par le commanditaire (28/12)

> **Une facture = une famille pour un mois. Une ligne de facture = une personne membre
> ce mois-là, au tarif du mois. Un versement = le paiement d'une facture. Chaque ligne a
> son statut ; le statut de la facture est calculé depuis ses lignes.** Une personne
> ajoutée avec une date passée ⇒ la ligne de ce mois est **créée**. Une personne retirée
> datée d'avant ⇒ sa ligne est **annulée**. Plus de membres ⇒ plus de lignes ⇒ la famille
> ne doit rien. Mais si la saisie dit explicitement qu'une personne a rejoint en mars,
> mars a une facture. — Commanditaire, 28/12.

Conséquences fondatrices :

1. **Jamais de réécriture.** Les lignes naissent ou s'annulent ; les montants d'origine
   et les paiements ne sont jamais modifiés. Les triggers d'immuabilité SQLite
   (`montant_due`, `effectif`, `bareme_id` sur les factures) restent **intact** : la
   vérité nouvelle vit dans les lignes, pas dans la réécriture.
2. **Dates d'effet explicites partout, la règle « au 1ᵉʳ du mois suivant » est abrogée.**
   Famille → session : date d'entrée ; personne → famille : **date de rejoindre saisie** ;
   sortie : date de sortie. Le mois de la date compte, dans les deux sens. Aucune
   qualification (fondateur ou autre) : une personne membre compte à partir du mois de sa
   date de rejoindre inclus, jusqu'au mois de sa sortie inclus — entrée et sortie le même
   mois ⇒ **une tête ce mois-là** (la règle 9 « ne compte jamais » est abrogée d'office
   par ce principe ; README mis à jour, §5 E8).
3. **Transfert F → G (arbitrage 28/12) :** le mois du transfert est payé par la
   **nouvelle famille** (l'ancienne ne compte plus la personne ce mois-là). Règle 8 du
   README ajustée en ce sens. **Le transfert se saisit au présent ou pour l'avenir :
   sa date ne peut pas être antérieure au mois courant** (« on interdit d'aller au mois
   passé » — le rattrapage ne s'applique pas aux transferts). **L'histoire est figée :**
   les transferts déjà facturés avant la mise à jour ne sont pas re-attribués — la
   conversion en lignes reconstitue chaque facture passée **telle qu'elle a été facturée**
   (choix A du 28/12, exemple Fanja validé).
4. **Mois vide déjà payé en partie (arbitrage 28/12) :** le dû est **réduit à ce qui a
   été payé** (ajustement à la baisse existant, tracé) ; si le payé dépasse le nouveau dû,
   l'excédent **redevient du crédit**. Rien n'est effacé, tout est tracé.
5. **Solidaire (inchangé, règle 9 sur le fond) :** le statut par ligne reste des
   coulisses comptables ; l'app n'affiche et ne réclame jamais une dette par personne —
   la dette est celle de la famille, statut global calculé.

## 2. Buts

1. **E1 — factures et lignes (schéma v6).** Nouvelle table `obligation_lignes` :
   `(facture_id, membre_id, montant, statut)` — une ligne active par (famille, mois,
   personne). **L'index unique exprime le maximum SQL** : partiel
   `(facture_id, membre_id) WHERE statut = 'active'` (les lignes anonymes `membre_id
   NULL` y sont multiples — NULL distincts, voulu) ; **la garde applicative est
   l'autorité** pour la paire famille-mois (SQLite ne jointe pas ; et l'index existant
   par adhésion laisse passer deux factures non annulées du même mois après
   résiliation→réinscription — E2 résout d'abord la facture du mois, réactive plutôt
   que crée). La facture (`obligation_mensuelles`) reste l'**ancrage du paiement** :
   les imputations FIFO continuent de la référencer, intouchées. **Dû** d'une famille =
   somme des lignes actives ; **payé** = imputations ; statut de facture = calculé.
   À l'ouverture d'un mois, l'automate crée la facture **et** une ligne par membre.
   Migration v6 : chaque facture existante est redécoupée en lignes (une par personne
   membre au 1ᵉʳ du mois, au tarif de la facture) ; factures ajustées : montant réparti
   déterministement (dernière ligne absorbant l'écart), chaque répartition tracée dans la
   migration. **Invariant de migration prouvé par test** : pour chaque famille, Σ dû et Σ
   payé avant = après, au centime ; toute facture dont les membres au 1ᵉʳ ne peuvent
   plus être reconstitués (effectif connu, personnes introuvables) reçoit des lignes
   « anonymes » (`membre_id NULL`, montant = part) et la migration le journalise —
   jamais d'abandon silencieux.
2. **E2 — réconciliation des lignes.** Opération de domaine
   `reconcilierLignesFamille(sessionId, familleId, depuisMois)` exécutée **dans la
   transaction** qui la déclenche (inscription famille, rattachement daté, sortie datée) :
   pour chaque mois ouvert entre `depuisMois` et aujourd'hui, aligner les lignes sur la
   vérité des périodes des membres — créer les lignes absentes (personne ajoutée datée
   d'avant ; **y compris sur une facture annulée ou inexistante** : la facture est
   réactivée/recréée si la vérité dit qu'il y a des têtes — arbitrage 28/12), annuler les
   lignes dont la personne n'était pas là ce mois-là, jamais modifier un montant ni un
   paiement. Mois sans aucune ligne active et sans paiement ⇒ facture `annulee`. Mois
   sans lignes **mais avec paiement** ⇒ réduction du dû à hauteur du payé par
   l'**ajustement à la baisse existant** (cas 4 du §1). Idempotence prouvée : rejouer la
   réconciliation, l'automate et un redémarrage n'ajoute ni n'enlève plus rien, le crédit
   n'est jamais consommé deux fois (solde relu après relance).
3. **E3 — crédit.** Après création de lignes rendant un dû, le crédit existant s'impute
   par le chemin FIFO existant (`VersementService.imputerCredit`, Dart de service,
   vérifié), exposé en version ciblée famille `imputerCreditDeFamille(familleId)` — la
   séquence `seq_fifo` est par versement (vérifié), aucune globalité à casser.
4. **E4 — dates à l'écran.** Formulaire famille et feuille « Inscrire à la session » :
   champ **date d'entrée** (défaut aujourd'hui), borné : antérieure au début de la session
   ⇒ refus **au service, chemin partagé** par les deux voies d'inscription (la feuille
   n'était gardée nulle part — correction builder-check), message nommant la borne ;
   postérieure à `dateFin` d'une session **active** : accepté (arbitrage 26/12). Ajout
   d'un membre (fiche famille) : champ **date de rejoindre**. Sortie : date de sortie si
   l'écran la collecte ; sinon aujourd'hui par défaut, sans écran inventé. **Transfert :**
   date bornée au mois courant ou après (E0 §1.3 — pas de transfert rétroactif). Les
   dates sont **verrouillées après coup** dans ce lot (redater une participation existante
   = geste à concevoir avec le retour terrain — écart connu, dit).
5. **E5 — aperçu honnête.** La carte d'aperçu annonce ce que la réconciliation va écrire,
   calculée **par la même fonction en mode lecture** : « Première facture : {mois} » et,
   si rattrapage : « Cette famille devra rattraper {n} mois ({premier}–{dernier}), total
   {montant} Ar — le crédit existant s'imputera automatiquement. » Montant **brut**
   (arbitrage « a »), lignes à effet nul exclues du compte. Le test rejoue le total
   annoncé contre la somme relue en base après écriture.
6. **E6 — écrans qui mentent → écrans qui parlent.**
   - S06 : valider sans membre choisi **dit pourquoi** (erreur inline sous le champ
     membres) ; premier test de la tâche : nom + 0 membre ⇒ message ; nom + membre ⇒
     création (close le doute du rapport émulateur, bug n° 1).
   - S02 sans session : page vivante — familles **hors session** rendues (compteur,
     recherche), bannière « Aucune session » avec actions « Créer une session » et créer
     une famille ; plus de centrage muet. Chips retard/crédit disparaissent avec la
     session.
   - Annulation du sélecteur système (export S26) : plus de verrouillage immédiat — la
     décision se prend sur le **délai écoulé** au retour au premier plan, jamais sur
     l'événement de cycle de vie (choix contrôleur : pas de porte ouverte).
   - **Après « Marquer sortie » (re-test v2 ④) : liste et fiche en désaccord** — la fiche
     dit « Sortie », mais S05 garde la famille dans « Toutes » à « à jour » et le chip
     « Sorties » reste vide. La sortie doit rendre la famille dans le chip « Sorties »
     et lui retirer les chips retard/crédit de « Toutes » ; le bandeau de sortie affiche
     **la date réelle de la sortie**, pas un 1ᵉʳ de mois décalé (artefact de l'ancienne
     convention `fin_effet = mois suivant`, tué par E0 §1.2).
   - **Remboursement de crédit sur session entièrement passée (re-test v2 ③)** : le
     décaissement daté d'aujourd'hui est refusé (« Aucune session ne couvre le … ») et
     l'opérateur est bloqué. La feuille de remboursement **propose d'office une date
     dans la session de l'adhésion** (dernier jour couvert) ; le refus garde son message
     honnête mais nomme la borne utilisable.
7. **E7 — dates en français.** `flutter_localizations` + `intl`, `MaterialApp` locale
   `fr` : sélecteurs de date en français, format `jj/MM/aaaa` indiqué (hint
   « Ex : 01/07/2025 »), saisie manuelle **remplaçant** le contenu, cause affichée si
   date invalide, `firstEntryDate` reculées (≈ 5 ans). Vérifié : formats actuels manuels
   (mois français en dur) → la locale ne les altère pas ; un test de format de mois le
   re-pinne. **Traduction malgache : hors lot** (refonte i18n à part, écart documenté).
8. **E8 — robustesse de saisie.**
   - Le formulaire en cours **survit** au verrouillage : cause établie (`GardeGlobal`
     remplace le sous-arbre routeur → State détruit). Correctif : verrou en **couche au
    -dessus** de l'arbre vivant (`Stack`/`IgnorePointer` — `GardeGlobal` est déjà au
     `builder` de `MaterialApp.router`, emplacement unique). Tests croisés exigés :
     valeurs présentes après déverrouillage **ET** arbre inatteignable porte fermée
     (aucun focus, aucune écriture possible). PIN jamais contourné.
   - Focus : taper dans un champ lui donne le focus (confirmation PIN S27,
     recherche-membre S06) ; test tap ⇒ `isFocused`. (Re-test v2 sur 1.5.0+6 : jugés OK
     sur émulateur neuf — l'exigence reste, pinnée par test, l'émulateur initial étant
     en cause possible.)
   - **Feuille « Ajouter un membre » sous le clavier (re-test v2 ② — bloquant)** :
     `showModalBottomSheet` sans `isScrollControlled` → résultats de recherche et bouton
     d'ajout inaccessibles clavier ouvert, **gestion des membres impossible**. La feuille
     doit s'élever avec le clavier (`isScrollControlled` + padding clavier) ; test :
     avec inset clavier simulé, le bouton d'ajout est visible et activable.
   - « Continuer la reconduction » reprend à l'étape atteinte si restaurable sans
     nouveau contrat ; sinon écart documenté.
9. **E9 — cohérences.** Libellé unique « Annuaire des personnes » ; écran « Changer le
   PIN » titré sur son objet ; ⚙ S20 outillé (tooltip) ; montants d'audit formatés
   « 10 000 Ar » ; chips de motif (S17) seulement sur le segment concerné ;
   Entrées/Sorties caisse avec signe (§1.2) ; reconduction ② sans famille propose
   « Créer une famille » (§1.8). **Audit (re-test v2 ⑤)** : création de famille et
   inscription à une session **laissent leur ligne d'audit** (D36 incomplet aujourd'hui) ;
   le filtre de période « Session » de l'audit rend les lignes après rattrapage (jamais
   vide quand la session porte des écritures) ; le chip « Barème » rend la ligne
   « Tarif initial » (aujourd'hui visible seulement du chip « Autre »).

## 3. Non-buts

- Reçus / SMS / relance / poste de caisse / rapports (arbitrage 26/12, inchangé).
- Traduction malgache (projet i18n à part).
- Redater une adhésion ou un rattachement existant (voir E4).
- Suppression de famille ; horodatage fin du journal (l'audit stocke des dates — autre
  lot).
- Dette par personne à l'écran : les lignes sont des coulisses ; l'affichage et le
  recouvrement restent familiaux (règle 9 sur le fond).

## 4. Contraintes

- **Migration v6 = la tâche la plus dangereuse du projet** : elle tourne sur les données
  réelles de l'opérateur. Exigences : tests rejouant les configurations réelles (facture
  soldée, partielle, annulée, ajustée, mois sans têtes) ; invariant Σ dû / Σ payé avant =
  après par famille, au centime ; l'app refuse de démarrer sur une migration échouée
  (comportement drift existant) ; la doc d'installation rappelle l'export de sauvegarde
  avant installation. **Translation historique des `fin_effet` (choix contrôleur,
  builder-check R3)** : toute période clôturée non vide est réécrite vers la convention
  neuve (`fin_effet = 1ᵉʳ du mois de sortie`, lecture inclusive) de manière à rendre
  **exactement les mêmes effectifs passés** ; les périodes vides de l'ancienne règle 9
  (« n'ont jamais compté ») reçoivent un marqueur explicite et **ne génèrent jamais de
  ligne** — jamais d'argent rétroactif accidentel sur données anciennes. La
  reconstitution des lignes des transferts passés suit la **convention ancienne**
  (histoire figée, §1.3 choix A), la règle neuve ne vaut que pour l'avenir.
- Suite verte à chaque tâche, compteur **monotone** (base 641). Tests hérités adaptés
  **un par un justifiés** : ils portent les règles abrogées (mois suivant, borne
  exclusive de sortie, règle 9 entrée+sortie même mois, transfert à borne partagée) et
  vivent dans `famille_service_test`, `periode_effet_test`, `membership_service_test`,
  `membres_s08_s10_test`, `polissage_64_test`, `famille_form_apercu_66_test`,
  `inscription_effet_66_test`, `famille_service_fakes` (liste à compléter en tâche — le
  builder-check a prouvé qu'elle n'est jamais exhaustive d'avance).
- Règle 31 : toute écriture tracée dans la transaction de son effet ; réconciliation
  résumée en **une ligne d'audit** (« Réconciliation {famille} : {n} lignes créées,
  {m} annulées ({premier}–{dernier}) », auteur opérateur).
- Aucun versement ni imputation jamais modifié ni supprimé ; aucun montant de facture ou
  de ligne jamais modifié (triggers intacts) ; statut seul peut bouger (déjà le cas en
  production).
- Doublons impossibles : une seule ligne active par (famille, mois, personne) — garde
  applicatif **plus** index, test famille résiliée puis réinscrite dans la même session.
- La **transaction est une** : erreur injectée dans la réconciliation ⇒ l'écriture qui la
  déclenche est annulée, zéro ligne orpheline (test d'injection).
- Chiffres affichés = lectures SQL ; loading → `SizedBox.shrink` dans les widgets testés.
- UI 100 % française via `AppTexts` ; pièges fake-async connus ; aucun artefact
  `pub get` / `generated_plugin_registrant.*` / `pubspec.lock` commité.
- `README.md` (source du métier) réécrit sur les règles 5/6/7/8/9 dans le commit final de
  docs, au texte des arbitrages §1 — c'est le commanditaire qui modifie le README, pas le
  code.
- APK fin de lot : `1.6.0+7`, arm64, `app-release-1.6.0.apk`.

## 5. Le comment, par décision

- **Lecture des montants.** La source du **dû net** devient « Σ lignes actives − Σ
  ajustements valides de la facture », posée au niveau SQL/mapper aux points de bascule
  recensés (vue `obligation_detail`, ~10 lectures drift `database.dart`,
  `ciblesDeFamille`, `obligationAjustable`, getters `montantDuNet`/`resteDu`) — les
  écrans consomment ces lectures centralisées et ne bougent pas (vérifié R3 : reçu et
  CSV n'impriment que du payé). **Chaque `customSelect` modifié doit ajouter la table
  des lignes à son `readsFrom`**, sinon les écrans ne se rafraîchissent plus. Le
  **statut de la facture reste stocké** et recalculé à chaque écriture de
  ligne/lettre/ajustement (pas de rendu par vue — sinon une vingtaine de filtres
  `statut` du FIFO et des lectures sont à retoucher). Les cartes prévisionnelles
  S20/S01 (effectif × barème, sans lecture des factures) **divergeront volontairement**
  sur les mois rattrapés : non-réécriture ≠ identité, écart documenté.
- **Périodes et comparaisons (choix contrôleur, validé par le modèle §1.2).**
  `debutEffet = premierDuMois(date)` partout (famille comme membre) ; `finEffet =
  premierDuMois(date de sortie)` avec comparaison d'effectif **inclusive**
  (`premier ≤ finEffet` : le mois de sortie compte) — usines de clôture (`_clorePourSorte`,
  `AdhesionFamille.cloturer`, SQL `adhesionsCouvrantMois`) alignées sur cette convention,
  stricticités corrigées. Transfert : `finEffet` F au 1ᵉʳ du mois du transfert **exclu du
  décompte F** (la ligne du mois va chez G) — mécanique exacte à la tâche, pin : le mois
  du transfert n'a de lignes que chez G.
- **Garde réentrée (choix contrôleur, builder-check G) :** refuser une date de rejoindre
  dont le mois chevauche une période déjà portée par la **même personne dans la même
  famille** (message nommant le mois en conflit) — sinon double ligne active violant le
  §4, et entrée+sortie+réentrée le même mois doit rester impossible sans erreur opaque.
- **Réconciliation nue (contrainte R3).** `reconcilierLignesFamille` est une fonction
  **sans sa propre transaction**, appelée dans la transaction du déclencheur — les
  appels en service l'exigent déjà (« pas de transactions imbriquées ») ; `effectifAu`
  reçoit une variante rendant les `personne_id` (l'ouverture crée une ligne par tête,
  pas un compte). L'audit d'ouverture (« n cotisations ») reste une ligne Dart comptant
  les factures : la ligne de facture **n'émet pas d'audit propre**.
- **Trop-payé (cas 4) = mécanismes existants.** La réconciliation termine toujours par
  l'ajustement à la baisse résiduel (cas 4 §1) : l'invariant `montant_payé ≤ Σ lignes −
  ajustements` est vrai **à chaque commit**, `ObligationMensuelle.avecPaiement` ne peut
  jamais lever, et l'excédent repart en crédit par `planifierLiberation`/
  `replayFifo` existants — aucun type de statut exotique. Les triggers protègent
  montant/`montant_due`/`effectif`/`bareme_id`, **pas** `montant_paye` ni les statuts
  (déjà modifiés en production).
- **E5 provider :** `apercuRattrapageProvider = FutureProvider.family` sur le mode lecture
  de la réconciliation ; une requête tarif par mois (≤ 12), pas de N+1 UI.
- **E8 verrou :** le mécanisme exact (Overlay vs Stack) est laissé au constructeur ; les
  deux tests (survie + inatteignabilité) décident. Écritures « en vol » au verrouillage :
  hors sol (transactions Drift courtes commitées avant tout événement de cycle de vie).
- **Ce qui reste au constructeur :** découpage des tâches et commits, noms de tests
  (préfixe `67`), mécanique du remplacement de saisie du date-picker, lieu exact du champ
  date dans la feuille d'ajout de membre, stratégie de répartition des factures ajustées
  en migration (toutes contraintes par l'invariant centime).

## 6. Focus de revue (preuves exigées)

1. **Migration** : invariant centime par famille sur chaque configuration réelle ;
   factures anonymement recomposées journalisées ; ré-exécution idempotente (v6 déjà
   appliquée ⇒ plus rien ne bouge) ; **aucun effectif rétroactif** : les périodes vides
   marqueur « jamais compté » ne génèrent aucune ligne, et les transferts passés
   restent dans le camp où ils ont été facturés (choix A).
2. **Idempotence triple** : réconciliation rejouée + passe d'automate + redémarrage ⇒
   rien de plus écrit, crédit consommé une fois (solde relu).
3. **Crédit** : famille crédit 8 000 Ar, rattrapage 3 × 5 000 ⇒ FIFO chronologique,
   résiduel exact, trace unique.
4. **Doublons** : (famille, mois, personne) actif unique malgré résiliation→réinscription
   et annulation→recréation (le §1 permet la recréation après annulation : ping-pong
   impossible, l'automate ne regarde jamais un mois ouvert, vérifié).
5. **Transaction une** : erreur injectée ⇒ rien écrit (ni participation, ni ligne).
6. **Aperçu = vérité** : total annoncé (avec effectifs, hors lignes nulles) = somme relue
   en base, même test.
7. **Sécurité** : PIN jamais contourné ; arbre préservé inatteignable porte fermée ;
   retour d'export jugé sur délai écoulé.
8. **Non-régressions métier** : transfert (à la nouvelle borne), solidarité, caisse,
   reçus de prêt, reconduction, audit — tout le reste de la suite passe sans adaptation
   hors liste §4.
