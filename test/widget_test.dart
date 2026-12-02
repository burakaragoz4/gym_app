import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gym_app/demo_api.dart';
import 'package:gym_app/main.dart';

void main() {
  testWidgets('shows trainer dashboard and primary navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(GymApp(api: InMemoryGymApi()));
    await tester.pumpAndSettle();

    expect(find.text('Bugün kontrol sende.'), findsOneWidget);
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
}
