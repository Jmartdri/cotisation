/// Statuts et motifs (README §2). Les noms sont stockés tels quels en base.
library;

enum StatutSession { brouillon, active, cloturee }

enum StatutSessionMois { aVenir, ouvert }

enum StatutFamille { active, sortie }

/// `planifiee` : gestion provisoire du point **O4 non tranché** — reconduction
/// créée planifiée, basculée active à l'ouverture du 1er mois de la session.
enum StatutAdhesionCotisation {
  active,
  resilee,
  sortieFamille,
  venueATerme,
  planifiee,
}

enum StatutObligation { enAttente, partiel, solde, annulee }

/// 6.7 T1 : ligne de facture par personne. Seul le statut vit (annulation,
/// réactivation d'un mois repris) ; montant et rattachements sont immuables.
enum StatutLigneObligation { active, annulee }

/// Écritures financières : jamais modifiées, seulement annulées (D28).
enum StatutEcriture { valide, annule }

/// Idem pour les imputations ; le README écrit « annulee » pour ce statut.
enum StatutImputation { valide, annulee }
