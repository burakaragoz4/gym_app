import 'dart:convert';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// A failed API call. [message] is safe to show to the user.
class ApiException implements Exception {
  const ApiException(this.code, this.message);

  /// Machine-readable reason, e.g. `lesson_time_conflict`, `not_found`,
  /// `unauthorized` or `network`.
  final String code;
  final String message;

  @override
  String toString() => 'ApiException($code): $message';
}

class ApiExercise {
  const ApiExercise({
    required this.id,
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    this.durationSeconds,
  });

  factory ApiExercise.fromJson(Map<String, dynamic> json) => ApiExercise(
    id: json['id'] as String,
    name: json['name'] as String,
    sets: json['sets'] as int,
    reps: json['reps'] as int,
    restSeconds: json['rest_seconds'] as int,
    durationSeconds: json['duration_seconds'] as int?,
  );

  final String id;
  final String name;
  final int sets;
  final int reps;
  final int restSeconds;

  /// Seconds per set for timed exercises (a plank); [reps] is 1 then.
  final int? durationSeconds;
}

class ApiWorkoutDay {
  ApiWorkoutDay({
    required this.id,
    required this.title,
    required this.exercises,
  });

  factory ApiWorkoutDay.fromJson(Map<String, dynamic> json) => ApiWorkoutDay(
    id: json['id'] as String,
    title: json['title'] as String,
    exercises: [
      for (final item in json['exercises'] as List<dynamic>)
        ApiExercise.fromJson(item as Map<String, dynamic>),
    ],
  );

  final String id;
  final String title;
  final List<ApiExercise> exercises;
}

class ApiMeal {
  const ApiMeal({
    required this.id,
    required this.title,
    required this.description,
    this.timeOfDay,
  });

  factory ApiMeal.fromJson(Map<String, dynamic> json) => ApiMeal(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    timeOfDay: json['time_of_day'] as String?,
  );

  final String id;
  final String title;
  final String description;

  /// 24-hour "HH:MM", or null.
  final String? timeOfDay;
}

class ApiDietDay {
  ApiDietDay({required this.id, required this.title, required this.meals});

  factory ApiDietDay.fromJson(Map<String, dynamic> json) => ApiDietDay(
    id: json['id'] as String,
    title: json['title'] as String,
    meals: [
      for (final item in json['meals'] as List<dynamic>)
        ApiMeal.fromJson(item as Map<String, dynamic>),
    ],
  );

  final String id;
  final String title;

  /// Timed meals first (earliest first), then the rest.
  final List<ApiMeal> meals;
}

class ApiMeasurement {
  const ApiMeasurement({
    required this.id,
    required this.measuredOn,
    required this.values,
  });

  factory ApiMeasurement.fromJson(Map<String, dynamic> json) => ApiMeasurement(
    id: json['id'] as String,
    measuredOn: DateTime.parse(json['measured_on'] as String),
    values: {
      for (final entry in (json['values'] as Map<String, dynamic>).entries)
        entry.key: (entry.value as num).toDouble(),
    },
  );

  final String id;

  /// Local calendar date.
  final DateTime measuredOn;

  /// Field name (e.g. `weight_kg`) to value.
  final Map<String, double> values;
}

class ApiMember {
  ApiMember({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.goal,
    required this.status,
    this.nutritionNotes = '',
    this.archivedDietPlans = 0,
    this.hasAccount = false,
    List<ApiWorkoutDay>? workoutDays,
    List<ApiDietDay>? dietDays,
    List<ApiMeasurement>? measurements,
  }) : workoutDays = workoutDays ?? [],
       dietDays = dietDays ?? [],
       measurements = measurements ?? [];

  factory ApiMember.fromJson(Map<String, dynamic> json) => ApiMember(
    id: json['id'] as String,
    fullName: json['full_name'] as String,
    phone: json['phone'] as String? ?? '',
    goal: json['goal'] as String?,
    status: json['status'] as String,
    nutritionNotes: json['nutrition_notes'] as String? ?? '',
    hasAccount: json['has_account'] as bool? ?? false,
    archivedDietPlans: json['archived_diet_plans'] as int? ?? 0,
    dietDays: [
      for (final item in json['diet_days'] as List<dynamic>? ?? const [])
        ApiDietDay.fromJson(item as Map<String, dynamic>),
    ],
    workoutDays: [
      for (final item in json['workout_days'] as List<dynamic>? ?? const [])
        ApiWorkoutDay.fromJson(item as Map<String, dynamic>),
    ],
    measurements: [
      for (final item in json['measurements'] as List<dynamic>? ?? const [])
        ApiMeasurement.fromJson(item as Map<String, dynamic>),
    ],
  );

  final String id;
  final String fullName;
  final String phone;
  final String? goal;

  /// `new`, `active` or `passive`.
  final String status;

  /// Allergies and other notes to keep in mind when planning the diet.
  final String nutritionNotes;

  /// How many earlier diet plans are kept as history.
  final int archivedDietPlans;

  /// Whether the member has signed up in the app through an invite.
  final bool hasAccount;

  /// Only filled by [GymApi.member]; empty in list results.
  final List<ApiWorkoutDay> workoutDays;

  /// Days of the active diet plan. Only filled by [GymApi.member].
  final List<ApiDietDay> dietDays;

  /// Newest first. Only filled by [GymApi.member]; empty in list results.
  final List<ApiMeasurement> measurements;
}

/// Who the signed-in user is.
class ApiSession {
  const ApiSession({this.role, this.memberId});

  factory ApiSession.fromJson(Map<String, dynamic> json) => ApiSession(
    role: json['role'] as String?,
    memberId: json['member_id'] as String?,
  );

  /// `trainer`, `member`, or null for a login without an account.
  final String? role;
  final String? memberId;
}

class ApiInvite {
  const ApiInvite({required this.code, required this.expiresAt});

  factory ApiInvite.fromJson(Map<String, dynamic> json) => ApiInvite(
    code: json['code'] as String,
    expiresAt: DateTime.parse(json['expires_at'] as String).toLocal(),
  );

  /// `ABCD-EFGH-JKMN-PQRS`; shown once, the server keeps only a digest.
  final String code;
  final DateTime expiresAt;
}

class ApiWorkingDay {
  const ApiWorkingDay({
    required this.weekday,
    required this.startsAt,
    required this.endsAt,
  });

  factory ApiWorkingDay.fromJson(Map<String, dynamic> json) => ApiWorkingDay(
    weekday: json['weekday'] as int,
    startsAt: json['starts_at'] as String,
    endsAt: json['ends_at'] as String,
  );

  /// 1 = Monday ... 7 = Sunday, like [DateTime.weekday].
  final int weekday;

  /// 24-hour "HH:MM".
  final String startsAt;
  final String endsAt;

  Map<String, Object> toJson() => {
    'weekday': weekday,
    'starts_at': startsAt,
    'ends_at': endsAt,
  };
}

class ApiAgendaItem {
  const ApiAgendaItem({
    required this.id,
    required this.date,
    required this.title,
    required this.note,
    required this.done,
    this.timeOfDay,
  });

  factory ApiAgendaItem.fromJson(Map<String, dynamic> json) => ApiAgendaItem(
    id: json['id'] as String,
    date: DateTime.parse(json['on_date'] as String),
    timeOfDay: json['time_of_day'] as String?,
    title: json['title'] as String,
    note: json['note'] as String? ?? '',
    done: json['done'] as bool? ?? false,
  );

  final String id;

  /// Local calendar date.
  final DateTime date;

  /// 24-hour "HH:MM", or null.
  final String? timeOfDay;
  final String title;
  final String note;
  final bool done;
}

class ApiLesson {
  const ApiLesson({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.startsAt,
    required this.endsAt,
    required this.lessonType,
    required this.note,
    this.workoutDayId,
    this.workoutDayTitle,
  });

  factory ApiLesson.fromJson(Map<String, dynamic> json) => ApiLesson(
    id: json['id'] as String,
    memberId: json['member_id'] as String,
    memberName: json['member_name'] as String,
    startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
    endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
    lessonType: json['lesson_type'] as String,
    note: json['note'] as String? ?? '',
    workoutDayId: json['workout_day_id'] as String?,
    workoutDayTitle: json['workout_day_title'] as String?,
  );

  final String id;
  final String memberId;
  final String memberName;

  /// Local time.
  final DateTime startsAt;
  final DateTime endsAt;
  final String lessonType;
  final String note;
  final String? workoutDayId;
  final String? workoutDayTitle;
}

/// A video in the trainer's exercise library.
class ApiVideo {
  const ApiVideo({
    required this.id,
    required this.name,
    required this.sizeBytes,
  });

  factory ApiVideo.fromJson(Map<String, dynamic> json) => ApiVideo(
    id: json['id'] as String,
    name: json['name'] as String,
    sizeBytes: (json['size_bytes'] as num).toInt(),
  );

  final String id;
  final String name;
  final int sizeBytes;

  /// The name folded the way the server matches it: lowercase, Turkish
  /// letters as ASCII, single spaces.
  static String key(String name) {
    const fold = {
      'İ': 'i',
      'I': 'i',
      'ı': 'i',
      'Ş': 's',
      'ş': 's',
      'Ğ': 'g',
      'ğ': 'g',
      'Ü': 'u',
      'ü': 'u',
      'Ö': 'o',
      'ö': 'o',
      'Ç': 'c',
      'ç': 'c',
    };
    final folded = name.split('').map((c) => fold[c] ?? c).join().toLowerCase();
    return folded.trim().split(RegExp(r'\s+')).join(' ');
  }
}

/// Where a video can be played from.
typedef VideoSource = ({Uri url, Map<String, String> headers});

class ApiPayment {
  const ApiPayment({
    required this.id,
    required this.paidOn,
    required this.amountCents,
    required this.note,
  });

  factory ApiPayment.fromJson(Map<String, dynamic> json) => ApiPayment(
    id: json['id'] as String,
    paidOn: DateTime.parse(json['paid_on'] as String),
    amountCents: (json['amount_cents'] as num).toInt(),
    note: json['note'] as String? ?? '',
  );

  final String id;
  final DateTime paidOn;

  /// Whole kuruş (1/100 TRY).
  final int amountCents;
  final String note;
}

/// One member's fee and payments in a month.
class ApiMemberMonth {
  const ApiMemberMonth({
    required this.monthlyCents,
    required this.paidCents,
    required this.dueCents,
    required this.payments,
  });

  factory ApiMemberMonth.fromJson(Map<String, dynamic> json) => ApiMemberMonth(
    monthlyCents: (json['monthly_cents'] as num?)?.toInt(),
    paidCents: (json['paid_cents'] as num).toInt(),
    dueCents: (json['due_cents'] as num?)?.toInt(),
    payments: [
      for (final item in json['payments'] as List<dynamic>)
        ApiPayment.fromJson(item as Map<String, dynamic>),
    ],
  );

  /// Null when no fee is set.
  final int? monthlyCents;
  final int paidCents;

  /// Never below zero; null without a fee.
  final int? dueCents;
  final List<ApiPayment> payments;
}

class ApiMemberBalance {
  const ApiMemberBalance({
    required this.memberId,
    required this.fullName,
    required this.monthlyCents,
    required this.paidCents,
    required this.dueCents,
  });

  factory ApiMemberBalance.fromJson(Map<String, dynamic> json) =>
      ApiMemberBalance(
        memberId: json['member_id'] as String,
        fullName: json['full_name'] as String,
        monthlyCents: (json['monthly_cents'] as num).toInt(),
        paidCents: (json['paid_cents'] as num).toInt(),
        dueCents: (json['due_cents'] as num).toInt(),
      );

  final String memberId;
  final String fullName;
  final int monthlyCents;
  final int paidCents;
  final int dueCents;
}

class ApiPaymentSummary {
  const ApiPaymentSummary({
    required this.expectedCents,
    required this.collectedCents,
    required this.outstandingCents,
    required this.members,
  });

  factory ApiPaymentSummary.fromJson(Map<String, dynamic> json) =>
      ApiPaymentSummary(
        expectedCents: (json['expected_cents'] as num).toInt(),
        collectedCents: (json['collected_cents'] as num).toInt(),
        outstandingCents: (json['outstanding_cents'] as num).toInt(),
        members: [
          for (final item in json['members'] as List<dynamic>)
            ApiMemberBalance.fromJson(item as Map<String, dynamic>),
        ],
      );

  static const empty = ApiPaymentSummary(
    expectedCents: 0,
    collectedCents: 0,
    outstandingCents: 0,
    members: [],
  );

  final int expectedCents;
  final int collectedCents;
  final int outstandingCents;

  /// Members with a fee, most owed first.
  final List<ApiMemberBalance> members;
}

/// A progress photo of a member; the image itself is fetched separately.
class ApiPhoto {
  const ApiPhoto({required this.id, required this.takenOn, required this.pose});

  factory ApiPhoto.fromJson(Map<String, dynamic> json) => ApiPhoto(
    id: json['id'] as String,
    takenOn: DateTime.parse(json['taken_on'] as String),
    pose: json['pose'] as String,
  );

  final String id;
  final DateTime takenOn;

  /// `front`, `side` or `back`.
  final String pose;
}

/// Which notifications an account wants.
class ApiNotificationPrefs {
  const ApiNotificationPrefs({
    required this.lessonUpdates,
    required this.reminders,
    required this.reminderMinutes,
    required this.lessonRequests,
    this.memberUpdates = true,
  });

  factory ApiNotificationPrefs.fromJson(Map<String, dynamic> json) =>
      ApiNotificationPrefs(
        lessonUpdates: json['lesson_updates'] as bool,
        reminders: json['reminders'] as bool,
        reminderMinutes: json['reminder_minutes'] as int,
        lessonRequests: json['lesson_requests'] as bool,
        memberUpdates: json['member_updates'] as bool? ?? true,
      );

  /// Trainers: members changing their own notes.
  final bool memberUpdates;

  /// Members: new, cancelled and answered lessons.
  final bool lessonUpdates;
  final bool reminders;

  /// 60, 120 or 1440.
  final int reminderMinutes;

  /// Trainers: new lesson requests.
  final bool lessonRequests;

  ApiNotificationPrefs copyWith({
    bool? lessonUpdates,
    bool? reminders,
    int? reminderMinutes,
    bool? lessonRequests,
    bool? memberUpdates,
  }) => ApiNotificationPrefs(
    lessonUpdates: lessonUpdates ?? this.lessonUpdates,
    reminders: reminders ?? this.reminders,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    lessonRequests: lessonRequests ?? this.lessonRequests,
    memberUpdates: memberUpdates ?? this.memberUpdates,
  );

  Map<String, dynamic> toJson() => {
    'lesson_updates': lessonUpdates,
    'reminders': reminders,
    'reminder_minutes': reminderMinutes,
    'lesson_requests': lessonRequests,
    'member_updates': memberUpdates,
  };
}

/// A member's request for a lesson time, answered by the trainer.
class ApiLessonRequest {
  const ApiLessonRequest({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.startsAt,
    required this.endsAt,
    required this.note,
    required this.status,
  });

  factory ApiLessonRequest.fromJson(Map<String, dynamic> json) =>
      ApiLessonRequest(
        id: json['id'] as String,
        memberId: json['member_id'] as String,
        memberName: json['member_name'] as String,
        startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
        endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
        note: json['note'] as String? ?? '',
        status: json['status'] as String,
      );

  final String id;
  final String memberId;
  final String memberName;

  /// Local time.
  final DateTime startsAt;
  final DateTime endsAt;
  final String note;

  /// `requested`, `approved` or `rejected`.
  final String status;

  int get minutes => endsAt.difference(startsAt).inMinutes;
}

/// Everything the trainer app needs from the backend. Every method throws an
/// [ApiException] on failure.
abstract class GymApi {
  /// Members without their plans and measurements.
  Future<List<ApiMember>> members();

  /// One member with training plan and measurements.
  Future<ApiMember> member(String id);

  Future<ApiMember> createMember({
    required String fullName,
    String phone = '',
    String? goal,
  });

  Future<ApiMember> updateMember(
    String id, {
    required String fullName,
    required String phone,
    required String? goal,
    required String status,
  });

  /// Uploads an MP4; one with the same name is replaced. [onProgress]
  /// receives 0..1.
  Future<ApiVideo> uploadExerciseVideo(
    String name,
    File file, {
    void Function(double progress)? onProgress,
  });

  Future<void> deleteExerciseVideo(String id);

  /// Deletes the member with everything attached, and their app account.
  Future<void> deleteMember(String id);

  /// [month] is any day in the month.
  Future<ApiMemberMonth> memberPayments(String memberId, DateTime month);

  /// Null removes the fee.
  Future<void> setMemberFee(String memberId, int? monthlyCents);

  Future<ApiPayment> addPayment(
    String memberId, {
    required DateTime paidOn,
    required int amountCents,
    String note = '',
  });

  Future<void> deletePayment(String id);

  Future<ApiPaymentSummary> paymentSummary(DateTime month);

  Future<ApiWorkoutDay> addWorkoutDay(String memberId, String title);

  Future<void> deleteWorkoutDay(String id);

  /// Returns the saved (trimmed) title.
  Future<String> renameWorkoutDay(String id, String title);

  Future<ApiExercise> addExercise(
    String dayId, {
    required String name,
    required int sets,
    required int reps,
    required int restSeconds,
    int? durationSeconds,
  });

  Future<ApiExercise> updateExercise(
    String id, {
    required String name,
    required int sets,
    required int reps,
    required int restSeconds,
    int? durationSeconds,
  });

  Future<void> deleteExercise(String id);

  Future<ApiMeasurement> addMeasurement(
    String memberId, {
    required DateTime measuredOn,
    required Map<String, double> values,
  });

  Future<void> deleteMeasurement(String id);

  /// Adds a day to the member's active diet plan (created when missing).
  Future<ApiDietDay> addDietDay(String memberId, String title);

  Future<void> deleteDietDay(String id);

  Future<ApiMeal> addMeal(
    String dayId, {
    required String title,
    required String description,
    required String? timeOfDay,
  });

  Future<ApiMeal> updateMeal(
    String id, {
    required String title,
    required String description,
    required String? timeOfDay,
  });

  Future<void> deleteMeal(String id);

  /// Archives the active diet plan and starts an empty one.
  Future<void> startNewDietPlan(String memberId);

  Future<void> setNutritionNotes(String memberId, String notes);

  /// The trainer's working days; a weekday that is missing is a day off.
  Future<List<ApiWorkingDay>> workingHours();

  /// Replaces the whole week.
  Future<List<ApiWorkingDay>> setWorkingHours(List<ApiWorkingDay> days);

  /// Lesson lengths offered when planning, in minutes, ascending.
  Future<List<int>> lessonDurations();

  /// Replaces the list; the server sorts it and drops repeats.
  Future<List<int>> setLessonDurations(List<int> minutes);

  /// To-dos and notes dated in `[from, to)` (calendar dates).
  Future<List<ApiAgendaItem>> agenda(DateTime from, DateTime to);

  Future<ApiAgendaItem> createAgendaItem({
    required DateTime date,
    required String title,
    String note = '',
    String? timeOfDay,
    bool done = false,
  });

  /// Replaces every field of the item.
  Future<ApiAgendaItem> updateAgendaItem(
    String id, {
    required DateTime date,
    required String title,
    required String note,
    required String? timeOfDay,
    required bool done,
  });

  Future<void> deleteAgendaItem(String id);

  /// Lessons starting in `[from, to)`, soonest first.
  Future<List<ApiLesson>> lessons(DateTime from, DateTime to);

  /// Throws an [ApiException] with code `lesson_time_conflict` when the time
  /// overlaps another lesson.
  Future<ApiLesson> createLesson({
    required String memberId,
    required DateTime startsAt,
    required int durationMinutes,
    required String lessonType,
    String note = '',
    String? workoutDayId,
  });

  Future<void> deleteLesson(String id);

  /// Replaces every field of a lesson; throws `lesson_time_conflict` when
  /// the new time overlaps another lesson.
  Future<ApiLesson> updateLesson(
    String id, {
    required String memberId,
    required DateTime startsAt,
    required int durationMinutes,
    required String lessonType,
    String note = '',
    String? workoutDayId,
  });

  /// The trainer's own display name ("Antrenör" until set).
  Future<String> trainerName();

  /// The exercise video library, by name.
  Future<List<ApiVideo>> exerciseVideos();

  /// Where to stream [video] from, with any headers the request needs.
  Future<VideoSource> videoSource(ApiVideo video);

  Future<ApiNotificationPrefs> notificationPrefs();

  Future<ApiNotificationPrefs> setNotificationPrefs(ApiNotificationPrefs prefs);

  /// Saves and returns the cleaned-up name.
  Future<String> setTrainerName(String name);

  /// The member's progress photos, oldest first.
  Future<List<ApiPhoto>> memberPhotos(String memberId);

  /// Stores a JPEG; [pose] is `front`, `side` or `back`.
  Future<ApiPhoto> uploadPhoto(
    String memberId, {
    required Uint8List jpeg,
    required DateTime takenOn,
    required String pose,
  });

  Future<Uint8List> photoImage(String id);

  Future<void> deletePhoto(String id);

  /// Member requests waiting for an answer, soonest first.
  Future<List<ApiLessonRequest>> lessonRequests();

  /// Puts the request in the calendar; throws `lesson_time_conflict` when
  /// the time was taken meanwhile.
  Future<ApiLessonRequest> approveLessonRequest(String id);

  Future<ApiLessonRequest> rejectLessonRequest(String id);

  /// A new one-time invite for [memberId]; replaces any unused one.
  Future<ApiInvite> createInvite(String memberId);

  /// Sets the studio accent color (`#RRGGBB`, null for the default) for
  /// everyone and returns the saved value.
  Future<String?> setBranding(String? accentColor);
}

/// What a signed-in member may do; every call is about the caller only.
abstract class MemberApi {
  /// The caller's profile with plans and measurements.
  Future<ApiMember> me();

  /// The caller's lessons starting in `[from, to)`.
  Future<List<ApiLesson>> myLessons(DateTime from, DateTime to);

  Future<void> setMyNutritionNotes(String notes);

  /// Deletes the caller's account and all their data on the server.
  Future<void> deleteMe();

  /// Lesson lengths the studio offers, in minutes.
  Future<List<int>> lessonDurations();

  /// The studio trainer's display name.
  Future<String> trainerName();

  /// The exercise video library, by name.
  Future<List<ApiVideo>> exerciseVideos();

  /// Where to stream [video] from, with any headers the request needs.
  Future<VideoSource> videoSource(ApiVideo video);

  Future<ApiNotificationPrefs> notificationPrefs();

  Future<ApiNotificationPrefs> setNotificationPrefs(ApiNotificationPrefs prefs);

  /// The caller's open and recently declined requests.
  Future<List<ApiLessonRequest>> myLessonRequests();

  /// Throws `too_many_requests` with three open requests.
  Future<ApiLessonRequest> requestLesson({
    required DateTime startsAt,
    required int durationMinutes,
    String note = '',
  });

  /// Takes back a request that has not been answered yet.
  Future<void> withdrawLessonRequest(String id);

  /// The caller's own progress photos, oldest first.
  Future<List<ApiPhoto>> myPhotos();

  Future<Uint8List> myPhotoImage(String id);

  /// Cancels one of the caller's lessons; throws `too_late_to_cancel`
  /// within [memberCancelNotice] of the start.
  Future<void> cancelMyLesson(String id);
}

/// How long before a lesson members can still cancel it themselves.
const memberCancelNotice = Duration(hours: 12);

/// Returns the current sign-in token; `refresh` forces a new one.
typedef TokenSource = Future<String> Function({bool refresh});

/// The studio's accent color (`#RRGGBB`, null for the default). `ok` is
/// false when the server could not be asked, so callers keep what they had.
/// Needs no sign-in, so the sign-in screen can be branded too.
Future<({bool ok, String? accent})> fetchBranding({
  required String baseUrl,
  http.Client? client,
}) async {
  final base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  try {
    final response = await (client ?? http.Client())
        .get(Uri.parse('$base/v1/branding'))
        .timeout(HttpGymApi._timeout);
    if (response.statusCode != 200) return (ok: false, accent: null);
    final json =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return (ok: true, accent: json['accent_color'] as String?);
  } on Exception {
    return (ok: false, accent: null);
  }
}

/// The invited member's first name, or an [ApiException] with code
/// `not_found` when the code is wrong, used or expired. Needs no sign-in.
Future<String> previewInvite({
  required String baseUrl,
  required String code,
  http.Client? client,
}) async {
  final base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  final http.Response response;
  try {
    response = await (client ?? http.Client())
        .get(Uri.parse('$base/v1/invites/${Uri.encodeComponent(code)}'))
        .timeout(HttpGymApi._timeout);
  } on Exception {
    throw const ApiException(
      'network',
      'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.',
    );
  }
  if (response.statusCode == 404) {
    throw const ApiException(
      'not_found',
      'Davet kodu geçersiz, kullanılmış ya da süresi dolmuş.',
    );
  }
  if (response.statusCode != 200) {
    throw ApiException(
      'http_${response.statusCode}',
      'Sunucu hatası (${response.statusCode}).',
    );
  }
  final json =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return json['first_name'] as String;
}

/// [GymApi] and [MemberApi] backed by the Rust backend's `/v1` endpoints.
class HttpGymApi implements GymApi, MemberApi {
  HttpGymApi({
    required String baseUrl,
    required TokenSource token,
    http.Client? client,
  }) : _baseUrl = baseUrl.endsWith('/')
           ? baseUrl.substring(0, baseUrl.length - 1)
           : baseUrl,
       _token = token,
       _client = client ?? http.Client();

  static const _timeout = Duration(seconds: 15);

  final String _baseUrl;
  final TokenSource _token;
  final http.Client _client;

  static const _messages = {
    'lesson_time_conflict': 'Bu saatte başka bir ders var.',
    'too_late_to_cancel':
        'Derse 12 saatten az kaldı. İptal için antrenörünle konuş.',
    'too_many_requests':
        'En fazla 3 bekleyen talebin olabilir. Yanıtlanmasını bekle.',
    'not_found': 'Kayıt bulunamadı. Listeyi yenileyip tekrar dene.',
    'unauthorized': 'Oturumun geçersiz. Çıkış yapıp tekrar giriş yap.',
    'forbidden': 'Bu hesabın antrenör yetkisi yok.',
    'auth_not_configured': 'Sunucuda giriş ayarları yapılmamış.',
    'validation': 'Girilen bilgiler sunucu tarafından kabul edilmedi.',
    'member_already_linked': 'Bu üye uygulamaya zaten katılmış.',
    'account_exists': 'Bu giriş zaten bir hesaba bağlı.',
  };

  /// [jpeg] is sent as the raw body; with [raw] the response bytes are
  /// returned instead of decoded JSON.
  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Uint8List? jpeg,
    bool raw = false,
  }) async {
    try {
      return await _sendOnce(
        method,
        path,
        query: query,
        body: body,
        jpeg: jpeg,
        raw: raw,
      );
    } on ApiException catch (error) {
      // An expired token is renewed once; any other failure is final.
      if (error.code != 'unauthorized') rethrow;
      return _sendOnce(
        method,
        path,
        query: query,
        body: body,
        jpeg: jpeg,
        raw: raw,
        refresh: true,
      );
    }
  }

  Future<dynamic> _sendOnce(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Uint8List? jpeg,
    bool raw = false,
    bool refresh = false,
  }) async {
    final String token;
    try {
      token = await _token(refresh: refresh);
    } on Exception {
      throw const ApiException(
        'unauthorized',
        'Oturumun yenilenemedi. Çıkış yapıp tekrar giriş yap.',
      );
    }
    final http.Response response;
    try {
      final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: query);
      final request = http.Request(method, uri)
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Accept'] = 'application/json';
      if (body != null) {
        request
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode(body);
      } else if (jpeg != null) {
        request
          ..headers['Content-Type'] = 'image/jpeg'
          ..bodyBytes = jpeg;
      }
      // Photos take longer than other calls on a slow connection.
      final timeout = jpeg != null || raw ? _timeout * 4 : _timeout;
      response = await http.Response.fromStream(
        await _client.send(request).timeout(timeout),
      ).timeout(timeout);
    } on Exception {
      throw const ApiException(
        'network',
        'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.',
      );
    }

    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode >= 400) {
      var code = 'http_${response.statusCode}';
      try {
        final error = (jsonDecode(text) as Map<String, dynamic>)['error'];
        code = (error as Map<String, dynamic>)['code'] as String;
      } on Object {
        // Not the API's error format (e.g. a proxy page); keep the HTTP code.
      }
      throw ApiException(
        code,
        _messages[code] ?? 'Sunucu hatası (${response.statusCode}).',
      );
    }
    if (raw) return response.bodyBytes;
    try {
      return text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      throw const ApiException('bad_response', 'Sunucudan beklenmeyen yanıt.');
    }
  }

  static String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  Future<List<ApiMember>> members() async {
    final json = await _send('GET', '/v1/members') as List<dynamic>;
    return [
      for (final item in json) ApiMember.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<ApiMember> member(String id) async => ApiMember.fromJson(
    await _send('GET', '/v1/members/$id') as Map<String, dynamic>,
  );

  @override
  Future<ApiMember> createMember({
    required String fullName,
    String phone = '',
    String? goal,
  }) async => ApiMember.fromJson(
    await _send(
          'POST',
          '/v1/members',
          body: {'full_name': fullName, 'phone': phone, 'goal': goal},
        )
        as Map<String, dynamic>,
  );

  @override
  Future<ApiMember> updateMember(
    String id, {
    required String fullName,
    required String phone,
    required String? goal,
    required String status,
  }) async => ApiMember.fromJson(
    await _send(
          'PUT',
          '/v1/members/$id',
          body: {
            'full_name': fullName,
            'phone': phone,
            'goal': goal,
            'status': status,
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<ApiWorkoutDay> addWorkoutDay(String memberId, String title) async =>
      ApiWorkoutDay.fromJson(
        await _send(
              'POST',
              '/v1/members/$memberId/workout-days',
              body: {'title': title},
            )
            as Map<String, dynamic>,
      );

  @override
  Future<String> renameWorkoutDay(String id, String title) async =>
      ((await _send('PUT', '/v1/workout-days/$id', body: {'title': title}))
              as Map<String, dynamic>)['title']
          as String;

  @override
  Future<void> deleteWorkoutDay(String id) =>
      _send('DELETE', '/v1/workout-days/$id');

  Map<String, Object?> _exerciseBody(
    String name,
    int sets,
    int reps,
    int restSeconds,
    int? durationSeconds,
  ) => {
    'name': name,
    'sets': sets,
    'reps': reps,
    'rest_seconds': restSeconds,
    'duration_seconds': durationSeconds,
  };

  @override
  Future<ApiExercise> addExercise(
    String dayId, {
    required String name,
    required int sets,
    required int reps,
    required int restSeconds,
    int? durationSeconds,
  }) async => ApiExercise.fromJson(
    await _send(
          'POST',
          '/v1/workout-days/$dayId/exercises',
          body: _exerciseBody(name, sets, reps, restSeconds, durationSeconds),
        )
        as Map<String, dynamic>,
  );

  @override
  Future<ApiExercise> updateExercise(
    String id, {
    required String name,
    required int sets,
    required int reps,
    required int restSeconds,
    int? durationSeconds,
  }) async => ApiExercise.fromJson(
    await _send(
          'PUT',
          '/v1/exercises/$id',
          body: _exerciseBody(name, sets, reps, restSeconds, durationSeconds),
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> deleteExercise(String id) =>
      _send('DELETE', '/v1/exercises/$id');

  @override
  Future<ApiMeasurement> addMeasurement(
    String memberId, {
    required DateTime measuredOn,
    required Map<String, double> values,
  }) async => ApiMeasurement.fromJson(
    await _send(
          'POST',
          '/v1/members/$memberId/measurements',
          body: {'measured_on': _date(measuredOn), 'values': values},
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> deleteMeasurement(String id) =>
      _send('DELETE', '/v1/measurements/$id');

  @override
  Future<ApiDietDay> addDietDay(String memberId, String title) async =>
      ApiDietDay.fromJson(
        await _send(
              'POST',
              '/v1/members/$memberId/diet-days',
              body: {'title': title},
            )
            as Map<String, dynamic>,
      );

  @override
  Future<void> deleteDietDay(String id) => _send('DELETE', '/v1/diet-days/$id');

  @override
  Future<ApiMeal> addMeal(
    String dayId, {
    required String title,
    required String description,
    required String? timeOfDay,
  }) async => ApiMeal.fromJson(
    await _send(
          'POST',
          '/v1/diet-days/$dayId/meals',
          body: {
            'title': title,
            'description': description,
            'time_of_day': timeOfDay,
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<ApiMeal> updateMeal(
    String id, {
    required String title,
    required String description,
    required String? timeOfDay,
  }) async => ApiMeal.fromJson(
    await _send(
          'PUT',
          '/v1/diet-meals/$id',
          body: {
            'title': title,
            'description': description,
            'time_of_day': timeOfDay,
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> deleteMeal(String id) => _send('DELETE', '/v1/diet-meals/$id');

  @override
  Future<void> startNewDietPlan(String memberId) =>
      _send('POST', '/v1/members/$memberId/diet-plans');

  @override
  Future<void> setNutritionNotes(String memberId, String notes) => _send(
    'PUT',
    '/v1/members/$memberId/nutrition-notes',
    body: {'notes': notes},
  );

  @override
  Future<List<int>> lessonDurations() async {
    final json =
        await _send('GET', '/v1/lesson-durations') as Map<String, dynamic>;
    return [for (final m in json['minutes'] as List<dynamic>) m as int];
  }

  @override
  Future<List<int>> setLessonDurations(List<int> minutes) async {
    final json =
        await _send('PUT', '/v1/lesson-durations', body: {'minutes': minutes})
            as Map<String, dynamic>;
    return [for (final m in json['minutes'] as List<dynamic>) m as int];
  }

  @override
  Future<List<ApiWorkingDay>> workingHours() async {
    final json = await _send('GET', '/v1/working-hours') as List<dynamic>;
    return [
      for (final item in json)
        ApiWorkingDay.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<ApiWorkingDay>> setWorkingHours(List<ApiWorkingDay> days) async {
    final json =
        await _send(
              'PUT',
              '/v1/working-hours',
              body: {
                'days': [for (final day in days) day.toJson()],
              },
            )
            as List<dynamic>;
    return [
      for (final item in json)
        ApiWorkingDay.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<ApiAgendaItem>> agenda(DateTime from, DateTime to) async {
    final json =
        await _send(
              'GET',
              '/v1/agenda',
              query: {'from': _date(from), 'to': _date(to)},
            )
            as List<dynamic>;
    return [
      for (final item in json)
        ApiAgendaItem.fromJson(item as Map<String, dynamic>),
    ];
  }

  Map<String, Object?> _agendaBody(
    DateTime date,
    String title,
    String note,
    String? timeOfDay,
    bool done,
  ) => {
    'on_date': _date(date),
    'title': title,
    'note': note,
    'time_of_day': timeOfDay,
    'done': done,
  };

  @override
  Future<ApiAgendaItem> createAgendaItem({
    required DateTime date,
    required String title,
    String note = '',
    String? timeOfDay,
    bool done = false,
  }) async => ApiAgendaItem.fromJson(
    await _send(
          'POST',
          '/v1/agenda',
          body: _agendaBody(date, title, note, timeOfDay, done),
        )
        as Map<String, dynamic>,
  );

  @override
  Future<ApiAgendaItem> updateAgendaItem(
    String id, {
    required DateTime date,
    required String title,
    required String note,
    required String? timeOfDay,
    required bool done,
  }) async => ApiAgendaItem.fromJson(
    await _send(
          'PUT',
          '/v1/agenda/$id',
          body: _agendaBody(date, title, note, timeOfDay, done),
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> deleteAgendaItem(String id) => _send('DELETE', '/v1/agenda/$id');

  @override
  Future<List<ApiLesson>> lessons(DateTime from, DateTime to) async {
    final json =
        await _send(
              'GET',
              '/v1/lessons',
              query: {
                'from': from.toUtc().toIso8601String(),
                'to': to.toUtc().toIso8601String(),
              },
            )
            as List<dynamic>;
    return [
      for (final item in json) ApiLesson.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<ApiLesson> createLesson({
    required String memberId,
    required DateTime startsAt,
    required int durationMinutes,
    required String lessonType,
    String note = '',
    String? workoutDayId,
  }) async => ApiLesson.fromJson(
    await _send(
          'POST',
          '/v1/lessons',
          body: {
            'member_id': memberId,
            'starts_at': startsAt.toUtc().toIso8601String(),
            'duration_minutes': durationMinutes,
            'lesson_type': lessonType,
            'note': note,
            'workout_day_id': workoutDayId,
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> deleteLesson(String id) => _send('DELETE', '/v1/lessons/$id');

  @override
  Future<ApiLesson> updateLesson(
    String id, {
    required String memberId,
    required DateTime startsAt,
    required int durationMinutes,
    required String lessonType,
    String note = '',
    String? workoutDayId,
  }) async => ApiLesson.fromJson(
    await _send(
          'PUT',
          '/v1/lessons/$id',
          body: {
            'member_id': memberId,
            'starts_at': startsAt.toUtc().toIso8601String(),
            'duration_minutes': durationMinutes,
            'lesson_type': lessonType,
            'note': note,
            'workout_day_id': workoutDayId,
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<ApiInvite> createInvite(String memberId) async => ApiInvite.fromJson(
    await _send('POST', '/v1/members/$memberId/invites')
        as Map<String, dynamic>,
  );

  @override
  Future<String?> setBranding(String? accentColor) async {
    final json =
        await _send('PUT', '/v1/branding', body: {'accent_color': accentColor})
            as Map<String, dynamic>;
    return json['accent_color'] as String?;
  }

  Future<ApiSession> session() async => ApiSession.fromJson(
    await _send('GET', '/v1/session') as Map<String, dynamic>,
  );

  /// Links the signed-in login to the invited member.
  Future<ApiSession> acceptInvite(String code) async {
    try {
      return ApiSession.fromJson(
        await _send(
              'POST',
              '/v1/invites/${Uri.encodeComponent(code.trim())}/accept',
            )
            as Map<String, dynamic>,
      );
    } on ApiException catch (error) {
      if (error.code != 'not_found') rethrow;
      throw const ApiException(
        'not_found',
        'Davet kodu geçersiz, kullanılmış ya da süresi dolmuş.',
      );
    }
  }

  @override
  Future<ApiMember> me() async =>
      ApiMember.fromJson(await _send('GET', '/v1/me') as Map<String, dynamic>);

  @override
  Future<List<ApiLesson>> myLessons(DateTime from, DateTime to) async {
    final json =
        await _send(
              'GET',
              '/v1/me/lessons',
              query: {
                'from': from.toUtc().toIso8601String(),
                'to': to.toUtc().toIso8601String(),
              },
            )
            as List<dynamic>;
    return [
      for (final item in json) ApiLesson.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> deleteMe() => _send('DELETE', '/v1/me');

  @override
  Future<String> trainerName() async =>
      ((await _send('GET', '/v1/trainer'))
              as Map<String, dynamic>)['display_name']
          as String;

  @override
  Future<String> setTrainerName(String name) async =>
      ((await _send('PUT', '/v1/trainer', body: {'display_name': name}))
              as Map<String, dynamic>)['display_name']
          as String;

  @override
  Future<ApiNotificationPrefs> notificationPrefs() async =>
      ApiNotificationPrefs.fromJson(
        await _send('GET', '/v1/me/notification-preferences')
            as Map<String, dynamic>,
      );

  @override
  Future<ApiNotificationPrefs> setNotificationPrefs(
    ApiNotificationPrefs prefs,
  ) async => ApiNotificationPrefs.fromJson(
    await _send('PUT', '/v1/me/notification-preferences', body: prefs.toJson())
        as Map<String, dynamic>,
  );

  @override
  Future<List<ApiVideo>> exerciseVideos() async => [
    for (final item
        in await _send('GET', '/v1/exercise-videos') as List<dynamic>)
      ApiVideo.fromJson(item as Map<String, dynamic>),
  ];

  @override
  Future<VideoSource> videoSource(ApiVideo video) async {
    final token = await _token();
    return (
      url: Uri.parse('$_baseUrl/v1/exercise-videos/${video.id}/file'),
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  @override
  Future<ApiVideo> uploadExerciseVideo(
    String name,
    File file, {
    void Function(double progress)? onProgress,
  }) async {
    Future<http.Response> attempt({required bool refresh}) async {
      final token = await _token(refresh: refresh);
      final length = await file.length();
      final request =
          http.StreamedRequest(
              'POST',
              Uri.parse(
                '$_baseUrl/v1/exercise-videos',
              ).replace(queryParameters: {'name': name}),
            )
            ..headers['Authorization'] = 'Bearer $token'
            ..headers['Content-Type'] = 'video/mp4'
            ..contentLength = length;
      var sent = 0;
      file.openRead().listen(
        (chunk) {
          sent += chunk.length;
          request.sink.add(chunk);
          onProgress?.call(length == 0 ? 1 : sent / length);
        },
        onDone: request.sink.close,
        onError: request.sink.addError,
        cancelOnError: true,
      );
      return http.Response.fromStream(
        await _client.send(request).timeout(const Duration(minutes: 10)),
      );
    }

    http.Response response;
    try {
      response = await attempt(refresh: false);
      if (response.statusCode == 401) response = await attempt(refresh: true);
    } on Exception {
      throw const ApiException(
        'network',
        'Video yüklenemedi. Bağlantını kontrol edip tekrar dene.',
      );
    }
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode != 201) {
      var message = 'Video yüklenemedi (${response.statusCode}).';
      try {
        message =
            ((jsonDecode(text) as Map<String, dynamic>)['error']
                    as Map<String, dynamic>)['message']
                as String;
      } on Object {
        // Not the API's error format.
      }
      throw ApiException('upload_failed', message);
    }
    return ApiVideo.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  @override
  Future<void> deleteExerciseVideo(String id) =>
      _send('DELETE', '/v1/exercise-videos/$id');

  static String _month(DateTime month) =>
      '${month.year.toString().padLeft(4, '0')}-'
      '${month.month.toString().padLeft(2, '0')}';

  @override
  Future<void> deleteMember(String id) => _send('DELETE', '/v1/members/$id');

  @override
  Future<ApiMemberMonth> memberPayments(
    String memberId,
    DateTime month,
  ) async => ApiMemberMonth.fromJson(
    await _send(
          'GET',
          '/v1/members/$memberId/payments',
          query: {'month': _month(month)},
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> setMemberFee(String memberId, int? monthlyCents) => _send(
    'PUT',
    '/v1/members/$memberId/fee',
    body: {'monthly_cents': monthlyCents},
  );

  @override
  Future<ApiPayment> addPayment(
    String memberId, {
    required DateTime paidOn,
    required int amountCents,
    String note = '',
  }) async => ApiPayment.fromJson(
    await _send(
          'POST',
          '/v1/members/$memberId/payments',
          body: {
            'paid_on': _date(paidOn),
            'amount_cents': amountCents,
            'note': note,
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> deletePayment(String id) => _send('DELETE', '/v1/payments/$id');

  @override
  Future<ApiPaymentSummary> paymentSummary(DateTime month) async =>
      ApiPaymentSummary.fromJson(
        await _send(
              'GET',
              '/v1/payments/summary',
              query: {'month': _month(month)},
            )
            as Map<String, dynamic>,
      );

  List<ApiPhoto> _photos(dynamic json) => [
    for (final item in json as List<dynamic>)
      ApiPhoto.fromJson(item as Map<String, dynamic>),
  ];

  @override
  Future<List<ApiPhoto>> memberPhotos(String memberId) async =>
      _photos(await _send('GET', '/v1/members/$memberId/photos'));

  @override
  Future<ApiPhoto> uploadPhoto(
    String memberId, {
    required Uint8List jpeg,
    required DateTime takenOn,
    required String pose,
  }) async => ApiPhoto.fromJson(
    await _send(
          'POST',
          '/v1/members/$memberId/photos',
          query: {'taken_on': _date(takenOn), 'pose': pose},
          jpeg: jpeg,
        )
        as Map<String, dynamic>,
  );

  @override
  Future<Uint8List> photoImage(String id) async =>
      await _send('GET', '/v1/photos/$id/image', raw: true) as Uint8List;

  @override
  Future<void> deletePhoto(String id) => _send('DELETE', '/v1/photos/$id');

  @override
  Future<List<ApiPhoto>> myPhotos() async =>
      _photos(await _send('GET', '/v1/me/photos'));

  @override
  Future<Uint8List> myPhotoImage(String id) async =>
      await _send('GET', '/v1/me/photos/$id/image', raw: true) as Uint8List;

  List<ApiLessonRequest> _requests(dynamic json) => [
    for (final item in json as List<dynamic>)
      ApiLessonRequest.fromJson(item as Map<String, dynamic>),
  ];

  @override
  Future<List<ApiLessonRequest>> lessonRequests() async =>
      _requests(await _send('GET', '/v1/lesson-requests'));

  @override
  Future<ApiLessonRequest> approveLessonRequest(String id) async =>
      ApiLessonRequest.fromJson(
        await _send('POST', '/v1/lesson-requests/$id/approve')
            as Map<String, dynamic>,
      );

  @override
  Future<ApiLessonRequest> rejectLessonRequest(String id) async =>
      ApiLessonRequest.fromJson(
        await _send('POST', '/v1/lesson-requests/$id/reject')
            as Map<String, dynamic>,
      );

  @override
  Future<List<ApiLessonRequest>> myLessonRequests() async =>
      _requests(await _send('GET', '/v1/me/lesson-requests'));

  @override
  Future<ApiLessonRequest> requestLesson({
    required DateTime startsAt,
    required int durationMinutes,
    String note = '',
  }) async => ApiLessonRequest.fromJson(
    await _send(
          'POST',
          '/v1/me/lesson-requests',
          body: {
            'starts_at': startsAt.toUtc().toIso8601String(),
            'duration_minutes': durationMinutes,
            'note': note,
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<void> cancelMyLesson(String id) =>
      _send('POST', '/v1/me/lessons/$id/cancel');

  @override
  Future<void> withdrawLessonRequest(String id) =>
      _send('DELETE', '/v1/me/lesson-requests/$id');

  /// Lets the server send this phone the signed-in account's notifications.
  Future<void> registerDevice(String token, String platform) => _send(
    'POST',
    '/v1/devices',
    body: {'token': token, 'platform': platform},
  );

  Future<void> unregisterDevice(String token) =>
      _send('DELETE', '/v1/devices', body: {'token': token});

  @override
  Future<void> setMyNutritionNotes(String notes) =>
      _send('PUT', '/v1/me/nutrition-notes', body: {'notes': notes});
}
