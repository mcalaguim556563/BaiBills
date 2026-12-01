import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/auth.dart';
import 'src/reminders.dart';
import 'src/storage/repository_factory.dart';
import 'src/ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = await AuthService.create();
  final reminders = await Reminders.create();
  final theme = await ThemeController.load();
  runApp(
    BaiBillsApp(
      auth: auth,
      repository: createRepository(),
      reminders: reminders,
      themeController: theme,
    ),
  );
}
