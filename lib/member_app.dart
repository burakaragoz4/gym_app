part of 'trainer_app.dart';

/// The app a signed-in member sees: only their own lessons, plans and
/// measurements. Everything is read-only except their nutrition notes.
class MemberApp extends StatefulWidget {
  const MemberApp({
    super.key,
    required this.api,
    required this.account,
    this.initialTab = 0,
  });

  final MemberApi api;
  final SignedInAccount account;

  /// Tab shown first (0 = home). Used for App Store screenshots.
  final int initialTab;

  @override
  State<MemberApp> createState() => _MemberAppState();
}

class _MemberAppState extends State<MemberApp> with WidgetsBindingObserver {
  /// Lessons are fetched this far ahead.
  static const _lessonWindow = Duration(days: 28);

  _Member? _member;
  List<_Appointment> _lessons = const [];
  List<ApiLessonRequest> _requests = const [];

  /// Null while unknown (an older server without requests).
  List<int>? _durations;
  String? _trainerName;

  /// The trainer's exercise videos, matched to exercises by name.
  List<ApiVideo> _videos = const [];

  ApiVideo? _videoFor(String name) {
    final key = ApiVideo.key(name);
    for (final video in _videos) {
      if (ApiVideo.key(video.name) == key) return video;
    }
    return null;
  }

  bool _loading = true;
  String? _error;
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PushRegistration.tapped.addListener(_onNotificationTap);
    _load().then((_) => _onNotificationTap());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PushRegistration.tapped.removeListener(_onNotificationTap);
    super.dispose();
  }

  /// A lesson notification shows the home page with fresh lessons.
  void _onNotificationTap() {
    if (PushRegistration.tapped.value != 'lessons') return;
    if (!mounted || _loading) return;
    PushRegistration.tapped.value = null;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _tab = 0);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // An answer or a new lesson may have arrived while away.
    if (state == AppLifecycleState.resumed && !_loading) _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      if (_member == null) _loading = true;
    });
    try {
      final today = _dateOnly(DateTime.now());
      final (me, lessons) = await (
        widget.api.me(),
        widget.api.myLessons(today, today.add(_lessonWindow)),
      ).wait;
      if (!mounted) return;
      setState(() {
        _member = _Member.fromApi(me);
        _lessons = lessons.map(_Appointment.fromApi).toList();
      });
    } on ParallelWaitError<
      (ApiMember?, List<ApiLesson>?),
      (AsyncError?, AsyncError?)
    > catch (error) {
      final cause = error.errors.$1?.error ?? error.errors.$2?.error;
      if (mounted) {
        setState(() {
          _error = cause is ApiException
              ? cause.message
              : 'Beklenmeyen bir hata oluştu.';
        });
      }
    }
    await (_loadRequests(), _loadVideos()).wait;
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadVideos() async {
    try {
      final videos = await widget.api.exerciseVideos();
      if (mounted) setState(() => _videos = videos);
    } on Object {
      // Videos are optional; the plan shows without them.
    }
  }

  Future<void> _loadRequests() async {
    try {
      final (requests, durations, trainer) = await (
        widget.api.myLessonRequests(),
        widget.api.lessonDurations(),
        widget.api.trainerName(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _durations = durations;
        _trainerName = trainer == 'Antrenör' ? null : trainer;
      });
    } on Object {
      // Requests are optional; the rest of the app works without them.
    }
  }

  /// What a tapped content block from the panel asks for.
  void _runRemoteAction(RemoteAction action) {
    switch (action) {
      case RemoteUrlAction(:final url):
        _openRemoteUrl(context, url);
      case RemoteTabAction(:final tab):
        final index = const {
          'home': 0,
          'workout': 1,
          'diet': 2,
          'measurements': 3,
          'profile': 4,
        }[tab];
        if (index != null) setState(() => _tab = index);
      case RemoteRequestLessonAction():
        if (_durations != null && _ui.feature('lesson_requests')) {
          _requestLesson();
        }
    }
  }

  Future<void> _requestLesson() async {
    final durations = _durations;
    if (durations == null || durations.isEmpty) return;
    final draft = await _showFormSheet<_LessonRequestDraft>(
      context,
      _LessonRequestSheet(durations: durations),
    );
    if (draft == null || !mounted) return;
    final sent = await _guard(context, () async {
      await widget.api.requestLesson(
        startsAt: draft.startsAt,
        durationMinutes: draft.minutes,
        note: draft.note,
      );
      return true;
    });
    if (sent == true && mounted) {
      await _loadRequests();
      if (mounted) {
        _showSnack(context, 'Talebin antrenörüne gönderildi.');
      }
    }
  }

  Future<void> _cancelLesson(_Appointment lesson) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ders iptal edilsin mi?'),
        content: Text(
          '${_relativeDay(lesson.day)} ${lesson.time} dersin iptal edilecek '
          've antrenörüne bildirilecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _danger),
            child: const Text('İptal et'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final done = await _guard(context, () async {
      await widget.api.cancelMyLesson(lesson.id);
      return true;
    });
    if (done == true && mounted) {
      await _load();
      if (mounted) _showSnack(context, 'Dersin iptal edildi.');
    }
  }

  Future<void> _withdraw(ApiLessonRequest request) async {
    final done = await _guard(context, () async {
      await widget.api.withdrawLessonRequest(request.id);
      return true;
    });
    if (done == true && mounted) {
      await _loadRequests();
      if (mounted) _showSnack(context, 'Talebin geri çekildi.');
    }
  }

  Future<void> _editNotes() async {
    final member = _member;
    if (member == null) return;
    final notes = await _showFormSheet<String>(
      context,
      _NutritionNotesSheet(initial: member.nutritionNotes),
    );
    if (notes == null || !mounted) return;
    final saved = await _guard(context, () async {
      await widget.api.setMyNutritionNotes(notes);
      return true;
    });
    if (saved == true && mounted) {
      setState(() => member.nutritionNotes = notes);
      _showSnack(context, 'Notların kaydedildi.');
    }
  }

  List<_Exercise> _exercisesFor(_Appointment lesson) {
    for (final day in _member?.workout ?? const <_WorkoutDay>[]) {
      if (day.id == lesson.workoutDayId) return day.exercises;
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final member = _member;
    if (_loading) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator(color: _ink)),
      );
    }
    if (member == null) {
      return _LoadErrorScreen(
        message: _error ?? 'Veriler yüklenemedi.',
        onRetry: _load,
        onSignOut: widget.account.signOut,
      );
    }

    final pages = [
      _MemberHome(
        member: member,
        lessons: _lessons,
        requests: _requests,
        onRequest: _durations == null || !_ui.feature('lesson_requests')
            ? null
            : _requestLesson,
        onRemoteAction: _runRemoteAction,
        onWithdraw: _withdraw,
        onCancelLesson: _cancelLesson,
        exercisesFor: _exercisesFor,
        onOpenTab: (tab) => setState(() => _tab = tab),
      ),
      _MemberPlanPage(
        title: 'Antrenmanım',
        emptyIcon: Icons.fitness_center_rounded,
        emptyText: 'Antrenörün henüz bir antrenman planı atamadı.',
        children: [
          for (final day in member.workout)
            _WorkoutDayCard(
              day: day,
              videoFor: _ui.feature('exercise_videos') ? _videoFor : null,
              onPlay: (video) =>
                  _playVideo(context, video, widget.api.videoSource),
            ),
        ],
      ),
      _MemberPlanPage(
        title: 'Beslenmem',
        emptyIcon: Icons.restaurant_menu_rounded,
        emptyText: 'Antrenörün henüz bir beslenme planı atamadı.',
        header: _ui.feature('member_nutrition_notes')
            ? _NotesCard(notes: member.nutritionNotes, onTap: _editNotes)
            : null,
        children: [for (final day in member.diet) _DietDayCard(day: day)],
      ),
      _MeasurementsTab(
        measurements: member.measurements,
        photos: !_ui.feature('progress_photos')
            ? null
            : _ProgressPhotos(
                load: widget.api.myPhotos,
                image: widget.api.myPhotoImage,
              ),
      ),
      _MemberProfile(
        member: member,
        account: widget.account,
        trainerName: _trainerName,
        api: widget.api,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: _ink,
          onRefresh: _load,
          child: IndexedStack(index: _tab, children: pages),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (tab) => setState(() => _tab = tab),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: _t('member.nav.home', 'Ana sayfa'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.fitness_center_outlined),
            selectedIcon: const Icon(Icons.fitness_center_rounded),
            label: _t('member.nav.workout', 'Antrenman'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.restaurant_menu_outlined),
            selectedIcon: const Icon(Icons.restaurant_menu_rounded),
            label: _t('member.nav.diet', 'Beslenme'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.monitor_weight_outlined),
            selectedIcon: const Icon(Icons.monitor_weight_rounded),
            label: _t('member.nav.measurements', 'Ölçümler'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: _t('member.nav.profile', 'Profil'),
          ),
        ],
      ),
    );
  }
}

/// Member home sections in their built-in order; the panel may reorder or
/// hide them.
const _memberHomeSections = [
  'blocks_top',
  'hero',
  'quick_actions',
  'lessons',
  'last_measurement',
  'blocks_bottom',
];

const _memberQuickActions = ['request', 'workout', 'diet', 'measurements'];

class _MemberHome extends StatelessWidget {
  const _MemberHome({
    required this.member,
    required this.lessons,
    required this.requests,
    required this.onRequest,
    required this.onWithdraw,
    required this.onCancelLesson,
    required this.exercisesFor,
    required this.onOpenTab,
    this.onRemoteAction = _ignoreRemoteAction,
  });

  final ValueChanged<RemoteAction> onRemoteAction;
  final _Member member;
  final List<_Appointment> lessons;
  final List<ApiLessonRequest> requests;

  /// Null when the server cannot take requests.
  final VoidCallback? onRequest;
  final ValueChanged<ApiLessonRequest> onWithdraw;
  final ValueChanged<_Appointment> onCancelLesson;
  final List<_Exercise> Function(_Appointment) exercisesFor;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming = lessons
        .where((lesson) => !lesson.startsAt.isBefore(now))
        .toList();
    final next = upcoming.firstOrNull;
    final latest = member.measurements
        .where((measurement) => measurement.kg != null)
        .firstOrNull;
    final greeting = switch (now.hour) {
      < 12 => 'Günaydın',
      < 18 => 'İyi günler',
      _ => 'İyi akşamlar',
    };

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const _BrandHeader(),
        const SizedBox(height: 28),
        Text(
          '$greeting 👋',
          style: TextStyle(
            color: _muted,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Merhaba ${member.name.split(' ').first}',
          style: _screenTitleStyle(context),
        ),
        const SizedBox(height: 5),
        Text(_longDate(now), style: TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(height: 22),
        for (final section in _ui.order('member_home', _memberHomeSections))
          ...switch (section) {
            'blocks_top' => [
              _RemoteBlocks(
                slot: 'home_top',
                role: 'member',
                onAction: onRemoteAction,
                spacing: 22,
              ),
            ],
            'hero' => [
              _TodayHero(
                title: next == null
                    ? _t('member.home.hero.empty_title', 'Planlanmış ders yok')
                    : '${_relativeDay(next.day)} · ${next.time}',
                subtitle: next == null
                    ? (onRequest == null
                          ? _t(
                              'member.home.hero.empty_subtitle',
                              'Antrenörün ders planladığında burada görünecek',
                            )
                          : _t(
                              'member.home.hero.request_subtitle',
                              'Ders istemek için dokun',
                            ))
                    : next.title,
                onTap: () {
                  if (next == null) {
                    onRequest?.call();
                  } else {
                    _showAppointmentDetails(
                      context,
                      next,
                      exercises: exercisesFor(next),
                    );
                  }
                },
              ),
              const SizedBox(height: 25),
            ],
            'quick_actions' => [
              _SectionHeader(
                title: _t('member.home.quick.title', 'Kısayollar'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final (index, action) in [
                    for (final action in _ui.order(
                      'member_quick_actions',
                      _memberQuickActions,
                    ))
                      if (action != 'request' || onRequest != null) action,
                  ].indexed) ...[
                    if (index > 0) const SizedBox(width: 10),
                    Expanded(
                      child: switch (action) {
                        'request' => _QuickAction(
                          icon: Icons.event_available_rounded,
                          label: _t('member.home.quick.request', 'Ders iste'),
                          onTap: onRequest!,
                        ),
                        'workout' => _QuickAction(
                          icon: Icons.fitness_center_rounded,
                          label: _t('member.home.quick.workout', 'Antrenman'),
                          onTap: () => onOpenTab(1),
                        ),
                        'diet' => _QuickAction(
                          icon: Icons.restaurant_menu_rounded,
                          label: _t('member.home.quick.diet', 'Beslenme'),
                          onTap: () => onOpenTab(2),
                        ),
                        _ => _QuickAction(
                          icon: Icons.monitor_weight_outlined,
                          label: _t(
                            'member.home.quick.measurements',
                            'Ölçümler',
                          ),
                          onTap: () => onOpenTab(3),
                        ),
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 25),
            ],
            'lessons' => [
              _SectionHeader(
                title: _t('member.home.lessons.title', 'Yaklaşan dersler'),
                actionLabel: onRequest == null
                    ? null
                    : _t('member.home.lessons.request', '+ Ders iste'),
                onAction: onRequest,
              ),
              const SizedBox(height: 12),
              for (final request in requests)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _LessonRequestCard(
                    request: request,
                    onWithdraw: () => onWithdraw(request),
                  ),
                ),
              if (upcoming.isEmpty)
                _DetailInfoCard(
                  icon: Icons.event_available_rounded,
                  title: _t(
                    'member.home.lessons.empty_title',
                    'Yaklaşan ders yok',
                  ),
                  detail: _t(
                    'member.home.lessons.empty_detail',
                    'Önümüzdeki 4 haftada planlanmış dersin bulunmuyor.',
                  ),
                )
              else
                for (final lesson in upcoming.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AppointmentCard(
                      appointment: lesson,
                      exercises: exercisesFor(lesson),
                      label: _relativeDay(lesson.day),
                      // Early enough to cancel without asking the trainer.
                      onDelete:
                          _ui.feature('member_cancel') &&
                              lesson.startsAt.isAfter(
                                now.add(memberCancelNotice),
                              )
                          ? () => onCancelLesson(lesson)
                          : null,
                      deleteLabel: _t('member.lesson.cancel', 'Dersi iptal et'),
                    ),
                  ),
              const SizedBox(height: 15),
            ],
            'last_measurement' => [
              _SectionHeader(
                title: _t('member.home.measurement.title', 'Son ölçüm'),
              ),
              const SizedBox(height: 12),
              _DetailInfoCard(
                icon: Icons.monitor_weight_outlined,
                title: latest == null
                    ? _t(
                        'member.home.measurement.empty_title',
                        'Henüz ölçüm yok',
                      )
                    : '${_formatNumber(latest.kg!)} kg',
                detail: latest == null
                    ? _t(
                        'member.home.measurement.empty_detail',
                        'Antrenörün ölçüm ekledikçe burada görünecek.',
                      )
                    : _longDate(latest.date),
              ),
              const SizedBox(height: 15),
            ],
            'blocks_bottom' => [
              _RemoteBlocks(
                slot: 'home_bottom',
                role: 'member',
                onAction: onRemoteAction,
              ),
            ],
            _ => const <Widget>[],
          },
      ],
    );
  }
}

/// A read-only list of plan days with a friendly empty state.
class _MemberPlanPage extends StatelessWidget {
  const _MemberPlanPage({
    required this.title,
    required this.emptyIcon,
    required this.emptyText,
    required this.children,
    this.header,
  });

  final String title;
  final IconData emptyIcon;
  final String emptyText;
  final List<Widget> children;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Text(title, style: _screenTitleStyle(context)),
        const SizedBox(height: 18),
        if (header case final header?) ...[header, const SizedBox(height: 14)],
        if (children.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: _radius(19),
            ),
            child: Column(
              children: [
                Icon(emptyIcon, color: _muted, size: 30),
                const SizedBox(height: 10),
                Text(
                  emptyText,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 14, height: 1.35),
                ),
              ],
            ),
          )
        else
          ...children,
      ],
    );
  }
}

class _NotesCard extends StatelessWidget {
  const _NotesCard({required this.notes, required this.onTap});

  final String notes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasNotes = notes.isNotEmpty;
    return Material(
      color: hasNotes ? _tintOrange : _surface,
      borderRadius: _radius(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                      'Alerji ve beslenme notlarım',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasNotes
                          ? notes
                          : 'Alerjin ya da hassasiyetin varsa ekle; '
                                'antrenörün planı hazırlarken görür.',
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
    );
  }
}

class _MemberProfile extends StatelessWidget {
  const _MemberProfile({
    required this.member,
    required this.account,
    this.trainerName,
    this.api,
  });

  /// For settings that live on the server; null hides them.
  final MemberApi? api;
  final _Member member;
  final SignedInAccount account;

  /// Null until the trainer has set a name.
  final String? trainerName;

  Future<void> _deleteAccount(BuildContext context) async {
    final delete = account.deleteAccount;
    if (delete == null) return;
    final deleted = await showDialog<bool>(
      context: context,
      builder: (context) => _DeleteAccountDialog(delete: delete),
    );
    if (deleted == true && context.mounted) {
      _showSnack(context, 'Hesabın ve tüm verilerin silindi.');
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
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

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Text(
          _t('member.profile.title', 'Profil'),
          style: _screenTitleStyle(context),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: _surface, borderRadius: _radius(22)),
          child: Row(
            children: [
              _Avatar(name: member.name, size: 54, color: _lime),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      account.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (trainerName case final trainerName?) ...[
          const SizedBox(height: 10),
          _SettingsTile(
            icon: Icons.sports_rounded,
            title: 'Antrenörün',
            subtitle: trainerName,
          ),
        ],
        const SizedBox(height: 12),
        _DetailInfoCard(
          icon: Icons.flag_outlined,
          title: 'Hedefim',
          detail: member.plan,
        ),
        if (api case final api?)
          _SettingsTile(
            icon: Icons.notifications_none_rounded,
            title: 'Bildirim tercihleri',
            subtitle: 'Ders değişiklikleri ve hatırlatmalar',
            onTap: () => _showNotificationPrefs(
              context,
              load: api.notificationPrefs,
              save: api.setNotificationPrefs,
              trainer: false,
            ),
          ),
        _SettingsTile(
          icon: Icons.palette_outlined,
          title: 'Görünüm',
          subtitle: _appearanceLabel(context),
          onTap: () => _showAppearancePicker(context),
        ),
        const _AppLockTile(),
        const _SupportTile(),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _confirmSignOut(context),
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
        if (account.deleteAccount != null) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _deleteAccount(context),
            style: TextButton.styleFrom(foregroundColor: _danger),
            child: const Text('Hesabımı sil'),
          ),
        ],
      ],
    );
  }
}

/// Explains what deleting removes and asks for the password before doing it.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.delete});

  final Future<void> Function(String password) delete;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_controller.text.isEmpty) {
      setState(() => _error = 'Şifreni gir.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.delete(_controller.text);
      if (mounted) Navigator.of(context).pop(true);
      return;
    } on FirebaseAuthException catch (error) {
      _error = _authErrorMessage(error);
    } on ApiException catch (error) {
      _error = error.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hesabın silinsin mi?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hesabın ve sana ait tüm veriler (antrenman ve beslenme '
            'planların, ölçümlerin, derslerin, notların) kalıcı olarak '
            'silinir. Bu işlem geri alınamaz.',
            style: TextStyle(color: _ink, fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Onay için şifren'),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 10),
            Text(
              error,
              style: TextStyle(
                color: _danger,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _busy ? null : _delete,
          style: FilledButton.styleFrom(backgroundColor: _danger),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Kalıcı olarak sil'),
        ),
      ],
    );
  }
}

/// What the member asks for.
typedef _LessonRequestDraft = ({DateTime startsAt, int minutes, String note});

class _LessonRequestCard extends StatelessWidget {
  const _LessonRequestCard({required this.request, required this.onWithdraw});

  final ApiLessonRequest request;
  final VoidCallback onWithdraw;

  @override
  Widget build(BuildContext context) {
    final pending = request.status == 'requested';
    final day = _dateOnly(request.startsAt);
    final time = _timeLabel(TimeOfDay.fromDateTime(request.startsAt));
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: _radius(18),
        border: Border.all(color: pending ? _line : _danger.withAlpha(90)),
      ),
      child: Row(
        children: [
          Icon(
            pending ? Icons.hourglass_top_rounded : Icons.event_busy_rounded,
            color: pending ? _warning : _danger,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_relativeDay(day)} · $time · ${request.minutes} dk',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  pending
                      ? 'Talep · antrenörünün onayını bekliyor'
                      : 'Antrenörün bu saatte uygun değil',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (pending)
            IconButton(
              onPressed: onWithdraw,
              tooltip: 'Talebi geri çek',
              icon: Icon(Icons.close_rounded, color: _muted),
            ),
        ],
      ),
    );
  }
}

class _LessonRequestSheet extends StatefulWidget {
  const _LessonRequestSheet({required this.durations});

  final List<int> durations;

  @override
  State<_LessonRequestSheet> createState() => _LessonRequestSheetState();
}

class _LessonRequestSheetState extends State<_LessonRequestSheet> {
  static const _days = 14;

  final _note = TextEditingController();
  late DateTime _day = _dateOnly(DateTime.now());
  TimeOfDay _time = const TimeOfDay(hour: 18, minute: 0);
  late int _minutes = widget.durations.contains(60)
      ? 60
      : widget.durations.first;

  DateTime get _startsAt =>
      DateTime(_day.year, _day.month, _day.day, _time.hour, _time.minute);

  bool get _inFuture => _startsAt.isAfter(DateTime.now());

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _time = picked);
  }

  @override
  Widget build(BuildContext context) {
    final today = _dateOnly(DateTime.now());
    return _FormSheet(
      title: 'Ders iste',
      subtitle: 'Antrenörün onaylayınca takvimine eklenir.',
      submitLabel: 'Talep gönder',
      onSubmit: _inFuture
          ? () => Navigator.of(context).pop<_LessonRequestDraft>((
              startsAt: _startsAt,
              minutes: _minutes,
              note: _note.text.trim(),
            ))
          : null,
      children: [
        const _FieldLabel('Gün'),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _days,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final day = today.add(Duration(days: index));
              return _PillChoice(
                label: index < 2
                    ? _relativeDay(day)
                    : '${_weekdayShort[day.weekday - 1]} ${day.day}',
                selected: day == _day,
                onTap: () => setState(() => _day = day),
              );
            },
          ),
        ),
        const _FieldLabel('Saat'),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _pickTime,
            icon: const Icon(Icons.schedule_rounded),
            label: Text(_timeLabel(_time)),
            style: OutlinedButton.styleFrom(
              foregroundColor: _ink,
              side: BorderSide(color: _line),
            ),
          ),
        ),
        if (!_inFuture)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Bu saat geçti, ileri bir saat seç.',
              style: TextStyle(color: _danger, fontSize: 12),
            ),
          ),
        const _FieldLabel('Süre'),
        Wrap(
          spacing: 8,
          children: [
            for (final minutes in widget.durations)
              _PillChoice(
                label: '$minutes dk',
                selected: minutes == _minutes,
                onTap: () => setState(() => _minutes = minutes),
              ),
          ],
        ),
        const _FieldLabel('Not (isteğe bağlı)'),
        TextField(
          controller: _note,
          maxLength: 500,
          maxLines: 2,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            hintText: 'Örn. bacak çalışmak istiyorum',
          ),
        ),
      ],
    );
  }
}
