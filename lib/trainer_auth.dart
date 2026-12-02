part of 'trainer_app.dart';

/// The signed-in user as the rest of the app sees it.
class SignedInAccount {
  const SignedInAccount({required this.email, required this.signOut});

  final String email;
  final VoidCallback signOut;
}

/// Shows the sign-in screen until a Firebase user is signed in, then the
/// trainer app talking to [baseUrl] with that user's ID token.
class SignInGate extends StatelessWidget {
  const SignInGate({super.key, required this.baseUrl});

  final String baseUrl;

  @override
  Widget build(BuildContext context) {
    final auth = FirebaseAuth.instance;
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      initialData: auth.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;
        if (user == null) return const _SignInScreen();
        return TrainerApp(
          // A different user gets a fresh app state.
          key: ValueKey(user.uid),
          api: HttpGymApi(
            baseUrl: baseUrl,
            token: ({bool refresh = false}) async {
              final token = await user.getIdToken(refresh);
              if (token == null) throw StateError('no ID token');
              return token;
            },
          ),
          account: SignedInAccount(
            email: user.email ?? '',
            signOut: () => auth.signOut(),
          ),
        );
      },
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
  'too-many-requests' =>
    'Çok fazla deneme yapıldı. Birkaç dakika bekleyip tekrar dene.',
  'network-request-failed' => 'İnternet bağlantını kontrol edip tekrar dene.',
  _ => 'Giriş yapılamadı. Tekrar dene.',
};

class _SignInScreen extends StatefulWidget {
  const _SignInScreen();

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
                child: Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _BrandHeader(),
                        const SizedBox(height: 40),
                        Text('Giriş yap', style: _screenTitleStyle(context)),
                        const SizedBox(height: 6),
                        const Text(
                          'Antrenör hesabınla devam et.',
                          style: TextStyle(color: _muted, fontSize: 14),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          autofillHints: const [
                            AutofillHints.username,
                            AutofillHints.email,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'E-posta',
                            fillColor: Colors.white,
                            prefixIcon: Icon(Icons.mail_outline_rounded),
                          ),
                          validator: (value) =>
                              (value?.trim() ?? '').contains('@')
                              ? null
                              : 'Geçerli bir e-posta adresi gir',
                        ),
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
                            fillColor: Colors.white,
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() {
                                _obscure = !_obscure;
                              }),
                              tooltip: _obscure
                                  ? 'Şifreyi göster'
                                  : 'Şifreyi gizle',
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
                            child: const Text('Şifremi unuttum'),
                          ),
                        ),
                        if (_error case final error?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              error,
                              style: const TextStyle(
                                color: _danger,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        FilledButton(
                          onPressed: _busy ? null : _signIn,
                          style: FilledButton.styleFrom(
                            backgroundColor: _ink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: _busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Giriş yap'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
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
            const Text(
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
