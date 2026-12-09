import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/remote_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final published = {
    'version': 7,
    'config': {
      'texts': {'home.title': 'Merhaba!', 'empty': '  '},
      'theme': {
        'light': {'accent': '#1E88E5', 'ink': 'blue'},
        'radius_scale': 1.5,
      },
      'layout': {
        'trainer_home': ['overview', 'future_section', 'hero'],
      },
      'lists': {
        'exercise_suggestions': ['Squat', '', 'Deadlift'],
        'lesson_types': [
          {'name': 'Pilates', 'color': '#B88CC4'},
          {'name': 'Bozuk', 'color': 'mor'},
        ],
      },
      'blocks': [
        {
          'id': 'yeni-yil',
          'slot': 'home_top',
          'audience': 'member',
          'ends_at': '2027-01-01T00:00:00Z',
          'items': [
            {
              'type': 'card',
              'title': 'Yeni yıl',
              'tone': 'accent',
              'action': {'kind': 'request_lesson'},
            },
            {'type': 'hologram'},
            {
              'type': 'button',
              'label': 'Kötü',
              'action': {'kind': 'url', 'url': 'http://insecure'},
            },
          ],
        },
        {'id': 'bos', 'slot': 'home_top', 'items': []},
      ],
      'app': {
        'min_build': 9,
        'maintenance': {'enabled': true, 'message': 'Bakımdayız'},
      },
      'features': {'progress_photos': false},
    },
  };

  test('reads a published configuration and drops what it cannot use', () {
    final ui = RemoteUi.fromJson(published);

    expect(ui.version, 7);
    expect(ui.text('home.title', 'x'), 'Merhaba!');
    expect(ui.text('empty', 'Varsayılan'), 'Varsayılan');
    expect(ui.text('missing', 'Varsayılan'), 'Varsayılan');
    expect(ui.light.accent, const Color(0xFF1E88E5));
    expect(ui.light.ink, isNull);
    expect(ui.dark.isEmpty, isTrue);
    expect(ui.radiusScale, 1.5);
    // Unknown sections are dropped; order is kept.
    expect(ui.order('trainer_home', ['hero', 'overview', 'requests']), [
      'overview',
      'hero',
    ]);
    expect(ui.order('member_home', ['hero']), ['hero']);
    expect(ui.list('exercise_suggestions', []), ['Squat', 'Deadlift']);
    expect(ui.lessonTypes, [(name: 'Pilates', color: const Color(0xFFB88CC4))]);
    expect(ui.feature('progress_photos'), isFalse);
    expect(ui.feature('lesson_requests'), isTrue);
    expect(ui.app.minBuild, 9);
    expect(ui.app.maintenanceMessage, 'Bakımdayız');

    // Broken components are skipped; empty blocks dropped.
    expect(ui.blocks, hasLength(1));
    expect(ui.blocks.single.items, hasLength(1));
    expect(ui.blocks.single.items.single, isA<RemoteCard>());
    final card = ui.blocks.single.items.single as RemoteCard;
    expect(card.action, isA<RemoteRequestLessonAction>());

    final now = DateTime.utc(2026, 12, 20);
    expect(ui.blocksFor('home_top', 'member', now), hasLength(1));
    expect(ui.blocksFor('home_top', 'trainer', now), isEmpty);
    expect(
      ui.blocksFor('home_top', 'member', DateTime.utc(2027, 2, 1)),
      isEmpty,
    );
  });

  test('anything unexpected means the built-in design', () {
    for (final bad in [
      null,
      'x',
      42,
      <String, Object?>{},
      {'config': 'x'},
    ]) {
      final ui = RemoteUi.fromJson(bad);
      expect(ui.version, 0);
      expect(ui.text('a', 'b'), 'b');
      expect(ui.feature('lesson_requests'), isTrue);
    }
    expect(RemoteUi.fromCache('{not json').version, 0);
    expect(RemoteUi.fromCache(null).version, 0);
    expect(RemoteUi.fromCache(jsonEncode(published)).version, 7);
  });

  test('fetch returns null when the server cannot be asked', () async {
    final ok = await RemoteUi.fetch(
      baseUrl: 'https://api.test/',
      client: MockClient(
        (request) async => http.Response(
          jsonEncode(published),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );
    expect(ok!.ui.version, 7);
    expect(RemoteUi.fromCache(ok.raw).version, 7);

    final failed = await RemoteUi.fetch(
      baseUrl: 'https://api.test',
      client: MockClient((request) async => http.Response('', 503)),
    );
    expect(failed, isNull);
  });

  test('measurement fields keep only well-formed entries', () {
    final ui = RemoteUi.fromJson({
      'version': 2,
      'config': {
        'measurements': [
          {
            'key': 'weight_kg',
            'label': 'Kilo',
            'unit': 'kg',
            'min': 20,
            'max': 300,
          },
          {
            'key': 'arm_cm',
            'label': ' Kol ',
            'unit': 'cm',
            'min': 10,
            'max': 100,
            'group': 'girth',
          },
          {'key': 'Bad Key', 'label': 'X', 'min': 1, 'max': 2},
          {'key': 'water', 'label': 'Su', 'min': 5, 'max': 2},
          {'key': 'weight_kg', 'label': 'Again', 'min': 1, 'max': 2},
          'nope',
        ],
      },
    });
    expect(ui.measurements!.map((field) => field.key), ['weight_kg', 'arm_cm']);
    expect(ui.measurements![1].label, 'Kol');
    expect(ui.measurements![1].girth, isTrue);
    expect(ui.measurements![0].girth, isFalse);

    expect(
      RemoteUi.fromJson({
        'config': {'measurements': []},
      }).measurements,
      isNull,
    );
    expect(RemoteUi.empty.measurements, isNull);
  });
}
