# Tâche 4.3 — Ajustements & Remboursement de cotisation

**Objectif métier** : Quand le dû était trop haut (erreur, trop-perçu), on le **baisse proprement** — le dû d'origine reste explicable. Un seul mécanisme couvre la régularisation ET le remboursement d'une cotisation déjà payée.
**Feature** : F4 — Argent en caisse (encaisser, décaisser, régulariser)
**Dépend de** : [4.1](4-1-inbound-money.md), [4.2](4-2-outbound-money.md)
**Priorité** : P0 — dernière pièce du moteur financier

---

## Objectif

Implémenter l'**Ajustement d'obligation** (D34) : seule exception au dû figé. Un seul mécanisme couvre la **régularisation** (règle 7) et le **remboursement de cotisation** (règle 26).

## Travaux

### 1. Command `ApplyAdjustment(obligationId, montant, motif, auteur, ?decaissementId)`
- [x] **Uniquement à la baisse** : `0 < montant ≤ montantDuNet` (hausse refusée → O6)
- [x] `montantDuNet = montantDue − Σ ajustements valides` (calculé, jamais stocké modifié)
- [x] `montantDue` d'origine **jamais modifié** — le dû reste explicable (D34)
- [x] Ajustement égal au dû net → obligation `annulee`
- [x] Un ajustement **jamais modifié** après création ; statut `valide / annule`

### 2. Libération de l'excédent payé
- [x] Si `montantPaye > nouveau montantDuNet` : l'excédent est **libéré vers le crédit**
- [x] Les imputations de l'obligation sont reprises **les plus récentes d'abord** (contre-passation partielle : annulation `annulee`, puis recréation du solde restant)
- [x] Le crédit libéré est conservé (régularisation simple)

### 3. Remboursement de cotisation (`rembourseCotisation`) — règle 26, D34
- [x] **Une seule transaction atomique** : (1) ajustement de `X` sur l'obligation visée, (2) `Decaissement rembourseCotisation` de `X` rattaché à la **session de l'obligation**
- [x] `X` **libre** (`≤ dû net`) : remboursement partiel d'un mois possible ; total → obligation `annulee`
- [x] Simulation préalable : crédit avant → après libération → après remboursement ; **refus** si crédit après libération `< X`
- [x] **Aucun repassage par le FIFO** entre (1) et (2) (transaction atomique — lecture provisoire O7)
- [x] Le décaissement lié est stocké dans `AjustementObligation.decaissementId` ; son annulation annule l'ajustement (déjà préparé en 4.2)
- [x] Gestion des arriérés (conflit **C2** non tranché) : implémenter derrière une stratégie injectable `RemboursementAvecArriereStrategy`, option **(b) autorisé, l'arriéré reste dû** par défaut, pour pouvoir basculer sans refactoriser

### 4. Régularisation (règle 7)
- [x] Exposer `RegulariserMoisOuvert(obligationId, montant, motif)` = ajustement simple (sans décaissement) — outil de l'opérateur pour les événements saisis après ouverture de mois

## Règles métier de référence (README.md)

- §3.5 règles 25–26 — §4.8 (workflow remboursement cotisation) — §5.3 (exemple chiffré)
- D33 (imputation), D34 (ajustement), O6, O7, O9/C2

## Livrables

- `lib/domain/services/financial/adjustment_service.dart`
- Unit tests : reproduction exacte du tableau §5.3

## Critères d'acceptation (DoD)

- [x] Exemple §5.3 reproduit : ajustement 15 sur février (40/40) → dû net 25, payé 25, crédit 30→45 ; puis `rembourseCotisation` 15 → crédit 30, sortie caisse 15. Contrôle : `150 − 105 − 15 = 30`. ✔
- [x] Ajustement à la hausse ou > dû net → refus.
- [x] Remboursement total (X = dû net) → obligation `annulee`.
- [x] Si le décaissement échoue, l'ajustement est rollback (atomicité — test).
- [x] Aucun repassage FIFO entre ajustement et décaissement (test : le crédit libéré n'est pas absorbé par une autre obligation dans la transaction).
- [x] Annulation du décaissement → ajustement lié `annule`, dû net restauré.
- [x] Couverture unit tests : 100 % de `adjustment_service`.
