import 'package:flutter/foundation.dart';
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
  bool _busy = false;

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
    final store = context.read<BillStore>();
    final themeCtrl = context.watch<ThemeController>();
    final user = auth.current;
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    final initial = (user?.firstName ?? '?').characters.first;
    final isDemo = user?.demo == true;

    Widget row(IconData icon, String title, String value) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: p.green),
      title: Text(title),
      subtitle: Text(value, style: text.bodySmall),
    );

    return ListView(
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
          ],
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                onSelectionChanged: (modes) => themeCtrl.setMode(modes.first),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              row(
                Icons.lock_outline_rounded,
                'Your bills',
                kIsWeb
                    ? 'Saved in this browser for this account only.'
                    : 'Saved securely on this phone for this account only.',
              ),
              row(
                Icons.notifications_none_rounded,
                'Reminders',
                store.reminders.supported
                    ? 'Android notifications, Philippine time, work offline.'
                    : 'Delivered by the Android app.',
              ),
              row(
                Icons.person_outline_rounded,
                'Personal account',
                'For your own household bills only. No bank or e-wallet logins required.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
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
          'Signing out cancels this account’s reminders on this phone. Your bills '
          'stay saved for when you sign in again.',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
      ],
    );
  }
}
