# Tâche 6.2 — Sauvegarde, restauration et partage (S26, A25, A24)

**Objectif métier** : Protéger les données — la base vit sur **un seul téléphone** ; sans export, une perte d'appareil = perte du dossier (README_UI S26, flux F10). Livre aussi le **partage** (A24) : reçu du versement S14 et futurs exports.
**Feature** : N7 — Sauvegarde (la priorité « risque données » de l'analyse d'écarts)
**Dépend de** : [Analyse d'écarts UI](analyse-ecarts-ui.md) ; sémaphore le bloc « Rappel de sauvegarde » de [6.1 Accueil complet](6-1-accueil-complet.md) ; l'entrée « Sécurité » de l'écran renvoie vers [6.3 Audit & verrouillage](6-3-audit-verrou.md)
**Priorité** : **P0 (risque n° 1 du local-first)**
**Fin de tâche** : APK arm64 — exporter puis restaurer sur un appareil vierge redonne les mêmes soldes.

---

## Travail

### Sauvegarde / restauration (A25, écran S26 « Réglages » — remplace le lien « bientôt » de Plus)

- [x] **Exporter maintenant** : copie du fichier unique Drift/SQLite (`applicationDocumentsDirectory`) vers un fichier `cotisation-aaaa-mm-jj.db`, **lecture à chaud sûre** : `_VACUUM INTO` ou `database.close()` temporaire + `checkpoint` — jamais copier un fichier en cours d'écriture. Partagé via `share_plus` (Drive, WhatsApp, fichier).
- [x] **Date de la dernière sauvegarde** : préférence locale (`PreferencesStore`) ; alimente le rappel hebdo de S01 (6.1) et l'affichage « Sauvegarde il y a N j » de S26.
- [x] **Restaurer une sauvegarde** : sélecteur de fichier → `ConfirmSheet` fort (« Remplace toutes les données actuelles », saisie éventuelle exigée) → remplacement du fichier + réouverture du `ProviderContainer` (les flux drift redémarrent). **La restauration n'est pas une écriture comptable : elle précède l'historique, elle n'entre pas dans l'audit.**
- [x] **Opérateur** : nom de l'opérateur local (champ de S26). Tant que 5.2 n'est pas là, **remplace le `encaissePar: 1` codé en dur** de S13 et le `traite_par` des décaissements 4.2 (provisoire O1 documenté). *(5.2 livré : la ligne S26 est en lecture seule sur le compte connecté ; les comptes s'écrivent en S24/6.4.)*

### Partage (A24)

- [x] **Partager le reçu** sur S14 : fichier texte lisible (famille, payeur, montant, date, réf., ventilation lisible, n° de reçu) via `share_plus`. **Aucune écriture dans les comptes** (A24) — le partage est un pur lecteur.
- [x] Le bouton est absent si le partage échoue matériellement (pas de fausse promesse) ; le reçu reste visible quoi qu'il arrive. *(Le reçu reste affichable même quand l'écriture ou le partage échoue : l'erreur est bornée à un SnackBar.)*

### Réglages restants de S26 (faible coût, même écran)

- [x] Thème (système / clair / sombre) — branché sur `AppTheme.de`, persisté.
- [x] Bloc technique : dernier rattrapage d'ouverture (déjà exposé par le service d'ouverture), version de l'app (`package_info_plus`).
- [x] Langue MG : **hors périmètre** ici (N8, ARB) — l'entrée est absente, pas grisée « bientôt ».

## Critères d'acceptation (DoD)

- [x] Test d'intégration : famille + versements → export → restauration dans une base neuve → `soldeFamille`, obligations et timeline **identiques** octet pour octet des valeurs. *(sauvegarde_test.dart, « aller-retour ».)*
- [x] Export pendant des écritures (test concourant) : fichier restaurable, base d'origine intacte. *(sauvegarde_test.dart, « export à chaud ».)*
- [x] Partage d'un reçu : aucun `INSERT`/`UPDATE` exécuté (test sur compteur de statements). *(partage_test.dart, compteur d'écritures.)*
- [x] ConfirmSheet de restauration non contournable d'un tap (bouton annuler ≠ glisser). *(reglages_s26_test.dart : tap barrière sans effet, `REMPLACER` exigé, Annuler explicite.)*
- [x] Analyze 0 issue ; tests verts ; APK arm64 livré.
