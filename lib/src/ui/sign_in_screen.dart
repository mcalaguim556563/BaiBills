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
    FocusScope.of(context).unfocus();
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
    final fieldStyle = text.bodyMedium?.copyWith(fontSize: 13.5);
    const fieldPad = EdgeInsets.symmetric(horizontal: 14, vertical: 11);
    final compactButton = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 28).clamp(
                  0,
                  double.infinity,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          BrandMark(size: 28),
                          Spacer(),
                          ThemeToggleButton(),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Every bill, on time.',
                                  style: TextStyle(
                                    fontSize: 21,
                                    height: 1.2,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: p.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Track monthly due dates and payments.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Mascot(height: 66, pose: MascotPose.phone),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (!auth.cloudReady) ...[
                        _DemoNotice(
                          busy: _busy,
                          onDemo: () => _run((a) => a.startDemo()),
                        ),
                        const SizedBox(height: 10),
                      ],
                      SoftCard(
                        padding: const EdgeInsets.all(16),
                        child: Form(
                          key: _form,
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _register ? 'Create account' : 'Sign in',
                                  style: text.titleMedium?.copyWith(
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => _run((a) => a.signInWithGoogle()),
                                  style: compactButton,
                                  icon: const Icon(
                                    Icons.account_circle_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Continue with Google'),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      const Expanded(child: Divider()),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Text(
                                          'or',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: p.muted,
                                          ),
                                        ),
                                      ),
                                      const Expanded(child: Divider()),
                                    ],
                                  ),
                                ),
                                if (_register) ...[
                                  TextFormField(
                                    controller: _name,
                                    style: fieldStyle,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    autofillHints: const [AutofillHints.name],
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Name',
                                      isDense: true,
                                      contentPadding: fieldPad,
                                    ),
                                    validator: (v) => (v ?? '').trim().isEmpty
                                        ? 'Enter your name.'
                                        : null,
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                TextFormField(
                                  controller: _email,
                                  style: fieldStyle,
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  autofillHints: const [AutofillHints.email],
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    isDense: true,
                                    contentPadding: fieldPad,
                                  ),
                                  validator: (v) => _validEmail(v ?? '')
                                      ? null
                                      : 'Enter a valid email address.',
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _password,
                                  style: fieldStyle,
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
                                    isDense: true,
                                    contentPadding: fieldPad,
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
                                        size: 19,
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
                                    return value.isEmpty
                                        ? 'Enter your password.'
                                        : null;
                                  },
                                ),
                                if (!_register)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _busy ? null : _forgotPassword,
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(48, 34),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        textStyle: const TextStyle(
                                          fontFamily: fontFamily,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      child: const Text('Forgot password?'),
                                    ),
                                  )
                                else
                                  const SizedBox(height: 12),
                                if (_error != null)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: p.overdueBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: p.overdueBorder,
                                      ),
                                    ),
                                    child: Text(
                                      _error!,
                                      style: TextStyle(
                                        color: p.overdueFg,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                FilledButton(
                                  onPressed: _busy ? null : _submit,
                                  style: compactButton,
                                  child: _busy
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          _register
                                              ? 'Create account'
                                              : 'Sign in',
                                        ),
                                ),
                                const SizedBox(height: 2),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => setState(() {
                                          _register = !_register;
                                          _error = null;
                                          _form = GlobalKey<FormState>();
                                        }),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 36),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    textStyle: const TextStyle(
                                      fontFamily: fontFamily,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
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
                    ],
                  ),
                ],
              ),
            ),
          ),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: p.soonBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.soonBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Offline preview',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: p.soonFg,
                  ),
                ),
                Text(
                  'Try sample bills on this device.',
                  style: TextStyle(fontSize: 11.5, color: p.soonFg),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: busy ? null : onDemo,
            style: FilledButton.styleFrom(
              backgroundColor: p.green,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Try the demo'),
          ),
        ],
      ),
    );
  }
}
