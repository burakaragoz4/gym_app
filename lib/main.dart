import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'demo_api.dart';
import 'firebase_options.dart';
import 'trainer_app.dart';

/// Set at build time with `--dart-define`. Without `API_BASE_URL` the app runs
/// on built-in sample data that is never saved, and without sign-in.
const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// App Store screenshots only, on sample data: `trainer:<tab>`,
/// `member-profile:<tab>` or `member:<tab>`. Ignored when `API_BASE_URL` is
/// set.
const _screenshot = String.fromEnvironment('SCREENSHOT');

const _appearanceKey = 'appearance_mode';
const _appLockKey = 'app_lock_enabled';
const _remoteUiKey = 'remote_ui';
const _accentKey = 'brand_accent';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final appearance = GymAppearance(
    mode: AppearanceMode.values.firstWhere(
      (mode) => mode.name == prefs.getString(_appearanceKey),
      orElse: () => AppearanceMode.system,
    ),
    // The last known studio color, so the app opens in it even offline.
    accent: colorFromHex(prefs.getString(_accentKey)),
    // The last published supervisor settings, likewise.
    remote: RemoteUi.fromCache(prefs.getString(_remoteUiKey)),
  );
  appearance.addListener(() {
    prefs.setString(_appearanceKey, appearance.mode.name);
    final accent = appearance.accent;
    accent == null
        ? prefs.remove(_accentKey)
        : prefs.setString(_accentKey, colorToHex(accent));
  });
  final demo = _apiBaseUrl.isEmpty;
  if (!demo) {
    // Not awaited: a slow network must not delay start-up. A failed fetch
    // keeps the cached color.
    fetchBranding(baseUrl: _apiBaseUrl).then((result) {
      if (result case (ok: true, :final accent)) {
        appearance.accent = colorFromHex(accent);
      }
    });
  }
  VoidCallback? refreshNow;
  final build = int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
  if (!demo) {
    // Fetched now and whenever the app comes back after a while; a failed
    // fetch keeps what the phone already has.
    DateTime? fetchedAt;
    Future<void> refreshRemoteUi({bool force = false}) async {
      final now = DateTime.now();
      if (!force &&
          fetchedAt != null &&
          now.difference(fetchedAt!) < const Duration(minutes: 5)) {
        return;
      }
      fetchedAt = now;
      final result = await RemoteUi.fetch(baseUrl: _apiBaseUrl);
      if (result == null) return;
      if (result.ui.version != appearance.remote.version) {
        appearance.remote = result.ui;
      }
      await prefs.setString(_remoteUiKey, result.raw);
    }

    unawaited(refreshRemoteUi());
    refreshNow = () => unawaited(refreshRemoteUi(force: true));
    AppLifecycleListener(onResume: () => unawaited(refreshRemoteUi()));
  }
  if (!demo) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  final lock = AppLock(
    auth: LocalDeviceAuth(),
    enabled: prefs.getBool(_appLockKey) ?? false,
    onEnabledChanged: (enabled) => prefs.setBool(_appLockKey, enabled),
    // Firebase reports a restored session a moment after start; until then
    // the user counts as signed out, and nothing is shown that needs locking.
    signedIn: demo,
  );
  if (!demo) {
    FirebaseAuth.instance.authStateChanges().listen(
      (user) => lock.signedInChanged(user != null),
    );
  }

  final demoApi = demo ? InMemoryGymApi() : null;
  if (demoApi != null && _screenshot.isNotEmpty) {
    await _stageScreenshot(demoApi);
  }

  runApp(
    GymApp(
      api: demoApi,
      appearance: appearance,
      lock: lock,
      build: build,
      onRefreshRemoteUi: refreshNow,
    ),
  );
}

class GymApp extends StatefulWidget {
  /// Without [api] the app asks the user to sign in and talks to
  /// `API_BASE_URL` on their behalf.
  const GymApp({
    super.key,
    this.api,
    this.appearance,
    this.lock,
    this.build,
    this.onRefreshRemoteUi,
  });

  /// This app's build number, for the panel's minimum-version check.
  final int? build;

  /// Fetches the panel's settings again (the maintenance screen's retry).
  final VoidCallback? onRefreshRemoteUi;

  final GymApi? api;

  /// Light/dark settings; a default one is created when omitted.
  final GymAppearance? appearance;

  /// Face ID / passcode lock; none when omitted.
  final AppLock? lock;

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
          builder: (context, child) => RemoteAppGate(
            appBuild: widget.build,
            onRetry: widget.onRefreshRemoteUi,
            child: switch (widget.lock) {
              final lock? => AppLockGate(lock: lock, child: child!),
              null => child!,
            },
          ),
          home: switch (widget.api) {
            final InMemoryGymApi api when _screenshot.isNotEmpty =>
              _screenshotHome(api),
            final api? => TrainerApp(api: api),
            null => const SignInGate(baseUrl: _apiBaseUrl),
          },
        ),
      ),
    );
  }
}

/// Fills the sample studio with what the store pictures should show: a
/// trainer name and a member's pending lesson request.
Future<void> _stageScreenshot(InMemoryGymApi api) async {
  await api.setTrainerName('Ahmet Yücel');
  final day = DateTime.now().add(const Duration(days: 2));
  await api.requestLesson(
    startsAt: DateTime(day.year, day.month, day.day, 18),
    durationMinutes: 60,
    note: 'Bacak günü yapalım mı?',
  );
}

Widget _screenshotHome(InMemoryGymApi api) {
  final [kind, tab] = [..._screenshot.split(':'), '0'].take(2).toList();
  final index = int.tryParse(tab) ?? 0;
  return switch (kind) {
    'member' => MemberApp(
      api: api,
      account: SignedInAccount(email: 'ayse@example.com', signOut: () {}),
      initialTab: index,
    ),
    'member-profile' => TrainerApp(api: api, openMemberTab: index),
    _ => TrainerApp(api: api, initialTab: index),
  };
}
