# Tâche 6.3 — Journal d'audit et verrouillage (S25, S27, A26)

**Objectif métier** : Savoir qui a changé quoi (G6, traçabilité règle 31) et protéger l'app quand le téléphone circule (A26).
**Feature** : N7 (suite de [6.2 Sauvegarde & partage](6-2-sauvegarde-partage.md))
**Dépend de** : [5.2 Identité & accès local](5-2-acces-local.md) pour le PIN haché et `AuthRepository` — **cette tâche livre l'écran et le parcours, 5.2 livre les briques** ; les deux se valident ensemble. La table `journal_audits` et le helper `journaliser()` existent déjà (5.1) ; les liens « Journal » et « Réglages » de Plus (S19) pointent ici.
**Priorité** : P1
**Fin de tâche** : APK arm64 — écran S25 filtrable ; PIN exigé au lancement et après le délai choisi.

---

## Travail

### S25 — Journal d'audit (écran plein, entrée depuis Plus)

- [ ] Liste des lignes `journal_audits` : date, objet, résumé « nom : Rakoto → Rakotoarivelo », auteur. **Lecture seule**, aucune action d'écriture.
- [ ] Filtres : objet (famille, personne, adhésion, session…), période, famille (les filtres se composent).
- [ ] Tap sur une ligne → détail avant / après + motif.
- [ ] Vérifier au passage que **toute** écriture directe est bien tracée (règle 31) : renommage famille/personne ✅ (2.1) ; compléter si un trou est découvert (ex. coordonnées, A11 — lié à [6.4](6-4-sessions-personnes.md)).
- [ ] Auteur : jointure sur l'identité locale (nom opérateur de 6.2 / 5.2), pas un id brut affiché.

### S27 — Verrouillage (A26, avec 5.2)

- [ ] `AuthRepository` domaine : `login(pin) / logout() / currentUser()` ; PIN 4–6 chiffres **haché** (`crypto` + `flutter_secure_storage`), jamais en clair, jamais en base (test d'inspection de la base).
- [ ] Biométrie optionnelle (`local_auth`) si le device la propose ; repli PIN obligatoire.
- [ ] Écran plein au lancement et à la reprise après le **délai choisi** (réglage dans S26 : immédiat / 1 min / 5 min / jamais).
- [ ] **Ordre exact après déverrouillage** : rattrapage d'ouverture des mois (A23) **puis** S01. Le hook de rattrapage vit déjà dans `app_shell` — le faire passer derrière le verrou (le shell ne se monte qu'une fois déverrouillé).
- [ ] Le verrou ne chiffre pas la base (hors périmètre, documenté) : il gêne l'accès, il ne protège pas un vol physique — le dire dans S26 pour ne pas mentir à l'utilisateur.

## Critères d'acceptation (DoD)

- [ ] S25 : les filtres objet/période/famille testés widget ; une ligne avant/après par changement tracé ; aucune donnée inventée quand un champ est nul.
- [ ] Redémarrage app → PIN exigé ; mauvais PIN refusé sans écraser le hash ; bon PIN → rattrapage A23 exécuté **avant** l'affichage de S01 (test d'ordre).
- [ ] Délai « jamais » : pas de verrou, mais le réglage reste visible dans S26 (pas d'impasse silencieuse).
- [ ] Analyze 0 issue ; tests verts ; APK arm64 livré.
