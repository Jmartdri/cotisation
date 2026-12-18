# Tâche 2.2 — Mouvements de Membres (Le moteur d'effet)

**Statut : ✅ terminée** (commit `9bd806e`, 18/12/2026) — moteur pur, pas d'APK (règle : build seulement si UI change ; APK suivant en 2.4).

**Objectif métier** : Gérer qui compte, quand — avec la règle d'or : **tout changement prend effet au 1er du mois suivant**.
**Feature** : F2 — Familles & Membres (la cotisation solidaire)
**Dépend de** : [2.1 Familles & Personnes](2-1-familles-personnes.md)
**Priorité** : P0 — cœur du principe de transaction claire (D30)

---

## Ce que l'utilisateur doit pouvoir faire

1. **Entrée** : ajouter un membre (il compte à partir du 1er du mois suivant).
2. **Sortie** : retirer un membre (il compte encore tout le mois du départ).
3. **Transfert F→G** : une seule opération, sans calculer de part, sans bouger d'argent.
4. Voir à tout moment l'**effectif au 1er** de chaque mois.

## Travaux

### Commands
- [x] `AddMember(familleId, personneId, dateReelle)` → `debutEffet` = 1er du mois suivant (règle 5). **O2 non tranché** : par défaut toujours le mois suivant, même si l'événement est daté du 1er (option a, helper central de 5.1).
- [x] `RemoveMember(adhesionId, motifFin, dateReelle)` → `finEffet` = 1er du mois suivant, exclusive (règle 6)
- [x] `TransferMember(personneId, F, G, dateReelle)` → **une seule opération** : `finEffet` chez F = `debutEffet` chez G ; aucun mouvement d'argent (règle 8, D4, D15)
- [x] Événement **tardif** (règle 7) : `moisEffet = max(1er du mois suivant, premier mois non ouvert)` ; la régularisation des mois déjà facturés se fera par ajustement (4.3)
- [x] **Sortie de la famille** (§4.6, règle 10) : quand le dernier membre part, **à sa date d'effet** → famille `sortie`, adhésion `sortieFamille` ; obligations ouvertes restantes dues ; crédit > 0 → « **crédit X en attente** » (D20)

### Invariants
- [x] Périodes d'effet **non chevauchantes par personne** (une seule appartenance effective à la fois)
- [x] Membre entré et sorti avant un même 1er → **n'a jamais compté** ; aucun solde individuel (règle 9, D14)
- [x] Transfert : zéro écriture financière, le crédit de F reste chez F (D15)
- [x] **O3 non tranché** : retour d'une famille `sortie` → erreur explicite « réactivation non spécifiée (O3) », rien n'est inventé

### Queries
- [x] `effectifAu(familleId, premierDuMois)` = adhésions dont la période d'effet couvre le 1er (D2) — alimente l'ouverture de mois (3.1)
- [x] `watchMembresActifs(familleId)` → Stream

## Critères d'acceptation (DoD — scénarios du README)

✅ 2026-12-18 : tous les scénarios ci-dessous sont testés (`membership_service_test.dart`, 13 tests + 2 tests SQLite réel `membership_repository_test.dart`). `retirerMembre` renvoie `ResultatSortie(familleSortie, creditEnAttente)` — le **montant** exact du crédit en attente viendra avec la 3.x (crédit famille) ; le signal est posé.

- [x] Entrée 15/03 → compte dès avril uniquement.
- [x] Sortie 20/01 → compte encore en janvier, plus en février.
- [x] Entrée 05/03 + sortie 25/03 (aucun 1er franchi) → n'a jamais compté (test).
- [x] **Exemple §5.2** : transfert 15/03 → mars facturé chez F, avril chez G, zéro écriture financière.
- [x] Double adhésion active d'une même personne (F et G) → refus.
- [x] Départ du dernier membre : famille `sortie` **à la date d'effet**, crédit en attente exposé.
- [x] Couverture unit tests `membership_service` : 100 %.

## Notes d'implémentation (18/12/2026)

- Service `lib/domain/services/membership_service.dart` ; queries et commandes, même style que `FamilleService` (horloge injectée, écritures signées).
- Transfert qui vide F : règle 10 appliquée aussi (« quand le **dernier membre sort** → Sortie de la famille ») ; F cotise jusqu'au mois de l'événement inclus, son adhésion se clôture à `fin_effet` = effet du transfert. Le crédit de F reste chez F (D15) — décaissement `rembourse_credit` possible plus tard (§4.6.3, tâche 4.x).
- `AdhesionFamille.copyWithPeriode` ajouté (règle 7 : l'entrée glisse au premier mois non ouvert, les dates réelles ne bougent pas).
- Port `FamilleRepository` : `adhesionFamilleParId` + `watchMembresDeFamille` (impl Drift + fake de test).
- La protection règle 7 du côté G est implicite : G ouvre exactement à `fin_effet` de F (continuité stricte, règle 8) ; l'adhésion active de G date d'avant le transfert, son premier mois non ouvert ne peut pas décaler l'effet.
