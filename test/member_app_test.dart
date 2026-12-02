import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/api.dart';
import 'package:gym_app/trainer_app.dart';

class _FakeMemberApi implements MemberApi {
  String? savedNotes;

  @override
  Future<ApiMember> me() async => ApiMember(
    id: 'm1',
    fullName: 'Musab Yücel',
    phone: '',
    goal: 'Güç kazanımı',
    status: 'active',
    hasAccount: true,
    workoutDays: [
      ApiWorkoutDay(
        id: 'd1',
        title: 'Üst vücut',
        exercises: const [
          ApiExercise(
            id: 'e1',
            name: 'Göğüs press',
            sets: 3,
            reps: 10,
            restSeconds: 90,
          ),
        ],
      ),
    ],
    measurements: [
      ApiMeasurement(
        id: 'w1',
        measuredOn: DateTime(2026, 11, 20),
        values: const {'weight_kg': 80.5},
      ),
    ],
  );

  @override
  Future<List<ApiLesson>> myLessons(DateTime from, DateTime to) async {
    final start = DateTime.now().add(const Duration(days: 1));
    final at = DateTime(start.year, start.month, start.day, 10);
    return [
      ApiLesson(
        id: 'l1',
        memberId: 'm1',
        memberName: 'Musab Yücel',
        startsAt: at,
        endsAt: at.add(const Duration(minutes: 45)),
        lessonType: 'Özel ders',
        note: '',
        workoutDayId: 'd1',
        workoutDayTitle: 'Üst vücut',
      ),
    ];
  }

  @override
  Future<void> setMyNutritionNotes(String notes) async {
    savedNotes = notes;
  }

  @override
  Future<void> deleteMe() async {}
}

void main() {
  group('inviteCodeFromUri', () {
    test('reads app and web invite links', () {
      expect(
        inviteCodeFromUri(Uri.parse('formstudio://invite/ABCD-EFGH-JKMN-PQRS')),
        'ABCD-EFGH-JKMN-PQRS',
      );
      expect(
        inviteCodeFromUri(
          Uri.parse('https://gymapi.example:8443/invite/ABCD-EFGH-JKMN-PQRS'),
        ),
        'ABCD-EFGH-JKMN-PQRS',
      );
    });

    test('ignores other links', () {
      expect(inviteCodeFromUri(Uri.parse('formstudio://invite')), isNull);
      expect(inviteCodeFromUri(Uri.parse('formstudio://other/x')), isNull);
      expect(inviteCodeFromUri(Uri.parse('https://example.com/')), isNull);
    });
  });

  testWidgets('member sees their own plan read-only and edits notes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FakeMemberApi();
    await tester.pumpWidget(
      MaterialApp(
        home: MemberApp(
          api: api,
          account: SignedInAccount(email: 'musab@example.com', signOut: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Merhaba Musab'), findsOneWidget);
    expect(find.textContaining('Yarın · 10:00'), findsOneWidget);

    await tester.tap(find.text('Antrenman'));
    await tester.pumpAndSettle();
    expect(find.text('Göğüs press'), findsOneWidget);
    expect(find.text('Hareket ekle'), findsNothing);
    expect(find.byTooltip('Günü sil'), findsNothing);

    await tester.tap(find.text('Ölçümler'));
    await tester.pumpAndSettle();
    expect(find.text('Ölçüm ekle'), findsNothing);
    expect(find.byTooltip('Ölçümü sil'), findsNothing);

    await tester.tap(find.text('Beslenme'));
    await tester.pumpAndSettle();
    expect(
      find.text('Antrenörün henüz bir beslenme planı atamadı.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Alerji ve beslenme notlarım'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Laktoz hassasiyeti');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(api.savedNotes, 'Laktoz hassasiyeti');
    expect(find.text('Laktoz hassasiyeti'), findsOneWidget);
  });

  testWidgets('member deletes their account after confirming the password', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final passwords = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: MemberApp(
          api: _FakeMemberApi(),
          account: SignedInAccount(
            email: 'musab@example.com',
            signOut: () {},
            deleteAccount: (password) async => passwords.add(password),
          ),
          initialTab: 4,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final delete = find.text('Hesabımı sil');
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.textContaining('geri alınamaz'), findsOneWidget);

    // No password, no deletion.
    await tester.tap(find.text('Kalıcı olarak sil'));
    await tester.pumpAndSettle();
    expect(passwords, isEmpty);
    expect(find.text('Şifreni gir.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'secret-password');
    await tester.tap(find.text('Kalıcı olarak sil'));
    await tester.pumpAndSettle();
    expect(passwords, ['secret-password']);
    expect(find.text('Hesabın ve tüm verilerin silindi.'), findsOneWidget);
  });
}
