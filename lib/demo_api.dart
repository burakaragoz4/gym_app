import 'dart:io' show File;
import 'dart:typed_data';
import 'api.dart';

/// [GymApi] that keeps sample data in memory. Used by widget tests and when
/// the app is built without `API_BASE_URL`; nothing is saved.
class InMemoryGymApi implements GymApi, MemberApi {
  InMemoryGymApi() {
    _seed();
  }

  final List<ApiMember> _members = [];
  final List<ApiLesson> _lessons = [];
  List<ApiWorkingDay> _workingHours = [
    for (var weekday = 1; weekday <= 5; weekday++)
      ApiWorkingDay(weekday: weekday, startsAt: '09:00', endsAt: '18:00'),
    const ApiWorkingDay(weekday: 6, startsAt: '10:00', endsAt: '14:00'),
  ];
  final List<ApiAgendaItem> _agenda = [];

  /// Member id to mutable diet state (the DTO fields are final).
  final Map<String, String> _notes = {};
  final Map<String, int> _archivedPlans = {};
  int _nextId = 1;

  String _id(String prefix) => '$prefix${_nextId++}';

  static const _notFound = ApiException(
    'not_found',
    'Kayıt bulunamadı. Listeyi yenileyip tekrar dene.',
  );

  void _seed() {
    final today = DateTime.now();
    DateTime daysAgo(int days) =>
        DateTime(today.year, today.month, today.day - days);

    ApiWorkoutDay upperBody() => ApiWorkoutDay(
      id: _id('d'),
      title: 'Üst vücut',
      exercises: [
        ApiExercise(
          id: _id('e'),
          name: 'Göğüs press',
          sets: 3,
          reps: 10,
          restSeconds: 90,
        ),
        ApiExercise(
          id: _id('e'),
          name: 'Lat pulldown',
          sets: 3,
          reps: 12,
          restSeconds: 60,
        ),
        ApiExercise(
          id: _id('e'),
          name: 'Omuz press',
          sets: 3,
          reps: 10,
          restSeconds: 60,
        ),
      ],
    );
    ApiWorkoutDay lowerBody() => ApiWorkoutDay(
      id: _id('d'),
      title: 'Alt vücut',
      exercises: [
        ApiExercise(
          id: _id('e'),
          name: 'Leg press',
          sets: 3,
          reps: 12,
          restSeconds: 90,
        ),
        ApiExercise(
          id: _id('e'),
          name: 'Romanian deadlift',
          sets: 3,
          reps: 10,
          restSeconds: 90,
        ),
        ApiExercise(
          id: _id('e'),
          name: 'Plank',
          sets: 3,
          reps: 1,
          restSeconds: 30,
          durationSeconds: 45,
        ),
      ],
    );
    ApiMeasurement weight(double kg, int ago) => ApiMeasurement(
      id: _id('w'),
      measuredOn: daysAgo(ago),
      values: {'weight_kg': kg, if (ago > 30) 'waist_cm': 82, 'height_cm': 168},
    );

    final ayse = ApiMember(
      id: _id('m'),
      fullName: 'Ayşe Demir',
      phone: '',
      goal: 'Güç kazanımı',
      status: 'active',
      workoutDays: [upperBody(), lowerBody()],
      measurements: [weight(72.4, 13), weight(73.0, 41)],
    );
    final can = ApiMember(
      id: _id('m'),
      fullName: 'Can Yılmaz',
      phone: '',
      goal: 'Genel kondisyon',
      status: 'active',
      workoutDays: [lowerBody()],
      measurements: [weight(84.1, 9)],
    );
    final ece = ApiMember(
      id: _id('m'),
      fullName: 'Ece Kaya',
      phone: '',
      goal: 'Yağ yakımı',
      status: 'active',
      measurements: [weight(63.8, 6), weight(65.2, 34)],
    );
    final mert = ApiMember(
      id: _id('m'),
      fullName: 'Mert Aydın',
      phone: '',
      goal: 'Kas gelişimi',
      status: 'active',
      workoutDays: [upperBody()],
      measurements: [weight(78.5, 20)],
    );
    final elif = ApiMember(
      id: _id('m'),
      fullName: 'Elif Şahin',
      phone: '',
      goal: 'Genel kondisyon',
      status: 'new',
    );
    ayse.dietDays.add(
      ApiDietDay(
        id: _id('n'),
        title: 'Her gün',
        meals: [
          ApiMeal(
            id: _id('f'),
            title: 'Kahvaltı',
            description: 'Yulaf, yoğurt ve mevsim meyvesi',
            timeOfDay: '08:00',
          ),
          ApiMeal(
            id: _id('f'),
            title: 'Öğle yemeği',
            description: 'Izgara tavuk, bulgur ve salata',
            timeOfDay: '12:30',
          ),
          ApiMeal(
            id: _id('f'),
            title: 'Ara öğün',
            description: 'Bir avuç çiğ badem',
            timeOfDay: '16:00',
          ),
        ],
      ),
    );
    _members.addAll([ayse, can, ece, mert, elif]);

    final monday = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    void lesson(
      int weekday,
      int hour,
      int minute,
      ApiMember member,
      String type,
      int minutes,
      String note, {
      ApiWorkoutDay? day,
    }) {
      final start = DateTime(
        monday.year,
        monday.month,
        monday.day + weekday,
        hour,
        minute,
      );
      _lessons.add(
        ApiLesson(
          id: _id('l'),
          memberId: member.id,
          memberName: member.fullName,
          startsAt: start,
          endsAt: start.add(Duration(minutes: minutes)),
          lessonType: type,
          note: note,
          workoutDayId: day?.id,
          workoutDayTitle: day?.title,
        ),
      );
    }

    const ayseNote = 'Göğüs ve sırt antrenmanı. Isınma için 10 dakika ayır.';
    const canNote = 'Genel kondisyon ve hareket tekniği çalışması.';
    const eceNote = 'Bacak ve core antrenmanı.';
    const mertNote = 'Teknik odaklı antrenman.';
    const elifNote = 'Hedeflerini ve başlangıç programını konuş.';
    final ayseDay = ayse.workoutDays.first;
    final mertDay = mert.workoutDays.first;
    lesson(0, 9, 0, ayse, 'Üst vücut', 45, ayseNote, day: ayseDay);
    lesson(0, 11, 30, can, 'Kişisel antrenman', 60, canNote);
    lesson(0, 16, 0, ece, 'Alt vücut', 45, eceNote);
    lesson(1, 10, 0, mert, 'Özel ders', 45, mertNote, day: mertDay);
    lesson(1, 14, 30, elif, 'Tanışma', 30, elifNote);
    lesson(2, 9, 0, ayse, 'Üst vücut', 45, ayseNote, day: ayseDay);
    lesson(2, 16, 0, ece, 'Alt vücut', 45, eceNote);
    lesson(3, 10, 0, mert, 'Özel ders', 45, mertNote, day: mertDay);
    lesson(3, 11, 30, can, 'Kişisel antrenman', 60, canNote);
    lesson(4, 14, 30, elif, 'Tanışma', 30, elifNote);

    final day = DateTime(today.year, today.month, today.day);
    _agenda.addAll([
      ApiAgendaItem(
        id: _id('a'),
        date: day,
        timeOfDay: '13:00',
        title: 'Salon ekipman kontrolü',
        note: 'Kablo makinesinin teli',
        done: false,
      ),
      ApiAgendaItem(
        id: _id('a'),
        date: day,
        title: 'Elif için başlangıç programını hazırla',
        note: '',
        done: false,
      ),
    ]);
  }

  ApiMember _member(String id) => _members.firstWhere(
    (member) => member.id == id,
    orElse: () => throw _notFound,
  );

  ApiWorkoutDay _day(String id) => _members
      .expand((member) => member.workoutDays)
      .firstWhere((day) => day.id == id, orElse: () => throw _notFound);

  @override
  Future<List<ApiMember>> members() async => [
    for (final member in _members)
      ApiMember(
        id: member.id,
        fullName: member.fullName,
        phone: member.phone,
        goal: member.goal,
        status: member.status,
      ),
  ];

  @override
  Future<ApiMember> member(String id) async {
    final member = _member(id);
    return ApiMember(
      id: member.id,
      fullName: member.fullName,
      phone: member.phone,
      goal: member.goal,
      status: member.status,
      workoutDays: [
        for (final day in member.workoutDays)
          ApiWorkoutDay(
            id: day.id,
            title: day.title,
            exercises: [...day.exercises],
          ),
      ],
      measurements: [...member.measurements],
      nutritionNotes: _notes[id] ?? '',
      archivedDietPlans: _archivedPlans[id] ?? 0,
      dietDays: [
        for (final day in member.dietDays)
          ApiDietDay(id: day.id, title: day.title, meals: _sorted(day.meals)),
      ],
    );
  }

  /// Timed meals first (earliest first), like the backend.
  static List<ApiMeal> _sorted(List<ApiMeal> meals) {
    final timed = meals.where((meal) => meal.timeOfDay != null).toList()
      ..sort((a, b) => a.timeOfDay!.compareTo(b.timeOfDay!));
    return [...timed, ...meals.where((meal) => meal.timeOfDay == null)];
  }

  ApiDietDay _dietDay(String id) => _members
      .expand((member) => member.dietDays)
      .firstWhere((day) => day.id == id, orElse: () => throw _notFound);

  @override
  Future<void> deleteMeasurement(String id) async {
    for (final member in _members) {
      member.measurements.removeWhere((item) => item.id == id);
    }
  }

  @override
  Future<ApiDietDay> addDietDay(String memberId, String title) async {
    final day = ApiDietDay(id: _id('n'), title: title, meals: []);
    _member(memberId).dietDays.add(day);
    return ApiDietDay(id: day.id, title: day.title, meals: []);
  }

  @override
  Future<void> deleteDietDay(String id) async {
    final day = _dietDay(id);
    for (final member in _members) {
      member.dietDays.remove(day);
    }
  }

  @override
  Future<ApiMeal> addMeal(
    String dayId, {
    required String title,
    required String description,
    required String? timeOfDay,
  }) async {
    final meal = ApiMeal(
      id: _id('f'),
      title: title,
      description: description,
      timeOfDay: timeOfDay,
    );
    _dietDay(dayId).meals.add(meal);
    return meal;
  }

  @override
  Future<ApiMeal> updateMeal(
    String id, {
    required String title,
    required String description,
    required String? timeOfDay,
  }) async {
    for (final day in _members.expand((member) => member.dietDays)) {
      final index = day.meals.indexWhere((item) => item.id == id);
      if (index < 0) continue;
      return day.meals[index] = ApiMeal(
        id: id,
        title: title,
        description: description,
        timeOfDay: timeOfDay,
      );
    }
    throw _notFound;
  }

  @override
  Future<void> deleteMeal(String id) async {
    for (final day in _members.expand((member) => member.dietDays)) {
      day.meals.removeWhere((item) => item.id == id);
    }
  }

  @override
  Future<void> startNewDietPlan(String memberId) async {
    final member = _member(memberId);
    _archivedPlans[memberId] = (_archivedPlans[memberId] ?? 0) + 1;
    member.dietDays.clear();
  }

  @override
  Future<void> setNutritionNotes(String memberId, String notes) async {
    _member(memberId);
    _notes[memberId] = notes;
  }

  @override
  Future<ApiMember> createMember({
    required String fullName,
    String phone = '',
    String? goal,
  }) async {
    final member = ApiMember(
      id: _id('m'),
      fullName: fullName,
      phone: phone,
      goal: goal,
      status: 'new',
    );
    _members.insert(0, member);
    return member;
  }

  @override
  Future<ApiMember> updateMember(
    String id, {
    required String fullName,
    required String phone,
    required String? goal,
    required String status,
  }) async {
    final old = _member(id);
    final updated = ApiMember(
      id: id,
      fullName: fullName,
      phone: phone,
      goal: goal,
      status: status,
      workoutDays: old.workoutDays,
      dietDays: old.dietDays,
      measurements: old.measurements,
    );
    _members[_members.indexOf(old)] = updated;
    return updated;
  }

  @override
  Future<ApiWorkoutDay> addWorkoutDay(String memberId, String title) async {
    final day = ApiWorkoutDay(id: _id('d'), title: title, exercises: []);
    _member(memberId).workoutDays.add(day);
    return ApiWorkoutDay(id: day.id, title: day.title, exercises: []);
  }

  @override
  Future<String> renameWorkoutDay(String id, String title) async {
    final day = _day(id);
    for (final member in _members) {
      final index = member.workoutDays.indexOf(day);
      if (index < 0) continue;
      member.workoutDays[index] = ApiWorkoutDay(
        id: day.id,
        title: title.trim(),
        exercises: day.exercises,
      );
    }
    return title.trim();
  }

  @override
  Future<void> deleteWorkoutDay(String id) async {
    final day = _day(id);
    for (final member in _members) {
      member.workoutDays.remove(day);
    }
    for (var index = 0; index < _lessons.length; index++) {
      final lesson = _lessons[index];
      if (lesson.workoutDayId != id) continue;
      _lessons[index] = ApiLesson(
        id: lesson.id,
        memberId: lesson.memberId,
        memberName: lesson.memberName,
        startsAt: lesson.startsAt,
        endsAt: lesson.endsAt,
        lessonType: lesson.lessonType,
        note: lesson.note,
      );
    }
  }

  @override
  Future<ApiExercise> addExercise(
    String dayId, {
    required String name,
    required int sets,
    required int reps,
    required int restSeconds,
    int? durationSeconds,
  }) async {
    final exercise = ApiExercise(
      id: _id('e'),
      name: name,
      sets: sets,
      reps: durationSeconds == null ? reps : 1,
      restSeconds: restSeconds,
      durationSeconds: durationSeconds,
    );
    _day(dayId).exercises.add(exercise);
    return exercise;
  }

  @override
  Future<ApiExercise> updateExercise(
    String id, {
    required String name,
    required int sets,
    required int reps,
    required int restSeconds,
    int? durationSeconds,
  }) async {
    for (final day in _members.expand((member) => member.workoutDays)) {
      final index = day.exercises.indexWhere((item) => item.id == id);
      if (index < 0) continue;
      return day.exercises[index] = ApiExercise(
        id: id,
        name: name,
        sets: sets,
        reps: durationSeconds == null ? reps : 1,
        restSeconds: restSeconds,
        durationSeconds: durationSeconds,
      );
    }
    throw _notFound;
  }

  @override
  Future<void> deleteExercise(String id) async {
    for (final day in _members.expand((member) => member.workoutDays)) {
      day.exercises.removeWhere((item) => item.id == id);
    }
  }

  @override
  Future<ApiMeasurement> addMeasurement(
    String memberId, {
    required DateTime measuredOn,
    required Map<String, double> values,
  }) async {
    final measurement = ApiMeasurement(
      id: _id('w'),
      measuredOn: measuredOn,
      values: values,
    );
    _member(memberId).measurements
      ..add(measurement)
      ..sort((a, b) => b.measuredOn.compareTo(a.measuredOn));
    return measurement;
  }

  List<int> _lessonDurations = [30, 45, 60, 90];

  @override
  Future<List<int>> lessonDurations() async => [..._lessonDurations];

  @override
  Future<List<int>> setLessonDurations(List<int> minutes) async {
    _lessonDurations = minutes.toSet().toList()..sort();
    return [..._lessonDurations];
  }

  @override
  Future<List<ApiWorkingDay>> workingHours() async => [..._workingHours];

  @override
  Future<List<ApiWorkingDay>> setWorkingHours(List<ApiWorkingDay> days) async {
    _workingHours = [...days]..sort((a, b) => a.weekday.compareTo(b.weekday));
    return [..._workingHours];
  }

  @override
  Future<List<ApiAgendaItem>> agenda(DateTime from, DateTime to) async {
    final items = _agenda
        .where((item) => !item.date.isBefore(from) && item.date.isBefore(to))
        .toList();
    items.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      if (a.timeOfDay == null) return b.timeOfDay == null ? 0 : 1;
      if (b.timeOfDay == null) return -1;
      return a.timeOfDay!.compareTo(b.timeOfDay!);
    });
    return items;
  }

  @override
  Future<ApiAgendaItem> createAgendaItem({
    required DateTime date,
    required String title,
    String note = '',
    String? timeOfDay,
    bool done = false,
  }) async {
    final item = ApiAgendaItem(
      id: _id('a'),
      date: date,
      timeOfDay: timeOfDay,
      title: title,
      note: note,
      done: done,
    );
    _agenda.add(item);
    return item;
  }

  @override
  Future<ApiAgendaItem> updateAgendaItem(
    String id, {
    required DateTime date,
    required String title,
    required String note,
    required String? timeOfDay,
    required bool done,
  }) async {
    final index = _agenda.indexWhere((item) => item.id == id);
    if (index < 0) throw _notFound;
    return _agenda[index] = ApiAgendaItem(
      id: id,
      date: date,
      timeOfDay: timeOfDay,
      title: title,
      note: note,
      done: done,
    );
  }

  @override
  Future<void> deleteAgendaItem(String id) async {
    final before = _agenda.length;
    _agenda.removeWhere((item) => item.id == id);
    if (_agenda.length == before) throw _notFound;
  }

  @override
  Future<List<ApiLesson>> lessons(DateTime from, DateTime to) async =>
      _lessons
          .where(
            (lesson) =>
                !lesson.startsAt.isBefore(from) && lesson.startsAt.isBefore(to),
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  @override
  Future<ApiLesson> createLesson({
    required String memberId,
    required DateTime startsAt,
    required int durationMinutes,
    required String lessonType,
    String note = '',
    String? workoutDayId,
  }) async {
    final member = _member(memberId);
    final endsAt = startsAt.add(Duration(minutes: durationMinutes));
    final overlaps = _lessons.any(
      (lesson) =>
          lesson.startsAt.isBefore(endsAt) && startsAt.isBefore(lesson.endsAt),
    );
    if (overlaps) {
      throw const ApiException(
        'lesson_time_conflict',
        'Bu saatte başka bir ders var.',
      );
    }
    final lesson = ApiLesson(
      id: _id('l'),
      memberId: memberId,
      memberName: member.fullName,
      startsAt: startsAt,
      endsAt: endsAt,
      lessonType: lessonType,
      note: note,
      workoutDayId: workoutDayId,
      workoutDayTitle: workoutDayId == null ? null : _day(workoutDayId).title,
    );
    _lessons.add(lesson);
    return lesson;
  }

  @override
  Future<String?> setBranding(String? accentColor) async => accentColor;

  // MemberApi: the sample data seen as its first member.

  @override
  Future<ApiMember> me() => member(_members.first.id);

  @override
  Future<List<ApiLesson>> myLessons(DateTime from, DateTime to) async => [
    for (final lesson in await lessons(from, to))
      if (lesson.memberId == _members.first.id) lesson,
  ];

  @override
  Future<void> deleteMe() async {
    final id = _members.first.id;
    _members.removeAt(0);
    _lessons.removeWhere((lesson) => lesson.memberId == id);
  }

  @override
  Future<void> setMyNutritionNotes(String notes) =>
      setNutritionNotes(_members.first.id, notes);

  @override
  Future<ApiInvite> createInvite(String memberId) async {
    _member(memberId);
    return ApiInvite(
      code: 'DEMO-0000-0000-0000',
      expiresAt: DateTime.now().add(const Duration(days: 7)),
    );
  }

  String _trainerName = 'Antrenör';
  var _prefs = const ApiNotificationPrefs(
    lessonUpdates: true,
    reminders: false,
    reminderMinutes: 120,
    lessonRequests: true,
  );

  @override
  Future<ApiNotificationPrefs> notificationPrefs() async => _prefs;

  @override
  Future<ApiNotificationPrefs> setNotificationPrefs(
    ApiNotificationPrefs prefs,
  ) async => _prefs = prefs;

  @override
  Future<String> trainerName() async => _trainerName;

  @override
  Future<String> setTrainerName(String name) async =>
      _trainerName = name.trim().split(RegExp(r'\s+')).join(' ');

  final List<ApiLessonRequest> _requests = [];

  final Map<String, ({ApiVideo video, File file})> _videos = {};

  @override
  Future<List<ApiVideo>> exerciseVideos() async =>
      [for (final entry in _videos.values) entry.video]
        ..sort((a, b) => ApiVideo.key(a.name).compareTo(ApiVideo.key(b.name)));

  @override
  Future<VideoSource> videoSource(ApiVideo video) async => (
    url: Uri.file(_videos[video.id]!.file.path),
    headers: const <String, String>{},
  );

  @override
  Future<ApiVideo> uploadExerciseVideo(
    String name,
    File file, {
    void Function(double progress)? onProgress,
  }) async {
    final clean = name.trim().split(RegExp(r'\s+')).join(' ');
    _videos.removeWhere(
      (_, entry) => ApiVideo.key(entry.video.name) == ApiVideo.key(clean),
    );
    final video = ApiVideo(
      id: _id('v'),
      name: clean,
      sizeBytes: await file.length(),
    );
    _videos[video.id] = (video: video, file: file);
    onProgress?.call(1);
    return video;
  }

  @override
  Future<void> deleteExerciseVideo(String id) async {
    if (_videos.remove(id) == null) throw _notFound;
  }

  final Map<String, int> _fees = {};
  final List<({String memberId, ApiPayment payment})> _payments = [];

  @override
  Future<void> deleteMember(String id) async {
    _member(id);
    _members.removeWhere((member) => member.id == id);
    _lessons.removeWhere((lesson) => lesson.memberId == id);
    _requests.removeWhere((request) => request.memberId == id);
    _fees.remove(id);
    _payments.removeWhere((entry) => entry.memberId == id);
    _photoStore.removeWhere((_, entry) => entry.memberId == id);
  }

  bool _sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  @override
  Future<ApiMemberMonth> memberPayments(String memberId, DateTime month) async {
    _member(memberId);
    final payments = [
      for (final entry in _payments)
        if (entry.memberId == memberId &&
            _sameMonth(entry.payment.paidOn, month))
          entry.payment,
    ]..sort((a, b) => a.paidOn.compareTo(b.paidOn));
    final paid = payments.fold(0, (sum, payment) => sum + payment.amountCents);
    final fee = _fees[memberId];
    return ApiMemberMonth(
      monthlyCents: fee,
      paidCents: paid,
      dueCents: fee == null ? null : (fee - paid).clamp(0, fee),
      payments: payments,
    );
  }

  @override
  Future<void> setMemberFee(String memberId, int? monthlyCents) async {
    _member(memberId);
    if (monthlyCents == null) {
      _fees.remove(memberId);
    } else {
      _fees[memberId] = monthlyCents;
    }
  }

  @override
  Future<ApiPayment> addPayment(
    String memberId, {
    required DateTime paidOn,
    required int amountCents,
    String note = '',
  }) async {
    _member(memberId);
    final payment = ApiPayment(
      id: _id('pay'),
      paidOn: paidOn,
      amountCents: amountCents,
      note: note.trim(),
    );
    _payments.add((memberId: memberId, payment: payment));
    return payment;
  }

  @override
  Future<void> deletePayment(String id) async {
    final before = _payments.length;
    _payments.removeWhere((entry) => entry.payment.id == id);
    if (_payments.length == before) throw _notFound;
  }

  @override
  Future<ApiPaymentSummary> paymentSummary(DateTime month) async {
    final balances = <ApiMemberBalance>[];
    for (final member in _members) {
      final fee = _fees[member.id];
      if (fee == null || member.status == 'passive') continue;
      final month0 = await memberPayments(member.id, month);
      balances.add(
        ApiMemberBalance(
          memberId: member.id,
          fullName: member.fullName,
          monthlyCents: fee,
          paidCents: month0.paidCents,
          dueCents: month0.dueCents ?? 0,
        ),
      );
    }
    balances.sort((a, b) => b.dueCents.compareTo(a.dueCents));
    final collected = _payments
        .where((entry) => _sameMonth(entry.payment.paidOn, month))
        .fold(0, (sum, entry) => sum + entry.payment.amountCents);
    return ApiPaymentSummary(
      expectedCents: balances.fold(0, (sum, b) => sum + b.monthlyCents),
      collectedCents: collected,
      outstandingCents: balances.fold(0, (sum, b) => sum + b.dueCents),
      members: balances,
    );
  }

  final Map<String, ({String memberId, ApiPhoto photo, Uint8List jpeg})>
  _photoStore = {};

  @override
  Future<List<ApiPhoto>> memberPhotos(String memberId) async => [
    for (final entry in _photoStore.values)
      if (entry.memberId == memberId) entry.photo,
  ]..sort((a, b) => a.takenOn.compareTo(b.takenOn));

  @override
  Future<ApiPhoto> uploadPhoto(
    String memberId, {
    required Uint8List jpeg,
    required DateTime takenOn,
    required String pose,
  }) async {
    _member(memberId);
    final photo = ApiPhoto(id: _id('p'), takenOn: takenOn, pose: pose);
    _photoStore[photo.id] = (memberId: memberId, photo: photo, jpeg: jpeg);
    return photo;
  }

  @override
  Future<Uint8List> photoImage(String id) async =>
      (_photoStore[id] ?? (throw _notFound)).jpeg;

  @override
  Future<void> deletePhoto(String id) async {
    if (_photoStore.remove(id) == null) throw _notFound;
  }

  @override
  Future<List<ApiPhoto>> myPhotos() => memberPhotos(_members.first.id);

  @override
  Future<Uint8List> myPhotoImage(String id) => photoImage(id);

  @override
  Future<List<ApiLessonRequest>> lessonRequests() async => [
    for (final request in _requests)
      if (request.status == 'requested') request,
  ];

  Future<ApiLessonRequest> _answer(String id, String status) async {
    final index = _requests.indexWhere(
      (request) => request.id == id && request.status == 'requested',
    );
    if (index < 0) throw _notFound;
    final request = _requests[index];
    if (status == 'approved') {
      await createLesson(
        memberId: request.memberId,
        startsAt: request.startsAt,
        durationMinutes: request.minutes,
        lessonType: 'Özel ders',
        note: request.note,
      );
    }
    return _requests[index] = ApiLessonRequest(
      id: request.id,
      memberId: request.memberId,
      memberName: request.memberName,
      startsAt: request.startsAt,
      endsAt: request.endsAt,
      note: request.note,
      status: status,
    );
  }

  @override
  Future<ApiLessonRequest> approveLessonRequest(String id) =>
      _answer(id, 'approved');

  @override
  Future<ApiLessonRequest> rejectLessonRequest(String id) =>
      _answer(id, 'rejected');

  @override
  Future<List<ApiLessonRequest>> myLessonRequests() async => [
    for (final request in _requests)
      if (request.memberId == _members.first.id && request.status != 'approved')
        request,
  ];

  @override
  Future<ApiLessonRequest> requestLesson({
    required DateTime startsAt,
    required int durationMinutes,
    String note = '',
  }) async {
    final member = _members.first;
    final open = _requests.where(
      (request) =>
          request.memberId == member.id && request.status == 'requested',
    );
    if (open.length >= 3) {
      throw const ApiException(
        'too_many_requests',
        'En fazla 3 bekleyen talebin olabilir. Yanıtlanmasını bekle.',
      );
    }
    final request = ApiLessonRequest(
      id: _id('r'),
      memberId: member.id,
      memberName: member.fullName,
      startsAt: startsAt,
      endsAt: startsAt.add(Duration(minutes: durationMinutes)),
      note: note,
      status: 'requested',
    );
    _requests.add(request);
    return request;
  }

  @override
  Future<void> cancelMyLesson(String id) async {
    final lesson = _lessons.firstWhere(
      (lesson) => lesson.id == id,
      orElse: () => throw _notFound,
    );
    if (lesson.startsAt.isBefore(DateTime.now().add(memberCancelNotice))) {
      throw const ApiException(
        'too_late_to_cancel',
        'Derse 12 saatten az kaldı. İptal için antrenörünle konuş.',
      );
    }
    _lessons.remove(lesson);
  }

  @override
  Future<void> withdrawLessonRequest(String id) async {
    _requests.removeWhere(
      (request) => request.id == id && request.status == 'requested',
    );
  }

  @override
  Future<void> deleteLesson(String id) async {
    _lessons.removeWhere((lesson) => lesson.id == id);
  }

  @override
  Future<ApiLesson> updateLesson(
    String id, {
    required String memberId,
    required DateTime startsAt,
    required int durationMinutes,
    required String lessonType,
    String note = '',
    String? workoutDayId,
  }) async {
    final index = _lessons.indexWhere((lesson) => lesson.id == id);
    if (index < 0) throw _notFound;
    final old = _lessons.removeAt(index);
    try {
      final created = await createLesson(
        memberId: memberId,
        startsAt: startsAt,
        durationMinutes: durationMinutes,
        lessonType: lessonType,
        note: note,
        workoutDayId: workoutDayId,
      );
      // Keep the lesson's identity, as the server does.
      _lessons.remove(created);
      final updated = ApiLesson(
        id: id,
        memberId: created.memberId,
        memberName: created.memberName,
        startsAt: created.startsAt,
        endsAt: created.endsAt,
        lessonType: created.lessonType,
        note: created.note,
        workoutDayId: created.workoutDayId,
        workoutDayTitle: created.workoutDayTitle,
      );
      _lessons.insert(index, updated);
      return updated;
    } on ApiException {
      _lessons.insert(index, old);
      rethrow;
    }
  }
}
