import 'package:cotisation/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/datasources/session_stockage.dart';
import 'presentation/preferences_store.dart';
import 'presentation/garde_global.dart';
import 'presentation/routes.dart';
import 'presentation/theme_controllers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PreferencesStore.initialiser();
  // La session d'identité doit être en mémoire avant le premier écran.
  await SessionStockageSecurisee.rehydrater();

  runApp(const ProviderScope(child: CotisationApp()));
}

class CotisationApp extends ConsumerWidget {
  const CotisationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = switch (ref.watch(controleurThemeProvider)) {
      themeClair => ThemeMode.light,
      themeSombre => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp.router(
      title: 'Cotisation Familiale',
      theme: AppTheme.de(Brightness.light),
      darkTheme: AppTheme.de(Brightness.dark),
      themeMode: themeMode,
      // 6.7 T7 : l'app est française — sélecteurs de date et textes système
      // Material/Cupertino suivent la locale, pas l'anglais de l'émulateur.
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(goRouterProvider),
      debugShowCheckedModeBanner: false,
      // Garde GLOBAL (6.3 revue) : la porte S27 doit couvrir les routes
      // POUSSEES, qui vivent dans le Navigator racine AU-DESSUS du shell —
      // le corps du shell seul ne les masque pas. Le routeur construit ses
      // pages via `builder`, donc le passe-through habille chaque page ; la
      // porte remplace chaque page, push compris. L'URL reste dans le
      // routeur (la coque ne navigue jamais).
      builder: (_, enfant) =>
          GardeGlobal(enfant: enfant ?? const SizedBox.shrink()),
    );
  }
}
