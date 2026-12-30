/// Motif de fin d'une AdhesionFamille (informationnel). `jamaisCompte` n'est
/// jamais saisi : la migration v6 (et la clôture d'une adhésion jamais
/// devenue effective) le pose sur les périodes règle 9 d'avant, qui n'ont
/// jamais compté.
enum MotifFinAdhesion { transfert, retrait, autre, jamaisCompte }

/// Motif **obligatoire** du décaissement (D26).
enum MotifDecaissement {
  rembourseCredit(true),
  rembourseCotisation(true),
  secours(false),
  entraide(false),
  autre(false);

  const MotifDecaissement(this.debiteCredit);

  /// true = débite le crédit famille, donc plafonné (règles 22, 32).
  final bool debiteCredit;
}
