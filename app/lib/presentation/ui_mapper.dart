import '../core/textes/app_texts.dart';
import '../domain/errors.dart';
import '../domain/models/session_mois.dart';
import '../domain/values/motifs.dart';
import '../domain/values/statuts.dart';

/// Mappings domaine → présentation. **Seul** endroit où un écran lit un enum
/// domaine ; lui seul change si un statut ou un libellé évolue.

String libelleMotifDecaissement(MotifDecaissement motif) => switch (motif) {
  MotifDecaissement.rembourseCredit => AppTexts.motifRembourseCredit,
  MotifDecaissement.rembourseCotisation => AppTexts.motifRembourseCotisation,
  MotifDecaissement.secours => AppTexts.motifSecours,
  MotifDecaissement.entraide => AppTexts.motifEntraide,
  MotifDecaissement.autre => AppTexts.motifAutre,
};

StatutSessionUi statutSessionUi(StatutSession statut) => switch (statut) {
  StatutSession.brouillon => StatutSessionUi.brouillon,
  StatutSession.active => StatutSessionUi.active,
  StatutSession.cloturee => StatutSessionUi.cloturee,
};

StatutFamilleUi statutFamilleUi(StatutFamille statut) => switch (statut) {
  StatutFamille.active => StatutFamilleUi.active,
  StatutFamille.sortie => StatutFamilleUi.sortie,
};

/// Libellé FR du motif de fin d'une adhésion famille (fiche S24).
String libelleMotifFinAdhesion(MotifFinAdhesion motif) => switch (motif) {
  MotifFinAdhesion.transfert => AppTexts.motifTransfert,
  MotifFinAdhesion.retrait => AppTexts.motifRetrait,
  MotifFinAdhesion.autre => AppTexts.motifAutre,
  MotifFinAdhesion.jamaisCompte => AppTexts.motifJamaisCompte,
};

/// Libellé court d'un mois de l'échéancier : « janv. 2026 · 1/12 ».
String libelleMois(SessionMois mois, int total) {
  final nom = AppTexts.moisCourt[mois.mois.numero - 1];
  return '$nom ${mois.debut.year} · ${mois.sequence}/$total';
}

/// D37 (règle 32) — vocabulaire UI unique des échéances de session : légende,
/// rubans S28 et groupes de la feuille parlent tous ces six mots.
enum StatutEcheanceUi {
  aVenir,
  enAttente,
  partiel,
  solde,
  enRecouvrement,
  annulee,
}

String libelleStatutEcheance(StatutEcheanceUi statut) => switch (statut) {
  StatutEcheanceUi.aVenir => AppTexts.statutEcheanceAVenir,
  StatutEcheanceUi.enAttente => AppTexts.statutEcheanceEnAttente,
  StatutEcheanceUi.partiel => AppTexts.statutEcheancePartiel,
  StatutEcheanceUi.solde => AppTexts.statutEcheanceSolde,
  StatutEcheanceUi.enRecouvrement => AppTexts.statutEcheanceRecouvrement,
  StatutEcheanceUi.annulee => AppTexts.statutEcheanceAnnulee,
};

/// Statut affiché d'un mois (6.6 T6, D1ter) : **état dérivé seulement** —
/// `StatutSessionMois` reste `{ aVenir, ouvert }`, « venu à terme » est le
/// libellé d'un `aVenir` dont le 1ᵉʳ est strictement passé. Jamais persisté.
String statutMoisLabel(SessionMois mois, DateTime maintenant) {
  if (mois.statut == StatutSessionMois.ouvert) return AppTexts.statutMoisOuvert;
  if (mois.debut.isBefore(maintenant)) return AppTexts.statutMoisVenuATerme;
  return AppTexts.statutMoisAVenir;
}

/// Erreurs typées du domaine → message affichable (SnackBar, jamais d'écran
/// rouge). Chaque `DomainError` porte déjà un message précis écrit par le
/// domaine : on l'affiche tel quel plutôt que de plaquer un libellé générique
/// qui ment sur la cause (ex : un refus de date montré comme « montant invalide »).
String messageErreur(Object erreur) => switch (erreur) {
  OverlapError() => AppTexts.erreurChevauchement,
  DomainError() => erreur.message,
  _ => AppTexts.erreurGenerique,
};
