import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/datasources/database.dart';
import '../data/repositories/bareme_repository_impl.dart';
import '../data/repositories/famille_repository_impl.dart';
import '../data/repositories/session_repository_impl.dart';
import '../domain/services/bareme_service.dart';
import '../domain/services/famille_service.dart';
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
  (ref) => SessionRepositoryImpl(ref.watch(databaseProvider)),
);

final baremeRepositoryProvider = Provider(
  (ref) => BaremeRepositoryImpl(ref.watch(databaseProvider)),
);

final familleRepositoryProvider = Provider(
  (ref) => FamilleRepositoryImpl(ref.watch(databaseProvider)),
);

final sessionServiceProvider = Provider(
  (ref) => SessionService(ref.watch(sessionRepositoryProvider)),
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
