import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/datasources/database.dart';
import '../data/repositories/bareme_repository_impl.dart';
import '../data/repositories/encaissement_repository_impl.dart';
import '../data/repositories/famille_repository_impl.dart';
import '../data/repositories/obligation_repository_impl.dart';
import '../data/repositories/session_repository_impl.dart';
import '../domain/services/bareme_service.dart';
import '../domain/services/famille_service.dart';
import '../domain/services/financial/versement_service.dart';
import '../domain/services/membership_service.dart';
import '../domain/services/ouverture_mois_service.dart';
import '../domain/services/reconduction_service.dart';
import '../domain/services/session_service.dart';
import '../domain/values/horloge.dart';

/// Base SQLite applicative — singleton racine, fermée avec l'app.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Horloge réelle : seul point d'entrée du temps dans l'app (le domaine la
/// reçoit, ne la lit jamais seul).
final horlogeProvider = Provider<Horloge>((_) => DateTime.now);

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

final sessionServiceProvider = Provider(
  (ref) => SessionService(
    ref.watch(sessionRepositoryProvider),
    baremes: ref.watch(baremeRepositoryProvider),
  ),
);

final baremeServiceProvider = Provider(
  (ref) => BaremeService(
    ref.watch(sessionRepositoryProvider),
    ref.watch(baremeRepositoryProvider),
  ),
);

final familleServiceProvider = Provider(
  (ref) => FamilleService(
    ref.watch(sessionRepositoryProvider),
    ref.watch(familleRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
  ),
);

/// Mouvements de membres (2.2) : entrée, sortie, transfert F→G.
final membershipServiceProvider = Provider(
  (ref) => MembershipService(
    ref.watch(familleRepositoryProvider),
    ref.watch(sessionRepositoryProvider),
    horloge: ref.watch(horlogeProvider),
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
