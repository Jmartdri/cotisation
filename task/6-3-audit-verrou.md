# Tâche 6.3 — Journal d'audit et verrouillage (S25, S27, A26)

**Objectif métier** : Savoir qui a changé quoi (G6, traçabilité règle 31) et protéger l'app quand le téléphone circule (A26).
**Feature** : N7 (suite de [6.2 Sauvegarde & partage](6-2-sauvegarde-partage.md))
**Dépend de** : [5.2 Identité & accès local](5-2-acces-local.md) pour le PIN haché et `AuthRepository` — **cette tâche livre l'écran et le parcours, 5.2 livre les briques** ; les deux se valident ensemble. La table `journal_audits` et le helper `journaliser()` existent déjà (5.1) ; les liens « Journal » et « Réglages » de Plus (S19) pointent ici.
**Priorité** : P1
**Fin de tâche** : APK arm64 — écran S25 filtrable ; PIN exigé au lancement et après le délai choisi.

---

## Travail

### S25 — Journal d'audit (écran plein, entrée depuis Plus)

- [x] Liste des lignes `journal_audits` : date, objet, résumé « nom : Rakoto → Rakotoarivelo », auteur. **Lecture seule**, aucune action d'écriture. *(pur lecteur prouvé : zéro INSERT/UPDATE au compteur de statements — `journal_audit_repository_test.dart`)*
- [x] Filtres : objet (famille, personne, adhésion, session…), période, famille (les filtres se composent). *(règle 6.3 : le filtre famille inclut les personnes des adhésions **passées**, `dateFin` non borné, règle 30)*
- [x] Tap sur une ligne → détail avant / après + motif.
- [x] Vérifier au passage que **toute** écriture directe est bien tracée (règle 31) : renommage famille/personne ✅ (2.1) ; compléter si un trou est découvert (ex. coordonnées, A11 — lié à [6.4](6-4-sessions-personnes.md)). **Inventaire 6.3 (honnête)** : seules 4 écritures sur ~38 appellent `journaliser()` — famille_service : nom famille (l.132), nom personne (l.176), sortie famille (l.197) ; membership_service : sortie avec adhésion (l.239). **Trous constatés, NON corrigés ici (action reportée en 6.4)** : sessions (création/validation/clôture/suppression brouillon, 7 écritures), barèmes (2), ouverture/reconduction de mois (6 dont `ouvrirMois`), toutes les écritures financières (versement/ajustements/décaissement/contre-passation, 10). **A11 (coordonnées)** : sous-ensemble du trou — `majPersonne` trace le changement de nom de la personne, mais l'édition des coordonnées elle-même ne produit pas sa propre ligne de journal.
- [x] Auteur : jointure sur l'identité locale (nom opérateur de 6.2 / 5.2), pas un id brut affiché. *(auteur supprimé → étiquette, jamais l'id)*

### S27 — Verrouillage (A26, avec 5.2)

- [x] `AuthRepository` domaine : `login(pin) / logout() / currentUser()` ; PIN 4–6 chiffres **haché** (`crypto` + `flutter_secure_storage`), jamais en clair, jamais en base (test d'inspection de la base). *(briques 5.2 ; 6.3 ajoute `deverrouiller()` — verrou ≠ logout, la session sécurisée survit au verrou)*
- [x] Biométrie optionnelle (`local_auth`) si le device la propose ; repli PIN obligatoire. *(seam `Biomtrie` écrasé en test ; opt-in S26, ligne absente si capteur indisponible)*
- [x] Écran plein au lancement et à la reprise après le **délai choisi** (réglage dans S26 : immédiat / 1 min / 5 min / jamais). *(garde au-dessus du navigateur : la porte remplace coque ET routes poussées ; pose forcée du PIN dès le premier lancement)*
- [x] **Ordre exact après déverrouillage** : rattrapage d'ouverture des mois (A23) **puis** S01. Le hook de rattrapage vit déjà dans `app_shell` — le faire passer derrière le verrou (le shell ne se monte qu'une fois déverrouillé). *(test d'ordre à la peinture : au premier texte d'accueil, le mois est déjà ouvert en base — `verrou_garde_test.dart`)*
- [x] Le verrou ne chiffre pas la base (hors périmètre, documenté) : il gêne l'accès, il ne protège pas un vol physique — le dire dans S26 pour ne pas mentir à l'utilisateur. *(note honnête visible dans S26, avec PIN oublié = changer le PIN ou réinstaller)*

## Critères d'acceptation (DoD)

- [x] S25 : les filtres objet/période/famille testés widget ; une ligne avant/après par changement tracé ; aucune donnée inventée quand un champ est nul. *(renommage tracé de bout en bout, sans rechargement : « apres un renommage via l'app, la ligne apparait sans rechargement » ; côté data : « renommage tracé en base (règle 31) » et « renommage personne tracé en base (règle 31) », `famille_repository_test.dart`)*
- [x] Redémarrage app → PIN exigé ; mauvais PIN refusé sans écraser le hash ; bon PIN → rattrapage A23 exécuté **avant** l'affichage de S01 (test d'ordre).
- [x] Délai « jamais » : pas de re-verrouillage à la reprise, mais le PIN reste exigé à chaque **lancement** (README_UI S27 ; ordonnance partenaire 22/12), et le réglage reste visible dans S26 (pas d'impasse silencieuse).
- [x] Analyze 0 issue ; tests verts ; APK arm64 livré. *(**431/431**, `dart analyze lib test` = 0, APK arm64 `1.1.0+2` — 23,6 Mo)*
