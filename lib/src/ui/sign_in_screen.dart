import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth.dart';
import 'theme.dart';
import 'widgets.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  GlobalKey<FormState> _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AuthService auth) action) async {
    final auth = context.read<AuthService>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(auth);
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    _run(
      (auth) => _register
          ? auth.register(_name.text, _email.text, _password.text)
          : auth.signIn(_email.text, _password.text),
    );
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (!_validEmail(email)) {
      setState(
        () => _error = 'Enter your email above, then tap Forgot password.',
      );
      return;
    }
    await _run((auth) async {
      await auth.resetPassword(email);
      if (mounted) showMessage(context, 'Password reset link sent to $email.');
    });
  }

  static bool _validEmail(String v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    InlineSpan pill(String label, Color bg, Color fg, Color border) =>
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Pill(
              label,
              background: bg,
              foreground: fg,
              borderColor: border,
              fontSize: 15,
            ),
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
          children: [
            const Row(children: [BrandMark(), Spacer(), ThemeToggleButton()]),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text.rich(
                      TextSpan(
                        style: text.displaySmall,
                        children: [
                          const TextSpan(text: 'Every bill,\n'),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                              decoration: BoxDecoration(
                                color: p.green,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'on time.',
                                style: text.displaySmall?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Mascot(height: 136, pose: MascotPose.phone),
              ],
            ),
            const SizedBox(height: 16),
            Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 16, height: 1.9, color: p.muted),
                children: [
                  const TextSpan(text: 'Save your '),
                  pill('bills', p.laterBg, p.laterFg, p.laterBorder),
                  const TextSpan(text: ' once, get a '),
                  pill('reminder', p.soonBg, p.soonFg, p.soonBorder),
                  const TextSpan(text: ' before each due date, and track '),
                  pill('what you paid', p.paidBg, p.paidFg, p.paidBorder),
                  const TextSpan(text: '.'),
                ],
              ),
            ),
            const SizedBox(height: 28),
            if (!auth.cloudReady) ...[
              _DemoNotice(
                busy: _busy,
                onDemo: () => _run((a) => a.startDemo()),
              ),
              const SizedBox(height: 16),
            ],
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _register ? 'Create your account' : 'Sign in',
                        style: text.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _register
                            ? 'One personal account for the bills you manage.'
                            : 'Welcome back. Your bills are waiting.',
                        style: text.bodySmall,
                      ),
                      const SizedBox(height: 18),
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _run((a) => a.signInWithGoogle()),
                        icon: const Icon(Icons.account_circle_outlined),
                        label: const Text('Continue with Google'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Text(
                                'or with email',
                                style: TextStyle(fontSize: 12, color: p.muted),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                      ),
                      if (_register) ...[
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Name'),
                          validator: (v) => (v ?? '').trim().isEmpty
                              ? 'Enter your name.'
                              : null,
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Email'),
                        validator: (v) => _validEmail(v ?? '')
                            ? null
                            : 'Enter a valid email address.',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: [
                          _register
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          helperText: _register
                              ? 'At least 8 characters.'
                              : null,
                          suffixIcon: IconButton(
                            tooltip: _obscure
                                ? 'Show password'
                                : 'Hide password',
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) {
                          final value = v ?? '';
                          if (_register) {
                            return value.length < 8
                                ? 'Enter at least 8 characters.'
                                : null;
                          }
                          return value.isEmpty ? 'Enter your password.' : null;
                        },
                      ),
                      if (!_register)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _busy ? null : _forgotPassword,
                            child: const Text('Forgot password?'),
                          ),
                        )
                      else
                        const SizedBox(height: 16),
                      if (_error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.overdueBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.overdueBorder),
                          ),
                          child: Text(
                            _error!,
                            style: TextStyle(color: p.overdueFg, fontSize: 13),
                          ),
                        ),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(_register ? 'Create account' : 'Sign in'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _register = !_register;
                                _error = null;
                                _form = GlobalKey<FormState>();
                              }),
                        child: Text(
                          _register
                              ? 'Already have an account? Sign in'
                              : 'New to BaiBills? Create account',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'BaiBills only records payments you make elsewhere. '
              'It never asks for bank or e-wallet logins.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: p.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice({required this.busy, required this.onDemo});
  final bool busy;
  final VoidCallback onDemo;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.soonBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.soonBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Offline preview',
            style: TextStyle(fontWeight: FontWeight.w800, color: p.soonFg),
          ),
          const SizedBox(height: 4),
          Text(
            'Sign-in isn’t active in this preview. Try the demo with sample bills saved on this device.',
            style: TextStyle(fontSize: 13, color: p.soonFg, height: 1.45),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: busy ? null : onDemo,
            style: FilledButton.styleFrom(
              backgroundColor: p.green,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 46),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Try the demo'),
          ),
        ],
      ),
    );
  }
}
