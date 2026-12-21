# Plan 6.2 — Sauvegarde, restauration, partage (S26, A24, A25)

Cadrage validé avec @JM (21/12) :
- Ligne Opérateur S26 = **lecture seule** « Connecté : <nom> (rôle) » ; comptes → S24 (6.4), PIN → S27 (6.3).
- Restaurer = **ConfirmSheet fort** : saisie exacte `REMPLACER` exigée, non dismissible au tap extérieur, Annuler explicite.
- CSV caisse : fichier écrit **puis feuille de partage ouverte** (share_plus) ; A24 pur lecteur.

## TDD — noyau (avant UI)

- [x] `SavegardePorte` (domaine) : `exporter()` → path, `restaurerDepuis(path)`, `derniereExport()`/`marquerExport()` ; impl Drift : **`VACUUM INTO`** (lecture à chaud sûre), jamais copier le fichier ouvert.
- [x] Test d'intégration (DoD) : famille + versements → export → restauration base neuve → `soldeFamille`, obligations, timeline identiques.
- [x] Test export concurrent aux écritures : fichier restaurable, base d'origine intacte.
- [x] `PartageRecu` : texte lisible (famille, payeur, montant, date, réf, ventilation, n°) ; test **aucun INSERT/UPDATE** (compteur de statements).

## UI S26

- [x] Écran `/plus/reglages` : ligne connecté, « Exporter maintenant », date « Sauvegarde il y a N j », « Restaurer une sauvegarde » (file_picker → ConfirmSheet fort → remplacement + redémarrage du conteneur), thème (système/clair/sombre persisté), bloc technique (dernier rattrapage, version), entrée Sécurité → 6.3, **jamais** de ligne langue MG.
- [x] Plus (S19) : la ligne Réglages n'est plus « bientôt ».
- [x] Reçu S14 : bouton « Partager » (absent si le partage échoue matériellement).

## DoD fiche

- [x] Tests verts (suite complète), analyze 0 issue.
- [x] APK arm64 : exporter puis restaurer sur appareil vierge redonne les mêmes soldes. *(APK 23.4 MB livré ; aller-retour identique prouvé en test d'intégration `sauvegarde_test.dart`.)*
- [x] Fiche 6-2 cochée + journal + tableau (17/21).
