import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/datasources/database.dart';
import '../data/datasources/sauvegarde.dart';
import '../data/datasources/session_stockage.dart';
import '../data/repositories/ajustement_repository_impl.dart';
import '../data/repositories/auth_repository_impl.dart';
import '../data/repositories/bareme_repository_impl.dart';
import '../data/repositories/decaissement_repository_impl.dart';
import '../data/repositories/encaissement_repository_impl.dart';
import '../data/repositories/famille_repository_impl.dart';
import '../data/repositories/journal_audit_ecriture_impl.dart';
import '../data/repositories/journal_audit_repository_impl.dart';
import '../data/repositories/obligation_repository_impl.dart';
import '../data/repositories/session_repository_impl.dart';
import '../domain/models/utilisateur.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/savegarde.dart';
import '../domain/services/auth/authorisateur.dart';
import '../domain/services/auth/pin_hasher.dart';
import '../domain/services/bareme_service.dart';
import '../domain/services/famille_service.dart';
import '../domain/services/financial/adjustment_service.dart';
import '../domain/services/financial/contre_passation_service.dart';
import '../domain/services/financial/decaissement_service.dart';
import '../domain/services/financial/versement_service.dart';
import '../domain/services/membership_service.dart';
import '../domain/services/ouverture_mois_service.dart';
import '../domain/services/reconduction_service.dart';
import '../domain/services/session_service.dart';
import '../presentation/auth_controller.dart';
import '../domain/values/horloge.dart';

/// Sauvegarde (A25) : le port est posé sur la base courante. Écrasé en test
/// par un spy — l'UI ne parle jamais à Drift directement ici. Le premier
/// appel charge l'horodatage en mémoire : les lectures qui suivent sont
/// immédiates (jamais de flux pendu sur un plugin).
final savegardeProvider = Provider<Savegarde>((ref) {
  final sauvegarde = SavegardeDrift(ref.watch(databaseProvider));
  unawaited(sauvegarde.derniereExport());
  return sauvegarde;
});

/// Base SQLite applicative — singleton racine, fermée avec l'app.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Horloge réelle : seul point d'entrée du temps dans l'app (le domaine la
/// reçoit, ne la lit jamais seul).
final horlogeProvider = Provider<Horloge>((_) => DateTime.now);

// --- Identité locale (5.2) ---------------------------------------------------

/// Coût du hachage : 100 000 itérations en production (un login reste
/// instantané sur mobile) ; les tests l'écrasent pour rester rapides.
final pinHasherProvider = Provider((_) => PinHasher());

final sessionStockageProvider = Provider<SessionStockage>(
  (_) => const SessionStockageSecurisee(),
);

final depotUtilisateursProvider = Provider(
  (ref) => DriftDepotUtilisateurs(
    ref.watch(databaseProvider),
    ref.watch(pinHasherProvider),
  ),
);

/// Port d'auth typé sur l'interface (domaine) : le test peut poser un faux
/// pilotable (fenêtre de `login` observable) sans factory séparée.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => DriftAuthRepository(
    db: ref.watch(databaseProvider),
    depot: ref.watch(depotUtilisateursProvider),
    stockage: ref.watch(sessionStockageProvider),
    hasher: ref.watch(pinHasherProvider),
  ),
);

/// Lecture de l'identité courante pour le moteur (5.2).
final authorisateurProvider = Provider<Authorisateur>(
  (ref) => _AuteurDuState(ref),
);

/// Adaptateur présentation → domaine : le domaine ignore Riverpod.
class _AuteurDuState implements Authorisateur {
  _AuteurDuState(this._ref);

  final Ref _ref;

  @override
  FutureOr<Utilisateur?> get courant {
    final etat = _ref.read(authControllerProvider);
    if (etat is! AsyncLoading) return etat.value;
    // Restauration de session en cours (démarrage à froid, premier appel) :
    // la commande attend le dépôt d'auth plutôt que de refuser sur un
    // `value` pas encore résolu.
    return _ref.read(authRepositoryProvider).currentUser();
  }
}

final sessionRepositoryProvider = Provider(
  (ref) => SessionRepositoryImpl(
    ref.watch(databaseProvider),
    horloge: ref.watch(horlogeProvider),
  ),
);

final baremeRepositoryProvider = Provider(
  (ref) => BaremeRepositoryImpl(ref.watch(databaseProvider)),
);

final familleRepositoryProvider = Provider(
  (ref) => FamilleRepositoryImpl(ref.watch(databaseProvider)),
);

final obligationRepositoryProvider = Provider(
  (ref) => ObligationRepositoryImpl(ref.watch(databaseProvider)),
);

/// Lecture du journal d'audit (6.3).
final journalAuditRepositoryProvider = Provider(
  (ref) => JournalAuditRepositoryImpl(ref.watch(databaseProvider)),
);

/// Écriture du journal (règle 31, 6.4) : les services sans `FamilleRepository`
/// journalisent par ce port.
final journalAuditWriterProvider = Provider(
  (ref) => JournalAuditWriterDrift(ref.watch(databaseProvider)),
);

final sessionServiceProvider = Provider(
  (ref) => SessionService(
    ref.watch(sessionRepositoryProvider),
    baremes: ref.watch(baremeRepositoryProvider),
    journal: ref.watch(journalAuditWriterProvider),
    auteurs: ref.watch(authorisateurProvider),
  ),
);

final baremeServiceProvider = Provider(
  (ref) => BaremeService(
    ref.watch(sessionRepositoryProvider),
    ref.watch(baremeRepositoryProvider),
    journal: ref.watch(journalAuditWriterProvider),
  ),
);

final familleServiceProvider = Provider(
  (ref) => FamilleService(
    ref.watch(sessionRepositoryProvider),
    ref.watch(familleRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
    db: ref.watch(databaseProvider),
  ),
);

/// Mouvements de membres (2.2) : entrée, sortie, transfert F→G.
final membershipServiceProvider = Provider(
  (ref) => MembershipService(
    ref.watch(familleRepositoryProvider),
    ref.watch(sessionRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
    db: ref.watch(databaseProvider),
  ),
);

/// Reconduction des familles dans une nouvelle session (2.3, §4.5).
final reconductionServiceProvider = Provider(
  (ref) => ReconductionService(
    ref.watch(familleRepositoryProvider),
    ref.watch(sessionRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
  ),
);

/// Automate d'ouverture de mois (3.1) — un seul exemplaire pour l'app.
/// Caisse (4.1) : encaissements et lettrage FIFO automatique.
final encaissementRepositoryProvider = Provider(
  (ref) => EncaissementRepositoryImpl(ref.watch(databaseProvider)),
);

final versementServiceProvider = Provider(
  (ref) => VersementService(
    encaissements: ref.watch(encaissementRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
    journal: ref.watch(journalAuditWriterProvider),
  ),
);

/// Sorties de caisse (4.2) : décaissements plafonnés et contre-passation.
final decaissementRepositoryProvider = Provider(
  (ref) => DecaissementRepositoryImpl(ref.watch(databaseProvider)),
);

final decaissementServiceProvider = Provider(
  (ref) => DecaissementService(
    decaissements: ref.watch(decaissementRepositoryProvider),
    caisse: ref.watch(encaissementRepositoryProvider),
    sessions: ref.watch(sessionRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
    journal: ref.watch(journalAuditWriterProvider),
    auteurs: ref.watch(authorisateurProvider),
  ),
);

final contrePassationServiceProvider = Provider(
  (ref) => ContrePassationService(
    caisse: ref.watch(encaissementRepositoryProvider),
    decaissements: ref.watch(decaissementRepositoryProvider),
    versements: ref.watch(versementServiceProvider),
    journal: ref.watch(journalAuditWriterProvider),
  ),
);

/// Ajustements et remboursement de cotisation (4.3, D34/règle 26).
final ajustementRepositoryProvider = Provider(
  (ref) => AjustementRepositoryImpl(ref.watch(databaseProvider)),
);

final adjustmentServiceProvider = Provider(
  (ref) => AdjustmentService(
    ajustements: ref.watch(ajustementRepositoryProvider),
    caisse: ref.watch(encaissementRepositoryProvider),
    decaissements: ref.watch(decaissementRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
    journal: ref.watch(journalAuditWriterProvider),
    auteurs: ref.watch(authorisateurProvider),
  ),
);

final ouvertureMoisServiceProvider = Provider(
  (ref) => OuvertureMoisService(
    sessions: ref.watch(sessionRepositoryProvider),
    familles: ref.watch(familleRepositoryProvider),
    baremes: ref.watch(baremeRepositoryProvider),
    obligations: ref.watch(obligationRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
    // Déclencheur b (règle 18) : le crédit disponible éponge la nouvelle
    // obligation dans la transaction même du mois.
    onMoisOuvert: (_, _) => ref.watch(versementServiceProvider).imputerCredit(),
  ),
);
