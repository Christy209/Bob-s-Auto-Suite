import 'package:flutter/material.dart';
import 'shared/theme/app_theme.dart';
import 'services/workspace_service.dart';
import 'reports/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ VERY IMPORTANT: Initialize workspace persistence
  await WorkspaceService.init();

  runApp(const AutoSuitApp());
}

class AutoSuitApp extends StatelessWidget {
  const AutoSuitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Bob's AutoSuit",
      theme: AppTheme.lightTheme,
      home: const LoginScreen(),
    );
  }
}
