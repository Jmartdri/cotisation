import '../../data/datasources/database.dart';
import '../../data/datasources/drift_variable.dart';
import '../errors.dart';
import '../models/adhesion_cotisation.dart';
import '../models/adhesion_famille.dart';
import '../models/famille.dart';
import '../models/journal_audit.dart';
import '../models/personne.dart';
import '../models/session.dart';
import '../repositories/famille_repository.dart';
import '../repositories/session_repository.dart';
import '../values/date_effects.dart';
import '../values/horloge.dart';
import '../values/motifs.dart';
import '../values/periode_effet.dart';
import '../values/statuts.dart';
import 'facturation_famille_service.dart';

/// Vue de consultation d'une famille : elle reste complète à jamais (D19).
class FamilleDetail {
  const FamilleDetail({
    required this.famille,
    required this.adhesionsCotisation,
    required this.membres,
  });

  final Famille famille;
  final List<AdhesionCotisation> adhesionsCotisation;
  final List<AdhesionFamille> membres;
}

/// Résultat de la création d'une famille : sa fiche + son adhésion session.
class FamilleCreee {
  const FamilleCreee({required this.famille, required this.adhesion});

  final Famille famille;
  final AdhesionCotisation adhesion;
}

/// Tâche 2.1 — Annuaire : Personnes, Familles, inscription à la session.
///
/// Toute écriture est signée (règle 31) et la création d'une famille est
/// atomique : un membre refusé annule famille et adhésion (règle 10).
class FamilleService {
  FamilleService(
    this._sessions,
    this._familles, {
    required this.horloge,
    AppDatabase? db,
  }) : _db = db;

  final SessionRepository _sessions;
  final FamilleRepository _familles;

  /// Réconciliation des lignes (6.7 T3) : présente dans la composition
  /// réelle, absente des tests purs du domaine (alors no-op).
  final AppDatabase? _db;

  /// Horloge injectée (le domaine ne lit jamais l'heure seul).
  final Horloge horloge;

  /// Identité de l'opérateur local qui signe les écritures (règle 31).
  /// O1 provisoire : 1 = unique opérateur local, la tâche 5.2 branchera la
  /// véritable identité.
  int auteur = 1;

  /// `CreatePersonne` — une Personne existe indépendamment de sa famille.
  Future<int> creerPersonne({required String nom, String? prenom}) =>
      _familles.insererPersonne(Personne.creer(nom: nom, prenom: prenom));

  Future<List<Personne>> searchPersonnes(String terme) =>
      _familles.rechercherPersonnes(terme);

  /// `CreateFamille` — famille active + adhésion à la session + membres.
  ///
  /// L'adhésion ne s'ouvre que dans la session **active** ; son effet court
  /// dès le 1ᵉʳ du mois de l'entrée, comme celui des membres (6.7, règles 4-5
  /// neuves : le mois de la date compte).
  Future<FamilleCreee> creerFamille({
    required String nom,
    required List<int> membres,
    DateTime? dateEntree,
    int? sessionId,
    Map<int, DateTime> membreEntrees = const {},
  }) async {
    final entree = dateEntree ?? horloge();
    final session = await _sessionValide(sessionId, entree);
    final famille = Famille.creer(nom: nom, dateCreation: dateOnly(entree));

    return _familles.transaction(() async {
      final familleId = await _familles.insererFamille(famille);

      final adhesion = await _inscrire(
        familleId: familleId,
        sessionId: session.id!,
        dateDebut: entree,
      );

      for (final personneId in membres) {
        await _ajouterMembre(
          familleId: familleId,
          personneId: personneId,
          entree: membreEntrees[personneId] ?? entree,
        );
      }

      // 6.7 T3 : l'entrée datée réconcilie les mois ouverts dans la
      // transaction même (règle 31) — rien de factice si rien n'est ouvert.
      await _reconcilier(session.id!, familleId, entree);

      final creee = famille.copyWith(id: familleId);
      return FamilleCreee(famille: creee, adhesion: adhesion);
    });
  }

  /// D36 (tranchée 20/12) — création **hors session** : ni adhésion de
  /// session, ni cotisation ; la famille garde ses membres (règle 5
  /// d'effet) et sa réintégration passe par la reconduction. Aucun contrôle
  /// de session : c'est précisément le geste « ne pas inscrire ».
  /// [membreEntrees] : date d'inclusion explicite par personne ; à défaut,
  /// la [dateEntree] de la famille.
  Future<Famille> creerFamilleHorsSession({
    required String nom,
    required List<int> membres,
    DateTime? dateEntree,
    Map<int, DateTime> membreEntrees = const {},
  }) async {
    final entree = dateEntree ?? horloge();
    final famille = Famille.creer(nom: nom, dateCreation: dateOnly(entree));
    return _familles.transaction(() async {
      final familleId = await _familles.insererFamille(famille);
      for (final personneId in membres) {
        await _ajouterMembre(
          familleId: familleId,
          personneId: personneId,
          entree: membreEntrees[personneId] ?? entree,
        );
      }
      return famille.copyWith(id: familleId);
    });
  }

  /// Règle 3 / D10 : une seule adhésion active par famille.
  ///
  /// Garde R5 (6.6, D1bis) : la session **clôturée** refuse l'inscription —
  /// le message nomme la reconduction. Une session active au terme dépassé
  /// reste inscriptible (arbitrage 26/12 : « active tant que non clôturée »).
  ///
  /// Règle 38 (D43, retour R12) : [dateEntree] est bornée à la **fenêtre** de
  /// la session (session finie non clôturée comprise) ; défaut =
  /// max(naissance de la famille, 1ᵉʳ jour de session). L'effet suit le 1ᵉʳ du
  /// mois retenu et la réconciliation crée les lignes dues (rattrapage).
  Future<AdhesionCotisation> inscrireFamilleDansSession({
    required int familleId,
    required int sessionId,
    DateTime? dateEntree,
  }) async {
    final session = await _sessions.parId(sessionId);
    if (session == null) throw ValidationError('Session introuvable.');
    final famille = await _familleOuErreur(familleId);
    // D1bis prima sur D43 : une session clôturée se refuse avant même de
    // regarder la date saisie.
    if (session.statut == StatutSession.cloturee) {
      throw SessionTermineeError(
        'La session ${session.libelle} est clôturée — inscrivez la famille '
        'lors de la reconduction.',
      );
    }
    final debut = dateOnly(session.dateDebut);
    final fin = dateOnly(session.dateFin);
    final naissance = dateOnly(famille.dateCreation);
    final defaut = naissance.isAfter(debut) ? naissance : debut;
    final entree = dateEntree == null ? defaut : dateOnly(dateEntree);
    if (entree.isBefore(debut) || entree.isAfter(fin)) {
      throw EntreeHorsFenetreError(
        'La date d\'entrée ${libelleJourFr(entree)} est hors de la fenêtre de la '
        'session ${session.libelle} (du ${libelleJourFr(debut)} au ${libelleJourFr(fin)}) '
        '— une session finie mais non clôturée reste bornée à sa fenêtre.',
      );
    }
    // T13 (terrain 29/12, arbitrage utilisateur) : une famille tient UNE
    // session en cours ET des sessions à venir. « À venir » se juge sur
    // AUJOURD'HUI (le geste), jamais sur la date saisie — sinon la saisie
    // retardataire T9 (entrée avant le début d'une session en cours)
    // tomberait ici par erreur. La règle 3 (une seule adhésion active) tient
    // toujours : la session à venir naît `planifiee`, son effet au 1ᵉʳ du
    // mois de début de session — l'automate (bascule O4) l'éveille et clos
    // l'actuelle à son heure. La même session tenue deux fois reste refusée.
    final aujourdHui = horloge();
    final sessionAVenir = premierDuMois(
      session.dateDebut,
    ).isAfter(premierDuMois(aujourdHui));
    if (session.statut == StatutSession.active && !sessionAVenir) {
      final tene = await _familles.adhesionActive(familleId);
      if (tene != null && tene.sessionId == sessionId) {
        throw OverlapError(
          'La famille tient déjà la session ${session.libelle}.',
        );
      }
      if (tene != null) {
        throw OverlapError(
          'La famille a déjà une adhésion active (session ${tene.sessionId}) : '
          'la nouvelle doit commencer après le début de la session en cours.',
        );
      }
    }
    final aVenir = session.statut == StatutSession.active && sessionAVenir;
    if (session.statut == StatutSession.cloturee) {
      throw SessionTermineeError(
        'La session ${session.libelle} est clôturée — inscrivez la famille '
        'lors de la reconduction.',
      );
    }
    // Règle 38 : la fenêtre [début, fin] est gardée ci-dessus — la saisie
    // retardataire reste libre DANS la fenêtre (même sur une session finie
    // non clôturée), jamais avant son début ni après son terme.
    return _familles.transaction(() async {
      final adhesion = aVenir
          ? await _inscrirePlanifiee(familleId: familleId, session: session)
          : await _inscrire(
              familleId: familleId,
              sessionId: sessionId,
              dateDebut: entree,
            );
      // T10 (terrain 29/12, arbitrage utilisateur) : aucune retouche des
      // dates de membres ici — la date d'inclusion se SAISIT (création de
      // famille, + Membre, ou « Changer la date d'inclusion »).
      // 6.7 T3 : réconciliation nue dans la transaction de l'inscription.
      await _reconcilier(sessionId, familleId, entree);
      return adhesion;
    });
  }

  /// Renommage tracé (règle 31) : valeur avant / après / auteur journalisés.
  Future<Famille> changerNomFamille({
    required int familleId,
    required String nouveauNom,
    required int auteur,
    required DateTime date,
  }) async {
    final courante = await _familleOuErreur(familleId);
    final nom = nouveauNom.trim();
    if (nom.isEmpty) {
      throw ValidationError('Le nom de la famille est obligatoire.');
    }
    if (nom == courante.nom) return courante;

    final maj = courante.copyWith(nom: nom);
    await _familles.majFamille(maj);
    await _journaliser(
      JournalAudit.tracer(
        objet: 'Famille',
        objetId: familleId,
        operation: OperationAudit.modification,
        auteur: auteur,
        date: dateOnly(date),
        champ: 'nom',
        valeurAvant: courante.nom,
        valeurApres: nom,
      ),
    );
    return maj;
  }

  /// Renommage tracé d'une personne (règle 31) : une ligne par champ changé.
  Future<Personne> changerNomPersonne({
    required int personneId,
    required String nouveauNom,
    String? nouveauPrenom,
    required int auteur,
    required DateTime date,
  }) async {
    final courante = await _personneOuErreur(personneId);
    final nom = nouveauNom.trim();
    if (nom.isEmpty) {
      throw ValidationError('Le nom de la personne est obligatoire.');
    }
    final prenom = nouveauPrenom?.trim();

    final maj = Personne(
      id: courante.id,
      nom: nom,
      prenom: prenom == null || prenom.isEmpty ? null : prenom,
      // majPersonne écrit la ligne complète : les coordonnées survivent au
      // renommage (v5, S24).
      coordonnees: courante.coordonnees,
    );
    final changements = <(String, String?, String?)>[
      if (nom != courante.nom) ('nom', courante.nom, nom),
      if (maj.prenom != courante.prenom)
        ('prenom', courante.prenom, maj.prenom),
    ];
    if (changements.isEmpty) return courante;

    await _familles.majPersonne(maj);
    for (final (champ, avant, apres) in changements) {
      await _journaliser(
        JournalAudit.tracer(
          objet: 'Personne',
          objetId: personneId,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: champ,
          valeurAvant: avant,
          valeurApres: apres,
        ),
      );
    }
    return maj;
  }

  /// Coordonnées tracées d'une personne (S24, règle 31) : une ligne
  /// « coordonnées : avant → après », auteur = session courante. `null` (ou
  /// vide) = effacement ; valeur inchangée → no-op silencieux, ni écriture ni
  /// ligne de journal.
  Future<Personne> modifierCoordonnees(
    int personneId,
    String? coordonnees, {
    required int auteur,
    required DateTime date,
    String? motif,
  }) async {
    final courante = await _personneOuErreur(personneId);
    final propre = coordonnees?.trim();
    final valeur = propre == null || propre.isEmpty ? null : propre;
    if (valeur == courante.coordonnees) return courante;

    await _familles.majCoordonnees(personneId, valeur);
    await _journaliser(
      JournalAudit.tracer(
        objet: 'Personne',
        objetId: personneId,
        operation: OperationAudit.modification,
        auteur: auteur,
        date: dateOnly(date),
        champ: 'coordonnees',
        valeurAvant: courante.coordonnees,
        valeurApres: valeur,
        motif: motif,
      ),
    );
    return Personne(
      id: courante.id,
      nom: courante.nom,
      prenom: courante.prenom,
      coordonnees: valeur,
    );
  }

  /// §4.6 : départ du dernier membre → statut sortie, jamais une suppression.
  ///
  /// [motif] (S12) : le libellé choisi à l'écran est porté par la ligne
  /// d'audit existante (champ `motif` de `JournalAudit.tracer`, texte libre —
  /// aucune migration). Optionnel et tolérant : absent, il garde le motif
  /// générique §4.6.
  ///
  /// B1 (revue 6.5) : la clôture **solde ses adhésions ouvertes** dans la
  /// même transaction. Sans ça, l'index unique `ux_adhesion_famille_en_cours`
  /// restait accroché aux membres d'une famille sortie — impasse définitive :
  /// plus aucune adhésion nouvelle acceptée, et `retirerMembre`/
  /// `transfererMembre` refusent la famille sortie. L'événement restant
  /// unique, la ligne d'audit est **une seule** ligne « Famille », son
  /// résumé portant le compte des clôtures (pas une ligne par adhésion).
  Future<Famille> marquerFamilleSortie(int familleId, {String? motif}) async {
    final courante = await _familleOuErreur(familleId);
    final sortie = courante.marquerSortie();
    final reelle = dateOnly(horloge());
    return _familles.transaction(() async {
      final ouvertes = (await _familles.membresDeFamille(
        familleId,
      )).where((a) => a.estEnCours).toList();
      for (final a in ouvertes) {
        await _familles.majAdhesionFamille(_clorePourSortie(a, reelle));
      }
      await _familles.majFamille(sortie);
      final motifPropre = motif?.trim();
      final libelle = motifPropre == null || motifPropre.isEmpty
          ? 'Départ du dernier membre'
          : motifPropre;
      await _journaliser(
        JournalAudit.tracer(
          objet: 'Famille',
          objetId: familleId,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(horloge()),
          champ: 'statut',
          valeurAvant: courante.statut.name,
          valeurApres: sortie.statut.name,
          motif: ouvertes.isEmpty
              ? libelle
              : '$libelle — ${ouvertes.length} adhésion(s) clôturée(s)',
        ),
      );
      return sortie;
    });
  }

  /// Clôture d'une adhésion ouverte par la sortie de sa famille : `fin_effet`
  /// reste **un 1ᵉʳ de mois**, désormais **inclusif** (6.7) : le mois de la
  /// résiliation compte encore, dû en entier (règle 6 neuve, comme la carte
  /// S12). Une adhésion à effet futur se clôt marquée « jamais compté » à son
  /// propre effet (miroir de la migration v6 et d'`AdhesionFamille.cloturer`).
  /// Motif `retrait` : l'enum ne connaît pas la résiliation — « transfert »
  /// mentirait (aucune adhésion nouvelle), la raison FR de la clôture vit
  /// dans la ligne d'audit « Famille ».
  AdhesionFamille _clorePourSortie(AdhesionFamille a, DateTime reelle) {
    final premier = premierDuMois(reelle);
    final jamaisCompte = premier.isBefore(a.periode.debutEffet);
    return AdhesionFamille(
      id: a.id,
      personneId: a.personneId,
      familleId: a.familleId,
      debut: a.debut,
      periode: PeriodeEffet(
        debutEffet: a.periode.debutEffet,
        finEffet: jamaisCompte ? a.periode.debutEffet : premier,
      ),
      fin: reelle.isBefore(a.debut) ? a.debut : reelle,
      motifFin: jamaisCompte
          ? MotifFinAdhesion.jamaisCompte
          : MotifFinAdhesion.retrait,
    );
  }

  /// Consultation : famille + toutes ses adhésions + tous ses membres.
  /// Avec db, flux vivant (T10) : toute écriture sur ces trois tables relit.
  Stream<FamilleDetail> watchFamille(int familleId) {
    Future<FamilleDetail> lire() async => FamilleDetail(
      famille: await _familleOuErreur(familleId),
      adhesionsCotisation: await _familles.adhesionsDeFamille(familleId),
      membres: await _familles.membresDeFamille(familleId),
    );
    final db = _db;
    if (db == null) return Stream.fromFuture(lire());
    return db
        .customSelect(
          'SELECT 1 AS n FROM familles WHERE id = ?',
          variables: [DriftVariable.sqlInt(familleId)],
          readsFrom: {db.familles, db.adhesionCotisations, db.adhesionFamilles},
        )
        .watch()
        .asyncMap((_) => lire());
  }

  /// Familles inscrites dans [sessionId] (une adhésion = une famille).
  Stream<List<Famille>> watchFamilles(int sessionId) =>
      _familles.watchAdhesionsDeSession(sessionId).asyncMap((adhesions) async {
        final vues = <Famille>[];
        for (final a in adhesions) {
          final f = await _familles.familleParId(a.familleId);
          if (f != null) vues.add(f);
        }
        return vues;
      });

  /// 6.6 (R2) — familles hors session : actives sans adhésion cotisation
  /// ouverte. Sans paramètre de session : c'est un **état global**, la
  /// relecture SQL qui prouve qu'aucune famille n'est perdue.
  Stream<List<Famille>> watchFamillesHorsSession() =>
      _familles.watchFamillesHorsSession();

  // -------------------------------------------------------------------------

  Future<AdhesionCotisation> _inscrire({
    required int familleId,
    required int sessionId,
    required DateTime dateDebut,
  }) async {
    // 6.7 (règle 4 neuve) — l'effet court dès le 1ᵉʳ du mois de l'entrée :
    // une famille inscrite le 15/07 compte ce mois de juillet.
    final adhesion = AdhesionCotisation.inscrire(
      familleId: familleId,
      sessionId: sessionId,
      dateDebut: dateDebut,
      debutEffet: premierDuMois(dateDebut),
    );
    final id = await _familles.insererAdhesionCotisation(adhesion);
    return adhesion.copyWith(id: id);
  }

  /// T13 — adhésion `planifiee` à une session à venir : effet au 1ᵉʳ du mois
  /// de début de session (jamais avant), l'automate la bascule à son heure.
  Future<AdhesionCotisation> _inscrirePlanifiee({
    required int familleId,
    required Session session,
  }) async {
    final adhesion = AdhesionCotisation.inscrire(
      familleId: familleId,
      sessionId: session.id!,
      dateDebut: horloge(),
      debutEffet: premierDuMois(session.dateDebut),
      statut: StatutAdhesionCotisation.planifiee,
    );
    final id = await _familles.insererAdhesionCotisation(adhesion);
    return adhesion.copyWith(id: id);
  }

  Future<void> _ajouterMembre({
    required int familleId,
    required int personneId,
    required DateTime entree,
  }) async {
    final enCours = await _familles.adhesionFamilleEnCours(personneId);
    if (enCours != null) {
      throw OverlapError(
        'La personne $personneId est déjà membre de la famille '
        '${enCours.familleId} (règle 10).',
      );
    }
    await _familles.insererAdhesionFamille(
      AdhesionFamille.entree(
        personneId: personneId,
        familleId: familleId,
        debut: entree,
      ),
    );
  }

  Future<Session> _sessionValide(int? sessionId, DateTime entree) async {
    final session = sessionId == null
        ? await _sessionActive()
        : await _sessions.parId(sessionId);
    if (session == null) throw ValidationError('Session introuvable.');
    if (session.statut != StatutSession.active) {
      throw ValidationError(
        'Aucune session active : impossible inscrire une famille.',
      );
    }
    // 6.6 (D1quater, arbitrage 26/12) : une session active reste inscriptible
    // tant qu'elle n'est pas clôturée — le terme dépassé ne refuse plus
    // l'entrée (l'effet suit : 1ᵉʳ du mois suivant). Seule la borne basse
    // (entrée antérieure à la session) reste refusée.
    _validerDateEntree(session, entree);
    return session;
  }

  /// Garde partagé E4 (6.7) : l'entrée ne peut pas précéder le début de la
  /// session ; le message nomme la borne. Chemin création de famille —
  /// l'inscription en session est bornée par la fenêtre (règle 38).
  static void _validerDateEntree(Session session, DateTime entree) {
    if (dateOnly(entree).isBefore(dateOnly(session.dateDebut))) {
      throw EntreeAvantSessionError(
        'La date d\'entrée est antérieure au début de la session '
        '(à partir du ${libelleJourFr(session.dateDebut)}).',
      );
    }
  }

  /// Réconciliation nue (6.7 T3) : appelée dans la transaction du geste,
  /// silencieuse hors composition réelle (pas de db) et hors session.
  Future<void> _reconcilier(
    int sessionId,
    int familleId,
    DateTime entree,
  ) async {
    final db = _db;
    if (db == null) return;
    await reconcilierLignesFamille(
      db,
      sessionId,
      familleId,
      premierDuMois(entree),
      horloge(),
    );
  }

  /// T12 (terrain 29/12, arbitrage utilisateur) — la famille QUITTE la session
  /// **courante** (celle dont elle a une adhésion ouverte) sans se dissoudre :
  /// adhésion close au 1ᵉʳ du mois saisi (mois de sortie inclus, règle 6),
  /// membres inchangés, dettes des mois ouverts gardées ; les échéances futures
  /// ne naîtront jamais (`adhesionsCouvrantMois` ne la retient plus). La
  /// famille devient « hors session », pas « sortie ».
  Future<void> quitterSessionFamille({
    required int familleId,
    required DateTime dateSortie,
  }) async {
    final courante = await _familleOuErreur(familleId);
    final adhesion = await _familles.adhesionActive(familleId);
    if (adhesion == null) {
      throw ValidationError(
        'La famille ${courante.nom} est déjà hors session : rien à quitter.',
      );
    }
    final session = await _sessions.parId(adhesion.sessionId);
    final libelle = session?.libelle ?? 'session ${adhesion.sessionId}';
    final reelle = dateOnly(dateSortie);
    // Rempart (retour terrain 30/12) : on ne quitte pas une session après sa
    // fin — la date saisie ne peut pas dépasser la date de fin de session.
    if (session != null && reelle.isAfter(dateOnly(session.dateFin))) {
      final f = dateOnly(session.dateFin);
      final fin =
          '${f.day.toString().padLeft(2, '0')}/'
          '${f.month.toString().padLeft(2, '0')}/${f.year}';
      throw ValidationError(
        'La sortie ne peut pas être après la fin de la session ($fin).',
      );
    }
    await _familles.transaction(() async {
      await _familles.majAdhesionCotisation(
        adhesion.terminer(
          StatutAdhesionCotisation.sortieFamille,
          dateReelle: reelle,
        ),
      );
      await _journaliser(
        JournalAudit.tracer(
          objet: 'Famille',
          objetId: familleId,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: reelle,
          champ: 'session',
          valeurAvant: libelle,
          valeurApres: 'hors session',
          motif:
              'A quitté la session $libelle — échéances futures jamais dues, '
              'mois ouverts restent dus.',
        ),
      );
    });
  }

  /// T11 (terrain 29/12, arbitrage utilisateur) — réintégrer une famille
  /// sortie ne change PAS ses personnes : seules les périodes closes par la
  /// sortie (§4.6, motif `retrait` + `fin` datée) sont rouvertes ; les
  /// départs personnels ne reviennent pas. La session repart à la date éditée
  /// (défaut : date de l'action), comme une inscription T9.
  Future<AdhesionCotisation> reintegrerFamille({
    required int familleId,
    required int sessionId,
    required DateTime dateReintegration,
  }) async {
    final courante = await _familleOuErreur(familleId);
    if (courante.estActive) {
      throw IllegalTransitionError(
        'La famille ${courante.nom} est déjà active : '
        'réintégrer est réservé aux familles sorties.',
      );
    }
    // La S12 ne clôture pas la cotisation : la réintégration la solde ici
    // (règle 3 : une seule adhésion active) avant de réinscrire.
    final restante = await _familles.adhesionActive(familleId);
    final session = await _sessions.parId(sessionId);
    if (session == null) throw ValidationError('Session introuvable.');
    if (session.statut == StatutSession.cloturee) {
      throw SessionTermineeError(
        'La session ${session.libelle} est clôturée — inscrivez la famille '
        'lors de la reconduction.',
      );
    }
    final reelle = dateOnly(dateReintegration);
    // Les périodes closes par la SORTIE (§4.6 : motif retrait + `fin` datée)
    // reviennent ; les départs personnels (jamaisCompte ou fin sans clôture
    // de sortie) restent clos.
    final rouvertes = (await _familles.membresDeFamille(familleId))
        .where(
          (a) =>
              !a.estEnCours &&
              a.motifFin == MotifFinAdhesion.retrait &&
              a.fin != null,
        )
        .toList();
    final derniereFin = rouvertes
        .map((a) => a.periode.finEffet!)
        .fold<DateTime?>(null, (m, d) => m == null || d.isAfter(m) ? d : m);
    // Solde à la frontière des têtes : clôturer au 1ᵉʳ du mois de sortie
    // (inclusif) laisse la ligne de ce mois à l'ancienne adhésion, jamais
    // annulée par la suite. Sans tête, la veille du premier effet.
    final cloturerReelle = restante == null
        ? null
        : (derniereFin ?? restante.periode.debutEffet);
    return _familles.transaction(() async {
      if (restante != null && cloturerReelle != null) {
        await _familles.majAdhesionCotisation(
          restante.terminer(
            StatutAdhesionCotisation.sortieFamille,
            dateReelle: cloturerReelle,
          ),
        );
      }
      await _familles.majFamille(
        courante.copyWith(statut: StatutFamille.active),
      );
      await _journaliser(
        JournalAudit.tracer(
          objet: 'Famille',
          objetId: familleId,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: reelle,
          champ: 'statut',
          valeurAvant: courante.statut.name,
          valeurApres: StatutFamille.active.name,
          motif: 'Réintégrée dans la session ${session.libelle}',
        ),
      );
      for (final a in rouvertes) {
        // La tête reprend au 1ᵉʳ du mois de sortie (sa propre fin) : le mois
        // de sortie reste la frontière de l'ancienne adhésion, la réouverture
        // rend la personne présente pour les mois d'après.
        await _familles.majAdhesionFamille(
          AdhesionFamille(
            id: a.id,
            personneId: a.personneId,
            familleId: a.familleId,
            debut: a.debut,
            periode: PeriodeEffet(debutEffet: a.periode.finEffet!),
            motifFin: null,
          ),
        );
      }
      // Repartir AVANT le mois de sortie serait une réécriture d'histoire
      // déjà facturée ; repartir AU mois de sortie reprend la frontière sans
      // re-facturer (la nouvelle adhésion n'ouvre que les mois d'après).
      final depuis = premierDuMois(reelle);
      if (derniereFin != null && depuis.isBefore(derniereFin)) {
        throw ValidationError(
          'La réintégration repart au plus tôt en ${libelleMoisFr(derniereFin)} '
          ': la famille compte jusqu’en ${libelleMoisFr(derniereFin)} au titre '
          'de l’ancienne adhésion.',
        );
      }
      final adhesion = await _inscrire(
        familleId: familleId,
        sessionId: sessionId,
        dateDebut: reelle,
      );
      if (rouvertes.isNotEmpty) {
        await _journaliser(
          JournalAudit.tracer(
            objet: 'Famille',
            objetId: familleId,
            operation: OperationAudit.modification,
            auteur: auteur,
            date: reelle,
            champ: 'membres',
            valeurAvant: 'périodes closes à la sortie',
            valeurApres: '${rouvertes.length} période(s) réouverte(s)',
            motif: 'Réintégration — mêmes personnes, aucune ajoutée',
          ),
        );
      }
      await _reconcilier(sessionId, familleId, reelle);
      return adhesion;
    });
  }

  Future<Session?> _sessionActive() async {
    for (final s in await _sessions.tout()) {
      if (s.statut == StatutSession.active) return s;
    }
    return null;
  }

  Future<Famille> _familleOuErreur(int id) async {
    final f = await _familles.familleParId(id);
    if (f == null) throw ValidationError('Famille introuvable (id: $id).');
    return f;
  }

  Future<Personne> _personneOuErreur(int id) async {
    final p = await _familles.personneParId(id);
    if (p == null) throw ValidationError('Personne introuvable (id: $id).');
    return p;
  }

  Future<void> _journaliser(JournalAudit audit) => _familles.journaliser(audit);
}
