import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  test('sends the bearer token and parses a member with plan', () async {
    late http.Request seen;
    final api = HttpGymApi(
      baseUrl: 'http://example.test:30080/',
      token: ({bool refresh = false}) async => 'secret-token',
      client: MockClient((request) async {
        seen = request;
        return _json({
          'id': 'm1',
          'full_name': 'Ayşe Demir',
          'phone': '',
          'goal': null,
          'status': 'new',
          'workout_days': [
            {
              'id': 'd1',
              'title': 'Üst vücut',
              'exercises': [
                {
                  'id': 'e1',
                  'name': 'Göğüs press',
                  'sets': 3,
                  'reps': 10,
                  'rest_seconds': 90,
                },
              ],
            },
          ],
          'nutrition_notes': 'Fıstık alerjisi',
          'archived_diet_plans': 2,
          'diet_days': [
            {
              'id': 'n1',
              'title': 'Her gün',
              'meals': [
                {
                  'id': 'f1',
                  'title': 'Kahvaltı',
                  'description': 'Yulaf',
                  'time_of_day': '08:00',
                },
                {
                  'id': 'f2',
                  'title': 'Ara öğün',
                  'description': '',
                  'time_of_day': null,
                },
              ],
            },
          ],
          'measurements': [
            {
              'id': 'w1',
              'measured_on': '2026-12-01',
              'values': {'weight_kg': 72.4, 'waist_cm': 80},
            },
          ],
        });
      }),
    );

    final member = await api.member('m1');

    expect(seen.url.toString(), 'http://example.test:30080/v1/members/m1');
    expect(seen.headers['Authorization'], 'Bearer secret-token');
    expect(member.fullName, 'Ayşe Demir');
    expect(member.goal, isNull);
    expect(member.workoutDays.single.exercises.single.restSeconds, 90);
    expect(member.measurements.single.values['waist_cm'], 80.0);
    expect(member.measurements.single.measuredOn, DateTime(2026, 12, 1));
    expect(member.nutritionNotes, 'Fıstık alerjisi');
    expect(member.archivedDietPlans, 2);
    expect(member.dietDays.single.meals.first.timeOfDay, '08:00');
    expect(member.dietDays.single.meals.last.timeOfDay, isNull);
  });

  test('creates a lesson in UTC and reads times back as local', () async {
    late Map<String, dynamic> sent;
    final api = HttpGymApi(
      baseUrl: 'http://example.test',
      token: ({bool refresh = false}) async => 't',
      client: MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({
          'id': 'l1',
          'member_id': 'm1',
          'member_name': 'Ayşe Demir',
          'starts_at': '2026-12-07T06:00:00Z',
          'ends_at': '2026-12-07T06:45:00Z',
          'lesson_type': 'Özel ders',
          'note': '',
          'status': 'approved',
          'workout_day_id': null,
          'workout_day_title': null,
        }, 201);
      }),
    );
    final start = DateTime.utc(2026, 12, 7, 6).toLocal();

    final lesson = await api.createLesson(
      memberId: 'm1',
      startsAt: start,
      durationMinutes: 45,
      lessonType: 'Özel ders',
    );

    expect(sent['starts_at'], '2026-12-07T06:00:00.000Z');
    expect(sent['duration_minutes'], 45);
    expect(lesson.startsAt, start);
    expect(lesson.startsAt.isUtc, isFalse);
    expect(lesson.endsAt.difference(lesson.startsAt).inMinutes, 45);
  });

  test('maps API and network failures to ApiException', () async {
    final conflict = HttpGymApi(
      baseUrl: 'http://example.test',
      token: ({bool refresh = false}) async => 't',
      client: MockClient(
        (_) async => _json({
          'error': {'code': 'lesson_time_conflict', 'message': 'conflict'},
        }, 409),
      ),
    );
    await expectLater(
      conflict.deleteLesson('l1'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.code, 'code', 'lesson_time_conflict')
            .having(
              (error) => error.message,
              'message',
              'Bu saatte başka bir ders var.',
            ),
      ),
    );

    final offline = HttpGymApi(
      baseUrl: 'http://example.test',
      token: ({bool refresh = false}) async => 't',
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    await expectLater(
      offline.members(),
      throwsA(
        isA<ApiException>().having((error) => error.code, 'code', 'network'),
      ),
    );
  });

  test('renews the token once after a 401', () async {
    final tokens = <String>[];
    final api = HttpGymApi(
      baseUrl: 'http://example.test',
      token: ({bool refresh = false}) async => refresh ? 'fresh' : 'stale',
      client: MockClient((request) async {
        final token = request.headers['Authorization']!;
        tokens.add(token);
        return token == 'Bearer fresh'
            ? _json([])
            : _json({
                'error': {'code': 'unauthorized', 'message': 'expired'},
              }, 401);
      }),
    );

    expect(await api.members(), isEmpty);
    expect(tokens, ['Bearer stale', 'Bearer fresh']);
  });

  test('does not retry when the account is not allowed', () async {
    var calls = 0;
    final api = HttpGymApi(
      baseUrl: 'http://example.test',
      token: ({bool refresh = false}) async => 't',
      client: MockClient((_) async {
        calls++;
        return _json({
          'error': {'code': 'forbidden', 'message': 'no'},
        }, 403);
      }),
    );

    await expectLater(
      api.members(),
      throwsA(
        isA<ApiException>().having((error) => error.code, 'code', 'forbidden'),
      ),
    );
    expect(calls, 1);
  });

  test('branding fetch tells failures apart from the default color', () async {
    final ok = await fetchBranding(
      baseUrl: 'http://example.test',
      client: MockClient((_) async => _json({'accent_color': '#7CC4FA'})),
    );
    expect(ok, (ok: true, accent: '#7CC4FA'));

    final reset = await fetchBranding(
      baseUrl: 'http://example.test',
      client: MockClient((_) async => _json({'accent_color': null})),
    );
    expect(reset, (ok: true, accent: null));

    final offline = await fetchBranding(
      baseUrl: 'http://example.test',
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(offline.ok, isFalse);
  });
}
