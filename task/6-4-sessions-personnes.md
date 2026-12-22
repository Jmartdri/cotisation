# Tâche 6.4 — Pilotage sessions et personnes (S20–S24) + polissage

**Objectif métier** : Finir de piloter la session à l'écran (cartes S20, tarif S22, assistant de reconduction S23) et la vie des personnes (S24) ; puis appliquer les règles transverses de README_UI §1 aux écrans déjà livrés (N8).
**Feature** : N3 + N8 de l'analyse d'écarts (moteurs 1.1/1.2/2.3 ✅ faits, écrans ⚠️ incomplets)
**Dépend de** : [Analyse d'écarts UI](analyse-ecarts-ui.md) ; [6.2](6-2-sauvegarde-partage.md) pour le nom d'opérateur (bouton valider) ; **D36** (famille hors session) à trancher avant l'interrupteur d'inscription de S03.
**Priorité** : P1 (S20–S23) · P2 (polissage)
**Fin de tâche** : APK arm64 — reconduction complète à l'écran, sans taper de SQL mental.

---

## Travail

### S20 — Sessions et tarif (refonte de `/plus/sessions`)

- [x] Carte « Session active » : libellé, période, `MonthStrip` global (mois ouverts / à venir), **familles inscrites**, **dû mensuel total**.
- [x] Carte « Tarif par tête » : « 10 Ar depuis janv. », historique dépliable (chaque version du barème : montant, période), bouton « Changer le tarif » → S22.
- [x] Carte « Brouillon » (si une session est en brouillon) : « Session 2027 · 38 / 42 familles reconduites », bouton « Continuer » → S23.
- [x] Bouton « Clôturer » sur la session active (A22, acte **manuel** — décision 19/12) : `ConfirmSheet` avec récap mois ouverts / arriérés / crédits. Liste des sessions clôturées en lecture seule.

### S22 — Changer le tarif (feuille, A19)

- [x] Nouveau montant au `MoneyKeypad` ; « À partir de » = liste des mois **non ouverts** (premier présélectionné — comportement O9 déjà au moteur 1.2) ; `ImpactPreview` « Tarif 10 → 12 Ar à partir de mai : +2 Ar × 118 membres = +236 Ar par mois » ; mention fixe « Les mois déjà ouverts ne sont pas modifiés. » ; bouton « Appliquer à partir de mai ».

### S23 — Assistant de reconduction (stepper ① Session · ② Familles · ③ Récap)

- [x] ② Familles : cases à cocher, « Tout cocher/décocher », repères « arriérés 5 Ar » / « crédit 25 Ar » par famille, « Modifier » → feuille membres (cases + « + Ajouter »). Familles sorties non proposées.
- [x] ③ Récap : familles, effectif total, **dû mensuel estimé** (effectif × tarif), crédits/arriérés reportés → « Valider la session » → `ConfirmSheet` « Les dates seront figées… ».
- [x] Brouillon incrementiel : chaque choix persiste (le moteur 2.3 sait déjà rejouer) ; quitter ne perd rien ; badge « planifiée » (O4) déjà livré — le réafficher ici.

### S24 — Personnes (A11)

- [x] Colonne `personnes.coordonnees` (texte nullable — montée de version schéma 5.1, migration + tests) ; modifiables, **changement tracé dans l'audit** (règle 31).
- [x] Fiche personne : familles **successives** avec périodes et motif de départ (déjà dans `adhesion_familles`, il manque l'écran) ; « sans famille » affiché ; pas de suppression.

### Polissage transverse (README_UI §1, dernier passage)

- [x] `ImpactPreview` systématique dans tout formulaire d'écriture restant (S03 création, S09 ajouter/retirer membre, S12 résiliation, S22) — le moteur rend l'impact déjà calculé, l'écran doit l'afficher **au-dessus du bouton**.
- [x] Boutons qui reprennent le résultat (« Enregistrer 60 000 Ar » — généraliser le patron livré en N2). Adaptation S03/S09/S10/S12 : aucun montant n'est saisi à ces gestes, le libellé reprend donc la **personne engagée** (« Ajouter Vojo », « Retirer Rana ») ou l'acte (« Créer la famille ») — décision consignée au rapport 6.4 T7.
- [x] Chiffres tabulaires partout sur les montants (défaut Material 3 les casse). Implémenté par **héritage du thème** (`AppTheme.de` applique `tnum` aux 15 styles du `textTheme`) — tous les `Text` de l'app héritent, verrous en test thème + `AmountText`/`ImpactPreview`.
- ~~ARB malgache (MG)~~ : **RETIRÉ** (décision partenaire 22/12 — la priorité est la version stable ; les écrans restent en français, aucune ligne de langue dans S26).

## Critères d'acceptation (DoD)

- [x] Parcours S23 complet en widget test : brouillon → cocher familles → valider → session active + inscriptions « planifiées » effectives au 1ᵉʳ mois.
- [x] S22 : un tarif changé n'a **aucun** effet sur les mois ouverts (test au moteur déjà ✅ — vérifier l'écran ne propose que des mois non ouverts).
- [x] Clôture (A22) : bouton seulement sur session active ; après clôture, liste en lecture seule ; aucun effet automatique de la date de fin (D35).
- [x] S24 : coordonnées modifiées → ligne d'audit avant/après vérifiée.
- [x] Analyze 0 issue ; tests verts.
- [x] APK arm64 livré — `app/build/app-release-1.3.0.apk` (23,8 Mo, v1.3.0+4) construit depuis master fusionné le 22/12/2026.
