import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/obligation_mensuelle.dart';
import 'package:cotisation/domain/models/personne.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/repositories/famille_repository.dart';
import 'package:cotisation/domain/repositories/obligation_repository.dart';
import 'package:cotisation/domain/repositories/session_repository.dart';
import 'package:cotisation/domain/values/date_effects.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';

/// Doubles 100 % domaine pour tester FamilleService sans base.
class FakeSessionRepository implements SessionRepository {
  FakeSessionRepository(
    this.sessionId,
    this.statut, {
    List<SessionMois> mois = const [],
    Map<int, Session> autres = const {},
  }) : _mois = mois,
       sessions = {sessionId: _la(sessionId, statut), ...autres};

  final int sessionId;
  final StatutSession statut;
  final Map<int, Session> sessions;
  final List<SessionMois> _mois;

  /// Sessions alternatives (cas transfert : F et G dans des sessions distinctes).
  final Map<int, List<SessionMois>> moisParSession = {};

  /// Premier mois d'une session, pour la bascule d'ouverture (2.3/3.1).
  Map<int, DateTime> premierMoisDe = {};

  static Session _la(int id, StatutSession statut) => Session.brouillon(
    libelle: 'S',
    dateDebut: DateTime(2026, 1, 1),
    dateFin: DateTime(2026, 12, 31),
    nbMois: 12,
  ).copyWith(id: id, statut: statut);

  @override
  Future<int> inserer(Session session) async => session.id ?? sessionId;

  @override
  Future<void> maj(Session session) async => sessions[session.id!] = session;

  @override
  Future<Session?> parId(int id) async => sessions[id];

  @override
  Future<int> nbAdhesionsDe(int sessionId) async => 0;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  Future<void> supprimerBrouillon(int sessionId) async =>
      sessions.remove(sessionId);

  @override
  Future<List<Session>> chevauchant(
    DateTime debut,
    DateTime fin, {
    int? excludeId,
  }) async => sessions.values
      .where((s) => s.statut != StatutSession.brouillon && s.id != excludeId)
      .toList();

  @override
  Future<void> syncEcheancier(
    int sessionId,
    DateTime dateDebut,
    int nbMois,
  ) async {}

  @override
  Future<List<SessionMois>> moisDe(int sessionId) async =>
      moisParSession[sessionId] ??
      (premierMoisDe[sessionId] == null
          ? _mois
          : [
              SessionMois(
                id: 1,
                sessionId: sessionId,
                sequence: 1,
                mois: MoisCalendaire.fromDateTime(premierMoisDe[sessionId]!),
                debut: premierMoisDe[sessionId]!,
                fin: moisSuivant(
                  premierMoisDe[sessionId]!,
                ).subtract(const Duration(days: 1)),
                statut: StatutSessionMois.aVenir,
              ),
            ]);

  @override
  Stream<List<SessionMois>> watchMoisDe(int sessionId) =>
      Stream.value(const []);

  @override
  Stream<List<SessionMois>> watchMoisEnRetard() => Stream.value(const []);

  @override
  Future<List<Session>> tout() async => sessions.values.toList();

  @override
  Stream<List<Session>> watchTout() => Stream.value(sessions.values.toList());

  @override
  Future<void> majMois(SessionMois mois) async {
    // La liste stockee est modifiee en place : l'automate relit le mois apres.
    final liste = moisParSession.putIfAbsent(
      mois.sessionId,
      () => List.of(_mois),
    );
    final i = liste.indexWhere((m) => m.id == mois.id);
    if (i >= 0) {
      liste[i] = mois;
    } else {
      liste.add(mois);
    }
  }
}

class FakeFamilleRepository implements FamilleRepository {
  final Map<int, Famille> familles = {};
  final Map<int, AdhesionCotisation> adhesions = {};
  final Map<int, AdhesionFamille> membres = {};
  final List<JournalAudit> journal = [];
  final List<Personne> annuaire = [];

  int _prochainId = 1;
  int _id() => _prochainId++;

  @override
  Future<int> insererFamille(Famille famille) async {
    final id = _id();
    familles[id] = famille.copyWith(id: id);
    return id;
  }

  @override
  Future<void> majFamille(Famille famille) async {
    familles[famille.id!] = famille;
  }

  @override
  Future<Famille?> familleParId(int id) async => familles[id];

  @override
  Future<int> insererPersonne(Personne personne) async {
    final id = _id();
    annuaire.add(personne.copyWith(id: id));
    return id;
  }

  @override
  Future<Personne?> personneParId(int id) async =>
      annuaire.where((p) => p.id == id).firstOrNull;

  @override
  Future<void> majPersonne(Personne personne) async {
    final i = annuaire.indexWhere((p) => p.id == personne.id);
    annuaire[i] = personne;
  }

  /// Les appels du service au port sont comptés : le no-op doit prouver
  /// qu'il n'écrit rien (6.4, S24).
  int majCoordonneesAppels = 0;

  @override
  Future<void> majCoordonnees(int personneId, String? coordonnees) async {
    majCoordonneesAppels++;
    final i = annuaire.indexWhere((p) => p.id == personneId);
    final p = annuaire[i];
    // Construction directe : `null` doit effacer, ce que copyWith ne fait pas.
    annuaire[i] = Personne(
      id: p.id,
      nom: p.nom,
      prenom: p.prenom,
      coordonnees: coordonnees,
    );
  }

  @override
  Future<List<Personne>> rechercherPersonnes(String terme) async {
    final t = terme.trim().toLowerCase();
    return annuaire
        .where(
          (p) =>
              p.nom.toLowerCase().contains(t) ||
              (p.prenom?.toLowerCase().contains(t) ?? false),
        )
        .toList();
  }

  @override
  Future<int> insererAdhesionCotisation(AdhesionCotisation a) async {
    _garderAdhesionActiveUnique(a);
    final id = _id();
    adhesions[id] = a.copyWith(id: id);
    return id;
  }

  @override
  Future<void> majAdhesionCotisation(AdhesionCotisation a) async {
    _garderAdhesionActiveUnique(a, excludeId: a.id);
    adhesions[a.id!] = a;
  }

  /// Reproduit l'index partiel ux_adhesion_cotisation_active (D10).
  void _garderAdhesionActiveUnique(AdhesionCotisation a, {int? excludeId}) {
    if (!a.estActive) return;
    final conflit = adhesions.values.any(
      (x) => x.familleId == a.familleId && x.estActive && x.id != excludeId,
    );
    if (conflit) {
      throw StateError('UNIQUE ux_adhesion_cotisation_active');
    }
  }

  @override
  Future<AdhesionCotisation?> adhesionActive(int familleId) async => adhesions
      .values
      .where((a) => a.familleId == familleId && a.estActive)
      .firstOrNull;

  @override
  Future<List<AdhesionCotisation>> adhesionsPlanifieesDeSession(
    int sessionId,
  ) async => adhesions.values
      .where(
        (a) =>
            a.sessionId == sessionId &&
            a.statutAdhesion == StatutAdhesionCotisation.planifiee,
      )
      .toList();

  @override
  Future<List<AdhesionCotisation>> adhesionsDeFamille(int familleId) async =>
      adhesions.values.where((a) => a.familleId == familleId).toList();

  @override
  Future<bool> supprimerPlanifiee(int familleId, int sessionId) async {
    final cible = adhesions.values
        .where(
          (a) =>
              a.familleId == familleId &&
              a.sessionId == sessionId &&
              a.statutAdhesion == StatutAdhesionCotisation.planifiee,
        )
        .firstOrNull;
    if (cible == null) return false;
    adhesions.remove(cible.id);
    return true;
  }

  @override
  Future<List<AdhesionCotisation>>
  adhesionsPlanifieesDeToutesSessions() async => adhesions.values
      .where((a) => a.statutAdhesion == StatutAdhesionCotisation.planifiee)
      .toList();

  @override
  Future<List<AdhesionCotisation>> adhesionsCouvrantMois(
    DateTime premierDuMois,
  ) async =>
      adhesions.values.where((a) => a.couvreLeMois(premierDuMois)).toList();

  @override
  Future<bool> moisEstOuvert(int sessionMoisId) async =>
      moisOuverts.any((m) => m.id == sessionMoisId);

  @override
  Future<void> ouvrirMois({
    required SessionMois mois,
    required List<ObligationMensuelle> obligations,
    required DateTime ouvertLe,
  }) => transaction(() async {
    moisOuverts.add(mois.ouvrir(le: ouvertLe));
    for (final o in obligations) {
      // Meme chemin qu'en base reelle : l insert passe par le port des
      // obligations (l index unique y refuse tout doublon).
      await obligationsDuPort!.inserer(o);
    }
  });

  /// Le port partage que le test inspecte (FakeObligationRepository du test).
  ObligationRepository? obligationsDuPort;

  /// Écrans de l'automate 3.1 dans le fake.
  final List<SessionMois> moisOuverts = [];

  @override
  Future<int> insererAdhesionFamille(AdhesionFamille a) async {
    final id = _id();
    membres[id] = a.copyWith(id: id);
    return id;
  }

  @override
  Future<void> majAdhesionFamille(AdhesionFamille a) async {
    membres[a.id!] = a;
  }

  @override
  Future<List<AdhesionFamille>> membresDeFamille(int familleId) async =>
      membres.values.where((a) => a.familleId == familleId).toList();

  @override
  Stream<List<AdhesionCotisation>> watchAdhesionsDeSession(int sessionId) =>
      Stream.value(
        adhesions.values.where((a) => a.sessionId == sessionId).toList(),
      );

  /// Mêmes sémantiques que la lecture SQL drift : familles actives sans
  /// adhésion cotisation ouverte (`fin_effet IS NULL`).
  @override
  Stream<List<Famille>> watchFamillesHorsSession() => Stream.value([
    for (final f in familles.values)
      if (f.statut == StatutFamille.active &&
          !adhesions.values.any(
            (a) => a.familleId == f.id && a.periode.finEffet == null,
          ))
        f,
  ]);

  @override
  Future<AdhesionFamille?> adhesionFamilleParId(int id) async => membres[id];

  @override
  Stream<List<AdhesionFamille>> watchMembresDeFamille(int familleId) =>
      Stream.value(
        membres.values.where((a) => a.familleId == familleId).toList(),
      );

  @override
  Stream<List<(AdhesionFamille, Personne)>> watchMembresDeFamilleAvecNom(
    int familleId,
  ) => watchMembresDeFamille(familleId).map(
    (l) => [
      for (final a in l) (a, annuaire.firstWhere((p) => p.id == a.personneId)),
    ],
  );

  @override
  Future<AdhesionFamille?> adhesionFamilleEnCours(int personneId) async =>
      membres.values
          .where((a) => a.personneId == personneId && a.estEnCours)
          .firstOrNull;

  @override
  Future<List<AdhesionFamille>> adhesionsSuccessivesDePersonne(
    int personneId,
  ) async {
    final liste = membres.values
        .where((a) => a.personneId == personneId)
        .toList();
    liste.sort((x, y) => x.periode.debutEffet.compareTo(y.periode.debutEffet));
    return liste;
  }

  @override
  Future<Famille?> familleActuelleDePersonne(
    int personneId,
    DateTime maintenant,
  ) async {
    final enCours = membres.values.where(
      (a) =>
          a.personneId == personneId &&
          !a.periode.debutEffet.isAfter(maintenant) &&
          (a.periode.finEffet == null ||
              a.periode.finEffet!.isAfter(maintenant)),
    );
    return enCours.isEmpty ? null : familles[enCours.first.familleId];
  }

  /// Simule le crash APRÈS l'écriture de la ligne d'audit (engagement M1) :
  /// le rollback doit emporter et l'écriture métier et la ligne.
  bool lacherApresJournaliser = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    // Snapshot pour reproduire le rollback SQLite (tout ou rien) — le journal
    // roule avec les données : une ligne isolée après rollback serait exactement
    // l'anomalie que l'engagement M1 interdit.
    final sf = Map.of(familles);
    final sa = Map.of(adhesions);
    final sm = Map.of(membres);
    final sj = List.of(journal);
    final sid = _prochainId;
    try {
      return await action();
    } catch (_) {
      familles
        ..clear()
        ..addAll(sf);
      adhesions
        ..clear()
        ..addAll(sa);
      membres
        ..clear()
        ..addAll(sm);
      journal
        ..clear()
        ..addAll(sj);
      _prochainId = sid;
      rethrow;
    }
  }

  @override
  Future<void> journaliser(JournalAudit audit) async {
    journal.add(audit);
    if (lacherApresJournaliser) {
      throw StateError('crash après le point d audit');
    }
  }
}
