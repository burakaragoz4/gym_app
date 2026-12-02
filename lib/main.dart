import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'demo_api.dart';
import 'firebase_options.dart';
import 'trainer_app.dart';

/// Set at build time with `--dart-define`. Without `API_BASE_URL` the app runs
/// on built-in sample data that is never saved, and without sign-in.
const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

const _appearanceKey = 'appearance_mode';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final appearance = GymAppearance(
    mode: AppearanceMode.values.firstWhere(
      (mode) => mode.name == prefs.getString(_appearanceKey),
      orElse: () => AppearanceMode.system,
    ),
  );
  appearance.addListener(
    () => prefs.setString(_appearanceKey, appearance.mode.name),
  );

  if (_apiBaseUrl.isEmpty) {
    runApp(GymApp(api: InMemoryGymApi(), appearance: appearance));
    return;
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(GymApp(appearance: appearance));
}

class GymApp extends StatefulWidget {
  /// Without [api] the app asks the user to sign in and talks to
  /// `API_BASE_URL` on their behalf.
  const GymApp({super.key, this.api, this.appearance});

  final GymApi? api;

  /// Light/dark settings; a default one is created when omitted.
  final GymAppearance? appearance;

  @override
  State<GymApp> createState() => _GymAppState();
}

class _GymAppState extends State<GymApp> {
  late final _appearance = widget.appearance ?? GymAppearance();

  @override
  Widget build(BuildContext context) {
    return MediaQuery.fromView(
      view: View.of(context),
      child: AppearanceScope(
        appearance: _appearance,
        builder: (context, palette) => MaterialApp(
          title: 'Form Studio',
          debugShowCheckedModeBanner: false,
          locale: const Locale('tr'),
          supportedLocales: const [Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: palette.toTheme(),
          home: switch (widget.api) {
            final api? => TrainerApp(api: api),
            null => const SignInGate(baseUrl: _apiBaseUrl),
          },
        ),
      ),
    );
  }
}
