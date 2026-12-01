import 'package:flutter/material.dart';

part 'trainer_screens.dart';
part 'trainer_sheets.dart';

const _ink = Color(0xFF18231D);
const _muted = Color(0xFF7E8780);
const _canvas = Color(0xFFF4F5F0);
const _lime = Color(0xFFC9F36A);
const _forest = Color(0xFF1F3327);
const _line = Color(0xFFE9ECE6);

class _NutritionTab extends StatelessWidget {
  const _NutritionTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        _InfoStrip(
          icon: Icons.info_outline_rounded,
          text: 'Örnek beslenme planı',
        ),
        SizedBox(height: 16),
        _SectionHeader(title: 'Bugünkü öğünler'),
        SizedBox(height: 10),
        _MealCard(
          time: '08:00',
          title: 'Kahvaltı',
          detail: 'Yulaf, yoğurt ve mevsim meyvesi',
        ),
        _MealCard(
          time: '12:30',
          title: 'Öğle yemeği',
          detail: 'Izgara tavuk, bulgur ve salata',
        ),
        _MealCard(
          time: '16:00',
          title: 'Ara öğün',
          detail: 'Bir avuç çiğ badem',
        ),
      ],
    );
  }
}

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
          decoration: BoxDecoration(
            color: _ink,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.fitness_center_rounded,
            color: _lime,
            size: 21,
          ),
        ),
        const SizedBox(width: 11),
        const Expanded(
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
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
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
                style: const TextStyle(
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
            style: const TextStyle(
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
      decoration: BoxDecoration(
        color: _canvas,
        borderRadius: BorderRadius.circular(18),
      ),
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
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(section.icon, color: _ink, size: 17),
              ),
              const SizedBox(width: 10),
              Text(
                section.title,
                style: const TextStyle(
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
                    decoration: const BoxDecoration(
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
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.detail,
                          style: const TextStyle(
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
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
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        member.plan,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _StatusBadge(label: member.status),
                const SizedBox(width: 3),
                const Icon(Icons.chevron_right_rounded, color: _muted),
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
          color: _ink,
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
        color: label == 'Yeni'
            ? const Color(0xFFE9EEFA)
            : const Color(0xFFEAF2DE),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: const TextStyle(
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
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2DE),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: _ink),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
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
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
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
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Appointment {
  const _Appointment({
    required this.time,
    required this.memberName,
    required this.title,
    required this.note,
    required this.color,
    required this.sections,
  });

  final String time;
  final String memberName;
  final String title;
  final String note;
  final Color color;
  final List<_SessionSection> sections;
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

class _Appointments {
  static const ayse = _Appointment(
    time: '09:00',
    memberName: 'Ayşe Demir',
    title: 'Üst vücut · 45 dk',
    note: 'Göğüs ve sırt antrenmanı. Isınma için 10 dakika ayır.',
    color: Color(0xFF86A956),
    sections: [
      _SessionSection(
        title: 'Isınma',
        icon: Icons.directions_walk_rounded,
        items: [
          _SessionItem(title: 'Hafif tempo yürüyüş', detail: '10 dakika'),
          _SessionItem(title: 'Omuz mobilitesi', detail: '2 set × 10 tekrar'),
        ],
      ),
      _SessionSection(
        title: 'Antrenman',
        icon: Icons.fitness_center_rounded,
        items: [
          _SessionItem(
            title: 'Bench press',
            detail: '3 set × 12 tekrar · 90 sn dinlenme',
          ),
          _SessionItem(
            title: 'Lat pulldown',
            detail: '3 set × 12 tekrar · 60 sn dinlenme',
          ),
          _SessionItem(
            title: 'Dumbbell shoulder press',
            detail: '3 set × 10 tekrar · 60 sn dinlenme',
          ),
        ],
      ),
      _SessionSection(
        title: 'Soğuma',
        icon: Icons.self_improvement_rounded,
        items: [
          _SessionItem(
            title: 'Göğüs ve omuz esnetme',
            detail: 'Her taraf 30 saniye · toplam 5 dakika',
          ),
        ],
      ),
    ],
  );
  static const can = _Appointment(
    time: '11:30',
    memberName: 'Can Yılmaz',
    title: 'Kişisel antrenman · 60 dk',
    note: 'Genel kondisyon ve hareket tekniği çalışması.',
    color: Color(0xFF7B92C8),
    sections: [
      _SessionSection(
        title: 'Isınma',
        icon: Icons.directions_walk_rounded,
        items: [
          _SessionItem(title: 'Kürek ergometresi', detail: '8 dakika'),
          _SessionItem(
            title: 'Kalça ve ayak bileği mobilitesi',
            detail: '5 dakika',
          ),
        ],
      ),
      _SessionSection(
        title: 'Antrenman',
        icon: Icons.fitness_center_rounded,
        items: [
          _SessionItem(
            title: 'Goblet squat',
            detail: '3 set × 12 tekrar · 75 sn dinlenme',
          ),
          _SessionItem(
            title: 'Dumbbell row',
            detail: '3 set × 10 tekrar · her kol',
          ),
          _SessionItem(
            title: 'Bisiklet intervali',
            detail: '6 tur · 30 sn hızlı / 60 sn rahat',
          ),
        ],
      ),
      _SessionSection(
        title: 'Soğuma',
        icon: Icons.self_improvement_rounded,
        items: [_SessionItem(title: 'Nefes ve esneme', detail: '5 dakika')],
      ),
    ],
  );
  static const ece = _Appointment(
    time: '16:00',
    memberName: 'Ece Kaya',
    title: 'Alt vücut · 45 dk',
    note: 'Bacak ve core antrenmanı. Program notlarını gözden geçir.',
    color: Color(0xFFD69973),
    sections: [
      _SessionSection(
        title: 'Isınma',
        icon: Icons.directions_walk_rounded,
        items: [
          _SessionItem(title: 'Eğimli yürüyüş', detail: '8 dakika'),
          _SessionItem(
            title: 'Vücut ağırlığı squat',
            detail: '2 set × 10 tekrar',
          ),
        ],
      ),
      _SessionSection(
        title: 'Antrenman',
        icon: Icons.fitness_center_rounded,
        items: [
          _SessionItem(
            title: 'Leg press',
            detail: '3 set × 12 tekrar · 90 sn dinlenme',
          ),
          _SessionItem(
            title: 'Romanian deadlift',
            detail: '3 set × 10 tekrar · 90 sn dinlenme',
          ),
          _SessionItem(title: 'Plank', detail: '3 set × 35 saniye'),
        ],
      ),
      _SessionSection(
        title: 'Soğuma',
        icon: Icons.self_improvement_rounded,
        items: [_SessionItem(title: 'Bacak esnetme', detail: '5 dakika')],
      ),
    ],
  );
  static const mert = _Appointment(
    time: '10:00',
    memberName: 'Mert Aydın',
    title: 'Özel ders · 45 dk',
    note: 'Teknik odaklı antrenman.',
    color: Color(0xFF86A956),
    sections: [
      _SessionSection(
        title: 'Isınma',
        icon: Icons.directions_walk_rounded,
        items: [
          _SessionItem(title: 'Hafif tempo yürüyüş', detail: '10 dakika'),
          _SessionItem(
            title: 'Dinamik omuz ısınması',
            detail: '2 set × 10 tekrar',
          ),
        ],
      ),
      _SessionSection(
        title: 'Antrenman',
        icon: Icons.fitness_center_rounded,
        items: [
          _SessionItem(
            title: 'Bench press',
            detail: '3 set × 12 tekrar · 90 sn dinlenme',
          ),
          _SessionItem(
            title: 'Seated row',
            detail: '3 set × 12 tekrar · 60 sn dinlenme',
          ),
          _SessionItem(
            title: 'Dumbbell curl',
            detail: '3 set × 10 tekrar · 60 sn dinlenme',
          ),
        ],
      ),
      _SessionSection(
        title: 'Soğuma',
        icon: Icons.self_improvement_rounded,
        items: [_SessionItem(title: 'Üst vücut esnetme', detail: '5 dakika')],
      ),
    ],
  );
  static const elif = _Appointment(
    time: '14:30',
    memberName: 'Elif Şahin',
    title: 'Tanışma seansı · 30 dk',
    note: 'Hedeflerini ve başlangıç programını konuş.',
    color: Color(0xFFB88CC4),
    sections: [
      _SessionSection(
        title: 'Tanışma',
        icon: Icons.chat_bubble_outline_rounded,
        items: [
          _SessionItem(
            title: 'Hedefleri ve beklentileri konuş',
            detail: '10 dakika',
          ),
          _SessionItem(
            title: 'Başlangıç hareket değerlendirmesi',
            detail: '10 dakika',
          ),
          _SessionItem(title: 'İlk hafta planını belirle', detail: '10 dakika'),
        ],
      ),
    ],
  );
  static const defaultSections = [
    _SessionSection(
      title: 'Isınma',
      icon: Icons.directions_walk_rounded,
      items: [
        _SessionItem(title: 'Hafif tempo yürüyüş', detail: '10 dakika'),
        _SessionItem(title: 'Dinamik esneme', detail: '5 dakika'),
      ],
    ),
    _SessionSection(
      title: 'Antrenman',
      icon: Icons.fitness_center_rounded,
      items: [
        _SessionItem(
          title: 'Bench press',
          detail: '3 set × 12 tekrar · 90 sn dinlenme',
        ),
        _SessionItem(
          title: 'Lat pulldown',
          detail: '3 set × 12 tekrar · 60 sn dinlenme',
        ),
      ],
    ),
    _SessionSection(
      title: 'Soğuma',
      icon: Icons.self_improvement_rounded,
      items: [_SessionItem(title: 'Esneme', detail: '5 dakika')],
    ),
  ];
}

Map<DateTime, List<_Appointment>> _createSchedule() {
  final today = DateUtils.dateOnly(DateTime.now());
  final monday = today.subtract(Duration(days: today.weekday - 1));
  return {
    monday: [_Appointments.ayse, _Appointments.can, _Appointments.ece],
    DateTime(monday.year, monday.month, monday.day + 1): [
      _Appointments.mert,
      _Appointments.elif,
    ],
    DateTime(monday.year, monday.month, monday.day + 2): [
      _Appointments.ayse,
      _Appointments.ece,
    ],
    DateTime(monday.year, monday.month, monday.day + 3): [
      _Appointments.can,
      _Appointments.mert,
    ],
    DateTime(monday.year, monday.month, monday.day + 4): [_Appointments.elif],
  };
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
const _memberFilters = [_filterAll, 'Aktif', 'Yeni'];

typedef _Lesson = ({DateTime day, _Appointment appointment});

class _Measurement {
  const _Measurement(this.kg, this.date);

  final double kg;
  final DateTime date;
}

class _Studio extends ChangeNotifier {
  final List<_Member> members = [
    _Member(
      name: 'Ayşe Demir',
      plan: 'Güç kazanımı',
      status: 'Aktif',
      measurements: [
        _Measurement(72.4, _daysAgo(13)),
        _Measurement(73.0, _daysAgo(41)),
      ],
      workout: [_sampleUpperBody(), _sampleLowerBody()],
    ),
    _Member(
      name: 'Can Yılmaz',
      plan: 'Genel kondisyon',
      status: 'Aktif',
      measurements: [_Measurement(84.1, _daysAgo(9))],
      workout: [_sampleLowerBody()],
    ),
    _Member(
      name: 'Ece Kaya',
      plan: 'Yağ yakımı',
      status: 'Aktif',
      measurements: [
        _Measurement(63.8, _daysAgo(6)),
        _Measurement(65.2, _daysAgo(34)),
      ],
    ),
    _Member(
      name: 'Mert Aydın',
      plan: 'Kas gelişimi',
      status: 'Aktif',
      measurements: [_Measurement(78.5, _daysAgo(20))],
      workout: [_sampleUpperBody()],
    ),
    _Member(name: 'Elif Şahin', plan: 'Genel kondisyon', status: 'Yeni'),
  ];

  final Map<DateTime, List<_Appointment>> _schedule = _createSchedule();

  List<_Appointment> appointmentsOn(DateTime day) =>
      _schedule[_dateOnly(day)] ?? const [];

  bool isSlotTaken(DateTime day, String time) =>
      appointmentsOn(day).any((appointment) => appointment.time == time);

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
    final nowLabel = _timeLabel(TimeOfDay.fromDateTime(now));
    return appointmentsOn(now)
        .where((appointment) => appointment.time.compareTo(nowLabel) >= 0)
        .toList();
  }

  /// Lessons of [member] from now on, soonest first.
  List<_Lesson> upcomingFor(_Member member) {
    final now = DateTime.now();
    final today = _dateOnly(now);
    final nowLabel = _timeLabel(TimeOfDay.fromDateTime(now));
    final lessons = <_Lesson>[];
    for (final entry in _schedule.entries) {
      if (entry.key.isBefore(today)) continue;
      for (final appointment in entry.value) {
        if (appointment.memberName != member.name) continue;
        if (entry.key == today && appointment.time.compareTo(nowLabel) < 0) {
          continue;
        }
        lessons.add((day: entry.key, appointment: appointment));
      }
    }
    lessons.sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      return byDay != 0
          ? byDay
          : a.appointment.time.compareTo(b.appointment.time);
    });
    return lessons;
  }

  List<_Member> get membersWithoutLesson =>
      members.where((member) => upcomingFor(member).isEmpty).toList();

  void addAppointment(DateTime day, _Appointment appointment) {
    _schedule.putIfAbsent(_dateOnly(day), () => [])
      ..add(appointment)
      ..sort((a, b) => a.time.compareTo(b.time));
    notifyListeners();
  }

  void removeAppointment(DateTime day, _Appointment appointment) {
    _schedule[_dateOnly(day)]?.remove(appointment);
    notifyListeners();
  }

  void addMember(_Member member, {int index = 0}) {
    members.insert(index.clamp(0, members.length), member);
    notifyListeners();
  }

  /// Returns the position the member had, so the removal can be undone.
  int removeMember(_Member member) {
    final index = members.indexOf(member);
    if (index >= 0) members.removeAt(index);
    notifyListeners();
    return index;
  }

  void addMeasurement(_Member member, _Measurement measurement) {
    member.measurements.insert(0, measurement);
    notifyListeners();
  }

  void addWorkoutDay(_Member member, _WorkoutDay day, {int? index}) {
    member.workout.insert(index ?? member.workout.length, day);
    notifyListeners();
  }

  /// Returns the position the day had, so the removal can be undone.
  int removeWorkoutDay(_Member member, _WorkoutDay day) {
    final index = member.workout.indexOf(day);
    if (index >= 0) member.workout.removeAt(index);
    notifyListeners();
    return index;
  }

  void addExercise(_WorkoutDay day, _Exercise exercise, {int? index}) {
    day.exercises.insert(index ?? day.exercises.length, exercise);
    notifyListeners();
  }

  void replaceExercise(_WorkoutDay day, _Exercise old, _Exercise updated) {
    final index = day.exercises.indexOf(old);
    if (index < 0) return;
    day.exercises[index] = updated;
    notifyListeners();
  }

  /// Returns the position the exercise had, so the removal can be undone.
  int removeExercise(_WorkoutDay day, _Exercise exercise) {
    final index = day.exercises.indexOf(exercise);
    if (index >= 0) day.exercises.removeAt(index);
    notifyListeners();
    return index;
  }
}

class TrainerApp extends StatefulWidget {
  const TrainerApp({super.key});

  @override
  State<TrainerApp> createState() => _TrainerAppState();
}

class _TrainerAppState extends State<TrainerApp> {
  final _studio = _Studio();
  int _selectedTab = 0;
  DateTime _selectedDay = _dateOnly(DateTime.now());
  String _memberFilter = _filterAll;

  @override
  void dispose() {
    _studio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _studio,
      builder: (context, _) => Scaffold(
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
                onDeleteAppointment: (appointment) =>
                    _deleteAppointment(_dateOnly(DateTime.now()), appointment),
                onOpenMember: _openMember,
                onOpenReminders: _openReminders,
              ),
              _ScheduleScreen(
                studio: _studio,
                selectedDay: _selectedDay,
                onSelectDay: (day) => setState(() {
                  _selectedDay = _dateOnly(day);
                }),
                onAddAppointment: () => _addAppointment(day: _selectedDay),
                onDeleteAppointment: (appointment) =>
                    _deleteAppointment(_selectedDay, appointment),
              ),
              _MembersScreen(
                members: _studio.members,
                filter: _memberFilter,
                onFilterChanged: (filter) => setState(() {
                  _memberFilter = filter;
                }),
                onAddMember: _addMember,
                onOpenMember: _openMember,
              ),
              _ProfileScreen(studio: _studio),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedTab,
          onDestinationSelected: (index) => setState(() {
            _selectedTab = index;
          }),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.grid_view_rounded),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Ana sayfa',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded),
              label: 'Program',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline_rounded),
              selectedIcon: Icon(Icons.people_rounded),
              label: 'Üyeler',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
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
    final member = await _showFormSheet<_Member>(
      context,
      _AddMemberSheet(
        existingNames: _studio.members.map((member) => member.name).toList(),
      ),
    );
    if (member == null || !mounted) return;

    _studio.addMember(member);
    _openMembers(_filterAll);
    _notify('${member.name} üyelere eklendi.');
  }

  Future<void> _addAppointment({required DateTime day, _Member? member}) async {
    if (_studio.members.isEmpty) {
      _notify('Ders planlamak için önce bir üye ekle.');
      return;
    }
    final lesson = await _showFormSheet<_Lesson>(
      context,
      _AddAppointmentSheet(
        studio: _studio,
        initialDay: day,
        initialMember: member,
      ),
    );
    if (lesson == null || !mounted) return;

    _studio.addAppointment(lesson.day, lesson.appointment);
    setState(() {
      _selectedDay = lesson.day;
    });
    _notify(
      '${_relativeDay(lesson.day)} ${lesson.appointment.time} dersi eklendi.',
      onUndo: () => _studio.removeAppointment(lesson.day, lesson.appointment),
    );
  }

  void _deleteAppointment(DateTime day, _Appointment appointment) {
    _studio.removeAppointment(day, appointment);
    _notify(
      '${appointment.memberName} ${appointment.time} dersi silindi.',
      onUndo: () => _studio.addAppointment(day, appointment),
    );
  }

  void _openMember(_Member member) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _MemberDetailScreen(
          studio: _studio,
          member: member,
          onPlanLesson: () =>
              _addAppointment(day: _dateOnly(DateTime.now()), member: member),
          onDelete: () => _deleteMember(member),
        ),
      ),
    );
  }

  void _deleteMember(_Member member) {
    Navigator.of(context).pop();
    final index = _studio.removeMember(member);
    _notify(
      '${member.name} silindi.',
      onUndo: () => _studio.addMember(member, index: index),
    );
  }

  void _openReminders() {
    final today = _dateOnly(DateTime.now());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => _RemindersSheet(
        lessons: _studio.remainingToday(),
        members: _studio.membersWithoutLesson,
        onOpenLesson: (appointment) {
          Navigator.of(sheetContext).pop();
          _showAppointmentDetails(
            context,
            appointment,
            onDelete: () => _deleteAppointment(today, appointment),
          );
        },
        onOpenMember: (member) {
          Navigator.of(sheetContext).pop();
          _openMember(member);
        },
      ),
    );
  }
}

DateTime _daysAgo(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - days);
}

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

String _formatKg(double kg) => kg.toStringAsFixed(1).replaceAll('.', ',');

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

class _Exercise {
  const _Exercise({
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
  });

  final String name;
  final int sets;
  final int reps;
  final int restSeconds;

  String get detail => restSeconds == 0
      ? '$sets set × $reps tekrar'
      : '$sets set × $reps tekrar · $restSeconds sn dinlenme';
}

/// One training day of a member's plan, e.g. "Üst vücut".
class _WorkoutDay {
  _WorkoutDay({required this.title, List<_Exercise>? exercises})
    : exercises = exercises ?? [];

  final String title;
  final List<_Exercise> exercises;
}

class _Member {
  _Member({
    required this.name,
    required this.plan,
    required this.status,
    this.phone = '',
    List<_Measurement>? measurements,
    List<_WorkoutDay>? workout,
  }) : measurements = measurements ?? [],
       workout = workout ?? [];

  final String name;
  final String plan;
  final String status;
  final String phone;

  /// Newest first.
  final List<_Measurement> measurements;

  /// The member's own training plan, edited from the profile.
  final List<_WorkoutDay> workout;
}

_WorkoutDay _sampleUpperBody() => _WorkoutDay(
  title: 'Üst vücut',
  exercises: const [
    _Exercise(name: 'Göğüs press', sets: 3, reps: 10, restSeconds: 90),
    _Exercise(name: 'Lat pulldown', sets: 3, reps: 12, restSeconds: 60),
    _Exercise(name: 'Omuz press', sets: 3, reps: 10, restSeconds: 60),
  ].toList(),
);

_WorkoutDay _sampleLowerBody() => _WorkoutDay(
  title: 'Alt vücut',
  exercises: const [
    _Exercise(name: 'Leg press', sets: 3, reps: 12, restSeconds: 90),
    _Exercise(name: 'Romanian deadlift', sets: 3, reps: 10, restSeconds: 90),
    _Exercise(name: 'Plank', sets: 3, reps: 1, restSeconds: 45),
  ].toList(),
);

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
    backgroundColor: Colors.white,
    builder: (context) => sheet,
  );
}
