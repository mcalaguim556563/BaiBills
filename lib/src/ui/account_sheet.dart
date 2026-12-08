import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth.dart';
import '../bill_store.dart';
import 'theme.dart';
import 'widgets.dart';

class AccountSheet extends StatefulWidget {
  const AccountSheet({super.key});

  @override
  State<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<AccountSheet> {
  final _profileForm = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _householdCtrl = TextEditingController();
  bool _editing = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthService>().current;
    _syncControllers(user);
    context.read<AuthService>().loadProfileDetails().then((_) {
      if (!mounted || _editing) return;
      _syncControllers(context.read<AuthService>().current);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _householdCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(AppUser? user) {
    _nameCtrl.text = user?.name.isNotEmpty == true
        ? user!.name
        : user?.firstName ?? '';
    _phoneCtrl.text = user?.phone ?? '';
    _householdCtrl.text = user?.household ?? '';
  }

  Future<void> _saveProfile() async {
    if (!_profileForm.currentState!.validate() || _busy) return;
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthService>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await auth.updateProfile(
        name: _nameCtrl.text,
        phone: _phoneCtrl.text,
        household: _householdCtrl.text,
      );
      if (!mounted) return;
      setState(() => _editing = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Profile updated')));
    } on AuthFailure catch (failure) {
      if (mounted) showMessage(context, failure.message);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not update your profile.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final store = context.read<BillStore>();
    final auth = context.read<AuthService>();
    Navigator.pop(context);
    await store.close();
    await auth.signOut();
  }

  Future<void> _resetPassword(String email) async {
    final auth = context.read<AuthService>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await auth.resetPassword(email);
      if (!mounted) return;
      Navigator.pop(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Password reset link sent to $email.')),
        );
    } on AuthFailure catch (failure) {
      if (mounted) showMessage(context, failure.message);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not send reset email.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount() async {
    final p = BaiPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your account and removes all bills and '
          'payment history saved on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: p.overdueFg),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final store = context.read<BillStore>();
    final auth = context.read<AuthService>();
    final owner = store.owner;
    setState(() => _busy = true);
    try {
      await auth.deleteAccount();
      await store.clearAccountData(owner);
      if (mounted) Navigator.pop(context);
    } on AuthFailure catch (failure) {
      if (mounted) showMessage(context, failure.message);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not delete your account.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    final themeCtrl = context.watch<ThemeController>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);

    return StreamBuilder<AppUser?>(
      stream: auth.changes,
      initialData: auth.current,
      builder: (context, snapshot) {
        final user = snapshot.data ?? auth.current;
        final initial = (user?.firstName ?? '?').characters.first;
        final isDemo = user?.demo == true;
        final hasExtra =
            (user?.phone.isNotEmpty == true) ||
            (user?.household.isNotEmpty == true);

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: p.mint,
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: p.greenDeep,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name.isNotEmpty == true
                              ? user!.name
                              : user?.firstName ?? '',
                          style: text.titleLarge,
                        ),
                        Text(user?.email ?? '', style: text.bodySmall),
                      ],
                    ),
                  ),
                  Pill(
                    isDemo ? 'Demo' : 'Signed in',
                    background: isDemo ? p.soonBg : p.paidBg,
                    foreground: isDemo ? p.soonFg : p.paidFg,
                    borderColor: isDemo ? p.soonBorder : p.paidBorder,
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: _editing ? 'Close profile editor' : 'Edit profile',
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            if (!_editing) _syncControllers(user);
                            _editing = !_editing;
                          }),
                    icon: Icon(
                      _editing ? Icons.close_rounded : Icons.edit_outlined,
                      color: p.greenDeep,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _editing
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SoftCard(
                          padding: const EdgeInsets.all(16),
                          child: Form(
                            key: _profileForm,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text('Edit profile', style: text.titleMedium),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _nameCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    labelText: 'Full name',
                                  ),
                                  validator: (v) => (v ?? '').trim().isEmpty
                                      ? 'Enter your name.'
                                      : null,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'Mobile number (optional)',
                                    hintText: 'e.g. 0917 123 4567',
                                  ),
                                  validator: (v) {
                                    final raw = (v ?? '').trim();
                                    if (raw.isEmpty) return null;
                                    if (RegExp(r'[A-Za-z]').hasMatch(raw)) {
                                      return 'Enter numbers only.';
                                    }
                                    final digits = raw.replaceAll(
                                      RegExp(r'\D'),
                                      '',
                                    );
                                    if (digits.length < 7) {
                                      return 'Enter a valid mobile number.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _householdCtrl,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  decoration: const InputDecoration(
                                    labelText: 'Household / address (optional)',
                                    hintText: 'e.g. Home · Davao City',
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: _busy
                                            ? null
                                            : () => setState(() {
                                                _editing = false;
                                                _syncControllers(user);
                                              }),
                                        child: const Text('Cancel'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: _busy ? null : _saveProfile,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: p.green,
                                        ),
                                        child: Text(_busy ? 'Saving…' : 'Save'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : hasExtra
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SoftCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: Column(
                            children: [
                              if (user!.phone.isNotEmpty)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.phone_outlined,
                                    color: p.green,
                                  ),
                                  title: const Text('Mobile number'),
                                  subtitle: Text(
                                    user.phone,
                                    style: text.bodySmall,
                                  ),
                                ),
                              if (user.household.isNotEmpty)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.home_outlined,
                                    color: p.green,
                                  ),
                                  title: const Text('Household'),
                                  subtitle: Text(
                                    user.household,
                                    style: text.bodySmall,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SoftCard(
                          onTap: () => setState(() {
                            _syncControllers(user);
                            _editing = true;
                          }),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.badge_outlined, color: p.green),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Add phone number or household info',
                                  style: text.bodyMedium,
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: p.muted),
                            ],
                          ),
                        ),
                      ),
              ),
              SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Appearance', style: text.titleMedium),
                    const SizedBox(height: 8),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_outlined, size: 18),
                          label: Text('Auto'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined, size: 18),
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined, size: 18),
                          label: Text('Dark'),
                        ),
                      ],
                      selected: {themeCtrl.mode},
                      onSelectionChanged: (modes) =>
                          themeCtrl.setMode(modes.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (!isDemo && user != null && user.email.isNotEmpty) ...[
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _resetPassword(user.email),
                  icon: const Icon(Icons.lock_reset_rounded),
                  label: const Text('Reset password'),
                ),
                const SizedBox(height: 10),
              ],
              FilledButton.icon(
                onPressed: _busy ? null : _signOut,
                icon: const Icon(Icons.logout_rounded),
                label: Text(isDemo ? 'Leave demo' : 'Sign out'),
              ),
              if (!isDemo && user != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _busy ? null : _deleteAccount,
                  style: TextButton.styleFrom(foregroundColor: p.overdueFg),
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Delete account'),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                'Your bills stay saved on this device when you sign out.',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }
}
