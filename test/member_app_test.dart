import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/api.dart';
import 'package:gym_app/trainer_app.dart';

class _FakeMemberApi implements MemberApi {
  String? savedNotes;

  /// When the sample lesson is, in days from today (at 10:00).
  int lessonDaysAhead = 1;
  final List<ApiLessonRequest> requests = [];

  @override
  Future<List<int>> lessonDurations() async => [45, 60, 90];

  @override
  Future<String> trainerName() async => 'Ahmet Yücel';

  List<ApiVideo> videos = [];

  @override
  Future<List<ApiVideo>> exerciseVideos() async => videos;

  @override
  Future<VideoSource> videoSource(ApiVideo video) async => (
    url: Uri.parse('https://example.test/${video.id}.mp4'),
    headers: const <String, String>{},
  );

  var prefs = const ApiNotificationPrefs(
    lessonUpdates: true,
    reminders: true,
    reminderMinutes: 120,
    lessonRequests: true,
  );

  @override
  Future<ApiNotificationPrefs> notificationPrefs() async => prefs;

  @override
  Future<ApiNotificationPrefs> setNotificationPrefs(
    ApiNotificationPrefs value,
  ) async => prefs = value;

  @override
  Future<List<ApiLessonRequest>> myLessonRequests() async => [...requests];

  @override
  Future<ApiLessonRequest> requestLesson({
    required DateTime startsAt,
    required int durationMinutes,
    String note = '',
  }) async {
    final request = ApiLessonRequest(
      id: 'r${requests.length + 1}',
      memberId: 'm1',
      memberName: 'Musab Yücel',
      startsAt: startsAt,
      endsAt: startsAt.add(Duration(minutes: durationMinutes)),
      note: note,
      status: 'requested',
    );
    requests.add(request);
    return request;
  }

  final cancelled = <String>[];

  @override
  Future<List<ApiPhoto>> myPhotos() async => [];

  @override
  Future<Uint8List> myPhotoImage(String id) async => Uint8List(0);

  @override
  Future<void> cancelMyLesson(String id) async => cancelled.add(id);

  @override
  Future<void> withdrawLessonRequest(String id) async =>
      requests.removeWhere((request) => request.id == id);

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
    final start = DateTime.now().add(Duration(days: lessonDaysAhead));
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

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Antrenman'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Göğüs press'), findsOneWidget);
    expect(find.text('Hareket ekle'), findsNothing);
    expect(find.byTooltip('Gün işlemleri'), findsNothing);
    expect(find.byTooltip('Hareketi düzenle'), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Ölçümler'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ölçüm ekle'), findsNothing);
    expect(find.byTooltip('Ölçümü sil'), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Beslenme'),
      ),
    );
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

  testWidgets('member requests a lesson and can withdraw it', (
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

    await tester.tap(find.text('+ Ders iste'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yarın'));
    await tester.tap(find.text('90 dk'));
    await tester.pump();
    await tester.tap(find.text('Talep gönder'));
    await tester.pumpAndSettle();

    expect(api.requests, hasLength(1));
    expect(api.requests.single.minutes, 90);
    expect(api.requests.single.startsAt.hour, 18);
    expect(find.textContaining('onayını bekliyor'), findsOneWidget);

    await tester.tap(find.byTooltip('Talebi geri çek'));
    await tester.pumpAndSettle();
    expect(api.requests, isEmpty);
    expect(find.textContaining('onayını bekliyor'), findsNothing);
  });

  testWidgets('member turns lesson updates off and picks a reminder time', (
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
          initialTab: 4,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bildirim tercihleri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ders değişiklikleri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 gün önce'));
    await tester.pumpAndSettle();

    expect(api.prefs.lessonUpdates, isFalse);
    expect(api.prefs.reminders, isTrue);
    expect(api.prefs.reminderMinutes, 1440);

    await tester.tap(find.text('Ders hatırlatması'));
    await tester.pumpAndSettle();
    expect(api.prefs.reminders, isFalse);
    expect(find.text('1 gün önce'), findsNothing);
  });

  testWidgets('member cancels a lesson that is far enough away', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FakeMemberApi()..lessonDaysAhead = 3;
    await tester.pumpWidget(
      MaterialApp(
        home: MemberApp(
          api: api,
          account: SignedInAccount(email: 'musab@example.com', signOut: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining('10:00').last,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.textContaining('10:00').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dersi iptal et'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('İptal et'));
    await tester.pumpAndSettle();

    expect(api.cancelled, ['l1']);
    expect(find.text('Dersin iptal edildi.'), findsOneWidget);
  });

  testWidgets('member sees progress photos without adding them', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MemberApp(
          api: _FakeMemberApi(),
          account: SignedInAccount(email: 'musab@example.com', signOut: () {}),
          initialTab: 3,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gelişim fotoğrafları'), findsOneWidget);
    expect(find.text('+ Fotoğraf'), findsNothing);
    expect(find.text('Henüz fotoğraf yok'), findsOneWidget);
  });

  testWidgets('member sees a play button where the trainer added a video', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Matched by name, ignoring case and Turkish letters.
    final api = _FakeMemberApi()
      ..videos = [const ApiVideo(id: 'v1', name: 'GOGUS PRESS', sizeBytes: 1)];
    await tester.pumpWidget(
      MaterialApp(
        home: MemberApp(
          api: api,
          account: SignedInAccount(email: 'musab@example.com', signOut: () {}),
          initialTab: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Göğüs press'), findsOneWidget);
    expect(find.byTooltip('Videoyu izle'), findsOneWidget);
  });

  testWidgets('no play button without a matching video', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FakeMemberApi()
      ..videos = [const ApiVideo(id: 'v1', name: 'Squat', sizeBytes: 1)];
    await tester.pumpWidget(
      MaterialApp(
        home: MemberApp(
          api: api,
          account: SignedInAccount(email: 'musab@example.com', signOut: () {}),
          initialTab: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Videoyu izle'), findsNothing);
  });
}
