/// Motif de fin d'une AdhesionFamille (informationnel).
enum MotifFinAdhesion { transfert, retrait, autre }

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
