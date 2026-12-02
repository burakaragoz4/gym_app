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

class _MemberAppState extends State<MemberApp> {
  /// Lessons are fetched this far ahead.
  static const _lessonWindow = Duration(days: 28);

  _Member? _member;
  List<_Appointment> _lessons = const [];
  bool _loading = true;
  String? _error;
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    _load();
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
    if (mounted) setState(() => _loading = false);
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
        exercisesFor: _exercisesFor,
        onOpenTab: (tab) => setState(() => _tab = tab),
      ),
      _MemberPlanPage(
        title: 'Antrenmanım',
        emptyIcon: Icons.fitness_center_rounded,
        emptyText: 'Antrenörün henüz bir antrenman planı atamadı.',
        children: [for (final day in member.workout) _WorkoutDayCard(day: day)],
      ),
      _MemberPlanPage(
        title: 'Beslenmem',
        emptyIcon: Icons.restaurant_menu_rounded,
        emptyText: 'Antrenörün henüz bir beslenme planı atamadı.',
        header: _NotesCard(notes: member.nutritionNotes, onTap: _editNotes),
        children: [for (final day in member.diet) _DietDayCard(day: day)],
      ),
      _MeasurementsTab(measurements: member.measurements),
      _MemberProfile(member: member, account: widget.account),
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
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Ana sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center_rounded),
            label: 'Antrenman',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu_rounded),
            label: 'Beslenme',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_weight_outlined),
            selectedIcon: Icon(Icons.monitor_weight_rounded),
            label: 'Ölçümler',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _MemberHome extends StatelessWidget {
  const _MemberHome({
    required this.member,
    required this.lessons,
    required this.exercisesFor,
    required this.onOpenTab,
  });

  final _Member member;
  final List<_Appointment> lessons;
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
        _TodayHero(
          title: next == null
              ? 'Planlanmış ders yok'
              : '${_relativeDay(next.day)} · ${next.time}',
          subtitle: next == null
              ? 'Antrenörün ders planladığında burada görünecek'
              : next.title,
          onTap: () {
            if (next != null) {
              _showAppointmentDetails(
                context,
                next,
                exercises: exercisesFor(next),
              );
            }
          },
        ),
        const SizedBox(height: 25),
        const _SectionHeader(title: 'Kısayollar'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.fitness_center_rounded,
                label: 'Antrenmanım',
                onTap: () => onOpenTab(1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.restaurant_menu_rounded,
                label: 'Beslenmem',
                onTap: () => onOpenTab(2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.monitor_weight_outlined,
                label: 'Ölçümlerim',
                onTap: () => onOpenTab(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 25),
        const _SectionHeader(title: 'Yaklaşan dersler'),
        const SizedBox(height: 12),
        if (upcoming.isEmpty)
          const _DetailInfoCard(
            icon: Icons.event_available_rounded,
            title: 'Yaklaşan ders yok',
            detail: 'Önümüzdeki 4 haftada planlanmış dersin bulunmuyor.',
          )
        else
          for (final lesson in upcoming.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _AppointmentCard(
                appointment: lesson,
                exercises: exercisesFor(lesson),
                label: _relativeDay(lesson.day),
              ),
            ),
        const SizedBox(height: 15),
        const _SectionHeader(title: 'Son ölçüm'),
        const SizedBox(height: 12),
        _DetailInfoCard(
          icon: Icons.monitor_weight_outlined,
          title: latest == null
              ? 'Henüz ölçüm yok'
              : '${_formatNumber(latest.kg!)} kg',
          detail: latest == null
              ? 'Antrenörün ölçüm ekledikçe burada görünecek.'
              : _longDate(latest.date),
        ),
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
              borderRadius: BorderRadius.circular(19),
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
      borderRadius: BorderRadius.circular(17),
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
  const _MemberProfile({required this.member, required this.account});

  final _Member member;
  final SignedInAccount account;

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
        Text('Profil', style: _screenTitleStyle(context)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(22),
          ),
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
        const SizedBox(height: 12),
        _DetailInfoCard(
          icon: Icons.flag_outlined,
          title: 'Hedefim',
          detail: member.plan,
        ),
        _SettingsTile(
          icon: Icons.palette_outlined,
          title: 'Görünüm',
          subtitle: _appearanceLabel(context),
          onTap: () => _showAppearancePicker(context),
        ),
        const _AppLockTile(),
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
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
