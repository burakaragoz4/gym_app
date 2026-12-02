import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'demo_api.dart';
import 'firebase_options.dart';
import 'trainer_app.dart';

/// Set at build time with `--dart-define`. Without `API_BASE_URL` the app runs
/// on built-in sample data that is never saved, and without sign-in.
const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

Future<void> main() async {
  if (_apiBaseUrl.isEmpty) {
    runApp(GymApp(api: InMemoryGymApi()));
    return;
  }
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const GymApp());
}

class GymApp extends StatelessWidget {
  /// Without [api] the app asks the user to sign in and talks to
  /// `API_BASE_URL` on their behalf.
  const GymApp({super.key, this.api});

  final GymApi? api;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC9F36A);
    const ink = Color(0xFF18231D);

    return MaterialApp(
      title: 'Form Studio',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F5F0),
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.light,
          surface: const Color(0xFFF4F5F0),
          primary: ink,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F5F0),
          foregroundColor: ink,
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: accent,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            return TextStyle(
              color: states.contains(WidgetState.selected)
                  ? ink
                  : const Color(0xFF7E8780),
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
            );
          }),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4F5F0),
          hintStyle: const TextStyle(color: Color(0xFF939B94)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: ink, width: 1.2),
          ),
        ),
      ),
      home: switch (api) {
        final api? => TrainerApp(api: api),
        null => const SignInGate(baseUrl: _apiBaseUrl),
      },
    );
  }
}
