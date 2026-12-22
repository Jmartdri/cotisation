# Plan 6.3 — Journal d'audit et verrouillage (S25, S27, A26)

Cadrage validé avec le partenaire (21/12) :
- Verrou dès le **premier lancement** : pose forcée du PIN, jamais de contournement.
- **Verrou ≠ logout** : `deverrouiller()` relit la session en stockage sécurisé, le verrou ne l'efface jamais. PIN oublié = changer le PIN (ancien exigé) ou réinstaller — pas de reset sans l'ancien PIN.
- **Ordre exact** : rattrapage A23 terminé **avant** le premier rendu de S01 (test d'ordre à la peinture).
- **Règle du filtre famille S25** : inclut les personnes des adhésions **passées** (jointure `adhesions`, `dateFin` non borné, règle 30) ; objet + période + famille se composent en ET.
- **Garde au-dessus du navigateur** : verrou armé ou session absente, la porte S27 remplace TOUTE la navigation (coque et routes poussées) — le routeur ne lit aucune auth.
- Version livrée : `1.1.0+2` (premier bump réel commité ; le bump 6.2 annoncé « 1.0.0+2 » n'avait jamais été commité).

## TDD — data et domaine (avant UI)

- [x] Port lecture `JournalAuditRepository` + `LigneAudit.resume()` + `JournalFiltre` : tri date décroissante, auteur joint par nom (jamais l'id brut), filtre famille historique, watch **pur lecteur** (zéro INSERT/UPDATE prouvé). *(commits `cfdc47f` + `18bbe3e`)*
- [x] Domaine `Verrouillage` pur : `DelaiVerrou` (immediat/1min/5min/jamais, défaut immediat), armement sur horloge injectée, seam cycle de vie `AppLifecycle`. *(commit `97f5180`)*
- [x] `AuthRepository.deverrouiller()` (verrou ≠ logout, session absente → erreur typée, hash intact) + seam `Biomtrie` sur `local_auth` (jamais exercée en test) + préférence biométrie opt-in. *(commit `a40662a`)*

## UI

- [x] **S25** `/plus/audit` : liste live date/objet/résumé/auteur, filtres composables, tap → feuille détail avant/après + motif, lecture seule stricte ; l'entrée Plus n'est plus « bientôt ». *(commits `35b196b` + `052ce01`)*
- [x] **S27** : porte plein écran, pose forcée au premier lancement (PIN + confirmation), mauvais PIN refusé sans écraser le hash, biométrie si activée **et** disponible, mode réglages (changer PIN, ancien exigé). *(commit `9385fd3`)*
- [x] Garde de session **au-dessus du navigateur** (la porte remplace coque + routes poussées) ; après déverrouillage : état « Ouverture des mois… » puis S01 seulement quand A23 est fini en base ; cycle de vie → ré-armement selon délai. *(commits `6cb4df7` + `ebae70e`)*
- [x] **S26 Sécurité active** : segment délai 4 valeurs persisté (jamais = pas de re-verrouillage à la reprise ; le lancement exige toujours le PIN), ligne PIN → S26 réglages, note honnête « le verrou gêne l'accès, il ne chiffre pas ». *(commit `7f9bb01`)*

## DoD fiche

- [x] Suite complète verte (**431 tests**), `flutter analyze` 0 issue.
- [x] APK arm64 release, version `1.1.0+2`.
- [x] Inventaire règle 31 fait (fiche 6-3) : 4 écritures tracées sur ~38 — **trou documenté**, action reportée en 6.4 ; trou A11 (coordonnées) consigné. Test data cité : « renommage tracé en base (règle 31) » + « renommage personne tracé en base (règle 31) » (`famille_repository_test.dart`).
- [x] Fiche 6-3 cochée + journal + tableau (18/21).
