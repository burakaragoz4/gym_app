import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/demo_api.dart';
import 'package:gym_app/main.dart';
import 'package:gym_app/trainer_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

RemoteUi published(Map<String, Object?> config) =>
    RemoteUi.fromJson({'version': 3, 'config': config});

Future<GymAppearance> pumpTrainer(
  WidgetTester tester,
  RemoteUi remote, {
  int? build,
}) async {
  tester.view.physicalSize = const Size(393, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final appearance = GymAppearance(mode: AppearanceMode.light, remote: remote);
  await tester.pumpWidget(
    GymApp(api: InMemoryGymApi(), appearance: appearance, build: build),
  );
  await tester.pumpAndSettle();
  return appearance;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('published layout, texts and blocks shape the trainer home', (
    WidgetTester tester,
  ) async {
    await pumpTrainer(
      tester,
      published({
        'texts': {'trainer.home.overview.title': 'Rakamlar'},
        'layout': {
          'trainer_home': ['blocks_top', 'overview', 'hero'],
          'trainer_quick_actions': ['plan_lesson'],
        },
        'blocks': [
          {
            'id': 'duyuru',
            'slot': 'home_top',
            'audience': 'trainer',
            'dismissible': true,
            'items': [
              {
                'type': 'card',
                'title': 'Yeni özellik: aylık takvim',
                'body': 'Program sekmesinde Ay seçeneğine dokun.',
                'icon': 'event',
                'tone': 'accent',
                'action': {'kind': 'tab', 'tab': 'schedule'},
              },
            ],
          },
          {
            'id': 'uyelere',
            'slot': 'home_top',
            'audience': 'member',
            'items': [
              {'type': 'text', 'text': 'Sadece üyeler görür'},
            ],
          },
        ],
      }),
    );

    expect(find.text('Rakamlar'), findsOneWidget);
    expect(find.text('Genel bakış'), findsNothing);
    // Hidden sections are gone.
    expect(find.text('Hızlı işlemler'), findsNothing);
    expect(find.text('Son üyelerin'), findsNothing);
    // Order: block, then overview, then hero.
    final block = tester.getTopLeft(find.text('Yeni özellik: aylık takvim'));
    final overview = tester.getTopLeft(find.text('Rakamlar'));
    expect(block.dy, lessThan(overview.dy));
    expect(find.text('Sadece üyeler görür'), findsNothing);

    // A block action opens the tab it names.
    await tester.tap(find.text('Yeni özellik: aylık takvim'));
    await tester.pumpAndSettle();
    expect(find.text('Program'), findsWidgets);
    expect(find.byTooltip('Sonraki hafta'), findsOneWidget);

    // Closing a dismissible block keeps it closed.
    await tester.tap(find.byType(NavigationDestination).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(find.text('Yeni özellik: aylık takvim'), findsNothing);
  });

  testWidgets('a new publish restyles the running app', (
    WidgetTester tester,
  ) async {
    final appearance = await pumpTrainer(tester, RemoteUi.empty);
    expect(find.text('Genel bakış'), findsOneWidget);

    appearance.remote = published({
      'texts': {'trainer.home.overview.title': 'Özet'},
      'theme': {
        'light': {'canvas': '#FFF8E1'},
      },
    });
    await tester.pumpAndSettle();

    expect(find.text('Özet'), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    final theme = Theme.of(tester.element(find.byType(Scaffold).first));
    expect(
      scaffold.backgroundColor ?? theme.scaffoldBackgroundColor,
      const Color(0xFFFFF8E1),
    );
  });

  testWidgets('maintenance covers the app until it ends', (
    WidgetTester tester,
  ) async {
    final appearance = await pumpTrainer(
      tester,
      published({
        'app': {
          'maintenance': {
            'enabled': true,
            'message': 'Sunucu bakımı 15 dakika sürecek.',
          },
        },
      }),
    );
    expect(find.text('Kısa bir bakımdayız'), findsOneWidget);
    expect(find.text('Sunucu bakımı 15 dakika sürecek.'), findsOneWidget);

    appearance.remote = RemoteUi.empty;
    await tester.pumpAndSettle();
    expect(find.text('Kısa bir bakımdayız'), findsNothing);
  });

  testWidgets('an older build is asked to update', (WidgetTester tester) async {
    final config = published({
      'app': {'min_build': 9, 'update_message': 'Yeni sürüm hazır!'},
    });
    await pumpTrainer(tester, config, build: 8);
    expect(find.text('Güncelleme gerekiyor'), findsOneWidget);
    expect(find.text('Yeni sürüm hazır!'), findsOneWidget);
  });

  testWidgets('the current build is not asked to update', (
    WidgetTester tester,
  ) async {
    final config = published({
      'app': {'min_build': 9},
    });
    await pumpTrainer(tester, config, build: 9);
    expect(find.text('Güncelleme gerekiyor'), findsNothing);
  });

  testWidgets('switched-off features disappear', (WidgetTester tester) async {
    await pumpTrainer(
      tester,
      published({
        'features': {'progress_photos': false},
      }),
    );
    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Demir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ölçümler'));
    await tester.pumpAndSettle();
    expect(find.text('Gelişim fotoğrafları'), findsNothing);
    expect(find.text('Ölçüm ekle'), findsOneWidget);
  });

  Future<void> openMeasurementForm(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.people_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Demir'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ölçümler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ölçümler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ölçüm ekle'));
    await tester.pumpAndSettle();
  }

  testWidgets('muscle mass is a built-in measurement field', (
    WidgetTester tester,
  ) async {
    await pumpTrainer(tester, RemoteUi.empty);
    await openMeasurementForm(tester);
    expect(find.widgetWithText(TextFormField, 'Kas kütlesi'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Bel'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kas kütlesi'),
      '31,5',
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('31,5 kg'), findsOneWidget);
  });

  testWidgets('the measurement form asks for the published fields', (
    WidgetTester tester,
  ) async {
    await pumpTrainer(
      tester,
      published({
        'measurements': [
          {
            'key': 'weight_kg',
            'label': 'Kilo',
            'unit': 'kg',
            'min': 20,
            'max': 300,
          },
          {
            'key': 'water_percent',
            'label': 'Su oranı',
            'unit': '%',
            'min': 20,
            'max': 80,
          },
        ],
      }),
    );
    await openMeasurementForm(tester);
    expect(find.widgetWithText(TextFormField, 'Su oranı'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Bel'), findsNothing);
    expect(find.text('Çevre ölçüleri'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Su oranı'),
      '90',
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('20–80'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Su oranı'),
      '55,5',
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('55,5 %'), findsOneWidget);
    // Waist is no longer asked for, but the older value is still shown.
    expect(find.textContaining('82 cm'), findsWidgets);
  });
}
