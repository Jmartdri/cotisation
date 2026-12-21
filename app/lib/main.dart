import 'package:cotisation/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/datasources/session_stockage.dart';
import 'presentation/preferences_store.dart';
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
      routerConfig: ref.watch(goRouterProvider),
      debugShowCheckedModeBanner: false,
    );
  }
}
