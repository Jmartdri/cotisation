/// Calculs du « mois d'effet » — cœur du principe de transaction claire (D30).
///
/// Point **O2 non tranché** : lecture par défaut = **toujours le 1er du mois
/// suivant**, même si l'événement est daté du 1er (option a). Décision
/// centralisée ici pour basculer sans toucher au reste du domaine.
/// Marquer les usages critiques par `// O2 pending`.
library;

/// Normalise [date] à minuit (ignore l'heure).
DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Le 1er du mois de [date].
DateTime premierDuMois(DateTime date) => DateTime(date.year, date.month);

/// Le 1er du mois **suivant** [date] — date d'effet d'un événement (règles 5-6).
/// O2 provisoire (option a) : même si [date] est un 1er, on passe au mois d'après.
DateTime moisSuivant(DateTime date) => DateTime(date.year, date.month + 1);

/// Vrai si [date] est exactement le 1ᵉʳ du mois **à minuit** (suivi 6.1) :
/// une heure/minute/seconde/nonante résiduelle dénonce une date venue d'une
/// horloge brute, jamais de `premierDuMois`/`moisSuivant` — la refuser ici
/// piège le bug à la source plutôt que dans les arrondis de mois.
bool estPremierDuMois(DateTime date) =>
    date.day == 1 &&
    date.hour == 0 &&
    date.minute == 0 &&
    date.second == 0 &&
    date.millisecond == 0 &&
    date.microsecond == 0;

const List<String> _moisFr = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// « mars 2026 » — résumé lisible des lignes d'audit (règle 31) ; le domaine
/// ne dépend pas de la présentation (`AppFormats.mois` a le même rendu).
String libelleMoisFr(DateTime date) =>
    '${_moisFr[date.month - 1]} ${date.year}';

/// « 05/03/2026 » — jour court pour les messages qui nomment une date borne.
String libelleJourFr(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Écart de mois entre deux dates, mois bornes inclus
/// (01/01/2026 → 31/12/2026 = 12).
int ecartMois(DateTime debut, DateTime fin) =>
    (fin.year - debut.year) * 12 + (fin.month - debut.month) + 1;

/// Les périodes d'effet [debutA, finA] et [debutB, finB] partagent-elles un
/// mois ? Comparaison **inclusive** depuis 6.7 : une fin = 1ᵉʳ du mois de
/// sortie, ce mois compte. Une fin `null` = période ouverte.
bool periodesChevauchent(
  DateTime debutA,
  DateTime? finA,
  DateTime debutB,
  DateTime? finB,
) {
  final aCouvreDebutB = finA == null || !debutB.isAfter(finA);
  final bCouvreDebutA = finB == null || !debutA.isAfter(finB);
  return aCouvreDebutB && bCouvreDebutA;
}
