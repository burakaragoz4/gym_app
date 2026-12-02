part of 'trainer_app.dart';

/// The phone's own owner check (Face ID, Touch ID, fingerprint or the device
/// passcode). Abstract so tests can stand in for the platform.
abstract class DeviceAuth {
  /// What the user will be asked for, e.g. "Face ID"; null when the device
  /// has no lock at all (then the app lock cannot be used).
  Future<String?> methodName();

  /// Asks the user to prove they own the phone. Biometrics fall back to the
  /// device passcode. Never throws; any failure or cancel returns false.
  Future<bool> authenticate(String reason);
}

class LocalDeviceAuth implements DeviceAuth {
  final _auth = LocalAuthentication();

  @override
  Future<String?> methodName() async {
    try {
      if (!await _auth.isDeviceSupported()) return null;
      final types = await _auth.getAvailableBiometrics();
      if (types.contains(BiometricType.face)) return 'Face ID';
      if (types.contains(BiometricType.fingerprint)) {
        return Platform.isIOS ? 'Touch ID' : 'Parmak izi';
      }
      if (types.isNotEmpty) return 'Biyometrik doğrulama';
      return 'Telefon şifresi';
    } on Exception {
      return null;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on Exception {
      return false;
    }
  }
}

/// Locks the app behind [DeviceAuth] on start and after it has been in the
/// background for longer than [grace]. The biometric data never leaves the
/// phone; the app only learns "yes" or "no".
class AppLock extends ChangeNotifier {
  AppLock({
    required this.auth,
    bool enabled = false,
    this.onEnabledChanged,
    bool signedIn = true,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _enabled = enabled,
       _locked = enabled,
       _signedIn = signedIn;

  static const grace = Duration(seconds: 30);

  final DeviceAuth auth;

  /// Persists the setting.
  final ValueChanged<bool>? onEnabledChanged;

  /// Nothing to protect while signed out; the sign-in screen asks for the
  /// password anyway. Kept up to date through [signedInChanged].
  bool _signedIn;

  /// Whether the user has been signed out while the app was running; a
  /// later sign-in then used the password and needs no second check.
  bool _sawSignedOut = false;
  final DateTime Function() _clock;

  bool _enabled;
  bool _locked;
  bool _hidden = false;
  bool _authenticating = false;
  DateTime? _backgroundedAt;

  bool get enabled => _enabled;
  bool get locked => _enabled && _locked && _signedIn;

  /// True while the app is not in front; content is covered so the app
  /// switcher does not show member data.
  bool get hidden => _enabled && _hidden && _signedIn;

  /// Turns the lock on after the user proves they can unlock it, so nobody
  /// locks themselves out. Returns whether it is on.
  Future<bool> enable() async {
    if (_enabled) return true;
    if (!await _authenticate('Uygulama kilidini açmak için doğrula')) {
      return false;
    }
    _enabled = true;
    _locked = false;
    onEnabledChanged?.call(true);
    notifyListeners();
    return true;
  }

  void disable() {
    if (!_enabled) return;
    _enabled = false;
    _locked = false;
    onEnabledChanged?.call(false);
    notifyListeners();
  }

  Future<void> unlock() async {
    if (!locked) return;
    if (await _authenticate('Form Studio\'yu açmak için doğrula')) {
      _locked = false;
      notifyListeners();
    }
  }

  Future<bool> _authenticate(String reason) async {
    if (_authenticating) return false;
    _authenticating = true;
    try {
      return await auth.authenticate(reason);
    } finally {
      _authenticating = false;
    }
  }

  /// Call with every sign-in state change. Firebase restores a saved
  /// session shortly after start, so the first event decides whether the
  /// start-up lock applies.
  void signedInChanged(bool signedIn) {
    if (!signedIn) {
      // Also when already "signed out": Firebase found no saved session.
      _sawSignedOut = true;
    } else if (_sawSignedOut && !_signedIn) {
      // Signed in with the password just now.
      _locked = false;
    }
    if (signedIn == _signedIn) return;
    _signedIn = signedIn;
    notifyListeners();
  }

  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        final away = _backgroundedAt;
        _backgroundedAt = null;
        if (away != null && _clock().difference(away) > grace) {
          _locked = true;
        }
        _hidden = false;
      case AppLifecycleState.inactive:
        // The Face ID prompt itself makes the app inactive; covering then
        // would hide the lock screen behind a blank page.
        if (!_authenticating) _hidden = true;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _backgroundedAt ??= _clock();
        _hidden = true;
      case AppLifecycleState.detached:
        break;
    }
    notifyListeners();
  }
}

/// Puts the lock screen (or a privacy cover) over [child] when needed.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.lock, required this.child});

  final AppLock lock;
  final Widget child;

  static AppLock? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AppLockInherited>()?.notifier;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool _prompted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.lock.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) _prompted = false;
  }

  @override
  Widget build(BuildContext context) {
    return _AppLockInherited(
      notifier: widget.lock,
      child: ListenableBuilder(
        listenable: widget.lock,
        builder: (context, child) {
          final lock = widget.lock;
          if (lock.locked && !_prompted) {
            // Ask right away instead of waiting for a tap.
            _prompted = true;
            WidgetsBinding.instance.addPostFrameCallback((_) => lock.unlock());
          }
          return Stack(
            children: [
              child!,
              if (lock.locked)
                Positioned.fill(child: _LockScreen(lock: lock))
              else if (lock.hidden)
                Positioned.fill(child: ColoredBox(color: _canvas)),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _AppLockInherited extends InheritedNotifier<AppLock> {
  const _AppLockInherited({required super.notifier, required super.child});
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.lock});

  final AppLock lock;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _canvas,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(flex: 2),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: _ink,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: _accentOnInk,
                  size: 34,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Form Studio kilitli',
                style: TextStyle(
                  color: _ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Devam etmek için kimliğini doğrula.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 14),
              ),
              const Spacer(flex: 3),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: lock.unlock,
                  icon: const Icon(Icons.fingerprint_rounded),
                  label: const Text('Kilidi aç'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _ink,
                    foregroundColor: _onInk,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () async {
                  // Escape hatch if biometrics stop working: sign in again
                  // with the password.
                  lock.disable();
                  await FirebaseAuth.instance.signOut();
                },
                style: TextButton.styleFrom(foregroundColor: _ink),
                child: const Text('Çıkış yap ve şifreyle gir'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The profile row that turns the lock on and off.
class _AppLockTile extends StatefulWidget {
  const _AppLockTile();

  @override
  State<_AppLockTile> createState() => _AppLockTileState();
}

class _AppLockTileState extends State<_AppLockTile> {
  Future<String?>? _method;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _method ??= AppLockGate.maybeOf(context)?.auth.methodName();
  }

  @override
  Widget build(BuildContext context) {
    final lock = AppLockGate.maybeOf(context);
    if (lock == null) return const SizedBox.shrink();
    return FutureBuilder<String?>(
      future: _method,
      builder: (context, snapshot) {
        final method = snapshot.data;
        final available = method != null;
        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(17),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              value: lock.enabled,
              onChanged: !available
                  ? null
                  : (on) async {
                      if (!on) {
                        lock.disable();
                        return;
                      }
                      final enabled = await lock.enable();
                      if (!enabled && context.mounted) {
                        _showSnack(context, 'Doğrulama tamamlanmadı.');
                      }
                    },
              activeTrackColor: _ink,
              secondary: Icon(Icons.lock_outline_rounded, color: _ink),
              title: Text(
                available ? '$method ile kilitle' : 'Uygulama kilidi',
                style: TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                available
                    ? 'Açılışta ve 30 saniyeden uzun aradan sonra sorar.'
                    : 'Telefonunda ekran kilidi ayarlı değil.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
          ),
        );
      },
    );
  }
}
