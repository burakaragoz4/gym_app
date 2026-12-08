part of 'trainer_app.dart';

/// The signed-in user as the rest of the app sees it.
class SignedInAccount {
  const SignedInAccount({
    required this.email,
    required this.signOut,
    this.inviteBaseUrl,
    this.deleteAccount,
  });

  final String email;
  final VoidCallback signOut;

  /// Deletes the member's account after re-checking [password]; throws a
  /// [FirebaseAuthException] or [ApiException] on failure. Null where
  /// deleting is not offered (trainer, demo).
  final Future<void> Function(String password)? deleteAccount;

  /// Base of invite links (`<base>/invite/<code>`); null in demo mode.
  final String? inviteBaseUrl;
}

/// Bumped when the signed-in user's role may have changed (after redeeming
/// an invite), so [SignInGate] asks the server again.
final _sessionEpoch = ValueNotifier<int>(0);

/// Shows sign-in until a Firebase user is signed in, then asks the server
/// who they are and opens the trainer app, the member app, or a screen to
/// redeem an invite. Also opens invite links (`formstudio://invite/<code>`).
class SignInGate extends StatefulWidget {
  const SignInGate({super.key, required this.baseUrl});

  final String baseUrl;

  @override
  State<SignInGate> createState() => _SignInGateState();
}

class _SignInGateState extends State<SignInGate> {
  final _links = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _links.getInitialLink().then((uri) {
      if (uri != null) _handleLink(uri);
    });
    _linkSubscription = _links.uriLinkStream.listen(_handleLink);
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  void _handleLink(Uri uri) {
    final code = inviteCodeFromUri(uri);
    if (code == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openInvite(code);
    });
  }

  void _openInvite(String? code) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            _InviteScreen(baseUrl: widget.baseUrl, initialCode: code),
      ),
    );
  }

  HttpGymApi _apiFor(User user) => HttpGymApi(
    baseUrl: widget.baseUrl,
    token: ({bool refresh = false}) async {
      final token = await user.getIdToken(refresh);
      if (token == null) throw StateError('no ID token');
      return token;
    },
  );

  @override
  Widget build(BuildContext context) {
    final auth = FirebaseAuth.instance;
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      initialData: auth.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;
        if (user == null) {
          return _SignInScreen(onInvite: () => _openInvite(null));
        }
        final api = _apiFor(user);
        final push = PushRegistration(api);
        final account = SignedInAccount(
          email: user.email ?? '',
          signOut: () async {
            await push.stop();
            await auth.signOut();
          },
          inviteBaseUrl: widget.baseUrl,
          deleteAccount: (password) async {
            // Firebase requires a fresh sign-in before deleting a login; it
            // also confirms that the owner is the one asking.
            await user.reauthenticateWithCredential(
              EmailAuthProvider.credential(
                email: user.email ?? '',
                password: password,
              ),
            );
            await api.deleteMe();
            try {
              await user.delete();
            } on FirebaseAuthException {
              // The data is already gone; a leftover login has no access.
            }
            await auth.signOut();
          },
        );
        return ValueListenableBuilder<int>(
          valueListenable: _sessionEpoch,
          builder: (context, epoch, _) => _SessionLoader(
            // A different user or a redeemed invite starts over.
            key: ValueKey('${user.uid}/$epoch'),
            api: api,
            push: push,
            account: account,
            onRedeemInvite: () => _openInvite(null),
          ),
        );
      },
    );
  }
}

/// The invite code in `formstudio://invite/<code>` or `.../invite/<code>`.
String? inviteCodeFromUri(Uri uri) {
  final segments = [
    if (uri.scheme == 'formstudio') uri.host,
    ...uri.pathSegments,
  ].where((segment) => segment.isNotEmpty).toList();
  final index = segments.indexOf('invite');
  if (index < 0 || index + 1 >= segments.length) return null;
  return segments[index + 1];
}

class _SessionLoader extends StatefulWidget {
  const _SessionLoader({
    super.key,
    required this.api,
    required this.push,
    required this.account,
    required this.onRedeemInvite,
  });

  final HttpGymApi api;
  final PushRegistration push;
  final SignedInAccount account;
  final VoidCallback onRedeemInvite;

  @override
  State<_SessionLoader> createState() => _SessionLoaderState();
}

class _SessionLoaderState extends State<_SessionLoader> {
  late Future<ApiSession> _session = _load();

  Future<ApiSession> _load() async {
    final session = await widget.api.session();
    if (session.role == 'trainer' || session.role == 'member') {
      unawaited(widget.push.start());
    }
    return session;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiSession>(
      future: _session,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            body: Center(child: CircularProgressIndicator(color: _ink)),
          );
        }
        if (snapshot.error case final error?) {
          return _LoadErrorScreen(
            message: error is ApiException
                ? error.message
                : 'Beklenmeyen bir hata oluştu.',
            onRetry: () => setState(() {
              _session = _load();
            }),
            onSignOut: widget.account.signOut,
          );
        }
        return switch (snapshot.data!.role) {
          'trainer' => TrainerApp(api: widget.api, account: widget.account),
          'member' => MemberApp(api: widget.api, account: widget.account),
          _ => _NoAccountScreen(
            email: widget.account.email,
            onRedeemInvite: widget.onRedeemInvite,
            onSignOut: widget.account.signOut,
          ),
        };
      },
    );
  }
}

/// A Firebase login that is not linked to any account yet.
class _NoAccountScreen extends StatelessWidget {
  const _NoAccountScreen({
    required this.email,
    required this.onRedeemInvite,
    required this.onSignOut,
  });

  final String email;
  final VoidCallback onRedeemInvite;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.link_off_rounded, color: _muted, size: 44),
                const SizedBox(height: 16),
                Text(
                  'Hesabın henüz bağlı değil',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$email ile giriş yaptın. Antrenörünün gönderdiği davet '
                  'koduyla hesabını bağlayabilirsin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 14),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: onRedeemInvite,
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: const Text('Davet kodunu gir'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _ink,
                    foregroundColor: _onInk,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onSignOut,
                  style: TextButton.styleFrom(foregroundColor: _ink),
                  child: const Text('Çıkış yap'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Turkish message for a Firebase sign-in error. Wrong email and wrong
/// password read the same, so the form does not reveal which accounts exist.
String _authErrorMessage(FirebaseAuthException error) => switch (error.code) {
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' ||
  'invalid-login-credentials' => 'E-posta veya şifre hatalı.',
  'invalid-email' => 'Geçerli bir e-posta adresi gir.',
  'user-disabled' => 'Bu hesap devre dışı bırakılmış.',
  'email-already-in-use' =>
    'Bu e-postayla zaten bir hesap var. Giriş yapıp davet kodunu yeniden gir.',
  'weak-password' => 'Şifre çok zayıf. Daha uzun bir şifre seç.',
  'too-many-requests' =>
    'Çok fazla deneme yapıldı. Birkaç dakika bekleyip tekrar dene.',
  'network-request-failed' => 'İnternet bağlantını kontrol edip tekrar dene.',
  _ => 'İşlem tamamlanamadı. Tekrar dene.',
};

class _SignInScreen extends StatefulWidget {
  const _SignInScreen({required this.onInvite});

  /// Opens the invite screen for people who were sent a code.
  final VoidCallback onInvite;

  @override
  State<_SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<_SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      // SignInGate swaps this screen out on success.
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _authErrorMessage(error);
        _busy = false;
      });
    }
  }

  Future<void> _resetPassword() async {
    final email = await showDialog<String>(
      context: context,
      builder: (context) =>
          _ResetPasswordDialog(initial: _emailController.text.trim()),
    );
    if (email == null || !mounted) return;
    final auth = FirebaseAuth.instance;
    await auth.setLanguageCode('tr');
    try {
      await auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // Unknown addresses are reported as success below, so the form does not
      // reveal which accounts exist; only real failures are shown.
      if (error.code != 'user-not-found') {
        if (mounted) _showSnack(context, _authErrorMessage(error));
        return;
      }
    }
    if (!mounted) return;
    _showSnack(
      context,
      'Bu adrese kayıtlı bir hesap varsa şifre sıfırlama bağlantısı gönderildi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _BrandHeader(),
              const SizedBox(height: 40),
              Text(
                _t('signin.title', 'Giriş yap'),
                style: _screenTitleStyle(context),
              ),
              const SizedBox(height: 6),
              Text(
                'Hesabınla devam et.',
                style: TextStyle(color: _muted, fontSize: 14),
              ),
              const SizedBox(height: 24),
              _EmailField(controller: _emailController),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _signIn(),
                decoration: InputDecoration(
                  labelText: 'Şifre',
                  fillColor: _surface,
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() {
                      _obscure = !_obscure;
                    }),
                    tooltip: _obscure ? 'Şifreyi göster' : 'Şifreyi gizle',
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) =>
                    (value ?? '').isEmpty ? 'Şifreni gir' : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy ? null : _resetPassword,
                  style: TextButton.styleFrom(foregroundColor: _ink),
                  child: Text(_t('signin.forgot_password', 'Şifremi unuttum')),
                ),
              ),
              if (_error case final error?) _ErrorText(error),
              _PrimaryButton(
                label: 'Giriş yap',
                busy: _busy,
                onPressed: _signIn,
              ),
              const SizedBox(height: 28),
              Divider(color: _line),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : widget.onInvite,
                icon: const Icon(Icons.vpn_key_outlined),
                label: Text(_t('signin.have_invite', 'Davet kodum var')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ink,
                  backgroundColor: _surface,
                  side: BorderSide(color: _line),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: _radius(15)),
                ),
              ),
              if (_ui.feature('trainer_demo')) ...[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: _busy ? null : () => _openTrainerDemo(context),
                  style: TextButton.styleFrom(foregroundColor: _muted),
                  child: Text(
                    _t('signin.trainer_demo', 'Antrenör demosunu incele'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Redeems an invite. Signed out: checks the code, creates a login and links
/// it. Signed in without an account: links the current login.
class _InviteScreen extends StatefulWidget {
  const _InviteScreen({required this.baseUrl, this.initialCode});

  final String baseUrl;
  final String? initialCode;

  @override
  State<_InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<_InviteScreen> {
  final _codeFormKey = GlobalKey<FormState>();
  final _accountFormKey = GlobalKey<FormState>();
  late final _codeController = TextEditingController(text: widget.initialCode);
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _repeatController = TextEditingController();

  /// Set once the code has been checked.
  String? _firstName;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if ((widget.initialCode ?? '').isNotEmpty) _checkCode();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _repeatController.dispose();
    super.dispose();
  }

  User? get _user => FirebaseAuth.instance.currentUser;

  Future<void> _run(Future<void> Function() action) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authErrorMessage(error));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _checkCode() => _run(() async {
    final name = await previewInvite(
      baseUrl: widget.baseUrl,
      code: _codeController.text.trim(),
    );
    if (mounted) setState(() => _firstName = name);
  });

  Future<void> _join() async {
    if (_user == null && !_accountFormKey.currentState!.validate()) return;
    await _run(() async {
      final user =
          _user ??
          (await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          )).user!;
      final api = HttpGymApi(
        baseUrl: widget.baseUrl,
        token: ({bool refresh = false}) async =>
            (await user.getIdToken(refresh))!,
      );
      await api.acceptInvite(_codeController.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      _sessionEpoch.value++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    final firstName = _firstName;

    return Scaffold(
      appBar: AppBar(title: const Text('Davetle katıl')),
      body: _AuthScaffold(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (firstName == null) ...[
              Text(
                _t('invite.title', 'Davet kodun'),
                style: _screenTitleStyle(context),
              ),
              const SizedBox(height: 6),
              Text(
                'Antrenörünün WhatsApp\'tan gönderdiği kodu gir.',
                style: TextStyle(color: _muted, fontSize: 14),
              ),
              const SizedBox(height: 24),
              Form(
                key: _codeFormKey,
                child: TextFormField(
                  controller: _codeController,
                  autofocus: (widget.initialCode ?? '').isEmpty,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  onFieldSubmitted: (_) => _checkCode(),
                  decoration: InputDecoration(
                    labelText: 'Davet kodu',
                    hintText: 'ABCD-EFGH-JKMN-PQRS',
                    fillColor: _surface,
                    prefixIcon: Icon(Icons.vpn_key_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_error case final error?) _ErrorText(error),
              _PrimaryButton(
                label: 'Devam',
                busy: _busy,
                onPressed: _checkCode,
              ),
            ] else ...[
              Text('Merhaba $firstName!', style: _screenTitleStyle(context)),
              const SizedBox(height: 6),
              Text(
                user == null
                    ? 'Uygulamaya giriş için kullanacağın e-posta ve şifreyi '
                          'belirle.'
                    : '${user.email} hesabını üyeliğine bağlayacağız.',
                style: TextStyle(color: _muted, fontSize: 14),
              ),
              const SizedBox(height: 24),
              if (user == null)
                Form(
                  key: _accountFormKey,
                  child: AutofillGroup(
                    child: Column(
                      children: [
                        _EmailField(controller: _emailController),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.newPassword],
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Şifre (en az 8 karakter)',
                            fillColor: _surface,
                            prefixIcon: Icon(Icons.lock_outline_rounded),
                          ),
                          validator: (value) => (value ?? '').length < 8
                              ? 'En az 8 karakter olmalı'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _repeatController,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _join(),
                          decoration: InputDecoration(
                            labelText: 'Şifre (tekrar)',
                            fillColor: _surface,
                            prefixIcon: Icon(Icons.lock_outline_rounded),
                          ),
                          validator: (value) =>
                              value != _passwordController.text
                              ? 'Şifreler aynı değil'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              if (_error case final error?) _ErrorText(error),
              _PrimaryButton(
                label: user == null ? 'Hesabımı oluştur' : 'Hesabımı bağla',
                busy: _busy,
                onPressed: _join,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmailField extends StatelessWidget {
  const _EmailField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      autofillHints: const [AutofillHints.username, AutofillHints.email],
      decoration: InputDecoration(
        labelText: 'E-posta',
        fillColor: _surface,
        prefixIcon: Icon(Icons.mail_outline_rounded),
      ),
      validator: (value) => (value?.trim() ?? '').contains('@')
          ? null
          : 'Geçerli bir e-posta adresi gir',
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        message,
        style: TextStyle(
          color: _danger,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: _ink,
        foregroundColor: _onInk,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: _radius(15)),
      ),
      child: busy
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: _onInk),
            )
          : Text(label),
    );
  }
}

class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog({required this.initial});

  final String initial;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Şifreni sıfırla'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hesabının e-posta adresine bir sıfırlama bağlantısı göndereceğiz.',
              style: TextStyle(color: _muted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(labelText: 'E-posta'),
              validator: (value) => (value?.trim() ?? '').contains('@')
                  ? null
                  : 'Geçerli bir e-posta adresi gir',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Gönder')),
      ],
    );
  }
}

/// The trainer app on sample data, for a look around before signing up (and
/// for App Review). Nothing reaches the server; leaving discards it.
void _openTrainerDemo(BuildContext context) {
  final navigator = Navigator.of(context);
  navigator.push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => TrainerApp(
        api: InMemoryGymApi(),
        account: SignedInAccount(
          email: 'Demo · örnek veriler',
          signOut: navigator.pop,
        ),
      ),
    ),
  );
}
