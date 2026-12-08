part of 'trainer_app.dart';

/// Every color the app paints with. Screens read the active palette through
/// the short getters below (`_ink`, `_surface`, ...), so switching palettes
/// recolors the whole app without touching any screen.
@immutable
class GymPalette {
  const GymPalette({
    required this.brightness,
    required this.ink,
    required this.onInk,
    required this.muted,
    required this.canvas,
    required this.surface,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.accentOnInk,
    required this.hero,
    required this.danger,
    required this.warning,
    required this.success,
    required this.tintGreen,
    required this.tintBlue,
    required this.tintOrange,
  });

  final Brightness brightness;

  /// Main text, icons and primary buttons.
  final Color ink;

  /// Text and icons on [ink] (primary buttons, selected chips).
  final Color onInk;

  /// Secondary text. Meets 4.5:1 contrast on [surface] and [canvas].
  final Color muted;

  /// Screen background.
  final Color canvas;

  /// Cards, sheets and fields.
  final Color surface;

  /// Dividers and outlines.
  final Color line;

  /// Brand highlight: add buttons, selected tab, avatars.
  final Color accent;

  /// Text and icons on [accent].
  final Color onAccent;

  /// The accent when drawn on an [ink] background.
  final Color accentOnInk;

  /// Background of the "today" card; always dark, with white text.
  final Color hero;

  final Color danger;
  final Color warning;
  final Color success;

  /// Soft backgrounds for info strips, badges and metric icons; [ink] text.
  final Color tintGreen;
  final Color tintBlue;
  final Color tintOrange;

  static const light = GymPalette(
    brightness: Brightness.light,
    ink: Color(0xFF18231D),
    onInk: Color(0xFFFFFFFF),
    muted: Color(0xFF5F6963),
    canvas: Color(0xFFF4F5F0),
    surface: Color(0xFFFFFFFF),
    line: Color(0xFFE3E7E0),
    accent: Color(0xFFC9F36A),
    onAccent: Color(0xFF18231D),
    accentOnInk: Color(0xFFC9F36A),
    hero: Color(0xFF1F3327),
    danger: Color(0xFFB3261E),
    warning: Color(0xFF8A5D14),
    success: Color(0xFF5E8A2E),
    tintGreen: Color(0xFFEAF2DE),
    tintBlue: Color(0xFFE9EEFA),
    tintOrange: Color(0xFFF8EADF),
  );

  static const dark = GymPalette(
    brightness: Brightness.dark,
    ink: Color(0xFFE8EEE6),
    onInk: Color(0xFF121814),
    muted: Color(0xFFA2ACA5),
    canvas: Color(0xFF0F1411),
    surface: Color(0xFF1A211D),
    line: Color(0xFF2C3530),
    accent: Color(0xFFC9F36A),
    onAccent: Color(0xFF18231D),
    accentOnInk: Color(0xFF3F6A12),
    hero: Color(0xFF223A2B),
    danger: Color(0xFFF2B8B5),
    warning: Color(0xFFE2B864),
    success: Color(0xFF9CCB64),
    tintGreen: Color(0xFF243220),
    tintBlue: Color(0xFF1F2638),
    tintOrange: Color(0xFF3A2B1F),
  );

  /// This palette with the brand [accent] replaced; foregrounds on it follow
  /// its lightness so text stays readable.
  /// [remote]'s colors in place of these; text colors on them are chosen
  /// for contrast.
  GymPalette withRemote(RemotePalette remote) {
    if (remote.isEmpty) return this;
    final ink = remote.ink ?? this.ink;
    final canvas = remote.canvas ?? this.canvas;
    final surface = remote.surface ?? this.surface;
    return GymPalette(
      brightness: brightness,
      ink: ink,
      onInk: remote.ink == null ? onInk : _bestTextOn(ink),
      muted: remote.muted == null ? muted : _readableOn(remote.muted!, surface),
      canvas: canvas,
      surface: surface,
      line: line,
      accent: accent,
      onAccent: onAccent,
      accentOnInk: remote.ink == null ? accentOnInk : _readableOn(accent, ink),
      hero: remote.hero ?? hero,
      danger: danger,
      warning: warning,
      success: success,
      tintGreen: tintGreen,
      tintBlue: tintBlue,
      tintOrange: tintOrange,
    );
  }

  GymPalette withAccent(Color accent) {
    return GymPalette(
      brightness: brightness,
      ink: ink,
      onInk: onInk,
      muted: muted,
      canvas: canvas,
      surface: surface,
      line: line,
      accent: accent,
      onAccent: _bestTextOn(accent),
      accentOnInk: _readableOn(
        brightness == Brightness.light
            ? accent
            : Color.lerp(accent, const Color(0xFF000000), 0.55)!,
        ink,
      ),
      hero: hero,
      danger: danger,
      warning: warning,
      success: success,
      tintGreen: tintGreen,
      tintBlue: tintBlue,
      tintOrange: tintOrange,
    );
  }

  /// Material theme built from this palette.
  ThemeData toTheme() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: brightness,
        ).copyWith(
          primary: ink,
          onPrimary: onInk,
          surface: canvas,
          onSurface: ink,
          error: danger,
        );
    final border = OutlineInputBorder(
      borderRadius: _radius(16),
      borderSide: BorderSide.none,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      dividerColor: line,
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: accent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? onAccent : muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? ink : muted,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface),
      popupMenuTheme: PopupMenuThemeData(color: surface),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: TextStyle(color: onInk),
        actionTextColor: accentOnInk == accent && brightness == Brightness.light
            ? accent
            : onInk,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: canvas,
        hintStyle: TextStyle(color: muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: ink, width: 1.2),
        ),
      ),
    );
  }
}

/// How the user wants the app to look.
enum AppearanceMode { system, light, dark }

/// The palette screens paint with right now. Changed only by [GymAppearance].
GymPalette _palette = GymPalette.light;

/// The published supervisor settings; kept in sync by [AppearanceScope].
RemoteUi _ui = RemoteUi.empty;

/// The published text for [key], or [fallback] (the built-in text).
String _t(String key, String fallback) => _ui.text(key, fallback);

/// Corner radius scaled by the published theme.
BorderRadius _radius(double radius) =>
    BorderRadius.circular(radius * _ui.radiusScale);

Color get _ink => _palette.ink;
Color get _onInk => _palette.onInk;
Color get _muted => _palette.muted;
Color get _canvas => _palette.canvas;
Color get _surface => _palette.surface;
Color get _line => _palette.line;
Color get _lime => _palette.accent;
Color get _onAccent => _palette.onAccent;
Color get _accentOnInk => _palette.accentOnInk;
Color get _forest => _palette.hero;
Color get _danger => _palette.danger;
Color get _warning => _palette.warning;
Color get _success => _palette.success;
Color get _tintGreen => _palette.tintGreen;
Color get _tintBlue => _palette.tintBlue;
Color get _tintOrange => _palette.tintOrange;

/// Owns the appearance settings and applies them: picks the palette for the
/// current mode and platform brightness, publishes it to the screens and
/// rebuilds everything below when it changes (keeping all state).
class GymAppearance extends ChangeNotifier {
  GymAppearance({
    AppearanceMode mode = AppearanceMode.system,
    Color? accent,
    RemoteUi remote = RemoteUi.empty,
  }) : _mode = mode,
       _accent = accent,
       _remote = remote;

  AppearanceMode _mode;
  Color? _accent;
  RemoteUi _remote;

  /// Settings published from the supervisor panel.
  RemoteUi get remote => _remote;

  set remote(RemoteUi value) {
    if (identical(value, _remote)) return;
    _remote = value;
    notifyListeners();
  }

  AppearanceMode get mode => _mode;

  /// Brand color override; null uses the default.
  Color? get accent => _accent;

  set mode(AppearanceMode value) {
    if (value == _mode) return;
    _mode = value;
    notifyListeners();
  }

  set accent(Color? value) {
    if (value == _accent) return;
    _accent = value;
    notifyListeners();
  }

  GymPalette paletteFor(Brightness platform) {
    final dark = switch (_mode) {
      AppearanceMode.system => platform == Brightness.dark,
      AppearanceMode.light => false,
      AppearanceMode.dark => true,
    };
    // Built-in design, then the supervisor's theme, then the studio color
    // the trainer picked.
    final remote = dark ? _remote.dark : _remote.light;
    final base = (dark ? GymPalette.dark : GymPalette.light).withRemote(remote);
    return switch (_accent ?? remote.accent) {
      final accent? => base.withAccent(accent),
      null => base,
    };
  }
}

/// Makes [GymAppearance] available below and keeps [_palette] in sync.
class AppearanceScope extends StatefulWidget {
  const AppearanceScope({
    super.key,
    required this.appearance,
    required this.builder,
  });

  final GymAppearance appearance;
  final Widget Function(BuildContext context, GymPalette palette) builder;

  static GymAppearance of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_AppearanceInherited>()!
      .appearance;

  /// Null when there is no scope (e.g. in widget tests of single screens).
  static GymAppearance? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_AppearanceInherited>()
      ?.appearance;

  @override
  State<AppearanceScope> createState() => _AppearanceScopeState();
}

class _AppearanceScopeState extends State<AppearanceScope> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appearance,
      builder: (context, _) {
        final palette = widget.appearance.paletteFor(
          MediaQuery.platformBrightnessOf(context),
        );
        final remote = widget.appearance.remote;
        if (palette != _palette || !identical(remote, _ui)) {
          _palette = palette;
          _ui = remote;
          // Screens read the palette through plain getters, so ask every
          // element to build again. State (forms, navigation, scroll
          // positions) is kept, as with a hot reload.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _rebuildAll(context as Element);
          });
        }
        return _AppearanceInherited(
          appearance: widget.appearance,
          palette: palette,
          child: widget.builder(context, palette),
        );
      },
    );
  }

  static void _rebuildAll(Element root) {
    void visit(Element element) {
      element.markNeedsBuild();
      element.visitChildren(visit);
    }

    root.visitChildren(visit);
  }
}

class _AppearanceInherited extends InheritedWidget {
  const _AppearanceInherited({
    required this.appearance,
    required this.palette,
    required super.child,
  });

  final GymAppearance appearance;
  final GymPalette palette;

  @override
  bool updateShouldNotify(_AppearanceInherited oldWidget) =>
      palette != oldWidget.palette;
}

/// Lets the user pick light, dark or the phone's setting.
Future<void> _showAppearancePicker(BuildContext context) async {
  final appearance = AppearanceScope.maybeOf(context);
  if (appearance == null) return;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (context) => ListenableBuilder(
      listenable: appearance,
      builder: (context, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Görünüm', style: _sheetTitleStyle),
              ),
              for (final (mode, label, icon) in const [
                (
                  AppearanceMode.system,
                  'Telefon ayarına uy',
                  Icons.brightness_auto_outlined,
                ),
                (AppearanceMode.light, 'Açık', Icons.light_mode_outlined),
                (AppearanceMode.dark, 'Koyu', Icons.dark_mode_outlined),
              ])
                ListTile(
                  leading: Icon(icon, color: _ink),
                  title: Text(label, style: TextStyle(color: _ink)),
                  trailing: appearance.mode == mode
                      ? Icon(Icons.check_rounded, color: _ink)
                      : null,
                  onTap: () => appearance.mode = mode,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

String _appearanceLabel(BuildContext context) =>
    switch (AppearanceScope.maybeOf(context)?.mode) {
      AppearanceMode.light => 'Açık',
      AppearanceMode.dark => 'Koyu',
      _ => 'Telefon ayarı',
    };

/// A tappable settings row on the profile screens.
class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// Null shows an information row without a chevron.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(17)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: _ink),
          title: Text(
            title,
            style: TextStyle(
              color: _ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(color: _muted, fontSize: 12),
          ),
          trailing: onTap == null
              ? null
              : Icon(Icons.chevron_right_rounded, color: _muted),
        ),
      ),
    );
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

/// [color] nudged toward white or black until it reads on [background]
/// (3:1, enough for icons and bold text).
Color _readableOn(Color color, Color background) {
  final target = background.computeLuminance() > 0.5
      ? const Color(0xFF000000)
      : const Color(0xFFFFFFFF);
  var result = color;
  for (var step = 1; step <= 10 && _contrast(result, background) < 3; step++) {
    result = Color.lerp(color, target, step / 10)!;
  }
  return result;
}

/// White or near-black, whichever reads better on [background].
Color _bestTextOn(Color background) {
  const light = Color(0xFFFFFFFF);
  const dark = Color(0xFF18231D);
  final best = _contrast(light, background) > _contrast(dark, background)
      ? light
      : dark;
  if (_contrast(best, background) >= 4.5) return best;
  // Mid tones: pure black gains the last bit of contrast that ink lacks.
  const black = Color(0xFF000000);
  return _contrast(black, background) > _contrast(light, background)
      ? black
      : light;
}

/// `#RRGGBB` to a color, or null when malformed.
Color? colorFromHex(String? value) {
  final hex = value?.trim().replaceFirst('#', '');
  if (hex == null || hex.length != 6) return null;
  final parsed = int.tryParse(hex, radix: 16);
  return parsed == null ? null : Color(0xFF000000 | parsed);
}

String colorToHex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Brand colors the trainer can pick from; null is the default lime.
const List<(String, Color?)> _brandPresets = [
  ('Limon', null),
  ('Nane', Color(0xFF7BE0B0)),
  ('Gökyüzü', Color(0xFF7CC4FA)),
  ('Mercan', Color(0xFFFF8A7A)),
  ('Kehribar', Color(0xFFFFC857)),
  ('Lavanta', Color(0xFFB9A6FF)),
  ('Pembe', Color(0xFFF48FB1)),
  ('Okyanus', Color(0xFF1E88E5)),
  ('Orman', Color(0xFF2E7D32)),
];

/// Lets the trainer choose the studio color; pops the chosen preset's color
/// wrapped in a record (so "default" is distinguishable from "cancel").
class _BrandColorSheet extends StatefulWidget {
  const _BrandColorSheet({required this.current});

  final Color? current;

  @override
  State<_BrandColorSheet> createState() => _BrandColorSheetState();
}

class _BrandColorSheetState extends State<_BrandColorSheet> {
  late Color? _selected = widget.current;

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: 'Marka rengi',
      subtitle: 'Seçtiğin renk senin ve tüm üyelerin uygulamasında kullanılır.',
      submitLabel: 'Kaydet',
      onSubmit: () => Navigator.of(context).pop((color: _selected)),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 14,
          children: [
            for (final (name, color) in _brandPresets)
              _Swatch(
                name: name,
                color: color ?? GymPalette.light.accent,
                selected: _selected?.toARGB32() == color?.toARGB32(),
                onTap: () => setState(() => _selected = color),
              ),
          ],
        ),
        const SizedBox(height: 18),
        _InfoStrip(
          icon: Icons.contrast_rounded,
          text:
              'Yazılar okunur kalsın diye renk üstündeki yazı ve ikonlar '
              'otomatik olarak açık ya da koyu seçilir.',
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onColor = _bestTextOn(color);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: InkWell(
        onTap: onTap,
        borderRadius: _radius(16),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? _ink : _line,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check_rounded, color: onColor)
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _ink,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the notification settings of the signed-in account.
void _showNotificationPrefs(
  BuildContext context, {
  required Future<ApiNotificationPrefs> Function() load,
  required Future<ApiNotificationPrefs> Function(ApiNotificationPrefs) save,
  required bool trainer,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: _surface,
    builder: (context) =>
        _NotificationPrefsSheet(load: load, save: save, trainer: trainer),
  );
}

class _NotificationPrefsSheet extends StatefulWidget {
  const _NotificationPrefsSheet({
    required this.load,
    required this.save,
    required this.trainer,
  });

  final Future<ApiNotificationPrefs> Function() load;
  final Future<ApiNotificationPrefs> Function(ApiNotificationPrefs) save;
  final bool trainer;

  @override
  State<_NotificationPrefsSheet> createState() =>
      _NotificationPrefsSheetState();
}

class _NotificationPrefsSheetState extends State<_NotificationPrefsSheet> {
  static const _leads = {
    60: '1 saat önce',
    120: '2 saat önce',
    1440: '1 gün önce',
  };

  ApiNotificationPrefs? _prefs;
  String? _error;
  bool? _systemAllowed;

  @override
  void initState() {
    super.initState();
    _fetch();
    PushRegistration.systemAllowed().then((allowed) {
      if (mounted) setState(() => _systemAllowed = allowed);
    });
  }

  Future<void> _fetch() async {
    setState(() => _error = null);
    try {
      final prefs = await widget.load();
      if (mounted) setState(() => _prefs = prefs);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  /// Shows the change at once and puts it back if saving fails.
  Future<void> _change(ApiNotificationPrefs next) async {
    final before = _prefs;
    setState(() => _prefs = next);
    try {
      final saved = await widget.save(next);
      if (mounted) setState(() => _prefs = saved);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _prefs = before);
      _showSnack(context, error.message);
    }
  }

  Widget _switch({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      activeTrackColor: _ink,
      title: Text(
        title,
        style: TextStyle(
          color: _ink,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(subtitle, style: TextStyle(color: _muted, fontSize: 12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Bildirim tercihleri',
              style: TextStyle(
                color: _ink,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            if (_systemAllowed == false)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _danger.withAlpha(25),
                  borderRadius: _radius(14),
                ),
                child: Text(
                  'Telefonun bu uygulamanın bildirimlerini kapatmış. '
                  'Açmak için: Ayarlar → Form Studio → Bildirimler.',
                  style: TextStyle(color: _ink, fontSize: 13),
                ),
              ),
            if (_error case final error?)
              Column(
                children: [
                  Text(error, style: TextStyle(color: _muted)),
                  TextButton(
                    onPressed: _fetch,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              )
            else if (prefs == null)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(color: _ink)),
              )
            else ...[
              if (widget.trainer) ...[
                _switch(
                  title: 'Ders talepleri ve iptaller',
                  subtitle:
                      'Bir üye ders istediğinde veya dersini iptal ettiğinde',
                  value: prefs.lessonRequests,
                  onChanged: (on) =>
                      _change(prefs.copyWith(lessonRequests: on)),
                ),
                _switch(
                  title: 'Üye güncellemeleri',
                  subtitle: 'Bir üye alerji ve beslenme notunu değiştirdiğinde',
                  value: prefs.memberUpdates,
                  onChanged: (on) => _change(prefs.copyWith(memberUpdates: on)),
                ),
              ] else
                _switch(
                  title: 'Ders değişiklikleri',
                  subtitle: 'Yeni ders, iptal ve talebine cevap',
                  value: prefs.lessonUpdates,
                  onChanged: (on) => _change(prefs.copyWith(lessonUpdates: on)),
                ),
              _switch(
                title: 'Ders hatırlatması',
                subtitle: widget.trainer
                    ? 'Her dersten önce, kiminle olduğunu hatırlat'
                    : 'Dersinden önce hatırlat',
                value: prefs.reminders,
                onChanged: (on) => _change(prefs.copyWith(reminders: on)),
              ),
              if (prefs.reminders)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final MapEntry(key: minutes, value: label)
                        in _leads.entries)
                      ChoiceChip(
                        label: Text(label),
                        selected: prefs.reminderMinutes == minutes,
                        onSelected: (_) =>
                            _change(prefs.copyWith(reminderMinutes: minutes)),
                        showCheckmark: false,
                        selectedColor: _ink,
                        backgroundColor: _canvas,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        labelStyle: TextStyle(
                          color: prefs.reminderMinutes == minutes
                              ? _onInk
                              : _ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Questions, contact and the privacy policy, on the public legal site.
final _supportUrl = Uri.parse('https://legal.tbctechstudio.com.tr/support/');

class _SupportTile extends StatelessWidget {
  const _SupportTile();

  @override
  Widget build(BuildContext context) {
    return _SettingsTile(
      icon: Icons.help_outline_rounded,
      title: _t('profile.support.title', 'Yardım ve destek'),
      subtitle: _t('profile.support.subtitle', 'Sık sorulanlar ve iletişim'),
      onTap: () async {
        final opened = await launchUrl(
          _supportUrl,
          mode: LaunchMode.inAppBrowserView,
        );
        if (!opened && context.mounted) {
          _showSnack(context, 'Sayfa açılamadı: ${_supportUrl.host}/support');
        }
      },
    );
  }
}
