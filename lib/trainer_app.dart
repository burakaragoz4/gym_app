import 'dart:async';
import 'dart:math' as math;
import 'dart:io' show File, Platform;
import 'dart:typed_data';

import 'package:app_links/app_links.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_compress/video_compress.dart';
import 'package:video_player/video_player.dart';

import 'api.dart';
import 'demo_api.dart';
import 'push_notifications.dart';
import 'remote_ui.dart';

export 'remote_ui.dart' show RemoteUi;

part 'app_lock.dart';
part 'design.dart';
part 'member_app.dart';
part 'payments.dart';
part 'exercise_videos.dart';
part 'progress_photos.dart';
part 'remote_blocks.dart';
part 'trainer_auth.dart';
part 'trainer_screens.dart';
part 'trainer_sheets.dart';

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: _ink, borderRadius: _radius(14)),
          child: Icon(
            Icons.fitness_center_rounded,
            color: _accentOnInk,
            size: 21,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FORM',
                style: TextStyle(
                  color: _ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  height: 1,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'TRAINER STUDIO',
                style: TextStyle(
                  color: _muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surface,
      borderRadius: _radius(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: _radius(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 13, 8, 12),
          child: Column(
            children: [
              Icon(icon, color: _ink, size: 21),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: _muted,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              actionLabel!,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}

class _SessionSectionCard extends StatelessWidget {
  const _SessionSectionCard({required this.section});

  final _SessionSection section;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: _canvas, borderRadius: _radius(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _lime,
                  borderRadius: _radius(10),
                ),
                child: Icon(section.icon, color: _onAccent, size: 17),
              ),
              const SizedBox(width: 10),
              Text(
                section.title,
                style: TextStyle(
                  color: _ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ...section.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 5, right: 10),
                    decoration: BoxDecoration(
                      color: _ink,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            color: _ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.detail,
                          style: TextStyle(
                            color: _muted,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.onTap});

  final _Member member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: _surface,
        borderRadius: _radius(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: _radius(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                _Avatar(name: member.name, size: 42, color: _lime),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.name,
                        style: TextStyle(
                          color: _ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        member.plan,
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _StatusBadge(label: member.status),
                const SizedBox(width: 3),
                Icon(Icons.chevron_right_rounded, color: _muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.size, required this.color});

  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((part) => part.isEmpty ? '' : part[0].toUpperCase())
        .join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        initials,
        style: TextStyle(
          color: _bestTextOn(color),
          fontSize: size * 0.31,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: switch (label) {
          'Yeni' => _tintBlue,
          'Pasif' => _line,
          _ => _tintGreen,
        },
        borderRadius: _radius(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: _ink,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InfoStrip extends StatelessWidget {
  const _InfoStrip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: _tintGreen, borderRadius: _radius(15)),
      child: Row(
        children: [
          Icon(icon, size: 17, color: _ink),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: _ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailInfoCard extends StatelessWidget {
  const _DetailInfoCard({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(17)),
      child: Row(
        children: [
          Icon(icon, color: _ink, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(detail, style: TextStyle(color: _muted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionSection {
  const _SessionSection({
    required this.title,
    required this.icon,
    required this.items,
  });

  final String title;
  final IconData icon;
  final List<_SessionItem> items;
}

class _SessionItem {
  const _SessionItem({required this.title, required this.detail});

  final String title;
  final String detail;
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String _shortDate(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]}';

const _weekdayNames = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

const _weekdayShort = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

const _monthNames = [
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

const _noPlan = 'Program atanmadı';
const _filterAll = 'Tümü';

DateTime _addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

DateTime _mondayOf(DateTime day) => _addDays(_dateOnly(day), 1 - day.weekday);

String _timeLabel(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String _longDate(DateTime day) =>
    '${_weekdayNames[day.weekday - 1]}, ${day.day} ${_monthNames[day.month - 1]}';

/// "Bugün", "Yarın" or the full date.
String _relativeDay(DateTime day) {
  final today = _dateOnly(DateTime.now());
  final date = _dateOnly(day);
  if (date == today) return 'Bugün';
  if (date == _addDays(today, 1)) return 'Yarın';
  return _longDate(date);
}

/// Lower-cases and strips Turkish diacritics so "ayse" finds "Ayşe" and
/// "isil" finds "Işıl".
String _searchKey(String text) {
  const replacements = {
    'İ': 'i',
    'I': 'i',
    'ı': 'i',
    'ş': 's',
    'ğ': 'g',
    'ü': 'u',
    'ö': 'o',
    'ç': 'c',
  };
  var key = text.trim();
  for (final entry in replacements.entries.take(2)) {
    key = key.replaceAll(entry.key, entry.value);
  }
  key = key.toLowerCase();
  for (final entry in replacements.entries.skip(2)) {
    key = key.replaceAll(entry.key, entry.value);
  }
  return key;
}

void _showSnack(BuildContext context, String message, {VoidCallback? onUndo}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false,
        action: onUndo == null
            ? null
            : SnackBarAction(label: 'Geri al', onPressed: onUndo),
      ),
    );
}

Future<T?> _showFormSheet<T>(BuildContext context, Widget sheet) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: _surface,
    builder: (context) => sheet,
  );
}

const _statusLabels = {'new': 'Yeni', 'active': 'Aktif', 'passive': 'Pasif'};
const _filterUnpaid = 'Ödemesi eksik';

List<String> get _memberFilters => [
  _filterAll,
  'Aktif',
  'Yeni',
  'Pasif',
  if (_ui.feature('payments')) _filterUnpaid,
];

/// Turkish money: "4.000 ₺", "1.500,50 ₺".
String _money(int cents) {
  final negative = cents < 0;
  final abs = cents.abs();
  final lira = (abs ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < lira.length; i++) {
    if (i > 0 && (lira.length - i) % 3 == 0) grouped.write('.');
    grouped.write(lira[i]);
  }
  final kurus = abs % 100;
  final decimals = kurus == 0 ? '' : ',${kurus.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}$grouped$decimals ₺';
}

/// Reads "1500", "1.500", "1.500,50", "1500,5" or "1500.50" as kuruş;
/// null when it is not an amount.
int? _parseMoney(String input) {
  var text = input.replaceAll(RegExp(r'[\s₺TLtl]'), '');
  if (text.isEmpty) return null;
  if (text.contains(',')) {
    text = text.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(text)) {
    text = text.replaceAll('.', '');
  }
  final value = double.tryParse(text);
  if (value == null || value < 0 || value > 1000000) return null;
  return (value * 100).round();
}

typedef _Lesson = ({DateTime day, _Appointment appointment});

/// What the lesson form collects; the store turns it into a saved lesson.
typedef _LessonDraft = ({
  _Member member,
  DateTime startsAt,
  int durationMinutes,
  String lessonType,
  String note,
  _WorkoutDay? workout,
});

typedef _MeasureField = MeasureField;

/// Built-in measurement fields; the supervisor panel can replace the list.
const List<_MeasureField> _defaultMeasureFields = [
  (
    key: 'weight_kg',
    label: 'Kilo',
    unit: 'kg',
    min: 20,
    max: 300,
    girth: false,
  ),
  (
    key: 'height_cm',
    label: 'Boy',
    unit: 'cm',
    min: 100,
    max: 250,
    girth: false,
  ),
  (
    key: 'body_fat_percent',
    label: 'Yağ oranı',
    unit: '%',
    min: 2,
    max: 70,
    girth: false,
  ),
  (
    key: 'muscle_mass_kg',
    label: 'Kas kütlesi',
    unit: 'kg',
    min: 5,
    max: 150,
    girth: false,
  ),
  (key: 'waist_cm', label: 'Bel', unit: 'cm', min: 30, max: 250, girth: true),
  (key: 'hip_cm', label: 'Kalça', unit: 'cm', min: 30, max: 250, girth: true),
  (key: 'chest_cm', label: 'Göğüs', unit: 'cm', min: 30, max: 250, girth: true),
  (key: 'arm_cm', label: 'Kol', unit: 'cm', min: 10, max: 100, girth: true),
  (key: 'leg_cm', label: 'Bacak', unit: 'cm', min: 20, max: 150, girth: true),
];

/// The fields the measurement form asks for.
List<_MeasureField> get _measureFields =>
    _ui.measurements ?? _defaultMeasureFields;

/// Fields shown in recorded measurements: the form's, then built-in ones the
/// panel has removed, so older values stay visible.
List<_MeasureField> get _shownMeasureFields => [
  ..._measureFields,
  for (final field in _defaultMeasureFields)
    if (!_measureFields.any((shown) => shown.key == field.key)) field,
];

/// One measurement session: a date and any subset of [_measureFields].
class _Measurement {
  const _Measurement({required this.date, required this.values, this.id = ''});

  factory _Measurement.fromApi(ApiMeasurement measurement) => _Measurement(
    id: measurement.id,
    date: _dateOnly(measurement.measuredOn),
    values: measurement.values,
  );

  /// Empty until saved.
  final String id;
  final DateTime date;

  /// Field key (e.g. `weight_kg`) to value.
  final Map<String, double> values;

  double? get kg => values['weight_kg'];
}

/// One decimal, Turkish decimal comma, no trailing ",0".
String _formatNumber(double value) {
  final text = value.toStringAsFixed(1).replaceAll('.', ',');
  return text.endsWith(',0') ? text.substring(0, text.length - 2) : text;
}

/// Body-mass index from the newest weight and height on record, or null.
/// Shown as a plain number, never as a health category.
double? _bmiOf(List<_Measurement> measurements) {
  double? latest(String key) {
    for (final measurement in measurements) {
      if (measurement.values[key] case final value?) return value;
    }
    return null;
  }

  final kg = latest('weight_kg');
  final cm = latest('height_cm');
  if (kg == null || cm == null) return null;
  final metres = cm / 100;
  return kg / (metres * metres);
}

class _Exercise {
  const _Exercise({
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    this.durationSeconds,
    this.id = '',
  });

  factory _Exercise.fromApi(ApiExercise exercise) => _Exercise(
    id: exercise.id,
    name: exercise.name,
    sets: exercise.sets,
    reps: exercise.reps,
    restSeconds: exercise.restSeconds,
    durationSeconds: exercise.durationSeconds,
  );

  /// Empty until the exercise is saved.
  final String id;
  final String name;
  final int sets;
  final int reps;
  final int restSeconds;

  /// Seconds per set for timed exercises; null counts repetitions.
  final int? durationSeconds;

  /// "10 tekrar", "45 sn" or "1 dk 30 sn".
  String get perSet => switch (durationSeconds) {
    null => '$reps tekrar',
    final s when s < 60 => '$s sn',
    final s when s % 60 == 0 => '${s ~/ 60} dk',
    final s => '${s ~/ 60} dk ${s % 60} sn',
  };

  String get detail => restSeconds == 0
      ? '$sets set × $perSet'
      : '$sets set × $perSet · $restSeconds sn dinlenme';
}

/// One training day of a member's plan, e.g. "Üst vücut".
class _WorkoutDay {
  _WorkoutDay({
    required this.id,
    required this.title,
    List<_Exercise>? exercises,
  }) : exercises = exercises ?? [];

  final String id;

  /// Changed in place when the day is renamed.
  String title;
  final List<_Exercise> exercises;
}

class _Meal {
  const _Meal({
    required this.title,
    required this.description,
    this.time,
    this.id = '',
  });

  factory _Meal.fromApi(ApiMeal meal) => _Meal(
    id: meal.id,
    title: meal.title,
    description: meal.description,
    time: meal.timeOfDay,
  );

  /// Empty until the meal is saved.
  final String id;
  final String title;
  final String description;

  /// 24-hour "HH:MM", or null when the meal has no fixed time.
  final String? time;
}

/// One day of a member's diet plan, e.g. "Her gün" or "Antrenman günü".
class _DietDay {
  _DietDay({required this.id, required this.title, List<_Meal>? meals})
    : meals = meals ?? [];

  final String id;
  final String title;
  final List<_Meal> meals;

  /// Keeps timed meals first (earliest first), like the backend returns them.
  void sortMeals() {
    final timed = meals.where((meal) => meal.time != null).toList()
      ..sort((a, b) => a.time!.compareTo(b.time!));
    final untimed = meals.where((meal) => meal.time == null).toList();
    meals
      ..clear()
      ..addAll(timed)
      ..addAll(untimed);
  }
}

class _Member {
  _Member({
    required this.id,
    required this.name,
    required this.plan,
    required this.status,
    this.phone = '',
    List<_Measurement>? measurements,
    List<_WorkoutDay>? workout,
    List<_DietDay>? diet,
    this.nutritionNotes = '',
    this.archivedDietPlans = 0,
    this.hasAccount = false,
  }) : measurements = measurements ?? [],
       workout = workout ?? [],
       diet = diet ?? [];

  /// [previous] supplies the plan and measurements when [member] comes from a
  /// call that does not return them.
  factory _Member.fromApi(ApiMember member, {_Member? previous}) => _Member(
    id: member.id,
    name: member.fullName,
    plan: member.goal ?? _noPlan,
    status: _statusLabels[member.status] ?? member.status,
    phone: member.phone,
    nutritionNotes: previous?.nutritionNotes ?? member.nutritionNotes,
    archivedDietPlans: previous?.archivedDietPlans ?? member.archivedDietPlans,
    hasAccount: member.hasAccount,
    diet:
        previous?.diet ??
        [
          for (final day in member.dietDays)
            _DietDay(
              id: day.id,
              title: day.title,
              meals: day.meals.map(_Meal.fromApi).toList(),
            ),
        ],
    measurements:
        previous?.measurements ??
        [
          for (final measurement in member.measurements)
            _Measurement.fromApi(measurement),
        ],
    workout:
        previous?.workout ??
        [
          for (final day in member.workoutDays)
            _WorkoutDay(
              id: day.id,
              title: day.title,
              exercises: day.exercises.map(_Exercise.fromApi).toList(),
            ),
        ],
  );

  final String id;
  final String name;
  final String plan;

  /// Display label: "Yeni", "Aktif" or "Pasif".
  final String status;
  final String phone;

  /// Measurement history, newest date first.
  final List<_Measurement> measurements;

  /// The member's own training plan, edited from the profile.
  final List<_WorkoutDay> workout;

  /// Days of the active diet plan.
  final List<_DietDay> diet;

  /// Allergies and other notes to keep in mind when planning the diet.
  String nutritionNotes;

  /// How many earlier diet plans are kept as history on the server.
  int archivedDietPlans;

  /// Whether the member has joined the app through an invite.
  final bool hasAccount;

  bool get isPassive => status == 'Pasif';
}

/// Working hours of one weekday, 24-hour "HH:MM".
typedef _Hours = ({String start, String end});

class _AgendaItem {
  const _AgendaItem({
    required this.date,
    required this.title,
    this.note = '',
    this.time,
    this.done = false,
    this.id = '',
  });

  factory _AgendaItem.fromApi(ApiAgendaItem item) => _AgendaItem(
    id: item.id,
    date: _dateOnly(item.date),
    title: item.title,
    note: item.note,
    time: item.timeOfDay,
    done: item.done,
  );

  /// Empty until the item is saved.
  final String id;
  final DateTime date;
  final String title;
  final String note;

  /// 24-hour "HH:MM", or null.
  final String? time;
  final bool done;
}

/// Orders agenda items like the backend: by time, untimed last.
int _compareAgenda(_AgendaItem a, _AgendaItem b) {
  if (a.time == null) return b.time == null ? 0 : 1;
  if (b.time == null) return -1;
  return a.time!.compareTo(b.time!);
}

int _minutesOf(String time) =>
    int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3));

class _Appointment {
  const _Appointment({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.startsAt,
    required this.durationMinutes,
    required this.lessonType,
    required this.note,
    this.workoutDayId,
    this.workoutTitle,
  });

  factory _Appointment.fromApi(ApiLesson lesson) => _Appointment(
    id: lesson.id,
    memberId: lesson.memberId,
    memberName: lesson.memberName,
    startsAt: lesson.startsAt,
    durationMinutes: lesson.endsAt.difference(lesson.startsAt).inMinutes,
    lessonType: lesson.lessonType,
    note: lesson.note,
    workoutDayId: lesson.workoutDayId,
    workoutTitle: lesson.workoutDayTitle,
  );

  final String id;
  final String memberId;
  final String memberName;
  final DateTime startsAt;
  final int durationMinutes;
  final String lessonType;
  final String note;
  final String? workoutDayId;
  final String? workoutTitle;

  DateTime get day => _dateOnly(startsAt);
  String get time => _timeLabel(TimeOfDay.fromDateTime(startsAt));
  String get title => '${workoutTitle ?? lessonType} · $durationMinutes dk';
  Color get color => _lessonTypes[lessonType] ?? const Color(0xFF86A956);
}

/// The app's data, loaded from and saved through a [GymApi]. Screens listen to
/// it so every tab and any open member profile stay in sync. Methods that save
/// throw an [ApiException] and leave the data unchanged when the call fails.
class _Studio extends ChangeNotifier {
  _Studio(this._api);

  final GymApi _api;

  /// Weeks fetched at startup, beginning with the current one.
  static const _initialWeeks = 4;

  bool loading = true;

  /// Why the initial load failed, or null.
  String? loadError;

  final List<_Member> members = [];
  final Map<DateTime, List<_Appointment>> _schedule = {};
  final Map<DateTime, List<_AgendaItem>> _agenda = {};
  final Set<DateTime> _loadedWeeks = {};

  /// Weekday (1 = Monday) to working hours; a missing weekday is a day off.
  final Map<int, _Hours> workingHours = {};

  /// Member requests waiting for an answer, soonest first.
  List<ApiLessonRequest> lessonRequests = const [];

  /// The trainer's name; "Antrenör" until they set one.
  String trainerName = 'Antrenör';

  /// First name for greetings, or null while no real name is set.
  String? get trainerFirstName =>
      trainerName == 'Antrenör' ? null : trainerName.split(' ').first;

  /// The exercise video library, by name.
  List<ApiVideo> videos = const [];

  /// The video for an exercise named [name], if any.
  ApiVideo? videoFor(String name) {
    final key = ApiVideo.key(name);
    for (final video in videos) {
      if (ApiVideo.key(video.name) == key) return video;
    }
    return null;
  }

  /// Exercise names in members' plans with no video yet.
  List<String> exercisesWithoutVideo() {
    final seen = <String>{};
    final names = <String>[];
    for (final member in members) {
      for (final day in member.workout) {
        for (final exercise in day.exercises) {
          final key = ApiVideo.key(exercise.name);
          if (videoFor(exercise.name) == null && seen.add(key)) {
            names.add(exercise.name);
          }
        }
      }
    }
    return names..sort();
  }

  Future<void> refreshVideos() async {
    try {
      videos = await _api.exerciseVideos();
      notifyListeners();
    } on ApiException {
      // An older server without videos.
    }
  }

  Future<void> uploadVideo(
    String name,
    File file, {
    required void Function(double) onProgress,
  }) async {
    await _api.uploadExerciseVideo(name, file, onProgress: onProgress);
    await refreshVideos();
  }

  Future<void> deleteVideo(ApiVideo video) async {
    await _api.deleteExerciseVideo(video.id);
    await refreshVideos();
  }

  Future<VideoSource> videoSource(ApiVideo video) => _api.videoSource(video);

  /// This month's fees and payments; empty until loaded.
  ApiPaymentSummary payments = ApiPaymentSummary.empty;

  /// Members owing money this month.
  Set<String> get unpaidMemberIds => {
    for (final balance in payments.members)
      if (balance.dueCents > 0) balance.memberId,
  };

  Future<void> refreshPayments() async {
    if (!_ui.feature('payments')) return;
    try {
      payments = await _api.paymentSummary(DateTime.now());
      notifyListeners();
    } on ApiException {
      // An older server, or offline: the overview just stays empty.
    }
  }

  Future<ApiMemberMonth> memberPayments(_Member member, DateTime month) =>
      _api.memberPayments(member.id, month);

  Future<void> setMemberFee(_Member member, int? cents) async {
    await _api.setMemberFee(member.id, cents);
    await refreshPayments();
  }

  Future<void> addPayment(
    _Member member, {
    required DateTime paidOn,
    required int amountCents,
    required String note,
  }) async {
    await _api.addPayment(
      member.id,
      paidOn: paidOn,
      amountCents: amountCents,
      note: note,
    );
    await refreshPayments();
  }

  Future<void> deletePayment(ApiPayment payment) async {
    await _api.deletePayment(payment.id);
    await refreshPayments();
  }

  /// Deletes the member for good, with their lessons and data.
  Future<void> deleteMember(_Member member) async {
    await _api.deleteMember(member.id);
    members.removeWhere((item) => item.id == member.id);
    for (final day in _schedule.values) {
      day.removeWhere((lesson) => lesson.memberId == member.id);
    }
    lessonRequests = [
      for (final request in lessonRequests)
        if (request.memberId != member.id) request,
    ];
    await refreshPayments();
    notifyListeners();
  }

  /// Lesson lengths offered when planning, in minutes.
  List<int> lessonDurations = const [30, 45, 60, 90];

  /// True when running on built-in sample data that is never saved.
  bool get isDemo => _api is InMemoryGymApi;

  Future<void> load() async {
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final list = await _api.members();
      final details = await Future.wait(
        list.map((member) => _api.member(member.id)),
      );
      members
        ..clear()
        ..addAll(details.map(_Member.fromApi));
      final hours = await _api.workingHours();
      workingHours
        ..clear()
        ..addAll({
          for (final day in hours)
            day.weekday: (start: day.startsAt, end: day.endsAt),
        });
      try {
        lessonDurations = await _api.lessonDurations();
      } on ApiException {
        // An older server without the setting: keep the defaults.
      }
      await _loadRequests();
      try {
        videos = await _api.exerciseVideos();
      } on ApiException {
        // An older server without videos.
      }
      if (_ui.feature('payments')) {
        try {
          payments = await _api.paymentSummary(DateTime.now());
        } on ApiException {
          // An older server without payments.
        }
      }
      try {
        trainerName = await _api.trainerName();
      } on ApiException {
        // An older server without names.
      }
      _schedule.clear();
      _agenda.clear();
      _loadedWeeks.clear();
      await _loadWeeks(_mondayOf(DateTime.now()), _initialWeeks);
    } on ApiException catch (error) {
      loadError = error.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _loadWeeks(DateTime monday, int count) async {
    final end = _addDays(monday, 7 * count);
    final (lessons, agenda) = await (
      _api.lessons(monday, end),
      _api.agenda(monday, end),
    ).wait;
    for (var day = 0; day < 7 * count; day++) {
      _schedule.remove(_addDays(monday, day));
      _agenda.remove(_addDays(monday, day));
    }
    for (final item in agenda) {
      _agenda
          .putIfAbsent(_dateOnly(item.date), () => [])
          .add(_AgendaItem.fromApi(item));
    }
    for (var week = 0; week < count; week++) {
      _loadedWeeks.add(_addDays(monday, 7 * week));
    }
    for (final lesson in lessons) {
      _schedule
          .putIfAbsent(_dateOnly(lesson.startsAt), () => [])
          .add(_Appointment.fromApi(lesson));
    }
  }

  /// Fetches the lessons of the week containing [day] if not loaded yet.
  Future<void> ensureWeekLoaded(DateTime day) async {
    final monday = _mondayOf(day);
    if (_loadedWeeks.contains(monday)) return;
    await _loadWeeks(monday, 1);
    notifyListeners();
  }

  /// Fetches every week the month calendar of [day] shows.
  Future<void> ensureMonthLoaded(DateTime day) async {
    final first = _mondayOf(DateTime(day.year, day.month));
    final last = DateTime(day.year, day.month + 1, 0);
    var changed = false;
    for (
      var monday = first;
      !monday.isAfter(last);
      monday = _addDays(monday, 7)
    ) {
      if (_loadedWeeks.contains(monday)) continue;
      await _loadWeeks(monday, 1);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Lessons in the calendar month of [day].
  int lessonCountInMonth(DateTime day) {
    var count = 0;
    final days = DateTime(day.year, day.month + 1, 0).day;
    for (var date = 1; date <= days; date++) {
      count += appointmentsOn(DateTime(day.year, day.month, date)).length;
    }
    return count;
  }

  /// Working hours of [day], or null on a day off.
  _Hours? hoursOn(DateTime day) => workingHours[day.weekday];

  /// True when working hours are set and the lesson falls outside them.
  bool isOutsideWorkingHours(DateTime day, TimeOfDay start, int minutes) {
    if (workingHours.isEmpty) return false;
    final hours = hoursOn(day);
    if (hours == null) return true;
    final from = start.hour * 60 + start.minute;
    return from < _minutesOf(hours.start) ||
        from + minutes > _minutesOf(hours.end);
  }

  List<_AgendaItem> agendaOn(DateTime day) =>
      _agenda[_dateOnly(day)] ?? const [];

  /// Today's agenda items that are not done yet.
  List<_AgendaItem> openAgendaToday() =>
      agendaOn(DateTime.now()).where((item) => !item.done).toList();

  Future<void> setWorkingHours(Map<int, _Hours> week) async {
    final saved = await _api.setWorkingHours([
      for (final entry in week.entries)
        ApiWorkingDay(
          weekday: entry.key,
          startsAt: entry.value.start,
          endsAt: entry.value.end,
        ),
    ]);
    workingHours
      ..clear()
      ..addAll({
        for (final day in saved)
          day.weekday: (start: day.startsAt, end: day.endsAt),
      });
    notifyListeners();
  }

  Future<void> _loadRequests() async {
    try {
      lessonRequests = await _api.lessonRequests();
    } on ApiException {
      // An older server without requests.
    }
  }

  /// Fetches new requests, e.g. when the app comes back to the front.
  Future<void> refreshRequests() async {
    await _loadRequests();
    notifyListeners();
  }

  /// Approves or rejects; an approved lesson appears in the calendar.
  Future<void> answerRequest(
    ApiLessonRequest request, {
    required bool approve,
  }) async {
    try {
      if (approve) {
        await _api.approveLessonRequest(request.id);
        final monday = _mondayOf(request.startsAt);
        _loadedWeeks.remove(monday);
        await _loadWeeks(monday, 1);
      } else {
        await _api.rejectLessonRequest(request.id);
      }
    } finally {
      // Answered here or elsewhere, the list is refreshed either way.
      await _loadRequests();
      notifyListeners();
    }
  }

  Future<void> setTrainerName(String name) async {
    trainerName = await _api.setTrainerName(name);
    notifyListeners();
  }

  Future<void> setLessonDurations(List<int> minutes) async {
    lessonDurations = await _api.setLessonDurations(minutes);
    notifyListeners();
  }

  void _putAgenda(_AgendaItem item) {
    _agenda.putIfAbsent(item.date, () => [])
      ..add(item)
      ..sort(_compareAgenda);
  }

  Future<_AgendaItem> addAgendaItem(_AgendaItem draft) async {
    final item = _AgendaItem.fromApi(
      await _api.createAgendaItem(
        date: draft.date,
        title: draft.title,
        note: draft.note,
        timeOfDay: draft.time,
        done: draft.done,
      ),
    );
    _putAgenda(item);
    notifyListeners();
    return item;
  }

  /// Saves [updated] over [old] (same id); the date may change.
  Future<void> updateAgendaItem(_AgendaItem old, _AgendaItem updated) async {
    final saved = _AgendaItem.fromApi(
      await _api.updateAgendaItem(
        old.id,
        date: updated.date,
        title: updated.title,
        note: updated.note,
        timeOfDay: updated.time,
        done: updated.done,
      ),
    );
    _agenda[old.date]?.removeWhere((item) => item.id == old.id);
    _putAgenda(saved);
    notifyListeners();
  }

  Future<void> removeAgendaItem(_AgendaItem item) async {
    await _api.deleteAgendaItem(item.id);
    _agenda[item.date]?.removeWhere((entry) => entry.id == item.id);
    notifyListeners();
  }

  List<_Member> get activeMembers =>
      members.where((member) => !member.isPassive).toList();

  List<_Appointment> appointmentsOn(DateTime day) =>
      _schedule[_dateOnly(day)] ?? const [];

  /// True when a lesson in the loaded weeks overlaps `[start, end)`.
  bool isSlotBusy(DateTime start, DateTime end) =>
      appointmentsOn(start).any((appointment) {
        final from = appointment.startsAt;
        final to = from.add(Duration(minutes: appointment.durationMinutes));
        return from.isBefore(end) && start.isBefore(to);
      });

  /// [except] is a lesson being edited, which never blocks its own slot.
  bool isSlotTaken(DateTime day, String time, {String? except}) =>
      appointmentsOn(day).any(
        (appointment) => appointment.time == time && appointment.id != except,
      );

  /// Exercises of the training day linked to [appointment], if any.
  List<_Exercise> exercisesFor(_Appointment appointment) {
    for (final member in members) {
      if (member.id != appointment.memberId) continue;
      for (final day in member.workout) {
        if (day.id == appointment.workoutDayId) return day.exercises;
      }
    }
    return const [];
  }

  int lessonCountInWeek(DateTime day) {
    final monday = _mondayOf(day);
    var count = 0;
    for (var offset = 0; offset < 7; offset++) {
      count += appointmentsOn(_addDays(monday, offset)).length;
    }
    return count;
  }

  int get newMemberCount =>
      members.where((member) => member.status == 'Yeni').length;

  /// Lessons of today that have not started yet.
  List<_Appointment> remainingToday() {
    final now = DateTime.now();
    return appointmentsOn(
      now,
    ).where((appointment) => !appointment.startsAt.isBefore(now)).toList();
  }

  /// Loaded lessons of [member] from now on, soonest first.
  List<_Lesson> upcomingFor(_Member member) {
    final now = DateTime.now();
    final lessons = <_Lesson>[
      for (final entry in _schedule.entries)
        for (final appointment in entry.value)
          if (appointment.memberId == member.id &&
              !appointment.startsAt.isBefore(now))
            (day: entry.key, appointment: appointment),
    ];
    lessons.sort(
      (a, b) => a.appointment.startsAt.compareTo(b.appointment.startsAt),
    );
    return lessons;
  }

  List<_Member> get membersWithoutLesson =>
      activeMembers.where((member) => upcomingFor(member).isEmpty).toList();

  void _insertAppointment(_Appointment appointment) {
    _schedule.putIfAbsent(appointment.day, () => [])
      ..add(appointment)
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    notifyListeners();
  }

  Future<_Appointment> _createLesson({
    required String memberId,
    required DateTime startsAt,
    required int durationMinutes,
    required String lessonType,
    required String note,
    required String? workoutDayId,
  }) async {
    final appointment = _Appointment.fromApi(
      await _api.createLesson(
        memberId: memberId,
        startsAt: startsAt,
        durationMinutes: durationMinutes,
        lessonType: lessonType,
        note: note,
        workoutDayId: workoutDayId,
      ),
    );
    _insertAppointment(appointment);
    return appointment;
  }

  Future<_Appointment> addAppointment(_LessonDraft draft) => _createLesson(
    memberId: draft.member.id,
    startsAt: draft.startsAt,
    durationMinutes: draft.durationMinutes,
    lessonType: draft.lessonType,
    note: draft.note,
    workoutDayId: draft.workout?.id,
  );

  /// Changes a lesson in place; it may move to another day.
  Future<_Appointment> updateAppointment(
    _Appointment old,
    _LessonDraft draft,
  ) async {
    final updated = _Appointment.fromApi(
      await _api.updateLesson(
        old.id,
        memberId: draft.member.id,
        startsAt: draft.startsAt,
        durationMinutes: draft.durationMinutes,
        lessonType: draft.lessonType,
        note: draft.note,
        workoutDayId: draft.workout?.id,
      ),
    );
    _schedule[old.day]?.removeWhere((item) => item.id == old.id);
    _insertAppointment(updated);
    return updated;
  }

  /// Saves a removed lesson again (used by "Geri al").
  Future<_Appointment> restoreAppointment(_Appointment appointment) =>
      _createLesson(
        memberId: appointment.memberId,
        startsAt: appointment.startsAt,
        durationMinutes: appointment.durationMinutes,
        lessonType: appointment.lessonType,
        note: appointment.note,
        workoutDayId: appointment.workoutDayId,
      );

  Future<void> removeAppointment(_Appointment appointment) async {
    await _api.deleteLesson(appointment.id);
    _schedule[appointment.day]?.removeWhere(
      (item) => item.id == appointment.id,
    );
    notifyListeners();
  }

  Future<_Member> addMember({
    required String name,
    required String phone,
    required String? goal,
  }) async {
    final member = _Member.fromApi(
      await _api.createMember(fullName: name, phone: phone, goal: goal),
    );
    members.insert(0, member);
    notifyListeners();
    return member;
  }

  /// Saves new name, phone and goal; the status stays.
  Future<_Member> updateMemberInfo(_Member member, _MemberDraft draft) async {
    final status = _statusLabels.entries
        .firstWhere(
          (entry) => entry.value == member.status,
          orElse: () => const MapEntry('active', 'Aktif'),
        )
        .key;
    final updated = _Member.fromApi(
      await _api.updateMember(
        member.id,
        fullName: draft.name,
        phone: draft.phone,
        goal: draft.goal,
        status: status,
      ),
      previous: member,
    );
    final index = members.indexWhere((item) => item.id == member.id);
    if (index >= 0) members[index] = updated;
    notifyListeners();
    return updated;
  }

  Future<List<ApiPhoto>> memberPhotos(_Member member) =>
      _api.memberPhotos(member.id);

  Future<void> uploadPhoto(_Member member, _PhotoDraft draft) =>
      _api.uploadPhoto(
        member.id,
        jpeg: draft.jpeg,
        takenOn: draft.takenOn,
        pose: draft.pose,
      );

  Future<Uint8List> photoImage(String id) => _api.photoImage(id);

  Future<void> deletePhoto(ApiPhoto photo) => _api.deletePhoto(photo.id);

  /// Changes the status to `new`, `active` or `passive` and returns the
  /// updated member, which replaces [member] in [members].
  Future<_Member> setMemberStatus(_Member member, String status) async {
    final updated = _Member.fromApi(
      await _api.updateMember(
        member.id,
        fullName: member.name,
        phone: member.phone,
        goal: member.plan == _noPlan ? null : member.plan,
        status: status,
      ),
      previous: member,
    );
    final index = members.indexWhere((item) => item.id == member.id);
    if (index >= 0) members[index] = updated;
    notifyListeners();
    return updated;
  }

  /// The current object for the member with [id]; members are replaced when
  /// their status changes.
  _Member? memberById(String id) {
    for (final member in members) {
      if (member.id == id) return member;
    }
    return null;
  }

  Future<void> addMeasurement(_Member member, _Measurement draft) async {
    final saved = await _api.addMeasurement(
      member.id,
      measuredOn: draft.date,
      values: draft.values,
    );
    member.measurements
      ..add(_Measurement.fromApi(saved))
      ..sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  Future<void> removeMeasurement(
    _Member member,
    _Measurement measurement,
  ) async {
    await _api.deleteMeasurement(measurement.id);
    member.measurements.removeWhere((item) => item.id == measurement.id);
    notifyListeners();
  }

  Future<_WorkoutDay> addWorkoutDay(_Member member, String title) async {
    final saved = await _api.addWorkoutDay(member.id, title);
    final day = _WorkoutDay(id: saved.id, title: saved.title);
    member.workout.add(day);
    notifyListeners();
    return day;
  }

  Future<void> renameWorkoutDay(_WorkoutDay day, String title) async {
    day.title = await _api.renameWorkoutDay(day.id, title);
    notifyListeners();
  }

  Future<void> removeWorkoutDay(_Member member, _WorkoutDay day) async {
    await _api.deleteWorkoutDay(day.id);
    member.workout.remove(day);
    // Lessons that used this day keep their time but lose the link.
    for (final entry in _schedule.entries) {
      for (var index = 0; index < entry.value.length; index++) {
        final lesson = entry.value[index];
        if (lesson.workoutDayId != day.id) continue;
        entry.value[index] = _Appointment(
          id: lesson.id,
          memberId: lesson.memberId,
          memberName: lesson.memberName,
          startsAt: lesson.startsAt,
          durationMinutes: lesson.durationMinutes,
          lessonType: lesson.lessonType,
          note: lesson.note,
        );
      }
    }
    notifyListeners();
  }

  Future<void> addExercise(_WorkoutDay day, _Exercise draft) async {
    final saved = await _api.addExercise(
      day.id,
      name: draft.name,
      sets: draft.sets,
      reps: draft.reps,
      restSeconds: draft.restSeconds,
      durationSeconds: draft.durationSeconds,
    );
    day.exercises.add(_Exercise.fromApi(saved));
    notifyListeners();
  }

  Future<void> replaceExercise(
    _WorkoutDay day,
    _Exercise old,
    _Exercise draft,
  ) async {
    final saved = await _api.updateExercise(
      old.id,
      name: draft.name,
      sets: draft.sets,
      reps: draft.reps,
      restSeconds: draft.restSeconds,
      durationSeconds: draft.durationSeconds,
    );
    final index = day.exercises.indexWhere((item) => item.id == old.id);
    if (index >= 0) day.exercises[index] = _Exercise.fromApi(saved);
    notifyListeners();
  }

  Future<void> removeExercise(_WorkoutDay day, _Exercise exercise) async {
    await _api.deleteExercise(exercise.id);
    day.exercises.removeWhere((item) => item.id == exercise.id);
    notifyListeners();
  }

  Future<ApiInvite> createInvite(_Member member) =>
      _api.createInvite(member.id);

  /// Saves the studio color for everyone; returns the saved value.
  Future<Color?> setBrandColor(Color? color) async => colorFromHex(
    await _api.setBranding(color == null ? null : colorToHex(color)),
  );

  Future<void> setNutritionNotes(_Member member, String notes) async {
    await _api.setNutritionNotes(member.id, notes);
    member.nutritionNotes = notes;
    notifyListeners();
  }

  Future<_DietDay> addDietDay(_Member member, String title) async {
    final saved = await _api.addDietDay(member.id, title);
    final day = _DietDay(id: saved.id, title: saved.title);
    member.diet.add(day);
    notifyListeners();
    return day;
  }

  Future<void> removeDietDay(_Member member, _DietDay day) async {
    await _api.deleteDietDay(day.id);
    member.diet.remove(day);
    notifyListeners();
  }

  Future<void> addMeal(_DietDay day, _Meal draft) async {
    final saved = await _api.addMeal(
      day.id,
      title: draft.title,
      description: draft.description,
      timeOfDay: draft.time,
    );
    day.meals.add(_Meal.fromApi(saved));
    day.sortMeals();
    notifyListeners();
  }

  Future<void> replaceMeal(_DietDay day, _Meal old, _Meal draft) async {
    final saved = await _api.updateMeal(
      old.id,
      title: draft.title,
      description: draft.description,
      timeOfDay: draft.time,
    );
    final index = day.meals.indexWhere((item) => item.id == old.id);
    if (index >= 0) day.meals[index] = _Meal.fromApi(saved);
    day.sortMeals();
    notifyListeners();
  }

  Future<void> removeMeal(_DietDay day, _Meal meal) async {
    await _api.deleteMeal(meal.id);
    day.meals.removeWhere((item) => item.id == meal.id);
    notifyListeners();
  }

  /// Archives the current diet plan on the server and starts an empty one.
  Future<void> startNewDietPlan(_Member member) async {
    await _api.startNewDietPlan(member.id);
    if (member.diet.isNotEmpty) member.archivedDietPlans++;
    member.diet.clear();
    notifyListeners();
  }
}

/// Runs a save and reports a failure to the user. Returns null when it failed.
Future<T?> _guard<T>(BuildContext context, Future<T> Function() action) async {
  try {
    return await action();
  } on ApiException catch (error) {
    if (context.mounted) _showSnack(context, error.message);
    return null;
  }
}

class TrainerApp extends StatefulWidget {
  const TrainerApp({
    super.key,
    required this.api,
    this.account,
    this.initialTab = 0,
    this.openMemberTab,
  });

  final GymApi api;

  /// The signed-in account (email and sign-out); null in demo mode.
  final SignedInAccount? account;

  /// Tab shown first (0 = home). Used for App Store screenshots.
  final int initialTab;

  /// When set, opens the first member's profile on this tab after loading.
  /// Used for App Store screenshots.
  final int? openMemberTab;

  @override
  State<TrainerApp> createState() => _TrainerAppState();
}

class _TrainerAppState extends State<TrainerApp> with WidgetsBindingObserver {
  late final _studio = _Studio(widget.api);
  late int _selectedTab = widget.initialTab;
  int _taglineSeed = math.Random().nextInt(1 << 30);

  void _newTagline() => _taglineSeed = math.Random().nextInt(1 << 30);
  DateTime _selectedDay = _dateOnly(DateTime.now());

  /// The program tab shows a month calendar instead of a week strip.
  bool _monthView = false;
  String _memberFilter = _filterAll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PushRegistration.tapped.addListener(_onNotificationTap);
    _studio.load().then((_) {
      _onNotificationTap();
      final tab = widget.openMemberTab;
      if (tab == null || !mounted || _studio.members.isEmpty) return;
      _openMember(_studio.members.first, initialTab: tab);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PushRegistration.tapped.removeListener(_onNotificationTap);
    _studio.dispose();
    super.dispose();
  }

  /// A tapped "new request" notification opens the requests once loaded.
  void _onNotificationTap() {
    if (PushRegistration.tapped.value != 'lesson_request') return;
    if (!mounted || _studio.loading) return;
    PushRegistration.tapped.value = null;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _selectedTab = 0);
    _openRequests();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A request may have come in while away (and a notification opened us).
    if (state == AppLifecycleState.resumed && !_studio.loading) {
      setState(_newTagline);
      _studio.refreshRequests();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _studio,
      builder: (context, _) {
        if (_studio.loading) {
          return Scaffold(
            body: Center(child: CircularProgressIndicator(color: _ink)),
          );
        }
        if (_studio.loadError case final error?) {
          return _LoadErrorScreen(
            message: error,
            onRetry: _studio.load,
            onSignOut: widget.account?.signOut,
          );
        }
        return _buildShell();
      },
    );
  }

  Widget _buildShell() {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _selectedTab,
          children: [
            _HomeScreen(
              studio: _studio,
              onOpenSchedule: _openToday,
              onOpenMembers: () => _openMembers(_filterAll),
              onOpenNewMembers: () => _openMembers('Yeni'),
              onAddMember: _addMember,
              onAddAppointment: () =>
                  _addAppointment(day: _dateOnly(DateTime.now())),
              onDeleteAppointment: _deleteAppointment,
              onEditAppointment: _editAppointment,
              onOpenMember: _openMember,
              onOpenReminders: _openReminders,
              onOpenRequests: _openRequests,
              onRemoteAction: _runRemoteAction,
              taglineSeed: _taglineSeed,
            ),
            _ScheduleScreen(
              studio: _studio,
              selectedDay: _selectedDay,
              onSelectDay: _selectDay,
              monthView: _monthView,
              onMonthView: _setMonthView,
              onAddAppointment: () => _addAppointment(day: _selectedDay),
              onDeleteAppointment: _deleteAppointment,
              onEditAppointment: _editAppointment,
              onAddAgenda: () =>
                  _editAgenda(_AgendaItem(date: _selectedDay, title: '')),
              onEditAgenda: _editAgenda,
              onToggleAgenda: _toggleAgenda,
              onDeleteAgenda: _deleteAgenda,
            ),
            _MembersScreen(
              studio: _studio,
              filter: _memberFilter,
              onFilterChanged: (filter) => setState(() {
                _memberFilter = filter;
              }),
              onAddMember: _addMember,
              onOpenMember: _openMember,
            ),
            _ProfileScreen(
              studio: _studio,
              onEditHours: _editWorkingHours,
              onEditDurations: _editLessonDurations,
              onEditName: _editName,
              onOpenUnpaid: () => _openMembers(_filterUnpaid),
              onOpenVideos: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _VideoLibraryScreen(studio: _studio),
                ),
              ),
              onEditNotifications: () => _showNotificationPrefs(
                context,
                load: widget.api.notificationPrefs,
                save: widget.api.setNotificationPrefs,
                trainer: true,
              ),
              account: widget.account,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() {
          if (index == 0 && _selectedTab != 0) _newTagline();
          _selectedTab = index;
        }),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.grid_view_rounded),
            selectedIcon: const Icon(Icons.grid_view_rounded),
            label: _t('nav.home', 'Ana sayfa'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month_rounded),
            label: _t('nav.schedule', 'Program'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.people_outline_rounded),
            selectedIcon: const Icon(Icons.people_rounded),
            label: _t('nav.members', 'Üyeler'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: _t('nav.profile', 'Profil'),
          ),
        ],
      ),
    );
  }

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = _dateOnly(day);
    });
    _guard(
      context,
      () => _monthView
          ? _studio.ensureMonthLoaded(day)
          : _studio.ensureWeekLoaded(day),
    );
  }

  void _setMonthView(bool month) {
    setState(() => _monthView = month);
    _selectDay(_selectedDay);
  }

  void _openToday() {
    setState(() {
      _selectedTab = 1;
      _selectedDay = _dateOnly(DateTime.now());
    });
  }

  void _openMembers(String filter) {
    setState(() {
      _selectedTab = 2;
      _memberFilter = filter;
    });
  }

  void _notify(String message, {VoidCallback? onUndo}) {
    _showSnack(context, message, onUndo: onUndo);
  }

  Future<void> _addMember() async {
    final draft = await _showFormSheet<_MemberDraft>(
      context,
      _AddMemberSheet(
        existingNames: _studio.members.map((member) => member.name).toList(),
      ),
    );
    if (draft == null || !mounted) return;

    final member = await _guard(
      context,
      () => _studio.addMember(
        name: draft.name,
        phone: draft.phone,
        goal: draft.goal,
      ),
    );
    if (member == null || !mounted) return;
    _openMembers(_filterAll);
    _notify('${member.name} üyelere eklendi.');
  }

  Future<void> _addAppointment({required DateTime day, _Member? member}) async {
    if (_studio.activeMembers.isEmpty) {
      _notify('Ders planlamak için önce bir üye ekle.');
      return;
    }
    final draft = await _showFormSheet<_LessonDraft>(
      context,
      _AddAppointmentSheet(
        studio: _studio,
        initialDay: day,
        initialMember: member,
      ),
    );
    if (draft == null || !mounted) return;

    final appointment = await _guard(
      context,
      () => _studio.addAppointment(draft),
    );
    if (appointment == null || !mounted) return;
    setState(() {
      _selectedDay = appointment.day;
    });
    _notify(
      '${_relativeDay(appointment.day)} ${appointment.time} dersi eklendi.',
      onUndo: () =>
          _guard(context, () => _studio.removeAppointment(appointment)),
    );
  }

  Future<void> _editAppointment(_Appointment appointment) async {
    final draft = await _showFormSheet<_LessonDraft>(
      context,
      _AddAppointmentSheet(
        studio: _studio,
        initialDay: appointment.day,
        editing: appointment,
      ),
    );
    if (draft == null || !mounted) return;
    final updated = await _guard(
      context,
      () => _studio.updateAppointment(appointment, draft),
    );
    if (updated == null || !mounted) return;
    setState(() => _selectedDay = updated.day);
    _notify(
      _t('lesson.edit.saved', '{name} dersi güncellendi: {when}.')
          .replaceAll('{name}', updated.memberName)
          .replaceAll('{when}', '${_relativeDay(updated.day)} ${updated.time}'),
    );
  }

  Future<void> _deleteAppointment(_Appointment appointment) async {
    final removed = await _guard(context, () async {
      await _studio.removeAppointment(appointment);
      return true;
    });
    if (removed != true || !mounted) return;
    _notify(
      '${appointment.memberName} ${appointment.time} dersi silindi.',
      onUndo: () =>
          _guard(context, () => _studio.restoreAppointment(appointment)),
    );
  }

  /// Opens the agenda form; an item with an empty id is created.
  Future<void> _editAgenda(_AgendaItem item) async {
    final isNew = item.id.isEmpty;
    final result = await _showFormSheet<_AgendaResult>(
      context,
      _AgendaSheet(initial: isNew ? null : item, date: item.date),
    );
    if (result == null || !mounted) return;
    switch (result) {
      case (delete: true, item: _):
        await _deleteAgenda(item);
      case (delete: false, item: final draft?):
        await _guard(
          context,
          () => isNew
              ? _studio.addAgendaItem(draft)
              : _studio.updateAgendaItem(item, draft),
        );
      default:
        break;
    }
  }

  Future<void> _toggleAgenda(_AgendaItem item) => _guard(
    context,
    () => _studio.updateAgendaItem(
      item,
      _AgendaItem(
        date: item.date,
        title: item.title,
        note: item.note,
        time: item.time,
        done: !item.done,
      ),
    ),
  );

  Future<void> _deleteAgenda(_AgendaItem item) async {
    final removed = await _guard(context, () async {
      await _studio.removeAgendaItem(item);
      return true;
    });
    if (removed != true || !mounted) return;
    _notify(
      '${item.title} silindi.',
      onUndo: () => _guard(context, () => _studio.addAgendaItem(item)),
    );
  }

  Future<void> _editWorkingHours() async {
    final week = await _showFormSheet<Map<int, _Hours>>(
      context,
      _WorkingHoursSheet(initial: _studio.workingHours),
    );
    if (week == null || !mounted) return;
    final saved = await _guard(context, () async {
      await _studio.setWorkingHours(week);
      return true;
    });
    if (saved == true && mounted) _notify('Çalışma saatleri kaydedildi.');
  }

  Future<void> _editName() async {
    final name = await _showFormSheet<String>(
      context,
      _NameSheet(
        initial: _studio.trainerFirstName == null ? '' : _studio.trainerName,
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final saved = await _guard(context, () async {
      await _studio.setTrainerName(name);
      return true;
    });
    if (saved == true && mounted) _notify('Adın kaydedildi.');
  }

  Future<void> _editLessonDurations() async {
    final minutes = await _showFormSheet<List<int>>(
      context,
      _LessonDurationsSheet(initial: _studio.lessonDurations),
    );
    if (minutes == null || !mounted) return;
    final saved = await _guard(context, () async {
      await _studio.setLessonDurations(minutes);
      return true;
    });
    if (saved == true && mounted) _notify('Ders süreleri kaydedildi.');
  }

  void _showLesson(_Appointment appointment) {
    _showAppointmentDetails(
      context,
      appointment,
      exercises: _studio.exercisesFor(appointment),
      onDelete: () => _deleteAppointment(appointment),
      onEdit: () => _editAppointment(appointment),
    );
  }

  void _openMember(_Member member, {int initialTab = 0}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _MemberDetailScreen(
          studio: _studio,
          memberId: member.id,
          initialTab: initialTab,
          onPlanLesson: (current) =>
              _addAppointment(day: _dateOnly(DateTime.now()), member: current),
          onSetStatus: _setMemberStatus,
          onInvite: _sendInvite,
        ),
      ),
    );
  }

  /// Creates a one-time invite and opens the share sheet (WhatsApp etc.).
  Future<void> _sendInvite(_Member member) async {
    final invite = await _guard(context, () => _studio.createInvite(member));
    if (invite == null || !mounted) return;
    final firstName = member.name.split(' ').first;
    final link = switch (widget.account?.inviteBaseUrl) {
      final base? => '$base/invite/${invite.code}',
      null => null,
    };
    final text = [
      'Merhaba $firstName! Form Studio uygulamasına katılmak için davetin:',
      ?link,
      'Davet kodu: ${invite.code}',
      'Davet 7 gün geçerlidir ve tek kullanımlıktır; kimseyle paylaşma.',
    ].join('\n');
    await SharePlus.instance.share(
      ShareParams(text: text, subject: 'Form Studio daveti'),
    );
  }

  Future<void> _setMemberStatus(_Member member, String status) async {
    final previous = _statusLabels.entries
        .firstWhere((entry) => entry.value == member.status)
        .key;
    final updated = await _guard(
      context,
      () => _studio.setMemberStatus(member, status),
    );
    if (updated == null || !mounted) return;
    _notify(
      '${updated.name} artık ${updated.status.toLowerCase()}.',
      onUndo: () =>
          _guard(context, () => _studio.setMemberStatus(updated, previous)),
    );
  }

  /// What a tapped content block from the panel asks for.
  void _runRemoteAction(RemoteAction action) {
    switch (action) {
      case RemoteUrlAction(:final url):
        _openRemoteUrl(context, url);
      case RemoteTabAction(:final tab):
        final index = const {
          'home': 0,
          'schedule': 1,
          'members': 2,
          'profile': 3,
        }[tab];
        if (index != null) setState(() => _selectedTab = index);
      case RemoteRequestLessonAction():
        // A member action; for the trainer the closest is the request list.
        _openRequests();
    }
  }

  void _openRequests() {
    _studio.refreshRequests();
    _showFormSheet<void>(context, _LessonRequestsSheet(studio: _studio));
  }

  void _openReminders() {
    _showFormSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => _RemindersSheet(
          agenda: _studio.openAgendaToday(),
          onOpenAgenda: (item) {
            Navigator.of(sheetContext).pop();
            _editAgenda(item);
          },
          lessons: _studio.remainingToday(),
          members: _studio.membersWithoutLesson,
          requestCount: _studio.lessonRequests.length,
          onOpenRequests: () {
            Navigator.of(sheetContext).pop();
            _openRequests();
          },
          onOpenLesson: (appointment) {
            Navigator.of(sheetContext).pop();
            _showLesson(appointment);
          },
          onOpenMember: (member) {
            Navigator.of(sheetContext).pop();
            _openMember(member);
          },
        ),
      ),
    );
  }
}

class _LoadErrorScreen extends StatelessWidget {
  const _LoadErrorScreen({
    required this.message,
    required this.onRetry,
    this.onSignOut,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_rounded, color: _muted, size: 44),
                const SizedBox(height: 16),
                Text(
                  'Veriler yüklenemedi',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 14),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tekrar dene'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _ink,
                    foregroundColor: _onInk,
                  ),
                ),
                if (onSignOut != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onSignOut,
                    style: TextButton.styleFrom(foregroundColor: _ink),
                    child: const Text('Çıkış yap'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
