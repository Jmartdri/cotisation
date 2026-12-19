# Tâche 2.4 — UI Familles & Membres

**Objectif métier** : Vivre l'annuaire et la cotisation solidaire à l'écran : qui est là, qui entre, qui part, vers quelle famille.
**Feature** : F2 — Familles & Membres (tranche UI ; moteurs 2.1/2.2/2.3 ✅ à leur livraison)
**Dépend de** : [1.3 UI Sessions & Barème](1-3-ui-sessions-bareme.md), [2.2 Mouvements](2-2-membres-mouvements.md), [2.3 Reconduction](2-3-reconduction.md)
**Priorité** : P0
**Fin de tâche** : APK arm64 avec annuaire, familles et mouvements pilotables à l'écran.

---

## Écrans Annuaire & Familles (moteur 2.1)

- [x] `familles_page.dart` : SearchBar familles + solde coloré ; accès annuaire personnes (recherche, création `creerPersonne`)
- [x] `famille_form_page.dart` : nom + sélection membres existants (recherche annuaire) ou création à la volée ; erreurs garde (règle 10, D10) en ligne. Date d'entrée = aujourd'hui : c'est le moteur qui tranche l'effet (règles 4/5/7).
- [x] `famille_detail_page.dart` : header (nom, statut, crédit) + Membres (qui compte ce mois, dates d'effet) + accès dues ; historique adhésions visible par les lignes fermées (« ne compte plus »). Les transactions s'afficheront avec les écrans d'encaissement (4.x).
- [x] Renommage famille/personne à l'écran → confirmation + trace journal (règle 31)

## Écrans Mouvements (moteur 2.2)

- [x] Actions famille : ajouter membre / retirer (motif ; date = saisie du jour) — effet au mois suivant visualisé (« comptera à partir de… »)
- [x] Transfert F → G : dialogue de destination depuis la fiche membre (une seule écriture logique, règles 9/10) — pas d'écran séparé, le moteur fait tout
- [x] Marquer famille sortie (départ du dernier membre, §4.6) avec confirmation

## Écrans Reconduction (moteur 2.3)

- [x] Écran Reconduction (menu Paramétrages) : cases à cocher familles actives de la session précédente + effectifs prévisionnels, validation en bloc (§4.5)
- [ ] Erreurs de chevauchement/planification affichées famille par famille — aujourd'hui : message d'échec atomique unique (transaction) ; à affiner si besoin

## Critères d'acceptation (DoD)

- [x] Parcours complet à l'écran : personne créée → famille créée avec 2 membres → départ 1 → transfert vers autre famille → tout est consultable, effet au mois suivant correct partout.
- [x] Les listes d'effectif suivent les streams Drift (une écriture quelque part → tous les écrans abonnés se mettent à jour). La jointure membres⋈personnes se fait en SQL : un `asyncMap` côté présentation se met en pause au démontage de l'écran et ne reprend jamais (db bloquée à la fermeture).
- [x] Toute action destructive/markable est confirmée ; aucune suppression physique possible depuis l'UI.
- [x] AsyncValue.when partout ; zéro hardcode (5.3) ; analyze 0 issue ; tests verts (217) ; APK arm64 livré (22,5 Mo, 19/12).
