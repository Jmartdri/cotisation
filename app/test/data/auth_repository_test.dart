import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/session_stockage.dart';
import 'package:cotisation/data/repositories/auth_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/utilisateur.dart';
import 'package:cotisation/domain/repositories/depot_utilisateurs.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/pin.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// 5.2 — l'identité en base : PIN jamais en clair, login par PIN seul,
/// session qui survit au redémarrage, et la FK auteur sur les écritures.
class _StockageSimule implements SessionStockage {
  int? _id;

  @override
  Future<int?> lire() async => _id;

  @override
  Future<void> ecrire(int utilisateurId) async => _id = utilisateurId;

  @override
  Future<void> effacer() async => _id = null;
}

void main() {
  late AppDatabase db;
  late PinHasher hasher;
  late DepotUtilisateurs depot;
  late _StockageSimule stockage;
  late DriftAuthRepository auth;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    hasher = PinHasher(iterations: 200);
    depot = DriftDepotUtilisateurs(db, hasher);
    stockage = _StockageSimule();
    auth = DriftAuthRepository(
      db: db,
      depot: depot,
      stockage: stockage,
      hasher: hasher,
    );
  });

  tearDown(() => db.close());

  Future<Utilisateur> operatrice({String pin = '2468'}) => depot.creer(
    nom: 'Odile',
    role: RoleUtilisateur.operateur,
    pin: Pin.saisi(pin),
  );

  test('le compte gestionnaire seedé naît avec la base, sans PIN', () async {
    final comptes = await depot.tout();
    expect(comptes, hasLength(1));
    final graine = comptes.single;
    expect(graine.nom, 'Opérateur');
    expect(graine.role, RoleUtilisateur.gestionnaire);
    expect(graine.aUnPin, isFalse);
    // Repli O1 provisoire : personne ne peut encore se connecter.
    expect((await auth.currentUser())?.id, graine.id);
  });

  test('login par PIN, session restaurée après redémarrage', () async {
    final odile = await operatrice();
    final connectee = await auth.login(Pin.saisi('2468'));
    expect(connectee.id, odile.id);
    expect(await auth.currentUser(), isNotNull);

    // « Redémarrage » : nouveaux dépôts, même stockage sécurisé.
    final apresRedemarrage = DriftAuthRepository(
      db: db,
      depot: DriftDepotUtilisateurs(db, hasher),
      stockage: stockage,
      hasher: hasher,
    );
    expect((await apresRedemarrage.currentUser())?.id, odile.id);
  });

  test('PIN erroné refusé sans dire pourquoi', () async {
    await operatrice();
    await expectLater(
      auth.login(Pin.saisi('1111')),
      throwsA(isA<PinIncorrectError>()),
    );
    expect(await auth.currentUser(), isNull);
  });

  test(
    'logout : plus d’utilisateur courant, repli éteint par le PIN posé',
    () async {
      await operatrice();
      await auth.login(Pin.saisi('2468'));
      await auth.logout();
      // Un PIN existe désormais : le repli bootstrap ne peut plus couvrir
      // une déconnexion —currentUser répond null jusqu'au prochain login.
      expect(await auth.currentUser(), isNull);
    },
  );

  test(
    'deux comptes ne partagent jamais le même PIN (login par PIN seul)',
    () async {
      await operatrice(pin: '2468');
      await expectLater(
        operatrice(pin: '2468'),
        throwsA(isA<PinDejaPrisError>()),
      );
    },
  );

  test('definirPin remplace le PIN en vigueur', () async {
    final odile = await operatrice(pin: '2468');
    await depot.definirPin(odile.id!, Pin.saisi('13579'));
    expect(auth.login(Pin.saisi('2468')), throwsA(isA<PinIncorrectError>()));
    expect((await auth.login(Pin.saisi('13579'))).id, odile.id);
  });

  test(
    'le PIN ne jamais en clair : inspection brute de la table (DoD)',
    () async {
      await operatrice(pin: '1357');
      final rows = await db.customSelect('SELECT * FROM utilisateurs').get();
      for (final row in rows) {
        final brut = row.data.toString();
        expect(brut, isNot(contains('1357')));
        final stock = row.read<String?>('pin_stock');
        if (stock != null) expect(stock, startsWith(r'pbkdf2$sha256$'));
      }
    },
  );

  test('deverrouiller apres verrou : session toujours en stockage → meme '
      'utilisateur (verrou ≠ logout)', () async {
    final odile = await operatrice();
    await auth.login(Pin.saisi('2468'));
    // Le verrou n'appelle jamais logout : l'id de session reste posé…
    expect(await stockage.lire(), odile.id);
    // …et deverrouiller relit exactement ce même id, sans rien écrire.
    final idAvant = await stockage.lire();
    expect((await auth.deverrouiller()).id, odile.id);
    expect(await stockage.lire(), idAvant);
  });

  test(
    'deverrouiller sans session (vrai logout) : erreur typée, pas de session '
    'fantôme',
    () async {
      await operatrice();
      await auth.login(Pin.saisi('2468'));
      await auth.logout();
      await expectLater(
        auth.deverrouiller(),
        throwsA(isA<PinIncorrectError>()),
      );
      expect(await auth.currentUser(), isNull);
      expect(await stockage.lire(), isNull);
    },
  );

  test(
    'deverrouiller n’écrit aucun nouveau secret, le hash est intact',
    () async {
      final odile = await operatrice(pin: '1357');
      await auth.login(Pin.saisi('1357'));
      Future<String> stockAvant() async {
        final row = await (db.select(
          db.utilisateurs,
        )..where((t) => t.id.equals(odile.id!))).getSingle();
        return row.pinStock!;
      }

      final avant = await stockAvant();

      expect((await auth.deverrouiller()).id, odile.id);

      // Même enveloppe PBKDF2 qu'avant : deverrouiller ne régénère rien.
      expect(await stockAvant(), avant);
      final brut = (await db.customSelect('SELECT * FROM utilisateurs').get())
          .map((r) => r.data.toString())
          .join('\n');
      expect(brut, isNot(contains('1357')));
    },
  );

  test('encaisse_par et traite_par sont des utilisateurs (FK, DoD)', () async {
    final auteur = await operatrice();
    final inconnu = auteur.id! + 100;
    final personneId = await db
        .into(db.personnes)
        .insert(PersonnesCompanion.insert(nom: 'Awa'));
    final familleId = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: 'R',
            dateCreation: DateTime(2026, 1, 1),
            statut: StatutFamille.active,
          ),
        );
    final sessionId = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            libelle: 'S1',
            dateDebut: DateTime(2026, 1, 1),
            dateFin: DateTime(2026, 12, 31),
            nbMois: 12,
            statut: StatutSession.active,
          ),
        );

    Future<void> insererVersementSansAuteur() => db
        .into(db.versements)
        .insert(
          VersementsCompanion.insert(
            familleId: familleId,
            payeurPersonneId: personneId,
            montant: 100,
            date: DateTime(2026, 1, 1),
            encaissePar: inconnu,
            statut: StatutEcriture.valide,
          ),
        );
    await expectLater(insererVersementSansAuteur(), throwsForeignKeys);

    Future<void> insererDecaissementSansAuteur() => db
        .into(db.decaissements)
        .insert(
          DecaissementsCompanion.insert(
            sessionId: sessionId,
            familleId: familleId,
            montant: 100,
            motif: MotifDecaissement.autre,
            date: DateTime(2026, 1, 1),
            traitePar: inconnu,
            statut: StatutEcriture.valide,
          ),
        );
    await expectLater(insererDecaissementSansAuteur(), throwsForeignKeys);

    // Même écriture avec un auteur réel : passe.
    await db
        .into(db.versements)
        .insert(
          VersementsCompanion.insert(
            familleId: familleId,
            payeurPersonneId: personneId,
            montant: 100,
            date: DateTime(2026, 1, 1),
            encaissePar: auteur.id!,
            statut: StatutEcriture.valide,
          ),
        );
  });
}

final throwsForeignKeys = throwsA(
  predicate<Object>((e) => '$e'.toLowerCase().contains('foreign key')),
);
