# Tâche 4.2 — Sorties de caisse (Decaissement & Remboursement)

**Objectif métier** : Toute sortie d'argent est **demandée, justifiée, plafonnée, tracée**. Et une erreur d'encaissement se corrige sans jamais réécrire une écriture.
**Feature** : F4 — Argent en caisse (encaisser, décaisser, régulariser)
**Dépend de** : [4.1 Encaissements](4-1-inbound-money.md)
**Priorité** : P0

---

## Objectif

Implémenter les sorties d'argent (`Decaissement`), les deux motifs de remboursement plafonnés au crédit, et la **contre-passation** (correction des écritures financières).

## Travaux

### 1. Command `RecordDecaissement(sessionId, familleId, montant, motif, beneficiaires[], date, traitePar)`
- [ ] **Motif obligatoire** (D26) : `rembourseCredit / rembourseCotisation` (débitent le crédit, plafonnés) OU `secours / entraide / autre` (sans effet sur le crédit, **indépendants des versements**, peuvent dépasser ce que la famille a versé — D29)
- [ ] Rattaché à une **session + famille**, jamais à un mois/obligation/versement (D26)
- [ ] Bénéficiaires optionnels (tous, quelques-uns, aucun) — purement informatifs (`DecaissementBeneficiaire`)
- [ ] Exécutable **même après la sortie de la famille** (règle 23)

### 2. Remboursement du crédit (`rembourseCredit`)
- [ ] Simulation : le système affiche le crédit disponible ; montant > crédit → **refusé** (règle §4.8)
- [ ] **Ce qui est écrit fait foi** : plafond calculé par le système (D18)
- [ ] Débite le crédit (entre dans la formule `SoldeFamille`)
- [ ] Session de rattachement : **la session active à la date du décaissement** (choix par défaut pour O1 — à confirmer, marqué dans le code par `// O1 pending`)

### 3. Contre-passation (D28, règle 31)
- [ ] `AnnulerVersement(id, motif, parUnNouveau?)` :
  - statut `annule`, ou annulation + ressaisie liée via `remplaceId`
  - annule ses imputations (→ `annulee`), obligations repassent `enAttente/partiel`, **FIFO rejoué** sur le crédit restant
  - **REFUS si le crédit calculé après opération serait `< 0`** (crédit déjà remboursé entre-temps) → l'anomalie est traitée d'abord (reversement ou ajustement) puis rejouée (D29, exemple §4.9)
- [ ] `AnnulerDecaissement(id, motif)` : idem ; si motif `rembourseCotisation` → annule aussi l'`AjustementObligation` lié (règle 31)

### 4. Garde-fous globaux
- [ ] Les montants et écritures `Versement`/`Decaissement`/`Imputation` ne sont **jamais modifiés en place** — la couche data refuse tout UPDATE sur ces colonnes (test)
- [ ] Le `SoldeFamille` ne peut jamais devenir négatif : toute commande qui le ferait échoue avec une erreur métier explicite et actionnable

## Règles métier de référence (README.md)

- §3.5 règles 21–24 — §3.7 règle 31 — §4.7, §4.8, §4.9 (exemple de refus)
- D12, D16, D18, D20, D23, D26, D28, D29, D32

## Livrables

- `lib/domain/services/financial/decaissement_service.dart`
- `lib/domain/services/financial/contre_passation_service.dart`
- Unit tests dont reproduction exacte de l'exemple §4.9

## Critères d'acceptation (DoD)

- [ ] `rembourseCredit` > crédit → refus avec message « plafond : X » ; un `secours` du même montant passe.
- [ ] Décaissement sur famille `sortie` → autorisé et tracé.
- [ ] Exemple §4.9 : la contre-passation du versement de 100 (crédit 20 déjà remboursé) est **refusée** ; après reversement de 20, elle réussit et le tableau final (janv. solde, févr. solde, mars partiel −20, crédit 0) est obtenu.
- [ ] Annuler un `rembourseCotisation` annule l'ajustement lié (préparé pour 4.3).
- [ ] Test : aucun UPDATE possible sur `Versement.montant` / `Decaissement.montant`.
- [ ] Couverture unit tests : 100 % des deux services.
