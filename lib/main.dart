import 'dart:ui';

import 'package:flutter/material.dart';

import 'state/app_controller.dart';
import 'ui/shell/merdian_shell.dart';
import 'ui/theme/merdian_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();
  await controller.initialize();
  runApp(MerdianApp(controller: controller));
}

class MerdianApp extends StatefulWidget {
  const MerdianApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<MerdianApp> createState() => _MerdianAppState();
}

class _MerdianAppState extends State<MerdianApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: () async {
        if (widget.controller.isConnected) {
          await widget.controller.stopTunnel();
        }
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final dark = widget.controller.settings.darkMode;
        return MaterialApp(
          title: 'Merdian',
          debugShowCheckedModeBanner: false,
          theme: MerdianTheme.build(dark: false),
          darkTheme: MerdianTheme.build(dark: true),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: MerdianShell(controller: widget.controller),
        );
      },
    );
  }
}
