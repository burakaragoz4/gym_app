import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/demo_api.dart';
import 'package:gym_app/main.dart';
import 'package:gym_app/trainer_app.dart';

class _FakeAuth implements DeviceAuth {
  bool answer = true;
  int prompts = 0;

  @override
  Future<String?> methodName() async => 'Face ID';

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return answer;
  }
}

void main() {
  group('AppLock', () {
    late _FakeAuth auth;
    late DateTime now;
    AppLock make({bool enabled = false, List<bool>? saved}) => AppLock(
      auth: auth,
      enabled: enabled,
      clock: () => now,
      onEnabledChanged: saved?.add,
    );

    setUp(() {
      auth = _FakeAuth();
      now = DateTime(2026, 12, 2, 12);
    });

    test('is locked on start only when enabled', () {
      expect(make().locked, isFalse);
      expect(make(enabled: true).locked, isTrue);
    });

    test('turning on requires a successful check', () async {
      final saved = <bool>[];
      final lock = make(saved: saved);
      auth.answer = false;
      expect(await lock.enable(), isFalse);
      expect(lock.enabled, isFalse);

      auth.answer = true;
      expect(await lock.enable(), isTrue);
      expect(lock.enabled, isTrue);
      expect(lock.locked, isFalse);
      expect(saved, [true]);
    });

    test('short trips away keep it open, long ones lock it', () async {
      final lock = make(enabled: true);
      await lock.unlock();
      expect(lock.locked, isFalse);

      lock.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(lock.hidden, isTrue, reason: 'app switcher shows a cover');
      now = now.add(const Duration(seconds: 10));
      lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(lock.locked, isFalse);
      expect(lock.hidden, isFalse);

      lock.didChangeAppLifecycleState(AppLifecycleState.paused);
      now = now.add(AppLock.grace + const Duration(seconds: 1));
      lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(lock.locked, isTrue);
    });

    test('a failed check keeps it locked', () async {
      final lock = make(enabled: true);
      auth.answer = false;
      await lock.unlock();
      expect(lock.locked, isTrue);
      auth.answer = true;
      await lock.unlock();
      expect(lock.locked, isFalse);
    });

    test('locks once a restored session arrives after start', () {
      // Firebase reports the saved session a moment after start.
      final lock = AppLock(auth: auth, enabled: true, signedIn: false);
      var notified = 0;
      lock.addListener(() => notified++);
      expect(lock.locked, isFalse);

      lock.signedInChanged(true);
      expect(lock.locked, isTrue);
      expect(notified, 1, reason: 'the gate must rebuild to show the lock');
    });

    test('a fresh password sign-in does not ask again', () {
      final lock = AppLock(auth: auth, enabled: true, signedIn: false);
      lock.signedInChanged(false);
      // Still signed out: start-up shows the sign-in screen.
      expect(lock.locked, isFalse);
      lock.signedInChanged(true);
      expect(lock.locked, isFalse);
    });

    test('signing out and back in with the password unlocks', () async {
      final lock = make(enabled: true);
      lock.signedInChanged(false);
      lock.signedInChanged(true);
      expect(lock.locked, isFalse);
    });
  });

  testWidgets('lock screen covers the app until unlocked', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = _FakeAuth()..answer = false;
    final lock = AppLock(auth: auth, enabled: true);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi(), lock: lock));
    await tester.pumpAndSettle();

    // Asked automatically once; it failed, so the lock screen stays.
    expect(auth.prompts, 1);
    expect(find.text('Form Studio kilitli'), findsOneWidget);

    auth.answer = true;
    await tester.tap(find.text('Kilidi aç'));
    await tester.pumpAndSettle();
    expect(find.text('Form Studio kilitli'), findsNothing);
    expect(find.text('Bugün kontrol sende.'), findsOneWidget);
  });
}
