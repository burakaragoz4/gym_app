import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gym_app/demo_api.dart';
import 'package:gym_app/main.dart';
import 'package:gym_app/push_notifications.dart';
import 'package:gym_app/trainer_app.dart';

void main() {
  testWidgets('shows trainer dashboard and primary navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    expect(find.text('Genel bakış'), findsOneWidget);
    expect(find.text('Program'), findsOneWidget);
    expect(find.text('Üyeler'), findsOneWidget);
  });

  testWidgets('can add a member from the dashboard', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Üye ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Deniz Test');
    await tester.tap(find.text('Üyeyi ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Deniz Test'), findsWidgets);
  });

  testWidgets('shows an itemized workout when opening a scheduled lesson', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Program').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pzt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Demir').last);
    await tester.pumpAndSettle();

    expect(find.text('Ders detayları'), findsOneWidget);
    expect(find.text('Üst vücut'), findsOneWidget);
    expect(find.text('Göğüs press'), findsOneWidget);
    expect(find.text('3 set × 10 tekrar · 90 sn dinlenme'), findsOneWidget);
    expect(find.text('Antrenör notu'), findsOneWidget);
  });

  testWidgets('member search ignores Turkish letter differences', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ayse');
    await tester.pumpAndSettle();

    expect(find.text('Ayşe Demir'), findsOneWidget);
    expect(find.text('Can Yılmaz'), findsNothing);
  });

  testWidgets('plans a lesson for a member from their profile', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Demir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ders planla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kondisyon'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Dersi ekle'));
    await tester.tap(find.text('Dersi ekle'));
    await tester.pumpAndSettle();

    expect(find.textContaining('dersi eklendi'), findsOneWidget);
  });

  testWidgets('deleting a lesson can be undone', (WidgetTester tester) async {
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Program').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pzt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Can Yılmaz').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dersi sil'));
    await tester.pumpAndSettle();

    expect(find.text('Kişisel antrenman · 60 dk'), findsNothing);

    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();

    expect(find.text('Kişisel antrenman · 60 dk'), findsOneWidget);
  });

  testWidgets(
    'lesson form keeps the note field above the keyboard and closes',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ders planla'));
      await tester.pumpAndSettle();
      final note = find.widgetWithText(TextFormField, 'Not (isteğe bağlı)');
      await tester.ensureVisible(note);
      await tester.tap(note);
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();

      expect(tester.getRect(note).bottom, lessThanOrEqualTo(852 - 336));
      expect(
        tester.getRect(find.text('Dersi ekle')).bottom,
        lessThan(852 - 336),
      );

      await tester.tap(find.byTooltip('Kapat'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();

      expect(find.text('Dersi ekle'), findsNothing);
    },
  );

  testWidgets('adds a workout day and an exercise to a member plan', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elif Şahin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Antrenman'));
    await tester.pumpAndSettle();
    expect(find.text('Henüz antrenman planı yok'), findsOneWidget);

    await tester.tap(find.text('Antrenman günü ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Üst vücut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Günü ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lat pulldown'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Set artır'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hareketi ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Lat pulldown'), findsOneWidget);
    expect(find.text('4 set × 10 tekrar · 60 sn dinlenme'), findsOneWidget);
  });

  testWidgets('trainer edits a member and compares progress photos', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    final elif = (await api.members()).firstWhere(
      (member) => member.fullName == 'Elif Şahin',
    );
    final jpeg = File('test/fixtures/tiny.jpg').readAsBytesSync();
    for (final day in [DateTime(2026, 9, 1), DateTime(2026, 12, 1)]) {
      await api.uploadPhoto(elif.id, jpeg: jpeg, takenOn: day, pose: 'front');
    }
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elif Şahin'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Bilgileri düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Elif Şahin Kaya');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Elif Şahin Kaya'), findsOneWidget);
    expect((await api.member(elif.id)).fullName, 'Elif Şahin Kaya');

    await tester.tap(find.text('Ölçümler'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('Gelişim fotoğrafları'), findsOneWidget);
    expect(find.text('+ Fotoğraf'), findsOneWidget);
    expect(find.text('91 gün arayla'), findsOneWidget);
    expect(find.textContaining('İlk ·'), findsOneWidget);
    expect(find.textContaining('Son ·'), findsOneWidget);
  });

  testWidgets('program tab switches to a month calendar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ay'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    const months = [
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık',
    ];
    expect(find.text('${months[now.month - 1]} ${now.year}'), findsOneWidget);
    expect(find.textContaining('Bu ay'), findsOneWidget);

    await tester.tap(find.byTooltip('Sonraki ay'));
    await tester.pumpAndSettle();
    final next = DateTime(now.year, now.month + 1);
    expect(find.text('${months[next.month - 1]} ${next.year}'), findsOneWidget);

    await tester.tap(find.text('Hafta'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Sonraki hafta'), findsOneWidget);
  });

  testWidgets('trainer renames a training day and edits an exercise', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Demir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Antrenman'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Gün işlemleri').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adını değiştir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Göğüs ve omuz');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Göğüs ve omuz'), findsOneWidget);

    await tester.tap(find.byTooltip('Hareketi düzenle').first);
    await tester.pumpAndSettle();
    expect(find.text('Hareketi düzenle'), findsOneWidget);
    await tester.tap(find.byTooltip('Set artır'));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('4 set ×'), findsOneWidget);
  });

  testWidgets('trainer tracks a member fee and payments', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Demir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ödemeler'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Aylık ücret belirle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '4.000');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('4.000 ₺'), findsNWidgets(2)); // fee and due

    // A partial payment of 1.500,50 TL.
    await tester.tap(find.text('Ödeme ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Kalan: 4.000 ₺'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '1.500,50');
    await tester.tap(find.text('Nakit'));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('2.499,50 ₺'), findsOneWidget);
    expect(find.text('1.500,50 ₺'), findsWidgets);

    // The rest, offered as the amount.
    await tester.tap(find.text('Ödeme ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ödemesi tamamlandı'), findsOneWidget);

    final summary = await api.paymentSummary(DateTime.now());
    expect(summary.collectedCents, 400000);
    expect(summary.outstandingCents, 0);

    // The member list can show only those who still owe.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Ödemesi eksik'));
    await tester.pumpAndSettle();
    expect(find.text('Ayşe Demir'), findsNothing);
  });

  testWidgets('deleting a member needs their name typed', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Can Yılmaz'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Diğer işlemler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Üyeyi sil'));
    await tester.pumpAndSettle();
    final delete = find.widgetWithText(FilledButton, 'Kalıcı olarak sil');
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'can yılmaz');
    await tester.pump();
    expect(tester.widget<FilledButton>(delete).onPressed, isNotNull);
    await tester.tap(delete);
    await tester.pumpAndSettle();

    expect(find.text('Can Yılmaz ve tüm verileri silindi.'), findsOneWidget);
    expect(find.text('Can Yılmaz'), findsNothing);
    expect(
      (await api.members()).where((member) => member.fullName == 'Can Yılmaz'),
      isEmpty,
    );
  });

  testWidgets('trainer video library feeds every member plan', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    final dir = Directory.systemTemp.createTempSync('videos');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/bench.mp4')..writeAsBytesSync([0, 1, 2]);
    // Real file IO runs outside the test's fake clock.
    await tester.runAsync(() => api.uploadExerciseVideo('bench PRESS', file));
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Hareket videoları'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(find.text('1 video'), findsOneWidget);
    await tester.tap(find.text('Hareket videoları'));
    await tester.pumpAndSettle();
    expect(find.text('bench PRESS'), findsOneWidget);
    // Exercises in plans without a video are offered.
    expect(find.text('Videosu olmayan hareketler'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Lat pulldown'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Bench press'), findsNothing);

    await tester.tap(find.widgetWithText(ActionChip, 'Lat pulldown'));
    await tester.pumpAndSettle();
    expect(find.text('Video çek'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'Lat pulldown',
    );
  });

  testWidgets('trainer edits a lesson from its details', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final before = await api.lessons(today, today.add(const Duration(days: 1)));
    final lesson = before.first;
    await tester.tap(find.text(lesson.memberName).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dersi düzenle'));
    await tester.pumpAndSettle();
    expect(find.text('Dersi düzenle'), findsOneWidget); // the form title

    await tester.tap(find.text('90 dk'));
    await tester.tap(find.text('Kondisyon'));
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.textContaining('dersi güncellendi'), findsOneWidget);
    final after = await api.lessons(today, today.add(const Duration(days: 1)));
    final edited = after.firstWhere((item) => item.id == lesson.id);
    expect(edited.endsAt.difference(edited.startsAt).inMinutes, 90);
    expect(edited.lessonType, 'Kondisyon');
    expect(edited.startsAt, lesson.startsAt);
  });

  testWidgets('a plank is added as a timed exercise', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elif Şahin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Antrenman'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Antrenman günü ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Üst vücut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Günü ekle'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Plank'));
    await tester.tap(find.text('Plank'));
    await tester.pumpAndSettle();
    expect(find.text('30 sn'), findsOneWidget);
    await tester.tap(find.byTooltip('Süre (her set) artır'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hareketi ekle'));
    await tester.pumpAndSettle();

    expect(find.text('3 set × 35 sn · 60 sn dinlenme'), findsOneWidget);
  });

  testWidgets('edits nutrition notes and adds a meal to a new diet day', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elif Şahin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beslenme'));
    await tester.pumpAndSettle();
    expect(find.text('Henüz beslenme planı yok'), findsOneWidget);

    await tester.tap(find.text('Alerji ve beslenme notları'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Fıstık alerjisi');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Fıstık alerjisi'), findsOneWidget);

    await tester.tap(find.text('Beslenme günü ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Her gün'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Günü ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kahvaltı'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'İçerik (isteğe bağlı)'),
      'Yulaf ve yoğurt',
    );
    await tester.tap(find.text('Öğünü ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Her gün'), findsOneWidget);
    expect(find.text('Kahvaltı'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('Yulaf ve yoğurt'), findsOneWidget);
    expect(find.text('1 öğün'), findsOneWidget);
  });

  testWidgets('adds, completes and deletes an agenda item on the schedule', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Yapılacaklar ve notlar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final add = find.text('Ekle').last;
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Başlık'),
      'Fatura öde',
    );
    await tester.tap(find.text('Ekle').last);
    await tester.pumpAndSettle();

    final row = find.ancestor(
      of: find.text('Fatura öde'),
      matching: find.byType(InkWell),
    );
    expect(row, findsWidgets);
    final checkbox = find.descendant(
      of: row.first,
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(checkbox).value, isTrue);

    await tester.tap(
      find.descendant(of: row.first, matching: find.byTooltip('Sil')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fatura öde'), findsNothing);
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(find.text('Fatura öde'), findsOneWidget);
  });

  testWidgets('working hours mark days off and warn on late lessons', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paz'));
    await tester.pumpAndSettle();
    expect(find.text('Çalışma dışı gün'), findsOneWidget);
    await tester.tap(find.text('Cmt'));
    await tester.pumpAndSettle();
    expect(find.text('Çalışma saatleri 10:00–14:00'), findsOneWidget);

    // Saturday 16:00 is the form's default and is after closing time.
    await tester.tap(find.byTooltip('Ders ekle'));
    await tester.pumpAndSettle();
    expect(find.textContaining('dışında; yine de'), findsOneWidget);
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çalışma saatleri'));
    await tester.pumpAndSettle();
    expect(find.text('Cumartesi'), findsOneWidget);
    // Turn Saturday off and save.
    final saturday = find.ancestor(
      of: find.text('Cumartesi'),
      matching: find.byType(Row),
    );
    await tester.ensureVisible(saturday.first);
    await tester.tap(
      find.descendant(of: saturday.first, matching: find.byType(Switch)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Çalışma saatleri kaydedildi.'), findsOneWidget);
    expect(find.textContaining('5 gün'), findsOneWidget);
  });

  testWidgets('records a multi-field measurement and shows changes and BMI', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Demir'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ölçümler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ölçümler'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Vücut kitle indeksi'), findsOneWidget);

    await tester.tap(find.text('Ölçüm ekle'));
    await tester.pumpAndSettle();
    // Empty form is rejected.
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('En az bir alan doldur.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Kilo'), '71,9');
    final waist = find.widgetWithText(TextFormField, 'Bel');
    await tester.ensureVisible(waist);
    await tester.enterText(waist, '400');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('30–250'), findsOneWidget);

    await tester.enterText(waist, '79');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    // Newest card first, compared with the earlier values (72,4 kg / 82 cm).
    expect(find.textContaining('71,9 kg  −0,5'), findsOneWidget);
    expect(find.textContaining('79 cm  −3'), findsOneWidget);
  });

  testWidgets('switches to dark mode from the profile and keeps state', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appearance = GymAppearance(mode: AppearanceMode.light);
    await tester.pumpWidget(
      GymApp(api: InMemoryGymApi(), appearance: appearance),
    );
    await tester.pumpAndSettle();

    Color background() =>
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor ??
        Theme.of(
          tester.element(find.byType(Scaffold).first),
        ).scaffoldBackgroundColor;
    expect(background(), GymPalette.light.canvas);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Görünüm'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // Clear of the navigation bar.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Görünüm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Koyu'));
    await tester.pumpAndSettle();

    expect(appearance.mode, AppearanceMode.dark);
    expect(background(), GymPalette.dark.canvas);
    // Still on the profile tab: switching did not reset the app.
    expect(find.text('Profil'), findsWidgets);
    expect(find.text('Çalışma saatleri'), findsOneWidget);
  });

  test('dark palette keeps text readable', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final palette in [GymPalette.light, GymPalette.dark]) {
      for (final background in [palette.canvas, palette.surface]) {
        expect(contrast(palette.ink, background), greaterThan(7));
        expect(contrast(palette.muted, background), greaterThan(4.5));
        expect(contrast(palette.danger, background), greaterThan(4.5));
      }
      expect(contrast(palette.onInk, palette.ink), greaterThan(7));
      expect(contrast(palette.onAccent, palette.accent), greaterThan(4.5));
      expect(contrast(palette.accentOnInk, palette.ink), greaterThan(3));
      for (final tint in [
        palette.tintGreen,
        palette.tintBlue,
        palette.tintOrange,
      ]) {
        expect(contrast(palette.ink, tint), greaterThan(7));
      }
    }
  });

  testWidgets('trainer sets their name and is greeted by it', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Adını ekle'), findsOneWidget);
    await tester.tap(find.byTooltip('Adını düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' Ahmet  Yücel ');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(await api.trainerName(), 'Ahmet Yücel');
    expect(find.text('Ahmet Yücel'), findsOneWidget);
    await tester.tap(find.byType(NavigationDestination).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ahmet 👋'), findsOneWidget);
  });

  testWidgets('tapping a request notification opens the requests', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    await api.requestLesson(
      startsAt: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 7),
      durationMinutes: 60,
    );
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();

    PushRegistration.tapped.value = 'lesson_request';
    await tester.pumpAndSettle();

    expect(find.text('Ders talepleri'), findsOneWidget);
    expect(find.text('Onayla'), findsOneWidget);
    expect(PushRegistration.tapped.value, isNull);
  });

  testWidgets('trainer approves a member lesson request', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final at = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 7, 0);
    await api.requestLesson(startsAt: at, durationMinutes: 60, note: 'Bacak');
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();

    expect(find.text('Yeni ders talebi'), findsOneWidget);
    await tester.tap(find.text('Yeni ders talebi'));
    await tester.pumpAndSettle();
    expect(find.text('“Bacak”'), findsOneWidget);
    await tester.tap(find.text('Onayla'));
    await tester.pumpAndSettle();

    expect(await api.lessonRequests(), isEmpty);
    final lessons = await api.lessons(at, at.add(const Duration(hours: 1)));
    expect(lessons.single.lessonType, 'Özel ders');
    expect(find.text('Yeni ders talebi'), findsNothing);
  });

  testWidgets('trainer edits lesson lengths and planning offers them', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = InMemoryGymApi();
    await tester.pumpWidget(GymApp(api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Ders süreleri'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ders süreleri'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '62');
    await tester.tap(find.text('Ekle'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5\'in katı'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '120');
    await tester.tap(find.text('Ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(await api.lessonDurations(), [30, 45, 60, 90, 120]);
    expect(find.text('Ders süreleri kaydedildi.'), findsOneWidget);
  });

  testWidgets('trainer picks a studio color and the app uses it', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appearance = GymAppearance(mode: AppearanceMode.light);
    await tester.pumpWidget(
      GymApp(api: InMemoryGymApi(), appearance: appearance),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Marka rengi'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marka rengi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Okyanus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(appearance.accent, const Color(0xFF1E88E5));
    expect(find.text('Marka rengi kaydedildi.'), findsOneWidget);
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(
      Theme.of(
        tester.element(find.byWidget(bar)),
      ).navigationBarTheme.indicatorColor,
      const Color(0xFF1E88E5),
    );
  });

  test('every brand color stays readable in both themes', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final hex in [
      '#7BE0B0',
      '#7CC4FA',
      '#FF8A7A',
      '#FFC857',
      '#B9A6FF',
      '#F48FB1',
      '#1E88E5',
      '#2E7D32',
      '#000000',
      '#FFFFFF',
    ]) {
      final accent = colorFromHex(hex)!;
      expect(colorToHex(accent), hex);
      for (final base in [GymPalette.light, GymPalette.dark]) {
        final palette = base.withAccent(accent);
        expect(
          contrast(palette.onAccent, palette.accent),
          greaterThan(4.5),
          reason: '$hex on accent',
        );
        expect(
          contrast(palette.accentOnInk, palette.ink),
          greaterThanOrEqualTo(3),
          reason: '$hex on ink',
        );
      }
    }
    expect(colorFromHex('nonsense'), isNull);
  });
}
