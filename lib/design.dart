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
  GymPalette withAccent(Color accent) {
    final darkAccent =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark;
    return GymPalette(
      brightness: brightness,
      ink: ink,
      onInk: onInk,
      muted: muted,
      canvas: canvas,
      surface: surface,
      line: line,
      accent: accent,
      onAccent: darkAccent ? const Color(0xFFFFFFFF) : const Color(0xFF18231D),
      accentOnInk: brightness == Brightness.light
          ? accent
          : Color.lerp(accent, const Color(0xFF000000), 0.55)!,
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
      borderRadius: BorderRadius.circular(16),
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
  GymAppearance({AppearanceMode mode = AppearanceMode.system, Color? accent})
    : _mode = mode,
      _accent = accent;

  AppearanceMode _mode;
  Color? _accent;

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
    final base = dark ? GymPalette.dark : GymPalette.light;
    return switch (_accent) {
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
        if (palette != _palette) {
          _palette = palette;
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
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
      ),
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
          trailing: Icon(Icons.chevron_right_rounded, color: _muted),
        ),
      ),
    );
  }
}
