# Analyse d'écarts — app existante vs spec UI/UX (20/12/2026)

> **Statut 20/12/2026 soir** : N1 coque livré (`184ed8a`), **N2 encaisser livré**
> (`7ad3a23`) : S13 complet (famille, pavé, suggestions, ventilation live, alerte
> doublon, D38 verrouillé au service), S14 reçu figé, FAB « + Versement » sur
> Accueil/Caisse. Les lignes S13–S14/X6 ci-dessous datent de l'analyse initiale.
> Reste : 4.2 contre-passation (S15/S16), S17 solde réel (D37), S07, S26.

Sources : `Cotisation Familiale informations, actions et flux UI UX.md` (G/A/F),
`README_UI.md` (S01–S27), confrontés au code de `app/` et aux décisions du
journal (task/README.md).

## 1. Ce qui est aligné (le moteur est dans le vrai)

| Exigence des docs | État dans l'app |
| --- | --- |
| Ouverture de mois idempotente, jamais de mois futur, rattrapage au lancement | ✅ `ouverture_mois_service` + hook démarrage/changement de session + rattrapage après validation |
| Toutes les écritures métier en services de domaine, transaction unique | ✅ D19/D32, triggers de protection |
| Barème versionné, mois ouverts jamais réécrits, tarif = prérequis | ✅ 1.2 + arbitrage 19/12 (champ montant à la validation) |
| Reconduction O4 (planifiée → bascule au 1ᵉʳ), une inscription active | ✅ 2.3 |
| MonthStrip « à venir » gris, mois annulé, statuts | partiels — voir §3 |
| Dérivés jamais stockés (crédit, reste dû) : requêtes Drift `watch` | ✅ flux Riverpod sur `watch()` |
| Journal d'audit | ✅ table `journal_audits` (écran S25 absent) |
| Tables présentes pour tout le G4 : versements, imputations, décaissements, bénéficiaires, ajustements | ✅ schéma complet — le retard est écran, pas modèle |
| Membre : effet au 1ᵉʳ du mois suivant, aucun mouvement d'argent au transfert | ✅ 2.2 |

## 2. Conflits à trancher (docs ↔ décisions prises)

| # | Conflit | Analyse | Proposition |
| --- | --- | --- | --- |
| X1 | **A22/S20 : « clôture automatique à la date de fin »** | Contredit l'arbitrage utilisateur 19/12 (« brouillon → active → cloture » uniquement manuel, saisie des anciennes données). Docs écrits le 19/12 aussi, apparemment avant l'arbitrage. | **La décision utilisateur gagne** ; réécrire A22 et S20 des deux docs en « clôture manuelle ». |
| X2 | **S03 : interrupteur « Inscrire à la session active »** | Le doc tranche la feature en attente « famille hors session » : une famille est créable sans adhésion (interrupteur décochable). | Considérer comme **go** ; implémenter tel quel (famille hors cotisation + adhésion différée). |
| X3 | « Les actions destructrices n'existent pas » | Notre suppression de brouillon (19/12) est physique. Les docs ne parlent jamais de supprimer un brouillon ; le brouillon n'a pas de compte à tenir. | Compatible (pas de compte = pas de contre-passation possible). Formaliser la dérogation dans les docs. |
| X4 | Navigation : docs imposent **Accueil · Familles · Caisse · Plus** + FAB « + Versement » | L'app a **Sessions · Familles · Mois**, sans accueil ni caisse, sans FAB. | Réorganisation majeure à programmer (§4, étape N1). L'écran « Mois » actuel devient la bannière S01 + le détail S20. |
| X5 | O3 « Réactiver famille sortie : masqué » | Déjà notre comportement. | Aligné, rien à faire. |
| X6 | S13 : date de versement future refusée ; alerte doublon non bloquante | Non implémenté (4.1 portait sur le moteur). | À intégrer à la tâche 4.4 (écran S13). |

## 3. Écarts par écran (couverture S01–S27)

| Écran | État | Écart principal |
| --- | --- | --- |
| S01 Accueil | ❌ absent | Bloc « mois en cours » (dû/encaissé/taux), en retard, crédits en attente, bannière d'ouverture (→ remplace l'onglet Mois actuel) |
| S02 Liste familles | ⚠️ partiel | Recherche sur membres aussi, chips Toutes/En retard/Avec crédit/Sorties, FamilyTile à 3 chiffres, badge « reconduite pour 2027 » |
| S03 Nouvelle famille | ⚠️ partiel | Membre(s) à la création, interrupteur inscription (X2), ImpactPreview |
| S04 Fiche famille | ⚠️ partiel | En-tête 3 chiffres + MonthStrip + barre d'actions + onglets Mois/Membres/Argent (actuellement : obligations seules) |
| S05–S06 Mois + détail | ⚠️ partiel | Vue « mois à venir », calcul dépliable (effectif figé × tarif), « payé par » |
| S07 Corriger/rembourser | ❌ absent | = tâche 4.3 (moteur `replayFifo` prêt), à construire avec SimulationCard |
| S08–S10 Membres | ⚠️ partiel | ImpactPreview systématique, double aperçu transfert, dernier membre → résiliation |
| S11 Argent + S15–S16 | ❌ absent | LedgerRow, annulation/ressaisie (4.2), feuille de refus solde négatif |
| S12 Résilier | ⚠️ partiel | 3 cartes de conséquences calculées en direct + ConfirmSheet |
| S13–S14 Versement + reçu | ❌ absent | **Le flux le plus fréquent (F1) n'a pas d'écran** — moteur 4.1 prêt ; MoneyKeypad, AllocationPreview, suggestions, alerte doublon |
| S17 Caisse | ❌ absent | = tâche 4.4 ; solde = versements valides − décaissements valides |
| S18 Décaissement | ❌ absent | = tâche 4.2 |
| S19 Plus | ❌ absent | Conteneur Sessions/Personnes/Journal/Réglages |
| S20–S23 Sessions/tarif/reconduction | ⚠️ partiels | Cartes S20 (active + tarif + brouillon), S22 en feuille avec mois non ouverts, S23 stepper 3 étapes avec récap chiffré |
| S24 Personnes | ⚠️ partiel | Annuaire existe ; fiches successives + coordonnées modifiables manquent |
| S25 Journal audit | ❌ absent | Table prête ; écran filtres + avant/après |
| S26 Réglages/sauvegarde | ❌ absent | **Risque n°1 du local-first** : export/restauration du fichier Drift, nom opérateur, thème |
| S27 Verrouillage | ❌ absent | PIN/biométrie (`local_auth`), rattrapage après déverrouillage |

## 4. Composants partagés à créer (README_UI §1.5)

Existent : `AmountText`, `StatusChip` (≈ StatusPill), `EmptyState`, `SectionCard`.
Manquent : `MonthStrip`, `MoneyKeypad`, `ImpactPreview`, `AllocationPreview`,
`SimulationCard`, `FamilyTile`, `LedgerRow`, `ConfirmSheet`, `PersonPicker`.
Règles transverses non appliquées : bouton qui reprend le résultat
(« Enregistrer 60 Ar »), aperçu au-dessus du bouton dans **tout** formulaire
d'écriture, chiffres tabulaires 36 sp pour le montant héros.

## 5. Ordre de réalisation proposé

Suit README_UI §6 en l'adaptant à l'avancement (moteurs 1–3 + 4.1 faits) :

1. **N1 — coque** : NavigationBar Accueil·Familles·Caisse·Plus (StatefulShellRoute),
   FAB « + Versement », écran S19 Plus. L'onglet Mois fusionne dans la bannière S01.
2. **N2 — encaisser** (valeur maximale, F1) : S13 + S14 + S15 volet versement,
   MoneyKeypad + AllocationPreview, alerte doublon, refus date future. → complète 4.4.
3. **N3 — fiche famille S04** telle que spec : 3 chiffres, MonthStrip, onglets.
4. **N4 — argent sortant** : 4.2 (S18, S15 annulations, S16 refus guidé).
5. **N5 — correction** : 4.3 (S07 avec SimulationCard, A3 mode `?corrige=`).
6. **N6 — accueil S01 complet** : blocs encaissé/retards/crédits en attente.
7. **N7 — sauvegarde S26** en priorité (risque données), puis S25 journal, S27 PIN.
   → fiches [6.2 Sauvegarde & partage](6-2-sauvegarde-partage.md) (inclut **A24**
   partage du reçu, oublié ici à la rédaction) et [6.3 Audit & verrou](6-3-audit-verrou.md).
8. **N8 — polissage** : ImpactPreview partout, libellés de boutons-résultat,
   ARB malgache *(retiré 22/12 — priorité version stable, cf. fiche 6.4)*,
   transitions partagées, animations.
   → absorbé par [6.4 Sessions & personnes](6-4-sessions-personnes.md) (polissage
   en dernière section) ; **N3** → [6.5 Familles spec](6-5-familles-conformite-spec.md) ;
   **N6** → [6.1 Accueil complet](6-1-accueil-complet.md) ; S20–S24 → 6.4.

> **Mise à jour 20/12 (audit de couverture)** : N1 et N2 sont livrés (`184ed8a`,
> `7ad3a23`). Chaque N restant a désormais une fiche de tâche : N3→6.5, N4/N5→4.2/4.3/4.4
> (existantes), N6→6.1, N7→6.2+6.3, N8→6.4. A24 (partage) et S20–S24, qui n'étaient
> assignés à personne, sont couverts par 6.2 et 6.4.

## 6. Décisions à prendre avant de coder N1/N2

- **D35** ✅ tranchée 20/12 : l'arbitrage 19/12 (clôture 100 % manuelle) bat A22 ;
  les deux docs ont été réécrits en ce sens.
- **D36** ✅ tranchée 20/12 (avec @JM) : famille hors session = statut ATTENDUE
  conservé, interrupteur d'inscription de S03 présent mais **désactivé** avec
  explication ; la réintégration passe par la reconduction (6.5).
- **D37** ✅ tranchée 20/12 (avec @JM) : solde de caisse = **Σ versements
  valides − Σ décaissements valides**, toutes familles confondues, depuis
  l'origine. Les secours/entraide/autre réduisent bien le solde (ils sortent
  de la caisse sans toucher au crédit famille).
- **D38** ✅ tranchée et codée 20/12 : refus au service `encaisser` avant toute
  écriture quand la date dépasse aujourd'hui (jour civil) ; la veille et le
  jour même restent admis (backfill).

## 7. Prochaine étape retenue (20/12)

**N1 coque** (NavigationBar Accueil·Familles·Caisse·Plus + FAB « + Versement » +
écran Plus) **puis N2 encaisser** (S13/S14/S15 volet versement).

**Fait 20/12** : N1 (`184ed8a`) et N2 (`7ad3a23`) livrés. Prochain au choix :
4.2 contre-passation (S15/S16, `replayFifo` prêt), S17 solde réel (D37), S07.
