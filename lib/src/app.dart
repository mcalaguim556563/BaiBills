import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth.dart';
import 'bill_store.dart';
import 'reminders.dart';
import 'storage/bill_repository.dart';
import 'ui/shell.dart';
import 'ui/sign_in_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

class BaiBillsApp extends StatefulWidget {
  const BaiBillsApp({
    super.key,
    required this.auth,
    required this.repository,
    required this.reminders,
    this.clock,
    this.themeController,
  });

  final AuthService auth;
  final BillRepository repository;
  final Reminders reminders;
  final DateTime Function()? clock;
  final ThemeController? themeController;

  @override
  State<BaiBillsApp> createState() => _BaiBillsAppState();
}

class _BaiBillsAppState extends State<BaiBillsApp> {
  late final ThemeController _ownedTheme =
      widget.themeController ?? ThemeController();

  @override
  void dispose() {
    if (widget.themeController == null) _ownedTheme.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>.value(value: widget.auth),
        ChangeNotifierProvider<ThemeController>.value(value: _ownedTheme),
        ChangeNotifierProvider(
          create: (_) => BillStore(
            repository: widget.repository,
            reminders: widget.reminders,
            clock: widget.clock,
          ),
        ),
      ],
      child: AnimatedBuilder(
        animation: _ownedTheme,
        builder: (context, _) => MaterialApp(
          title: 'BaiBills',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: _ownedTheme.mode,
          // Phone-width layout when previewed in a wide browser.
          builder: (context, child) {
            final p = BaiPalette.of(context);
            return ColoredBox(
              color: p.backdrop,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: child,
                ),
              ),
            );
          },
          home: const _LaunchGate(),
        ),
      ),
    );
  }
}

class _LaunchGate extends StatefulWidget {
  const _LaunchGate();

  @override
  State<_LaunchGate> createState() => _LaunchGateState();
}

class _LaunchGateState extends State<_LaunchGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  late final Animation<double> _mascotFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.42, curve: Curves.easeOut),
  );
  late final Animation<double> _mascotScale = Tween(begin: 0.72, end: 1.0)
      .animate(
        CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.0, 0.48, curve: Curves.easeOutBack),
        ),
      );
  late final Animation<Offset> _mascotSlide =
      Tween(begin: const Offset(0, 0.14), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
        ),
      );
  late final Animation<double> _brandFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.22, 0.62, curve: Curves.easeOut),
  );
  late final Animation<Offset> _brandSlide =
      Tween(begin: const Offset(0, 0.2), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.22, 0.64, curve: Curves.easeOutCubic),
        ),
      );
  late final Animation<double> _taglineFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.42, 0.78, curve: Curves.easeOut),
  );

  bool _done = false;
  bool _promptedPermission = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _done = true);
        _askNotificationsOnce();
      }
    });
    _controller.forward();
  }

  Future<void> _askNotificationsOnce() async {
    if (_promptedPermission) return;
    _promptedPermission = true;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    final store = context.read<BillStore>();
    if (!store.reminders.supported) return;
    if (await store.reminders.hasPermission()) return;

    final granted = await store.reminders.requestPermission();
    if (!mounted) return;
    if (granted) {
      if (store.owner != null) await store.rescheduleAll();
      return;
    }

    const skipKey = 'baibills.skipped_notif_prompt';
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(skipKey) == true) return;
    } catch (_) {}
    if (!mounted) return;

    final open = await showDialog<bool>(
      context: context,
      builder: (context) {
        final p = BaiPalette.of(context);
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          icon: CircleAvatar(
            radius: 26,
            backgroundColor: p.mint,
            child: Icon(
              Icons.notifications_active_outlined,
              color: p.greenDeep,
              size: 26,
            ),
          ),
          title: const Text('Stay ahead of due dates'),
          content: const Text(
            'Turn on notifications in phone settings so BaiBills can alert you before your bills are due.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: p.green),
              child: const Text('Open settings'),
            ),
          ],
        );
      },
    );
    if (open == true) {
      await store.reminders.openSettings();
    } else if (open == false) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(skipKey, true);
      } catch (_) {}
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_done && MediaQuery.disableAnimationsOf(context)) {
      _done = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _askNotificationsOnce(),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      child: _done
          ? const AuthGate(key: ValueKey('auth-gate'))
          : Scaffold(
              key: const ValueKey('launch-splash'),
              backgroundColor: p.canvas,
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FadeTransition(
                      opacity: _mascotFade,
                      child: SlideTransition(
                        position: _mascotSlide,
                        child: ScaleTransition(
                          scale: _mascotScale,
                          child: const Mascot(
                            height: 150,
                            pose: MascotPose.celebrate,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FadeTransition(
                      opacity: _brandFade,
                      child: SlideTransition(
                        position: _brandSlide,
                        child: const BrandMark(size: 42),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FadeTransition(
                      opacity: _taglineFade,
                      child: Text(
                        'Every bill, on time.',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    return StreamBuilder<AppUser?>(
      stream: auth.changes,
      initialData: auth.current,
      builder: (context, snapshot) {
        final user = snapshot.data;
        if (user == null) return const SignInScreen();
        return _Session(key: ValueKey(user.id), user: user);
      },
    );
  }
}

class _Session extends StatefulWidget {
  const _Session({super.key, required this.user});
  final AppUser user;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  @override
  void initState() {
    super.initState();
    final store = context.read<BillStore>();
    // Deferred: opening notifies listeners, which must not happen mid-build.
    Future.microtask(
      () => store.open(widget.user.id, seedSamples: widget.user.demo),
    );
  }

  @override
  Widget build(BuildContext context) => const Shell();
}
