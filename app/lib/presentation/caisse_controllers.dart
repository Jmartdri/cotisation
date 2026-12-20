import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../composition/providers.dart';
import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../data/datasources/database.dart' show TransactionEntry;
import '../domain/values/motifs.dart';
import '../domain/values/statuts.dart';
import 'active_session_provider.dart';
import 'ui_mapper.dart';

/// S17 — période choisie par l'opérateur (« Ce mois · Session ·
/// Personnalisée »), puis type et motifs. L'état vit dans un provider pour
/// que l'AppBar (export CSV) voie exactement ce que la liste affiche.
enum PeriodeCaisse { ceMois, session, personnalisee }

enum TypeEcriture { tout, versements, decaissements }

class FiltresCaisse {
  const FiltresCaisse({
    this.periode = PeriodeCaisse.ceMois,
    this.debut,
    this.fin,
    this.type = TypeEcriture.tout,
    this.motifs = const {},
  });

  final PeriodeCaisse periode;

  /// Bornes de la période « Personnalisée » (dates civiles, `fin` incluse).
  final DateTime? debut;
  final DateTime? fin;
  final TypeEcriture type;

  /// Vide = tous les motifs.
  final Set<MotifDecaissement> motifs;

  FiltresCaisse copieAvec({
    PeriodeCaisse? periode,
    DateTime? debut,
    DateTime? fin,
    TypeEcriture? type,
    Set<MotifDecaissement>? motifs,
  }) => FiltresCaisse(
    periode: periode ?? this.periode,
    debut: debut ?? this.debut,
    fin: fin ?? this.fin,
    type: type ?? this.type,
    motifs: motifs ?? this.motifs,
  );
}

class FiltresCaisseNotifier extends Notifier<FiltresCaisse> {
  @override
  FiltresCaisse build() => const FiltresCaisse();

  void setPeriode(PeriodeCaisse periode) {
    // Le hors-personnalisée n'a pas de bornes libres.
    state = state.copieAvec(periode: periode, debut: null, fin: null);
  }

  void setBornes(DateTime debut, DateTime fin) => state = state.copieAvec(
    periode: PeriodeCaisse.personnalisee,
    debut: debut,
    fin: fin,
  );

  void setType(TypeEcriture type) => state = state.copieAvec(type: type);

  void toggleMotif(MotifDecaissement motif) {
    final motifs = {...state.motifs};
    motifs.contains(motif) ? motifs.remove(motif) : motifs.add(motif);
    state = state.copieAvec(motifs: motifs);
  }
}

final filtresCaisseProvider =
    NotifierProvider<FiltresCaisseNotifier, FiltresCaisse>(
      FiltresCaisseNotifier.new,
    );

/// Journal global (toutes écritures, toutes familles), réactif.
final ledgerGlobalProvider = StreamProvider<List<TransactionEntry>>(
  (ref) => ref.watch(databaseProvider).watchTransactionsGlobales(),
);

/// D37 (tranchée 20/12) : solde de caisse = Σ versements valides − Σ
/// décaissements valides, toutes familles confondues, depuis l'origine.
final soldeCaisseProvider = Provider<int>((ref) {
  final lignes = ref.watch(ledgerGlobalProvider).value ?? const [];
  var solde = 0;
  for (final t in lignes) {
    if (t.statut != StatutEcriture.valide) continue;
    solde += t.type == 'versement' ? t.montant.value : -t.montant.value;
  }
  return solde;
});

/// Bornes effectives de la période affichée (`fin` exclue, compatible
/// comparaison avec des horodatages). `null` = pas de filtre de date
/// (période « Session » sans session courante).
final bornesPeriodeProvider = Provider<(DateTime, DateTime)?>((ref) {
  final f = ref.watch(filtresCaisseProvider);
  switch (f.periode) {
    case PeriodeCaisse.ceMois:
      final a = ref.watch(horlogeProvider)();
      return (DateTime(a.year, a.month), DateTime(a.year, a.month + 1));
    case PeriodeCaisse.session:
      final s = ref.watch(sessionCouranteProvider);
      if (s == null) return null;
      // date_fin est un jour civil inclus.
      return (
        DateTime(s.dateDebut.year, s.dateDebut.month, s.dateDebut.day),
        DateTime(s.dateFin.year, s.dateFin.month, s.dateFin.day + 1),
      );
    case PeriodeCaisse.personnalisee:
      final d = f.debut;
      final f2 = f.fin;
      if (d == null || f2 == null) return null;
      return (
        DateTime(d.year, d.month, d.day),
        DateTime(f2.year, f2.month, f2.day + 1),
      );
  }
});

/// Lignes de la liste S17 : période + type + motifs, dans l'ordre du journal.
final ledgerFiltreProvider = Provider<List<TransactionEntry>>((ref) {
  final lignes = ref.watch(ledgerGlobalProvider).value ?? const [];
  final f = ref.watch(filtresCaisseProvider);
  final bornes = ref.watch(bornesPeriodeProvider);
  return [
    for (final t in lignes)
      if (_dansLaPeriode(t, bornes) &&
          _selonType(t, f.type) &&
          (f.motifs.isEmpty || (t.motif != null && f.motifs.contains(t.motif))))
        t,
  ];
});

bool _dansLaPeriode(TransactionEntry t, (DateTime, DateTime)? bornes) {
  if (bornes == null) return true;
  final jour = DateTime(t.date.year, t.date.month, t.date.day);
  return !jour.isBefore(bornes.$1) && jour.isBefore(bornes.$2);
}

bool _selonType(TransactionEntry t, TypeEcriture type) => switch (type) {
  TypeEcriture.tout => true,
  TypeEcriture.versements => t.type == 'versement',
  TypeEcriture.decaissements => t.type == 'decaissement',
};

/// Entrées / sorties de la période affichée (écritures valides seulement).
final totauxPeriodeProvider = Provider<(int, int)>((ref) {
  var entrees = 0, sorties = 0;
  for (final t in ref.watch(ledgerFiltreProvider)) {
    if (t.statut != StatutEcriture.valide) continue;
    if (t.type == 'versement') {
      entrees += t.montant.value;
    } else {
      sorties += t.montant.value;
    }
  }
  return (entrees, sorties);
});

/// Dossier d'export, injectable (les tests le pointent vers un dossier
/// temporaire ; la production écrit dans les documents de l'app).
final repertoireExportProvider = Provider<Future<String>>(
  (ref) => getApplicationDocumentsDirectory().then((d) => d.path),
);

/// Export de la période filtrée (A24) : CSV `;` décimal FR, renvoie le nom
/// du fichier écrit pour le retour visuel.
final exportCsvProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    final lignes = ref.read(ledgerFiltreProvider);
    final nom = 'caisse_${DateTime.now().millisecondsSinceEpoch}.csv';
    final dossier = await ref.read(repertoireExportProvider);
    await File(
      '$dossier${Platform.pathSeparator}$nom',
    ).writeAsString(caisseCsv(lignes));
    return nom;
  };
});

/// CSV de la période : séparateur `;` (Excel FR), montants entiers,
/// en-têtes dans l'ordre de la liste.
String caisseCsv(List<TransactionEntry> lignes) {
  final tampon = StringBuffer('date;type;famille;motif;montant;statut\n');
  for (final t in lignes) {
    final champs = [
      AppFormats.date(t.date),
      t.type == 'versement' ? AppTexts.filtreVersements : AppTexts.decaissement,
      t.familleNom ?? '',
      t.motif == null ? '' : libelleMotifDecaissement(t.motif!),
      t.montant.value.toString(),
      t.statut.name,
    ];
    tampon.writeln(champs.join(';'));
  }
  return tampon.toString();
}
