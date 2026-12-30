import 'package:drift/drift.dart';

import '../../domain/models/adhesion_cotisation.dart';
import '../../domain/models/adhesion_famille.dart';
import '../../domain/models/famille.dart';
import '../../domain/models/journal_audit.dart';
import '../../domain/models/obligation_mensuelle.dart';
import '../../domain/models/personne.dart';
import '../../domain/models/session_mois.dart' as dom;
import '../../domain/repositories/famille_repository.dart';
import '../../domain/values/motifs.dart';
import '../../domain/values/periode_effet.dart';
import '../../domain/values/statuts.dart';
import '../datasources/database.dart';

class FamilleRepositoryImpl implements FamilleRepository {
  FamilleRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Future<void> journaliser(JournalAudit audit) => _db.journaliser(audit);

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  // Personnes ----------------------------------------------------------------

  @override
  Future<int> insererPersonne(Personne personne) => _db
      .into(_db.personnes)
      .insert(
        PersonnesCompanion.insert(
          nom: personne.nom,
          prenom: Value(personne.prenom),
          coordonnees: Value(personne.coordonnees),
        ),
      );

  @override
  Future<Personne?> personneParId(int id) async {
    final row = await (_db.select(
      _db.personnes,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _personne(row);
  }

  @override
  Future<void> majPersonne(Personne personne) =>
      (_db.update(
        _db.personnes,
      )..where((t) => t.id.equals(personne.id!))).write(
        PersonnesCompanion(
          nom: Value(personne.nom),
          prenom: Value(personne.prenom),
          coordonnees: Value(personne.coordonnees),
        ),
      );

  @override
  Future<void> majCoordonnees(int personneId, String? coordonnees) =>
      (_db.update(_db.personnes)..where((t) => t.id.equals(personneId))).write(
        PersonnesCompanion(coordonnees: Value(coordonnees)),
      );

  @override
  Future<List<Personne>> rechercherPersonnes(String terme) async {
    final motif = '%${terme.trim()}%';
    final q = _db.select(_db.personnes)
      ..where((t) => t.nom.lower().like(motif) | t.prenom.lower().like(motif))
      ..orderBy([
        (t) => OrderingTerm.asc(t.nom),
        (t) => OrderingTerm.asc(t.prenom),
      ])
      ..limit(50);
    return (await q.get()).map(_personne).toList(growable: false);
  }

  // Familles -----------------------------------------------------------------

  @override
  Future<int> insererFamille(Famille famille) => _db
      .into(_db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: famille.nom,
          dateCreation: famille.dateCreation,
          statut: famille.statut,
        ),
      );

  @override
  Future<void> majFamille(Famille famille) =>
      (_db.update(_db.familles)..where((t) => t.id.equals(famille.id!))).write(
        FamillesCompanion(
          nom: Value(famille.nom),
          statut: Value(famille.statut),
        ),
      );

  @override
  Future<Famille?> familleParId(int id) async {
    final row = await (_db.select(
      _db.familles,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _famille(row);
  }

  Personne _personne(PersonneRow r) => Personne(
    id: r.id,
    nom: r.nom,
    prenom: r.prenom,
    coordonnees: r.coordonnees,
  );

  Famille _famille(FamilleRow r) => Famille(
    id: r.id,
    nom: r.nom,
    dateCreation: r.dateCreation,
    statut: r.statut,
  );

  // Adhésions cotisation (Famille -> Session) --------------------------------

  @override
  Future<int> insererAdhesionCotisation(AdhesionCotisation a) =>
      _db.into(_db.adhesionCotisations).insert(_acompanion(a));

  @override
  Future<void> majAdhesionCotisation(AdhesionCotisation a) => (_db.update(
    _db.adhesionCotisations,
  )..where((t) => t.id.equals(a.id!))).write(_acompanion(a));

  @override
  Future<AdhesionCotisation?> adhesionActive(int familleId) async {
    final row =
        await (_db.select(_db.adhesionCotisations)
              ..where(
                (t) =>
                    t.familleId.equals(familleId) &
                    t.statut.equalsValue(StatutAdhesionCotisation.active),
              )
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _acotisation(row);
  }

  @override
  Future<List<AdhesionCotisation>> adhesionsPlanifieesDeSession(
    int sessionId,
  ) async {
    final q = _db.select(_db.adhesionCotisations)
      ..where(
        (t) =>
            t.sessionId.equals(sessionId) &
            t.statut.equalsValue(StatutAdhesionCotisation.planifiee),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.familleId)]);
    return (await q.get()).map(_acotisation).toList(growable: false);
  }

  @override
  Future<List<AdhesionCotisation>> adhesionsDeFamille(int familleId) async {
    final q = _db.select(_db.adhesionCotisations)
      ..where((t) => t.familleId.equals(familleId))
      ..orderBy([(t) => OrderingTerm.asc(t.dateDebut)]);
    return (await q.get()).map(_acotisation).toList(growable: false);
  }

  @override
  Future<bool> supprimerPlanifiee(int familleId, int sessionId) async {
    // Le filtre `planifiee` est dans le WHERE : une active ou une passée ne
    // peut pas être effacée par cette voie, même par erreur d'appel.
    final n =
        await (_db.delete(_db.adhesionCotisations)..where(
              (t) =>
                  t.familleId.equals(familleId) &
                  t.sessionId.equals(sessionId) &
                  t.statut.equalsValue(StatutAdhesionCotisation.planifiee),
            ))
            .go();
    return n > 0;
  }

  @override
  Stream<List<AdhesionCotisation>> watchAdhesionsDeSession(int sessionId) {
    final q = _db.select(_db.adhesionCotisations)
      ..where((t) => t.sessionId.equals(sessionId));
    return q.watch().map((r) => r.map(_acotisation).toList(growable: false));
  }

  @override
  Stream<List<Famille>> watchFamillesHorsSession() => _db
      .customSelect(
        '''
        SELECT f.* FROM familles f
        LEFT JOIN adhesion_cotisations a
          ON a.famille_id = f.id AND a.fin_effet IS NULL
        WHERE f.statut = 'active' AND a.id IS NULL
        ORDER BY f.nom ASC
        ''',
        readsFrom: {_db.familles, _db.adhesionCotisations},
      )
      .watch()
      .map((rows) => [for (final r in rows) _familleBrute(r)]);

  /// Ligne brute de `familles` lue par un `customSelect` (pas de ligne typée).
  Famille _familleBrute(QueryRow r) => Famille(
    id: r.read<int>('id'),
    nom: r.read<String>('nom'),
    dateCreation: r.read<DateTime>('date_creation'),
    statut: StatutFamille.values.byName(r.read<String>('statut')),
  );

  AdhesionCotisationsCompanion _acompanion(AdhesionCotisation a) =>
      AdhesionCotisationsCompanion(
        familleId: Value(a.familleId),
        sessionId: Value(a.sessionId),
        dateDebut: Value(a.dateDebut),
        debutEffet: Value(a.periode.debutEffet),
        dateFin: Value(a.dateFin),
        finEffet: Value(a.periode.finEffet),
        statut: Value(a.statutAdhesion),
      );

  AdhesionCotisation _acotisation(AdhesionCotisationRow r) =>
      AdhesionCotisation(
        id: r.id,
        familleId: r.familleId,
        sessionId: r.sessionId,
        dateDebut: r.dateDebut,
        dateFin: r.dateFin,
        periode: PeriodeEffet(debutEffet: r.debutEffet, finEffet: r.finEffet),
        statutAdhesion: r.statut,
      );

  // Adhésions famille (Personne -> Famille) -----------------------------------

  @override
  Future<int> insererAdhesionFamille(AdhesionFamille a) =>
      _db.into(_db.adhesionFamilles).insert(_afamille(a));

  @override
  Future<void> majAdhesionFamille(AdhesionFamille a) => (_db.update(
    _db.adhesionFamilles,
  )..where((t) => t.id.equals(a.id!))).write(_afamille(a));

  @override
  Future<List<AdhesionFamille>> membresDeFamille(int familleId) async {
    final q = _db.select(_db.adhesionFamilles)
      ..where((t) => t.familleId.equals(familleId))
      ..orderBy([(t) => OrderingTerm.asc(t.debut)]);
    return (await q.get()).map(_membred).toList(growable: false);
  }

  @override
  Future<AdhesionFamille?> adhesionFamilleParId(int id) async {
    final row = await (_db.select(
      _db.adhesionFamilles,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _membred(row);
  }

  @override
  Stream<List<AdhesionFamille>> watchMembresDeFamille(int familleId) {
    final q = _db.select(_db.adhesionFamilles)
      ..where((t) => t.familleId.equals(familleId))
      ..orderBy([(t) => OrderingTerm.asc(t.debut)]);
    return q.watch().map((rows) => rows.map(_membred).toList(growable: false));
  }

  @override
  Stream<List<(AdhesionFamille, Personne)>> watchMembresDeFamilleAvecNom(
    int familleId,
  ) => _db
      .customSelect(
        '''
        SELECT af.*, p.nom AS personne_nom, p.prenom AS personne_prenom,
               p.coordonnees AS personne_coordonnees
        FROM adhesion_familles af
        JOIN personnes p ON p.id = af.personne_id
        WHERE af.famille_id = ?
        ORDER BY af.debut ASC
        ''',
        variables: [Variable<int>(familleId)],
        readsFrom: {_db.adhesionFamilles, _db.personnes},
      )
      .watch()
      .map(
        (rows) => [for (final r in rows) (_membreBrut(r), _personneBrute(r))],
      );

  /// Ligne brute de la jointure adhesion_familles ⋈ personnes : colonnes lues
  /// à la main (le `customSelect` ne produit pas de ligne typée).
  AdhesionFamille _membreBrut(QueryRow r) {
    final motif = r.read<String?>('motif_fin');
    return AdhesionFamille(
      id: r.read<int>('id'),
      personneId: r.read<int>('personne_id'),
      familleId: r.read<int>('famille_id'),
      debut: r.read<DateTime>('debut'),
      fin: r.read<DateTime?>('fin'),
      motifFin: motif == null ? null : MotifFinAdhesion.values.byName(motif),
      periode: PeriodeEffet(
        debutEffet: r.read<DateTime>('debut_effet'),
        finEffet: r.read<DateTime?>('fin_effet'),
      ),
    );
  }

  Personne _personneBrute(QueryRow r) => Personne(
    id: r.read<int>('personne_id'),
    nom: r.read<String>('personne_nom'),
    prenom: r.read<String?>('personne_prenom'),
    coordonnees: r.read<String?>('personne_coordonnees'),
  );

  @override
  Future<AdhesionFamille?> adhesionFamilleEnCours(int personneId) async {
    final row =
        await (_db.select(_db.adhesionFamilles)
              ..where(
                (t) => t.personneId.equals(personneId) & t.finEffet.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _membred(row);
  }

  @override
  Future<List<AdhesionFamille>> adhesionsSuccessivesDePersonne(
    int personneId,
  ) async {
    // Toutes périodes confondues (règle 30 : rien ne s'efface), l'ordre de
    // lecture est celui de la vie vécue : l'effet, pas la saisie.
    final q = _db.select(_db.adhesionFamilles)
      ..where((t) => t.personneId.equals(personneId))
      ..orderBy([(t) => OrderingTerm.asc(t.debutEffet)]);
    return (await q.get()).map(_membred).toList(growable: false);
  }

  @override
  Future<Famille?> familleActuelleDePersonne(
    int personneId,
    DateTime maintenant,
  ) async {
    // La garde est la forme de la règle 12 : début inclus, fin exclusive.
    final q =
        _db.select(_db.adhesionFamilles).join([
            innerJoin(
              _db.familles,
              _db.familles.id.equalsExp(_db.adhesionFamilles.familleId),
            ),
          ])
          ..where(
            _db.adhesionFamilles.personneId.equals(personneId) &
                _db.adhesionFamilles.debutEffet.isSmallerOrEqualValue(
                  maintenant,
                ) &
                (_db.adhesionFamilles.finEffet.isNull() |
                    _db.adhesionFamilles.finEffet.isBiggerThanValue(
                      maintenant,
                    )),
          )
          ..limit(1);
    final rows = await q.get();
    if (rows.isEmpty) return null;
    return _famille(rows.first.readTable(_db.familles));
  }

  AdhesionFamillesCompanion _afamille(AdhesionFamille a) =>
      AdhesionFamillesCompanion(
        personneId: Value(a.personneId),
        familleId: Value(a.familleId),
        debut: Value(a.debut),
        debutEffet: Value(a.periode.debutEffet),
        fin: Value(a.fin),
        finEffet: Value(a.periode.finEffet),
        motifFin: Value(a.motifFin),
      );

  AdhesionFamille _membred(AdhesionFamilleRow r) => AdhesionFamille(
    id: r.id,
    personneId: r.personneId,
    familleId: r.familleId,
    debut: r.debut,
    fin: r.fin,
    motifFin: r.motifFin,
    periode: PeriodeEffet(debutEffet: r.debutEffet, finEffet: r.finEffet),
  );

  @override
  Future<List<AdhesionCotisation>> adhesionsPlanifieesDeToutesSessions() async {
    final q = _db.select(_db.adhesionCotisations)
      ..where((t) => t.statut.equalsValue(StatutAdhesionCotisation.planifiee));
    return (await q.get()).map(_acotisation).toList(growable: false);
  }

  @override
  Future<List<AdhesionCotisation>> adhesionsCouvrantMois(
    DateTime premierDuMois,
  ) async {
    // Règle 12, convention 6.7 : toutes les adhésions dont l'effet couvre le
    // 1er (début **et** fin inclus — le mois de finEffet compte) ; la sentinelle
    // « période vide » (fin au mois précédent le début) ne couvre ainsi aucun
    // mois. Le service filtre par session (adhésion → session → mois ouvert).
    final q = _db.select(_db.adhesionCotisations)
      ..where(
        (t) =>
            t.debutEffet.isSmallerOrEqualValue(premierDuMois) &
            (t.finEffet.isNull() |
                t.finEffet.isBiggerOrEqualValue(premierDuMois)),
      );
    return (await q.get()).map(_acotisation).toList(growable: false);
  }

  @override
  Future<bool> moisEstOuvert(int sessionMoisId) async {
    final row = await (_db.select(
      _db.sessionMois,
    )..where((t) => t.id.equals(sessionMoisId))).getSingle();
    return row.statut == StatutSessionMois.ouvert;
  }

  @override
  Future<void> ouvrirMois({
    required dom.SessionMois mois,
    required List<ObligationMensuelle> obligations,
    required DateTime ouvertLe,
  }) => _db.transaction(() async {
    for (final o in obligations) {
      final obligationId = await _db
          .into(_db.obligationMensuelles)
          .insert(
            ObligationMensuellesCompanion.insert(
              adhesionCotisationId: o.adhesionCotisationId,
              sessionMoisId: o.sessionMoisId,
              baremeId: o.baremeId,
              effectif: o.effectif,
              montantDue: o.montantDue.value,
              montantPaye: Value(o.montantPaye.value),
              statut: o.statut,
            ),
          );
      await _insererLignesDuMois(obligationId, o, mois.debut);
    }
    await (_db.update(
      _db.sessionMois,
    )..where((t) => t.id.equals(mois.id!))).write(
      SessionMoisCompanion(
        statut: Value(StatutSessionMois.ouvert),
        ouvertLe: Value(ouvertLe),
      ),
    );
  });

  /// 6.7 T1 : une ligne par tête du mois, au tarif de la facture
  /// (`montant_due ~/ n`), la dernière ligne absorbante pour que
  /// Σ lignes = dû exactement. Le cas « 0 tête » ne passe jamais par
  /// l'ouverture (le service ne facture pas un effectif nul) mais reçoit
  /// une ligne anonyme par sécurité d'invariant.
  Future<void> _insererLignesDuMois(
    int obligationId,
    ObligationMensuelle o,
    DateTime moisDebut,
  ) async {
    final cotisation = await (_db.select(
      _db.adhesionCotisations,
    )..where((t) => t.id.equals(o.adhesionCotisationId))).getSingle();
    final tetes = await _db.tetesDuMois(cotisation.familleId, moisDebut);
    final du = o.montantDue.value;
    Future<void> ligne(int? membreId, int montant) => _db
        .into(_db.obligationLignes)
        .insert(
          ObligationLignesCompanion.insert(
            obligationId: obligationId,
            membreId: Value(membreId),
            montant: montant,
            statut: StatutLigneObligation.active,
            cree: moisDebut,
          ),
        );
    if (tetes.isEmpty) {
      await ligne(null, du);
      return;
    }
    final part = du ~/ tetes.length;
    for (final (i, membreId) in tetes.indexed) {
      await ligne(
        membreId,
        i == tetes.length - 1 ? du - part * (tetes.length - 1) : part,
      );
    }
  }
}
