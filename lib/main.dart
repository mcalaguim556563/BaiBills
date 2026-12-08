import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/auth.dart';
import 'src/reminders.dart';
import 'src/storage/repository_factory.dart';
import 'src/ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final authFuture = AuthService.create();
  final remindersFuture = Reminders.create();
  final themeFuture = ThemeController.load();
  final auth = await authFuture;
  final reminders = await remindersFuture;
  final theme = await themeFuture;
  runApp(
    BaiBillsApp(
      auth: auth,
      repository: createRepository(),
      reminders: reminders,
      themeController: theme,
    ),
  );
}
