# Tâche 2.4 — UI Familles & Membres

**Objectif métier** : Vivre l'annuaire et la cotisation solidaire à l'écran : qui est là, qui entre, qui part, vers quelle famille.
**Feature** : F2 — Familles & Membres (tranche UI ; moteurs 2.1/2.2/2.3 ✅ à leur livraison)
**Dépend de** : [1.3 UI Sessions & Barème](1-3-ui-sessions-bareme.md), [2.2 Mouvements](2-2-membres-mouvements.md), [2.3 Reconduction](2-3-reconduction.md)
**Priorité** : P0
**Fin de tâche** : APK arm64 avec annuaire, familles et mouvements pilotables à l'écran.

---

## Écrans Annuaire & Familles (moteur 2.1)

- [ ] `familles_list_screen.dart` : SearchBar familles + solde coloré ; accès annuaire personnes (recherche, création `creerPersonne`)
- [ ] `famille_create_screen.dart` : nom + sélection membres existants (autocomplete) ou création à la volée ; date d'entrée ; erreurs garde (règle 10, D10) en ligne
- [ ] `famille_detail_screen.dart` : header (nom, statut, crédit) + Membres (qui compte ce mois, dates d'effet) + historique adhésions/obligations/transactions — consultation éternelle (D19)
- [ ] Renommage famille/personne à l'écran → confirmation + trace journal (règle 31)

## Écrans Mouvements (moteur 2.2)

- [ ] Actions famille : ajouter membre / retirer (date + motif) — effet au mois suivant visualisé (« comptera à partir de mars »)
- [ ] `transfert_screen.dart` : écran unique F → G (départ + arrivée, une seule écriture logique, règles 9/10)
- [ ] Marquer famille sortie (départ du dernier membre, §4.6) avec confirmation

## Écrans Reconduction (moteur 2.3)

- [ ] Tab reconduction dans `session_detail` : cases à cocher familles + effectifs prévisionnels, validation en bloc (§4.5)
- [ ] Erreurs de chevauchement/planification affichées famille par famille

## Critères d'acceptation (DoD)

- [ ] Parcours complet à l'écran : personne créée → famille créée avec 2 membres → départ 1 → transfert vers autre famille → tout est consultable, effet au mois suivant correct partout.
- [ ] Les listes d'effectif suivent les streams Drift (une écriture quelque part → tous les écrans abonnés se mettent à jour).
- [ ] Toute action destructive/markable est confirmée ; aucune suppression physique possible depuis l'UI.
- [ ] AsyncValue.when partout ; zéro hardcode (5.3) ; analyze 0 issue ; tests verts ; APK arm64 livré.
