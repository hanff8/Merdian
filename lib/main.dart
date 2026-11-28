import 'dart:ui';

import 'package:flutter/material.dart';

import 'state/app_controller.dart';
import 'ui/shell/meridian_shell.dart';
import 'ui/theme/meridian_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();
  await controller.initialize();
  runApp(MeridianApp(controller: controller));
}

class MeridianApp extends StatefulWidget {
  const MeridianApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<MeridianApp> createState() => _MeridianAppState();
}

class _MeridianAppState extends State<MeridianApp> {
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
          title: 'Meridian',
          debugShowCheckedModeBanner: false,
          theme: MeridianTheme.build(dark: false),
          darkTheme: MeridianTheme.build(dark: true),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: MeridianShell(controller: widget.controller),
        );
      },
    );
  }
}
