part of 'trainer_app.dart';

Widget get _previewFooter => Center(
  child: Text(
    'Demo · Örnek veriler, hiçbir şey kaydedilmez',
    style: TextStyle(color: _muted, fontSize: 12),
  ),
);

TextStyle? _screenTitleStyle(BuildContext context) =>
    Theme.of(context).textTheme.headlineSmall?.copyWith(
      color: _ink,
      fontSize: 27,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.7,
    );

/// General home headlines, mixed with ones built from the studio's data.
List<String> get _homeTaglines =>
    _ui.list('home_taglines', _defaultHomeTaglines);

const _defaultHomeTaglines = [
  'Bugün kontrol sende.',
  'Bugün kimi güçlendiriyoruz?',
  'Her tekrar bir adım.',
  'Disiplin, motivasyonu yener.',
  'Küçük adımlar, büyük sonuçlar.',
  'Bugün de fark yarat.',
  'Üyelerin seni bekliyor.',
  'Güçlü bir gün olsun.',
  'Hedefler planla başlar.',
  'Bugün rekor günü olabilir.',
  'Ter bugün, gurur yarın.',
  'Planla, uygula, geliş.',
  'İstikrar her şeydir.',
  'Bir set daha, bir adım ileri.',
  'Form bir süreç, sen rehberisin.',
  'Bugün birinin hedefine dokun.',
  'Güç, tekrarla gelir.',
  'Doğru teknik, uzun yol.',
  'Bahane değil, plan.',
  'Bugün iyi bir antrenman günü.',
  'Motivasyon başlatır, alışkanlık sürdürür.',
  'Her üye ayrı bir hikâye.',
  'Isınmayı atlatma.',
  'Dinlenme de antrenmanın parçası.',
  'Su içmeyi unutma.',
  'İlerleme, mükemmellikten iyidir.',
  'Ölçmediğini geliştiremezsin.',
  'Bugün bir PR kırılabilir.',
  'Ritmi koru.',
  'Sabır en iyi programdır.',
  'Az ama düzenli.',
  'Güçlü bedende güçlü zihin.',
  'Her ders bir yatırım.',
  'Hedef net, plan hazır.',
  'Bugün de yanlarındasın.',
  'Kas hafızası yalan söylemez.',
  'Yavaş ama emin adımlarla.',
  'Bugünün işi yarına kalmasın.',
  'Antrenör olmak liderliktir.',
  'Bir üyeni bugün tebrik et.',
  'Ağırlık değil, form önemli.',
  'Ter, emeğin imzasıdır.',
  'Zor setler karakter yapar.',
  'Bugün enerjin yüksek olsun.',
  'Değişim konfor alanının dışında.',
  'Başarı tekrarların toplamı.',
  'Bugün kimin günü?',
  'Sağlıklı beslenme, yarı yol.',
  'Uyku da antrenmandır.',
  'Takvim düzenli, kafa rahat.',
  'Bugün de sahnede sen varsın.',
  'Gelişim günlük işler.',
];

/// A headline for [now]: half the time about the studio's day when there is
/// something to say, otherwise a general one. [seed] changes when the
/// headline should change (start, return to the app, opening home).
String _homeTagline(_Studio studio, DateTime now, int seed) {
  final remaining = studio.remainingToday();
  final today = studio.appointmentsOn(now);
  final week = studio.lessonCountInWeek(now);
  final requests = studio.lessonRequests.length;
  final idle = studio.membersWithoutLesson;
  final active = studio.activeMembers.length;
  // The trainer's own week: first and last working day, Monday to Friday
  // until working hours are set.
  final workDays = studio.workingHours.keys.toList()..sort();
  final firstDay = workDays.firstOrNull ?? DateTime.monday;
  final lastDay = workDays.lastOrNull ?? DateTime.friday;
  final dayOff = workDays.isNotEmpty && !workDays.contains(now.weekday);
  final contextual = [
    if (requests > 0) '$requests ders talebi seni bekliyor.',
    if (remaining.length > 1)
      'Bugün ${remaining.length} dersin kaldı, sıradaki ${remaining.first.time}.',
    if (remaining.length == 1)
      'Bugünkü son ders: ${remaining.first.time} · ${remaining.first.memberName.split(' ').first}',
    if (today.isNotEmpty && remaining.isEmpty)
      'Bugünkü derslerin bitti, eline sağlık.',
    if (dayOff) 'Bugün izin günün, dinlenmek de antrenman.',
    if (today.isEmpty && !dayOff) 'Bugün takvim boş, plan yapma zamanı.',
    if (week > 0) 'Bu hafta $week ders planladın 💪',
    if (idle.isNotEmpty)
      '${idle[seed % idle.length].name.split(' ').first} için ders planlamayı unutma.',
    if (active > 1) '$active üyen seninle çalışıyor.',
    if (now.weekday == firstDay) 'Yeni hafta, yeni hedefler.',
    if (now.weekday == lastDay && lastDay != firstDay) 'Haftayı güçlü kapat.',
    if (now.weekday >= DateTime.saturday && !dayOff)
      'Hafta sonu da form korunur.',
    if (now.hour < 9) 'Erken kalkan rekoru kırar.',
    if (now.hour >= 21) 'Yarının planı bugünden.',
  ];
  final random = math.Random(seed);
  if (contextual.isNotEmpty && random.nextBool()) {
    return contextual[random.nextInt(contextual.length)];
  }
  return _homeTaglines[random.nextInt(_homeTaglines.length)];
}

/// Trainer home sections in their built-in order; the panel may reorder or
/// hide them.
const _trainerHomeSections = [
  'blocks_top',
  'hero',
  'requests',
  'overview',
  'quick_actions',
  'today_schedule',
  'recent_members',
  'blocks_bottom',
];

const _trainerQuickActions = ['add_member', 'plan_lesson', 'find_members'];

class _HomeScreen extends StatelessWidget {
  const _HomeScreen({
    required this.studio,
    required this.onOpenSchedule,
    required this.onOpenMembers,
    required this.onOpenNewMembers,
    required this.onAddMember,
    required this.onAddAppointment,
    required this.onDeleteAppointment,
    required this.onEditAppointment,
    required this.onOpenMember,
    required this.onOpenReminders,
    required this.onOpenRequests,
    this.onRemoteAction = _ignoreRemoteAction,
    this.taglineSeed = 0,
  });

  /// Runs what a tapped content block asks for.
  final ValueChanged<RemoteAction> onRemoteAction;

  /// Changes whenever the headline should change.
  final int taglineSeed;
  final _Studio studio;
  final VoidCallback onOpenRequests;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenMembers;
  final VoidCallback onOpenNewMembers;
  final VoidCallback onAddMember;
  final VoidCallback onAddAppointment;
  final ValueChanged<_Appointment> onDeleteAppointment;
  final ValueChanged<_Appointment> onEditAppointment;
  final ValueChanged<_Member> onOpenMember;
  final VoidCallback onOpenReminders;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final nowLabel = _timeLabel(TimeOfDay.fromDateTime(now));
    final appointments = studio.appointmentsOn(now);
    final remaining = studio.remainingToday();
    // Only what needs attention today; members without a lesson are listed
    // in the sheet but would otherwise keep the badge on for good.
    final reminderCount =
        remaining.length +
        studio.openAgendaToday().length +
        studio.lessonRequests.length;
    final members = studio.activeMembers;
    final greeting = switch (now.hour) {
      < 12 => 'Günaydın',
      < 18 => 'İyi günler',
      _ => 'İyi akşamlar',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        _BrandHeader(
          trailing: Badge(
            isLabelVisible: reminderCount > 0,
            label: Text('$reminderCount'),
            offset: const Offset(-2, 2),
            child: IconButton(
              onPressed: onOpenReminders,
              tooltip: 'Hatırlatmalar',
              style: IconButton.styleFrom(
                backgroundColor: _surface,
                foregroundColor: _ink,
                fixedSize: const Size(46, 46),
              ),
              icon: const Icon(Icons.notifications_none_rounded),
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          studio.trainerFirstName == null
              ? '$greeting 👋'
              : '$greeting ${studio.trainerFirstName} 👋',
          style: TextStyle(
            color: _muted,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _homeTagline(studio, now, taglineSeed),
          style: _screenTitleStyle(context),
        ),
        const SizedBox(height: 5),
        Text(_longDate(now), style: TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(height: 22),
        for (final section in _ui.order('trainer_home', _trainerHomeSections))
          ...switch (section) {
            'blocks_top' => [
              _RemoteBlocks(
                slot: 'home_top',
                role: 'trainer',
                onAction: onRemoteAction,
                spacing: 22,
              ),
            ],
            'hero' => [
              _TodayHero(
                title: appointments.isEmpty
                    ? _t('trainer.home.hero.empty_title', 'Bugün ders yok')
                    : _t(
                        'trainer.home.hero.count_title',
                        '{count} ders planlandı',
                      ).replaceAll('{count}', '${appointments.length}'),
                subtitle: appointments.isEmpty
                    ? _t(
                        'trainer.home.hero.empty_subtitle',
                        'Ders planlamak için dokun',
                      )
                    : remaining.isEmpty
                    ? _t(
                        'trainer.home.hero.done_subtitle',
                        'Bugünkü derslerin tamamlandı',
                      )
                    : '${_t('trainer.home.hero.next', 'Sıradaki')}: '
                          '${remaining.first.time} · ${remaining.first.memberName}',
                onTap: appointments.isEmpty ? onAddAppointment : onOpenSchedule,
              ),
              const SizedBox(height: 12),
            ],
            'requests' when studio.lessonRequests.isNotEmpty => [
              _RequestsBanner(
                count: studio.lessonRequests.length,
                onTap: onOpenRequests,
              ),
              const SizedBox(height: 12),
            ],
            'overview' => [
              const SizedBox(height: 13),
              _SectionHeader(
                title: _t('trainer.home.overview.title', 'Genel bakış'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.schedule_rounded,
                      value: '${appointments.length}',
                      label: _t('trainer.home.overview.today', 'Bugünkü ders'),
                      tint: _tintGreen,
                      onTap: onOpenSchedule,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.people_alt_outlined,
                      value: '${members.length}',
                      label: _t('trainer.home.overview.members', 'Üye'),
                      tint: _tintBlue,
                      onTap: onOpenMembers,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.fiber_new_outlined,
                      value: '${studio.newMemberCount}',
                      label: _t('trainer.home.overview.new', 'Yeni üye'),
                      tint: _tintOrange,
                      onTap: onOpenNewMembers,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
            ],
            'quick_actions' => [
              const SizedBox(height: 12),
              _SectionHeader(
                title: _t('trainer.home.quick.title', 'Hızlı işlemler'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final (index, action)
                      in _ui
                          .order('trainer_quick_actions', _trainerQuickActions)
                          .indexed) ...[
                    if (index > 0) const SizedBox(width: 10),
                    Expanded(
                      child: switch (action) {
                        'add_member' => _QuickAction(
                          icon: Icons.person_add_alt_1_rounded,
                          label: _t(
                            'trainer.home.quick.add_member',
                            'Üye ekle',
                          ),
                          onTap: onAddMember,
                        ),
                        'plan_lesson' => _QuickAction(
                          icon: Icons.add_task_rounded,
                          label: _t(
                            'trainer.home.quick.plan_lesson',
                            'Ders planla',
                          ),
                          onTap: onAddAppointment,
                        ),
                        _ => _QuickAction(
                          icon: Icons.manage_search_rounded,
                          label: _t(
                            'trainer.home.quick.find_members',
                            'Üyeleri bul',
                          ),
                          onTap: onOpenMembers,
                        ),
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 15),
            ],
            'today_schedule' => [
              const SizedBox(height: 12),
              _SectionHeader(
                title: _t('trainer.home.today.title', 'Bugünün programı'),
                actionLabel: _t('common.see_all', 'Tümünü gör'),
                onAction: onOpenSchedule,
              ),
              const SizedBox(height: 12),
              if (appointments.isEmpty)
                _EmptyScheduleCard(onAddAppointment: onAddAppointment)
              else ...[
                for (final appointment in appointments.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AppointmentCard(
                      appointment: appointment,
                      exercises: studio.exercisesFor(appointment),
                      dimmed: appointment.time.compareTo(nowLabel) < 0,
                      onDelete: () => onDeleteAppointment(appointment),
                      onEdit: () => onEditAppointment(appointment),
                    ),
                  ),
                if (appointments.length > 3)
                  Center(
                    child: TextButton(
                      onPressed: onOpenSchedule,
                      style: TextButton.styleFrom(foregroundColor: _ink),
                      child: Text(
                        _t(
                          'trainer.home.today.more',
                          '+{count} ders daha',
                        ).replaceAll('{count}', '${appointments.length - 3}'),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 5),
            ],
            'recent_members' => [
              const SizedBox(height: 12),
              _SectionHeader(
                title: _t('trainer.home.recent.title', 'Son üyelerin'),
                actionLabel: _t('common.see_all_members', 'Hepsini gör'),
                onAction: onOpenMembers,
              ),
              const SizedBox(height: 10),
              if (members.isEmpty)
                _EmptyMembersCard(
                  message: _t(
                    'trainer.home.recent.empty',
                    'Henüz üye eklemedin.',
                  ),
                  actionLabel: _t('trainer.home.quick.add_member', 'Üye ekle'),
                  onAction: onAddMember,
                )
              else
                for (final member in members.take(3))
                  _MemberRow(member: member, onTap: () => onOpenMember(member)),
              const SizedBox(height: 12),
            ],
            'blocks_bottom' => [
              const SizedBox(height: 12),
              _RemoteBlocks(
                slot: 'home_bottom',
                role: 'trainer',
                onAction: onRemoteAction,
              ),
            ],
            _ => const <Widget>[],
          },
        const SizedBox(height: 14),
        if (studio.isDemo) _previewFooter,
      ],
    );
  }
}

class _ScheduleScreen extends StatelessWidget {
  const _ScheduleScreen({
    required this.studio,
    required this.selectedDay,
    required this.onSelectDay,
    required this.onAddAppointment,
    required this.onDeleteAppointment,
    required this.onEditAppointment,
    required this.onAddAgenda,
    required this.onEditAgenda,
    required this.onToggleAgenda,
    required this.onDeleteAgenda,
    this.monthView = false,
    this.onMonthView,
  });

  /// Shows the whole month as a calendar instead of one week.
  final bool monthView;
  final ValueChanged<bool>? onMonthView;

  final _Studio studio;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback onAddAppointment;
  final ValueChanged<_Appointment> onDeleteAppointment;
  final ValueChanged<_Appointment> onEditAppointment;
  final VoidCallback onAddAgenda;
  final ValueChanged<_AgendaItem> onEditAgenda;
  final ValueChanged<_AgendaItem> onToggleAgenda;
  final ValueChanged<_AgendaItem> onDeleteAgenda;

  @override
  Widget build(BuildContext context) {
    final today = _dateOnly(DateTime.now());
    final monday = _mondayOf(selectedDay);
    final week = List.generate(7, (index) => _addDays(monday, index));
    final sunday = week.last;
    final weekLabel = monday.month == sunday.month
        ? '${monday.day}–${sunday.day} ${_monthNames[sunday.month - 1]}'
        : '${_shortDate(monday)} – ${_shortDate(sunday)}';
    final appointments = studio.appointmentsOn(selectedDay);
    final weekCount = studio.lessonCountInWeek(selectedDay);
    final monthCount = studio.lessonCountInMonth(selectedDay);
    final monthLabel =
        '${_monthNames[selectedDay.month - 1]} ${selectedDay.year}';

    /// The same day in the month [delta] months away, kept inside it.
    DateTime shiftMonth(int delta) {
      final lastDay = DateTime(
        selectedDay.year,
        selectedDay.month + delta + 1,
        0,
      ).day;
      return DateTime(
        selectedDay.year,
        selectedDay.month + delta,
        math.min(selectedDay.day, lastDay),
      );
    }

    final agenda = studio.agendaOn(selectedDay);
    final hours = studio.hoursOn(selectedDay);
    final hoursSet = studio.workingHours.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        _BrandHeader(
          trailing: IconButton(
            onPressed: onAddAppointment,
            tooltip: 'Ders ekle',
            style: IconButton.styleFrom(
              backgroundColor: _lime,
              foregroundColor: _onAccent,
              fixedSize: const Size(46, 46),
            ),
            icon: const Icon(Icons.add_rounded),
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Text(
                _t('schedule.title', 'Program'),
                style: _screenTitleStyle(context),
              ),
            ),
            if (onMonthView case final onMonthView?)
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Hafta')),
                  ButtonSegment(value: true, label: Text('Ay')),
                ],
                selected: {monthView},
                onSelectionChanged: (value) => onMonthView(value.single),
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: _ink,
                  selectedForegroundColor: _onInk,
                  foregroundColor: _ink,
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _WeekArrow(
              icon: Icons.chevron_left_rounded,
              tooltip: monthView ? 'Önceki ay' : 'Önceki hafta',
              onTap: () => onSelectDay(
                monthView ? shiftMonth(-1) : _addDays(selectedDay, -7),
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    monthView ? monthLabel : weekLabel,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    monthView
                        ? (monthCount == 0
                              ? 'Bu ay ders yok'
                              : 'Bu ay $monthCount ders')
                        : weekCount == 0
                        ? 'Bu hafta ders yok'
                        : 'Bu hafta $weekCount ders',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            _WeekArrow(
              icon: Icons.chevron_right_rounded,
              tooltip: monthView ? 'Sonraki ay' : 'Sonraki hafta',
              onTap: () => onSelectDay(
                monthView ? shiftMonth(1) : _addDays(selectedDay, 7),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (monthView)
          _MonthGrid(
            studio: studio,
            selectedDay: selectedDay,
            today: today,
            onSelectDay: onSelectDay,
          )
        else
          Row(
            children: [
              for (final day in week)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _DayChip(
                      date: day,
                      selected: day == selectedDay,
                      isToday: day == today,
                      hasLessons: studio.appointmentsOn(day).isNotEmpty,
                      dayOff: hoursSet && studio.hoursOn(day) == null,
                      onTap: () => onSelectDay(day),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                _longDate(selectedDay),
                style: TextStyle(
                  color: _ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (selectedDay != today)
              TextButton(
                onPressed: () => onSelectDay(today),
                style: TextButton.styleFrom(
                  foregroundColor: _ink,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Bugüne dön'),
              )
            else
              Text(
                '${appointments.length} ders',
                style: TextStyle(
                  color: _muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        if (hoursSet) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                hours == null
                    ? Icons.event_busy_outlined
                    : Icons.access_time_rounded,
                size: 16,
                color: _muted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  hours == null
                      ? 'Çalışma dışı gün'
                      : 'Çalışma saatleri ${hours.start}–${hours.end}',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        if (appointments.isEmpty)
          _EmptyScheduleCard(onAddAppointment: onAddAppointment)
        else ...[
          for (final appointment in appointments)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _AppointmentCard(
                appointment: appointment,
                exercises: studio.exercisesFor(appointment),
                onDelete: () => onDeleteAppointment(appointment),
                onEdit: () => onEditAppointment(appointment),
              ),
            ),
          const SizedBox(height: 2),
          OutlinedButton.icon(
            onPressed: onAddAppointment,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Bu güne ders ekle'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _ink,
              side: BorderSide(color: _line),
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: _radius(16)),
            ),
          ),
          const SizedBox(height: 18),
          const _InfoStrip(
            icon: Icons.tips_and_updates_outlined,
            text: 'Ders akışını görmek veya dersi silmek için karta dokun.',
          ),
        ],
        const SizedBox(height: 24),
        _SectionHeader(
          title: _t('schedule.agenda.title', 'Yapılacaklar ve notlar'),
          actionLabel: 'Ekle',
          onAction: onAddAgenda,
        ),
        const SizedBox(height: 10),
        if (agenda.isEmpty)
          Material(
            color: _surface,
            borderRadius: _radius(17),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onAddAgenda,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.add_task_rounded, color: _muted, size: 20),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Bu güne yapılacak iş ya da not ekle',
                        style: TextStyle(color: _muted, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: _radius(17),
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, item) in agenda.indexed) ...[
                    if (index > 0) Divider(height: 1, color: _line, indent: 52),
                    _AgendaRow(
                      item: item,
                      onToggle: () => onToggleAgenda(item),
                      onTap: () => onEditAgenda(item),
                      onDelete: () => onDeleteAgenda(item),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        if (studio.isDemo) _previewFooter,
      ],
    );
  }
}

class _WeekArrow extends StatelessWidget {
  const _WeekArrow({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: _surface,
        foregroundColor: _ink,
      ),
      icon: Icon(icon),
    );
  }
}

class _MembersScreen extends StatefulWidget {
  const _MembersScreen({
    required this.studio,
    required this.filter,
    required this.onFilterChanged,
    required this.onAddMember,
    required this.onOpenMember,
  });

  final _Studio studio;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onAddMember;
  final ValueChanged<_Member> onOpenMember;

  @override
  State<_MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<_MembersScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    setState(_searchController.clear);
  }

  @override
  Widget build(BuildContext context) {
    final members = widget.studio.members;
    final query = _searchKey(_searchController.text);
    final filteredMembers = members.where((member) {
      if (widget.filter == _filterUnpaid) {
        if (!widget.studio.unpaidMemberIds.contains(member.id)) return false;
      } else if (widget.filter != _filterAll &&
          member.status != widget.filter) {
        return false;
      }
      return query.isEmpty ||
          _searchKey(member.name).contains(query) ||
          _searchKey(member.plan).contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        _BrandHeader(
          trailing: IconButton(
            onPressed: widget.onAddMember,
            tooltip: 'Üye ekle',
            style: IconButton.styleFrom(
              backgroundColor: _lime,
              foregroundColor: _onAccent,
              fixedSize: const Size(46, 46),
            ),
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          _t('members.title', 'Üyelerin'),
          style: _screenTitleStyle(context),
        ),
        const SizedBox(height: 5),
        Text(
          '${members.length} üye · Profilleri ve planları yönet',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
        const SizedBox(height: 19),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'İsim veya hedefle ara',
            fillColor: _surface,
            prefixIcon: Icon(Icons.search_rounded, color: _muted),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: _clearSearch,
                    tooltip: 'Aramayı temizle',
                    icon: Icon(Icons.close_rounded, color: _muted),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final filter in _memberFilters)
              _PillChoice(
                label: switch (filter) {
                  _filterAll => '$filter · ${members.length}',
                  _filterUnpaid =>
                    '$filter · ${widget.studio.unpaidMemberIds.length}',
                  _ =>
                    '$filter · ${members.where((member) => member.status == filter).length}',
                },
                selected: widget.filter == filter,
                background: _surface,
                onTap: () => widget.onFilterChanged(filter),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (members.isEmpty)
          _EmptyMembersCard(
            message: 'Henüz üye eklemedin.',
            actionLabel: 'Üye ekle',
            onAction: widget.onAddMember,
          )
        else if (filteredMembers.isEmpty)
          _EmptyMembersCard(
            message: 'Aramanla eşleşen üye yok.',
            actionLabel: 'Filtreleri temizle',
            onAction: () {
              _clearSearch();
              widget.onFilterChanged(_filterAll);
            },
          )
        else
          for (final member in filteredMembers)
            _MemberRow(
              member: member,
              onTap: () => widget.onOpenMember(member),
            ),
        const SizedBox(height: 20),
        if (widget.studio.isDemo) _previewFooter,
      ],
    );
  }
}

class _ProfileScreen extends StatelessWidget {
  const _ProfileScreen({
    required this.studio,
    required this.onEditHours,
    required this.onEditDurations,
    required this.onEditName,
    required this.onEditNotifications,
    required this.onOpenUnpaid,
    required this.onOpenVideos,
    this.account,
  });

  final _Studio studio;
  final VoidCallback onEditHours;
  final VoidCallback onEditDurations;
  final VoidCallback onEditName;
  final VoidCallback onEditNotifications;

  /// Shows the members who still owe this month.
  final VoidCallback onOpenUnpaid;
  final VoidCallback onOpenVideos;
  final SignedInAccount? account;

  Future<void> _editBrandColor(BuildContext context) async {
    final appearance = AppearanceScope.maybeOf(context);
    final choice = await _showFormSheet<({Color? color})>(
      context,
      _BrandColorSheet(current: appearance?.accent),
    );
    if (choice == null || !context.mounted) return;
    final saved = await _guard(
      context,
      () async => (color: await studio.setBrandColor(choice.color)),
    );
    if (saved == null || !context.mounted) return;
    appearance?.accent = saved.color;
    _showSnack(context, 'Marka rengi kaydedildi.');
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    SignedInAccount account,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Çıkış yapılsın mı?'),
        content: Text('${account.email} hesabından çıkış yapılacak.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _danger),
            child: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
    if (confirmed == true) account.signOut();
  }

  String get _hoursSummary {
    final hours = studio.workingHours;
    if (hours.isEmpty) return 'Ayarlanmadı';
    final days = hours.keys.toList()..sort();
    return '${days.length} gün · ${days.map((day) => _weekdayShort[day - 1]).join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const _BrandHeader(),
        const SizedBox(height: 28),
        Text(_t('profile.title', 'Profil'), style: _screenTitleStyle(context)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: _surface, borderRadius: _radius(22)),
          child: Row(
            children: [
              _Avatar(name: studio.trainerName, size: 54, color: _lime),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      studio.trainerFirstName == null
                          ? 'Adını ekle'
                          : studio.trainerName,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      account?.email ?? 'Örnek veri · giriş yok',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onEditName,
                tooltip: 'Adını düzenle',
                icon: Icon(Icons.edit_outlined, color: _muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (_ui.feature('payments')) ...[
          _PaymentsOverviewCard(studio: studio, onOpen: onOpenUnpaid),
          const SizedBox(height: 22),
        ],
        _SectionHeader(title: _t('profile.week.title', 'Bu hafta')),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Icons.event_note_rounded,
                value: '${studio.lessonCountInWeek(DateTime.now())}',
                label: 'Planlı ders',
                tint: _tintGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                icon: Icons.people_alt_outlined,
                value: '${studio.activeMembers.length}',
                label: 'Üye',
                tint: _tintBlue,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                icon: Icons.event_busy_outlined,
                value: '${studio.membersWithoutLesson.length}',
                label: 'Derssiz üye',
                tint: _tintOrange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _SectionHeader(title: _t('profile.settings.title', 'Ayarlar')),
        const SizedBox(height: 12),
        Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(color: _surface, borderRadius: _radius(17)),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: ListTile(
              onTap: onEditHours,
              leading: Icon(Icons.schedule_rounded, color: _ink),
              title: Text(
                'Çalışma saatleri',
                style: TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                _hoursSummary,
                style: TextStyle(color: _muted, fontSize: 12),
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: _muted),
            ),
          ),
        ),
        if (_ui.feature('exercise_videos'))
          _SettingsTile(
            icon: Icons.ondemand_video_rounded,
            title: _t('videos.title', 'Hareket videoları'),
            subtitle: studio.videos.isEmpty
                ? _t(
                    'videos.tile_empty',
                    'Üyelerin hareketleri videodan izlesin',
                  )
                : _t(
                    'videos.tile_count',
                    '{count} video',
                  ).replaceAll('{count}', '${studio.videos.length}'),
            onTap: onOpenVideos,
          ),
        _SettingsTile(
          icon: Icons.timer_outlined,
          title: _t('profile.lesson_durations', 'Ders süreleri'),
          subtitle: studio.lessonDurations.map((m) => '$m dk').join(' · '),
          onTap: onEditDurations,
        ),
        _SettingsTile(
          icon: Icons.notifications_none_rounded,
          title: _t('profile.notifications.title', 'Bildirim tercihleri'),
          subtitle: _t(
            'profile.notifications.trainer_subtitle',
            'Ders talepleri ve hatırlatmalar',
          ),
          onTap: onEditNotifications,
        ),
        _SettingsTile(
          icon: Icons.palette_outlined,
          title: _t('profile.appearance', 'Görünüm'),
          subtitle: _appearanceLabel(context),
          onTap: () => _showAppearancePicker(context),
        ),
        _SettingsTile(
          icon: Icons.color_lens_outlined,
          title: _t('profile.brand_color.title', 'Marka rengi'),
          subtitle: _t(
            'profile.brand_color.subtitle',
            'Tüm üyelerin uygulamasında kullanılır',
          ),
          onTap: () => _editBrandColor(context),
        ),
        if (account != null) const _AppLockTile(),
        const _SupportTile(),
        if (account case final account?) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _confirmSignOut(context, account),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Çıkış yap'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _danger,
              side: BorderSide(color: _line),
              backgroundColor: _surface,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: _radius(15)),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Center(
          child: Text(
            'Form Studio · Önizleme sürümü',
            style: TextStyle(color: _muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _MemberDetailScreen extends StatelessWidget {
  const _MemberDetailScreen({
    required this.studio,
    required this.memberId,
    required this.onPlanLesson,
    required this.onSetStatus,
    required this.onInvite,
    this.initialTab = 0,
  });

  final _Studio studio;

  /// 0 = summary, 1 = workout, 2 = nutrition, 3 = measurements.
  final int initialTab;

  /// Creates an invite for the member and shares it.
  final ValueChanged<_Member> onInvite;

  /// Looked up on every rebuild, because a status change replaces the object.
  final String memberId;
  final ValueChanged<_Member> onPlanLesson;

  /// Called with the member and the new API status (`active`, `passive`).
  final void Function(_Member member, String status) onSetStatus;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: studio,
      builder: (context, _) {
        final member = studio.memberById(memberId);
        if (member == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Üye profili')),
            body: const Center(child: Text('Üye bulunamadı.')),
          );
        }
        return _build(context, member);
      },
    );
  }

  Widget _build(BuildContext context, _Member member) {
    final payments = _ui.feature('payments');
    return DefaultTabController(
      length: payments ? 5 : 4,
      initialIndex: initialTab,
      child: Scaffold(
        backgroundColor: _canvas,
        appBar: AppBar(
          title: const Text('Üye profili'),
          actions: [
            IconButton(
              onPressed: () => _edit(context, member),
              tooltip: 'Bilgileri düzenle',
              icon: const Icon(Icons.edit_outlined),
            ),
            PopupMenuButton<void>(
              tooltip: 'Diğer işlemler',
              itemBuilder: (context) => [
                if (member.status != 'Aktif')
                  PopupMenuItem(
                    onTap: () => onSetStatus(member, 'active'),
                    child: const Text('Aktif yap'),
                  ),
                if (!member.hasAccount && !member.isPassive)
                  PopupMenuItem(
                    onTap: () => onInvite(member),
                    child: const Text('Uygulamaya davet et'),
                  ),
                if (!member.isPassive)
                  PopupMenuItem(
                    onTap: () => _confirmPassive(context, member),
                    child: const Text('Pasife al'),
                  ),
                PopupMenuItem(
                  onTap: () => _delete(context, member),
                  child: Text(
                    _t('member.delete.menu', 'Üyeyi sil'),
                    style: TextStyle(color: _danger),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: _radius(22),
                ),
                child: Row(
                  children: [
                    _Avatar(name: member.name, size: 52, color: _lime),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            member.name,
                            style: TextStyle(
                              color: _ink,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              member.plan,
                              if (member.phone.isNotEmpty) member.phone,
                              if (member.hasAccount) 'Uygulamada',
                            ].join(' · '),
                            style: TextStyle(color: _muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    _StatusBadge(label: member.status),
                  ],
                ),
              ),
            ),
            TabBar(
              tabAlignment: TabAlignment.fill,
              labelColor: _ink,
              unselectedLabelColor: _muted,
              indicatorColor: _ink,
              indicatorSize: TabBarIndicatorSize.label,
              labelPadding: EdgeInsets.zero,
              tabs: [
                const Tab(text: 'Özet'),
                Tab(text: 'Antrenman'),
                Tab(text: 'Beslenme'),
                Tab(text: 'Ölçümler'),
                if (payments) Tab(text: _t('payments.tab', 'Ödemeler')),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _MemberOverview(
                    member: member,
                    upcoming: studio.upcomingFor(member),
                    onPlanLesson: member.isPassive
                        ? null
                        : () => onPlanLesson(member),
                  ),
                  _WorkoutTab(studio: studio, member: member),
                  _NutritionTab(studio: studio, member: member),
                  _MeasurementsTab(
                    measurements: member.measurements,
                    onAddMeasurement: () => _addMeasurement(context, member),
                    onDeleteMeasurement: (measurement) =>
                        _deleteMeasurement(context, member, measurement),
                    photos: !_ui.feature('progress_photos')
                        ? null
                        : _ProgressPhotos(
                            key: ValueKey('photos-${member.id}'),
                            load: () => studio.memberPhotos(member),
                            image: studio.photoImage,
                            upload: (draft) =>
                                studio.uploadPhoto(member, draft),
                            delete: studio.deletePhoto,
                          ),
                  ),
                  if (payments)
                    _PaymentsTab(
                      key: ValueKey('payments-${member.id}'),
                      studio: studio,
                      member: member,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, _Member member) async {
    final draft = await _showFormSheet<_MemberDraft>(
      context,
      _AddMemberSheet(
        existingNames: [
          for (final other in studio.members)
            if (other.id != member.id) other.name,
        ],
        initial: member,
      ),
    );
    if (draft == null || !context.mounted) return;
    final saved = await _guard(context, () async {
      await studio.updateMemberInfo(member, draft);
      return true;
    });
    if (saved == true && context.mounted) {
      _showSnack(context, 'Üye bilgileri kaydedildi.');
    }
  }

  Future<void> _delete(BuildContext context, _Member member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _DeleteMemberDialog(member: member),
    );
    if (confirmed != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await _guard(context, () async {
      await studio.deleteMember(member);
      return true;
    });
    if (deleted != true) return;
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          _t(
            'member.delete.done',
            '{name} ve tüm verileri silindi.',
          ).replaceAll('{name}', member.name),
        ),
      ),
    );
  }

  Future<void> _addMeasurement(BuildContext context, _Member member) async {
    final draft = await _showFormSheet<_Measurement>(
      context,
      const _MeasurementSheet(),
    );
    if (draft == null || !context.mounted) return;
    await _guard(context, () => studio.addMeasurement(member, draft));
  }

  Future<void> _deleteMeasurement(
    BuildContext context,
    _Member member,
    _Measurement measurement,
  ) async {
    final removed = await _guard(context, () async {
      await studio.removeMeasurement(member, measurement);
      return true;
    });
    if (removed != true || !context.mounted) return;
    _showSnack(
      context,
      '${_shortDate(measurement.date)} ölçümü silindi.',
      onUndo: () =>
          _guard(context, () => studio.addMeasurement(member, measurement)),
    );
  }

  Future<void> _confirmPassive(BuildContext context, _Member member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${member.name} pasife alınsın mı?'),
        content: const Text(
          'Üye ve kayıtları silinmez; ders planlanacak üyeler arasında '
          'görünmez. İstediğin zaman yeniden aktif yapabilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _ink),
            child: const Text('Pasife al'),
          ),
        ],
      ),
    );
    if (confirmed == true) onSetStatus(member, 'passive');
  }
}

class _MemberOverview extends StatelessWidget {
  const _MemberOverview({
    required this.member,
    required this.upcoming,
    required this.onPlanLesson,
  });

  final _Member member;
  final List<_Lesson> upcoming;

  /// Null for passive members, who cannot get new lessons.
  final VoidCallback? onPlanLesson;

  @override
  Widget build(BuildContext context) {
    final next = upcoming.firstOrNull;
    final latest = member.measurements
        .where((measurement) => measurement.kg != null)
        .firstOrNull;
    final bmi = _bmiOf(member.measurements);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _SectionHeader(title: _t('member_detail.next_lesson', 'Sıradaki ders')),
        const SizedBox(height: 10),
        _DetailInfoCard(
          icon: next == null
              ? Icons.event_busy_outlined
              : Icons.event_available_rounded,
          title: next == null
              ? 'Planlanmış ders yok'
              : '${_relativeDay(next.day)} · ${next.appointment.time}',
          detail: next == null
              ? 'Bu üye için bir ders planla.'
              : upcoming.length == 1
              ? next.appointment.title
              : '${next.appointment.title} · +${upcoming.length - 1} ders daha',
        ),
        FilledButton.icon(
          onPressed: onPlanLesson,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Ders planla'),
          style: FilledButton.styleFrom(
            backgroundColor: _ink,
            foregroundColor: _onInk,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: _radius(15)),
          ),
        ),
        const SizedBox(height: 22),
        _SectionHeader(title: _t('member_detail.summary', 'Program özeti')),
        const SizedBox(height: 10),
        _DetailInfoCard(
          icon: Icons.fitness_center_rounded,
          title: 'Hedef',
          detail: member.plan,
        ),
        _DetailInfoCard(
          icon: Icons.monitor_weight_outlined,
          title: 'Son ölçüm',
          detail: latest == null
              ? 'Henüz ölçüm yok'
              : '${_formatNumber(latest.kg!)} kg · ${_shortDate(latest.date)}'
                    '${bmi == null ? '' : ' · VKİ ${_formatNumber(bmi)}'}',
        ),
        if (member.phone.isNotEmpty)
          _DetailInfoCard(
            icon: Icons.phone_outlined,
            title: 'Telefon',
            detail: member.phone,
          ),
      ],
    );
  }
}

class _MeasurementsTab extends StatelessWidget {
  const _MeasurementsTab({
    required this.measurements,
    this.onAddMeasurement,
    this.onDeleteMeasurement,
    this.photos,
  });

  /// Progress photos shown above the measurement history.
  final Widget? photos;

  /// Newest first.
  final List<_Measurement> measurements;

  /// Null hides adding and deleting (the member's read-only view).
  final VoidCallback? onAddMeasurement;
  final ValueChanged<_Measurement>? onDeleteMeasurement;

  /// The newest value of [key] recorded before [index], i.e. the previous
  /// value to compare with.
  double? _previous(String key, int index) {
    for (final measurement in measurements.skip(index + 1)) {
      if (measurement.values[key] case final value?) return value;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bmi = _bmiOf(measurements);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (onAddMeasurement != null)
          FilledButton.icon(
            onPressed: onAddMeasurement,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Ölçüm ekle'),
            style: FilledButton.styleFrom(
              backgroundColor: _ink,
              foregroundColor: _onInk,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: _radius(15)),
            ),
          ),
        if (bmi != null) ...[
          const SizedBox(height: 14),
          _InfoStrip(
            icon: Icons.calculate_outlined,
            text:
                'Vücut kitle indeksi (son kilo ve boydan): ${_formatNumber(bmi)}. '
                'Bilgi amaçlıdır, tanı yerine geçmez.',
          ),
        ],
        if (photos case final photos?) ...[const SizedBox(height: 20), photos],
        const SizedBox(height: 20),
        _SectionHeader(title: _t('measurements.history', 'Ölçüm geçmişi')),
        const SizedBox(height: 10),
        if (measurements.isEmpty)
          _DetailInfoCard(
            icon: Icons.monitor_weight_outlined,
            title: 'Henüz ölçüm yok',
            detail: onAddMeasurement == null
                ? 'Antrenörün ölçüm ekledikçe burada görünecek.'
                : 'Kilo, boy, çevre ölçüleri veya yağ oranıyla takibe başla.',
          )
        else
          for (final (index, measurement) in measurements.indexed)
            _MeasurementCard(
              measurement: measurement,
              previous: (key) => _previous(key, index),
              onDelete: onDeleteMeasurement == null
                  ? null
                  : () => onDeleteMeasurement!(measurement),
            ),
      ],
    );
  }
}

class _MeasurementCard extends StatelessWidget {
  const _MeasurementCard({
    required this.measurement,
    required this.previous,
    this.onDelete,
  });

  final _Measurement measurement;

  /// The previous recorded value of a field, for the change label.
  final double? Function(String key) previous;
  final VoidCallback? onDelete;

  static String _change(double difference) {
    if (difference.abs() < 0.05) return '±0';
    final sign = difference > 0 ? '+' : '−';
    return '$sign${_formatNumber(difference.abs())}';
  }

  @override
  Widget build(BuildContext context) {
    final fields = [
      for (final field in _shownMeasureFields)
        if (measurement.values[field.key] case final value?)
          (field: field, value: value),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(15, 8, 4, 14),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(17)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_note_rounded, color: _ink, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _longDate(measurement.date),
                  style: TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Ölçümü sil',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: _muted,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (:field, :value) in fields)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _canvas,
                    borderRadius: _radius(12),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${field.label} ',
                          style: TextStyle(color: _muted),
                        ),
                        TextSpan(
                          text: '${_formatNumber(value)} ${field.unit}',
                          style: TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (previous(field.key) case final before?)
                          TextSpan(
                            text: '  ${_change(value - before)}',
                            style: TextStyle(color: _muted),
                          ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TodayHero extends StatelessWidget {
  const _TodayHero({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _forest,
      borderRadius: _radius(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 164,
          child: Stack(
            children: [
              Positioned(
                right: -24,
                top: -34,
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 28,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 24,
                top: 20,
                child: Icon(Icons.bolt_rounded, color: _lime, size: 40),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: _radius(99),
                      ),
                      child: Text(
                        'BUGÜNÜN ÖZETİ',
                        style: TextStyle(
                          color: _lime,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFC7D0C8),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: _lime,
                          size: 16,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.tint,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surface,
      borderRadius: _radius(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 31,
                height: 31,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: _radius(10),
                ),
                child: Icon(icon, size: 17, color: _ink),
              ),
              const SizedBox(height: 11),
              Text(
                value,
                style: TextStyle(
                  color: _ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    this.exercises = const [],
    this.onDelete,
    this.onEdit,
    this.deleteLabel = 'Dersi sil',
    this.dimmed = false,
    this.label,
  });

  final String deleteLabel;
  final VoidCallback? onEdit;

  /// Shown before the title, e.g. "Yarın", when lessons of several days
  /// are listed together.
  final String? label;

  final _Appointment appointment;
  final List<_Exercise> exercises;
  final VoidCallback? onDelete;

  /// Shown faded when the lesson has already started or finished.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: Material(
        color: _surface,
        borderRadius: _radius(19),
        child: InkWell(
          onTap: () => _showAppointmentDetails(
            context,
            appointment,
            exercises: exercises,
            onDelete: onDelete,
            onEdit: onEdit,
            deleteLabel: deleteLabel,
          ),
          borderRadius: _radius(19),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 48,
                  decoration: BoxDecoration(
                    color: appointment.color,
                    borderRadius: _radius(8),
                  ),
                ),
                const SizedBox(width: 13),
                SizedBox(
                  width: 50,
                  child: Text(
                    appointment.time,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _Avatar(
                  name: appointment.memberName,
                  size: 38,
                  color: appointment.color.withValues(alpha: 0.2),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.memberName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        label == null
                            ? appointment.title
                            : '$label · ${appointment.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: _muted, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.date,
    required this.selected,
    required this.isToday,
    required this.hasLessons,
    required this.onTap,
    this.dayOff = false,
  });

  final DateTime date;
  final bool selected;
  final bool isToday;
  final bool hasLessons;

  /// Shown faded: the trainer does not work this weekday.
  final bool dayOff;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? _ink
          : dayOff
          ? _surface.withValues(alpha: 0.45)
          : _surface,
      shape: RoundedRectangleBorder(
        borderRadius: _radius(16),
        side: isToday && !selected
            ? BorderSide(color: _ink, width: 1.4)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              Text(
                _weekdayShort[date.weekday - 1],
                style: TextStyle(
                  color: selected ? _onInk.withValues(alpha: 0.7) : _muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${date.day}',
                style: TextStyle(
                  color: selected ? _accentOnInk : _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: !hasLessons
                      ? Colors.transparent
                      : selected
                      ? _accentOnInk
                      : _success,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyScheduleCard extends StatelessWidget {
  const _EmptyScheduleCard({required this.onAddAppointment});

  final VoidCallback onAddAppointment;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(20)),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: _canvas, shape: BoxShape.circle),
            child: Icon(Icons.event_available_rounded, color: _ink),
          ),
          const SizedBox(height: 11),
          Text(
            'Bu gün için ders yok',
            style: TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Yeni bir ders ekleyerek programını oluştur.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onAddAppointment,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Ders ekle'),
            style: FilledButton.styleFrom(
              backgroundColor: _lime,
              foregroundColor: _onAccent,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyMembersCard extends StatelessWidget {
  const _EmptyMembersCard({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(19)),
      child: Column(
        children: [
          Icon(Icons.person_search_rounded, color: _muted, size: 30),
          const SizedBox(height: 10),
          Text(
            message,
            style: TextStyle(
              color: _ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(foregroundColor: _ink),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _PillChoice extends StatelessWidget {
  const _PillChoice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.background,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Defaults to the canvas color.
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: _ink,
      backgroundColor: background ?? _canvas,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        color: selected ? _onInk : _ink,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// The member's own training plan: days, each with editable exercises.
class _WorkoutTab extends StatelessWidget {
  const _WorkoutTab({required this.studio, required this.member});

  final _Studio studio;
  final _Member member;

  Future<void> _addDay(BuildContext context) async {
    final title = await _showFormSheet<String>(
      context,
      _WorkoutDaySheet(
        existingTitles: member.workout.map((day) => day.title).toList(),
      ),
    );
    if (title == null || !context.mounted) return;
    final day = await _guard(
      context,
      () => studio.addWorkoutDay(member, title),
    );
    // A day is only useful with exercises, so continue straight to the first.
    if (day != null && context.mounted) await _editExercise(context, day);
  }

  Future<void> _editExercise(
    BuildContext context,
    _WorkoutDay day, [
    _Exercise? existing,
  ]) async {
    final draft = await _showFormSheet<_Exercise>(
      context,
      _ExerciseSheet(dayTitle: day.title, initial: existing),
    );
    if (draft == null || !context.mounted) return;
    await _guard(
      context,
      () => existing == null
          ? studio.addExercise(day, draft)
          : studio.replaceExercise(day, existing, draft),
    );
  }

  Future<void> _removeExercise(
    BuildContext context,
    _WorkoutDay day,
    _Exercise item,
  ) async {
    final removed = await _guard(context, () async {
      await studio.removeExercise(day, item);
      return true;
    });
    if (removed != true || !context.mounted) return;
    _showSnack(
      context,
      '${item.name} silindi.',
      onUndo: () => _guard(context, () => studio.addExercise(day, item)),
    );
  }

  Future<void> _renameDay(BuildContext context, _WorkoutDay day) async {
    final title = await _showFormSheet<String>(
      context,
      _WorkoutDaySheet(
        existingTitles: [
          for (final other in member.workout)
            if (other.id != day.id) other.title,
        ],
        initial: day.title,
        title: 'Günün adını değiştir',
        subtitle: 'Hareketler olduğu gibi kalır.',
        submitLabel: 'Kaydet',
      ),
    );
    if (title == null || title == day.title || !context.mounted) return;
    await _guard(context, () => studio.renameWorkoutDay(day, title));
  }

  /// Asks first: a removed day cannot be restored with its exercises.
  Future<void> _removeDay(BuildContext context, _WorkoutDay day) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${day.title} silinsin mi?'),
        content: Text(
          day.exercises.isEmpty
              ? 'Bu antrenman günü kaldırılır.'
              : 'Bu gün ve içindeki ${day.exercises.length} hareket '
                    'kalıcı olarak silinir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _danger),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _guard(context, () => studio.removeWorkoutDay(member, day));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (member.workout.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: _radius(19),
            ),
            child: Column(
              children: [
                Icon(Icons.fitness_center_rounded, color: _muted, size: 30),
                SizedBox(height: 10),
                Text(
                  'Henüz antrenman planı yok',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Bir gün ekle, sonra o günün hareketlerini, set ve '
                  'tekrarlarını gir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 13, height: 1.35),
                ),
              ],
            ),
          )
        else
          for (final day in member.workout)
            _WorkoutDayCard(
              day: day,
              onAddExercise: () => _editExercise(context, day),
              onEditExercise: (item) => _editExercise(context, day, item),
              onRemoveExercise: (item) => _removeExercise(context, day, item),
              onRemoveDay: () => _removeDay(context, day),
              onRenameDay: () => _renameDay(context, day),
              videoFor: _ui.feature('exercise_videos') ? studio.videoFor : null,
              onPlay: (video) => _playVideo(context, video, studio.videoSource),
            ),
        FilledButton.icon(
          onPressed: () => _addDay(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Antrenman günü ekle'),
          style: FilledButton.styleFrom(
            backgroundColor: _ink,
            foregroundColor: _onInk,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: _radius(15)),
          ),
        ),
      ],
    );
  }
}

class _WorkoutDayCard extends StatelessWidget {
  const _WorkoutDayCard({
    required this.day,
    this.onAddExercise,
    this.onEditExercise,
    this.onRemoveExercise,
    this.onRemoveDay,
    this.onRenameDay,
    this.videoFor,
    this.onPlay,
  });

  /// The library video for an exercise, if any; shown with a play button.
  final ApiVideo? Function(String exerciseName)? videoFor;
  final ValueChanged<ApiVideo>? onPlay;
  final VoidCallback? onRenameDay;
  final _WorkoutDay day;
  final VoidCallback? onAddExercise;
  final ValueChanged<_Exercise>? onEditExercise;
  final ValueChanged<_Exercise>? onRemoveExercise;
  final VoidCallback? onRemoveDay;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(19)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 10, 6, 6),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _lime,
                      borderRadius: _radius(11),
                    ),
                    child: Icon(
                      Icons.fitness_center_rounded,
                      color: _onAccent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          day.title,
                          style: TextStyle(
                            color: _ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          day.exercises.isEmpty
                              ? 'Hareket eklenmedi'
                              : '${day.exercises.length} hareket',
                          style: TextStyle(color: _muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (onRemoveDay != null || onRenameDay != null)
                    PopupMenuButton<void>(
                      tooltip: 'Gün işlemleri',
                      icon: Icon(Icons.more_horiz_rounded, color: _muted),
                      itemBuilder: (context) => [
                        if (onRenameDay case final rename?)
                          PopupMenuItem(
                            onTap: rename,
                            child: const Text('Adını değiştir'),
                          ),
                        if (onRemoveDay case final remove?)
                          PopupMenuItem(
                            onTap: remove,
                            child: Text(
                              'Günü sil',
                              style: TextStyle(color: _danger),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            for (final exercise in day.exercises) ...[
              Divider(height: 1, color: _line, indent: 15),
              InkWell(
                onTap: onEditExercise == null
                    ? null
                    : () => onEditExercise!(exercise),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(15, 8, 6, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              exercise.name,
                              style: TextStyle(
                                color: _ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              exercise.detail,
                              style: TextStyle(color: _muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if ((videoFor?.call(exercise.name), onPlay) case (
                        final video?,
                        final play?,
                      ))
                        IconButton(
                          onPressed: () => play(video),
                          tooltip: _t('videos.watch', 'Videoyu izle'),
                          icon: Icon(
                            Icons.play_circle_fill_rounded,
                            color: _ink,
                            size: 28,
                          ),
                        ),
                      if (onEditExercise != null)
                        IconButton(
                          onPressed: () => onEditExercise!(exercise),
                          tooltip: 'Hareketi düzenle',
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          color: _muted,
                        ),
                      if (onRemoveExercise != null)
                        IconButton(
                          onPressed: () => onRemoveExercise!(exercise),
                          tooltip: 'Hareketi sil',
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: _muted,
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (onAddExercise != null) ...[
              Divider(height: 1, color: _line),
              TextButton.icon(
                onPressed: onAddExercise,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Hareket ekle'),
                style: TextButton.styleFrom(
                  foregroundColor: _ink,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: const RoundedRectangleBorder(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The member's active diet plan: nutrition notes and days with meals.
class _NutritionTab extends StatelessWidget {
  const _NutritionTab({required this.studio, required this.member});

  final _Studio studio;
  final _Member member;

  Future<void> _editNotes(BuildContext context) async {
    final notes = await _showFormSheet<String>(
      context,
      _NutritionNotesSheet(initial: member.nutritionNotes),
    );
    if (notes == null || !context.mounted) return;
    await _guard(context, () => studio.setNutritionNotes(member, notes));
  }

  Future<void> _addDay(BuildContext context) async {
    final title = await _showFormSheet<String>(
      context,
      _WorkoutDaySheet(
        existingTitles: member.diet.map((day) => day.title).toList(),
        title: 'Beslenme günü ekle',
        subtitle: 'Günü adlandır, ardından öğünlerini ekle.',
        hint: 'Örn. Her gün',
        suggestions: _dietDaySuggestions,
      ),
    );
    if (title == null || !context.mounted) return;
    final day = await _guard(context, () => studio.addDietDay(member, title));
    // A day is only useful with meals, so continue straight to the first.
    if (day != null && context.mounted) await _editMeal(context, day);
  }

  Future<void> _editMeal(
    BuildContext context,
    _DietDay day, [
    _Meal? existing,
  ]) async {
    final draft = await _showFormSheet<_Meal>(
      context,
      _MealSheet(dayTitle: day.title, initial: existing),
    );
    if (draft == null || !context.mounted) return;
    await _guard(
      context,
      () => existing == null
          ? studio.addMeal(day, draft)
          : studio.replaceMeal(day, existing, draft),
    );
  }

  Future<void> _removeMeal(
    BuildContext context,
    _DietDay day,
    _Meal meal,
  ) async {
    final removed = await _guard(context, () async {
      await studio.removeMeal(day, meal);
      return true;
    });
    if (removed != true || !context.mounted) return;
    _showSnack(
      context,
      '${meal.title} silindi.',
      onUndo: () => _guard(context, () => studio.addMeal(day, meal)),
    );
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
    Color? color,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: color ?? _danger),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// Asks first: a removed day cannot be restored with its meals.
  Future<void> _removeDay(BuildContext context, _DietDay day) async {
    final confirmed = await _confirm(
      context,
      title: '${day.title} silinsin mi?',
      message: day.meals.isEmpty
          ? 'Bu beslenme günü kaldırılır.'
          : 'Bu gün ve içindeki ${day.meals.length} öğün kalıcı olarak '
                'silinir.',
      action: 'Sil',
    );
    if (!confirmed || !context.mounted) return;
    await _guard(context, () => studio.removeDietDay(member, day));
  }

  Future<void> _startNewPlan(BuildContext context) async {
    final confirmed = await _confirm(
      context,
      title: 'Yeni plan başlatılsın mı?',
      message:
          'Mevcut plan silinmez, geçmişe taşınır ve bu sekme boş bir planla '
          'başlar. Geçmiş planlar şimdilik uygulamada görüntülenemiyor.',
      action: 'Yeni plan başlat',
      color: _ink,
    );
    if (!confirmed || !context.mounted) return;
    await _guard(context, () => studio.startNewDietPlan(member));
  }

  @override
  Widget build(BuildContext context) {
    final hasNotes = member.nutritionNotes.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Material(
          color: hasNotes ? _tintOrange : _surface,
          borderRadius: _radius(17),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _editNotes(context),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.health_and_safety_outlined, color: _ink, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Alerji ve beslenme notları',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hasNotes
                              ? member.nutritionNotes
                              : 'Not yok. Eklemek için dokun.',
                          style: TextStyle(
                            color: hasNotes ? _ink : _muted,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.edit_outlined, color: _muted, size: 18),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (member.diet.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: _radius(19),
            ),
            child: Column(
              children: [
                Icon(Icons.restaurant_menu_rounded, color: _muted, size: 30),
                SizedBox(height: 10),
                Text(
                  'Henüz beslenme planı yok',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Bir gün ekle (ör. "Her gün"), sonra o günün öğünlerini gir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 13, height: 1.35),
                ),
              ],
            ),
          )
        else
          for (final day in member.diet)
            _DietDayCard(
              day: day,
              onAddMeal: () => _editMeal(context, day),
              onEditMeal: (meal) => _editMeal(context, day, meal),
              onRemoveMeal: (meal) => _removeMeal(context, day, meal),
              onRemoveDay: () => _removeDay(context, day),
            ),
        FilledButton.icon(
          onPressed: () => _addDay(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Beslenme günü ekle'),
          style: FilledButton.styleFrom(
            backgroundColor: _ink,
            foregroundColor: _onInk,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: _radius(15)),
          ),
        ),
        if (member.diet.isNotEmpty) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => _startNewPlan(context),
            icon: const Icon(Icons.restart_alt_rounded, size: 19),
            label: const Text('Yeni plan başlat'),
            style: TextButton.styleFrom(foregroundColor: _ink),
          ),
        ],
        if (member.archivedDietPlans > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(
              child: Text(
                'Geçmişte ${member.archivedDietPlans} plan saklanıyor.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}

class _DietDayCard extends StatelessWidget {
  const _DietDayCard({
    required this.day,
    this.onAddMeal,
    this.onEditMeal,
    this.onRemoveMeal,
    this.onRemoveDay,
  });

  final _DietDay day;
  final VoidCallback? onAddMeal;
  final ValueChanged<_Meal>? onEditMeal;
  final ValueChanged<_Meal>? onRemoveMeal;
  final VoidCallback? onRemoveDay;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(19)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 10, 6, 6),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _lime,
                      borderRadius: _radius(11),
                    ),
                    child: Icon(
                      Icons.restaurant_menu_rounded,
                      color: _onAccent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          day.title,
                          style: TextStyle(
                            color: _ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          day.meals.isEmpty
                              ? 'Öğün eklenmedi'
                              : '${day.meals.length} öğün',
                          style: TextStyle(color: _muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (onRemoveDay != null)
                    IconButton(
                      onPressed: onRemoveDay,
                      tooltip: 'Günü sil',
                      icon: const Icon(Icons.delete_outline_rounded),
                      color: _muted,
                    ),
                ],
              ),
            ),
            for (final meal in day.meals) ...[
              Divider(height: 1, color: _line, indent: 15),
              InkWell(
                onTap: onEditMeal == null ? null : () => onEditMeal!(meal),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(15, 8, 6, 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: Text(
                          meal.time ?? '—',
                          style: TextStyle(
                            color: _muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              meal.title,
                              style: TextStyle(
                                color: _ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (meal.description.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                meal.description,
                                style: TextStyle(
                                  color: _muted,
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (onRemoveMeal != null)
                        IconButton(
                          onPressed: () => onRemoveMeal!(meal),
                          tooltip: 'Öğünü sil',
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: _muted,
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (onAddMeal != null) ...[
              Divider(height: 1, color: _line),
              TextButton.icon(
                onPressed: onAddMeal,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Öğün ekle'),
                style: TextButton.styleFrom(
                  foregroundColor: _ink,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: const RoundedRectangleBorder(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({
    required this.item,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  final _AgendaItem item;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final details = [?item.time, if (item.note.isNotEmpty) item.note];

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        child: Row(
          children: [
            Checkbox(
              value: item.done,
              onChanged: (_) => onToggle(),
              activeColor: _ink,
              shape: RoundedRectangleBorder(borderRadius: _radius(5)),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        color: item.done ? _muted : _ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: item.done
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        details.join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            IconButton(
              onPressed: onDelete,
              tooltip: 'Sil',
              icon: const Icon(Icons.close_rounded, size: 20),
              color: _muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestsBanner extends StatelessWidget {
  const _RequestsBanner({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surface,
      borderRadius: _radius(18),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: _lime,
          foregroundColor: _onAccent,
          child: Text(
            '$count',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        title: Text(
          count == 1 ? 'Yeni ders talebi' : '$count ders talebi bekliyor',
          style: TextStyle(
            color: _ink,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'Onaylamak veya reddetmek için dokun',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: _muted),
      ),
    );
  }
}

/// The month of [selectedDay] as a Monday-first calendar; every day shows
/// how many lessons it has.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.studio,
    required this.selectedDay,
    required this.today,
    required this.onSelectDay,
  });

  final _Studio studio;
  final DateTime selectedDay;
  final DateTime today;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(selectedDay.year, selectedDay.month);
    final days = DateTime(selectedDay.year, selectedDay.month + 1, 0).day;
    final leading = first.weekday - 1;
    final cells = ((leading + days) / 7).ceil() * 7;
    final hoursSet = studio.workingHours.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(20)),
      child: Column(
        children: [
          Row(
            children: [
              for (final name in _weekdayShort)
                Expanded(
                  child: Center(
                    child: Text(
                      name,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < cells ~/ 7; row++)
            Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: switch (row * 7 + column - leading + 1) {
                      final date when date < 1 || date > days => const SizedBox(
                        height: 50,
                      ),
                      final date => _MonthDay(
                        date: DateTime(first.year, first.month, date),
                        lessons: studio
                            .appointmentsOn(
                              DateTime(first.year, first.month, date),
                            )
                            .length,
                        selected:
                            DateTime(first.year, first.month, date) ==
                            selectedDay,
                        isToday:
                            DateTime(first.year, first.month, date) == today,
                        dayOff:
                            hoursSet &&
                            studio.hoursOn(
                                  DateTime(first.year, first.month, date),
                                ) ==
                                null,
                        onTap: () => onSelectDay(
                          DateTime(first.year, first.month, date),
                        ),
                      ),
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MonthDay extends StatelessWidget {
  const _MonthDay({
    required this.date,
    required this.lessons,
    required this.selected,
    required this.isToday,
    required this.dayOff,
    required this.onTap,
  });

  final DateTime date;
  final int lessons;
  final bool selected;
  final bool isToday;
  final bool dayOff;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: selected ? _ink : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: _radius(12),
          side: isToday && !selected
              ? BorderSide(color: _ink, width: 1.4)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${date.day}',
                  semanticsLabel:
                      '${_longDate(date)}, ${lessons == 0 ? 'ders yok' : '$lessons ders'}',
                  style: TextStyle(
                    color: selected
                        ? _accentOnInk
                        : dayOff
                        ? _muted
                        : _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                if (lessons == 0)
                  const SizedBox(height: 14)
                else
                  Container(
                    height: 14,
                    constraints: const BoxConstraints(minWidth: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: selected ? _accentOnInk : _success,
                      borderRadius: _radius(7),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$lessons',
                      style: TextStyle(
                        color: selected ? _ink : Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _ignoreRemoteAction(RemoteAction action) {}
