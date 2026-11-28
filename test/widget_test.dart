import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sing_box_gui/core/storage/storage_service.dart';
import 'package:sing_box_gui/state/app_controller.dart';
import 'package:sing_box_gui/ui/shell/meridian_shell.dart';
import 'package:sing_box_gui/ui/theme/meridian_theme.dart';

void main() {
  testWidgets('Meridian shell renders the instrument console with a cold controller',
      (WidgetTester tester) async {
    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/meridian-widget-test'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: MeridianTheme.build(dark: false),
        home: MeridianShell(controller: controller),
      ),
    );
    await tester.pump();

    expect(find.text('Meridian'), findsOneWidget);
    expect(find.text('控制台'), findsOneWidget);
    expect(
      find.text('实时信号链路已建立').evaluate().isNotEmpty ||
          find.text('信号链路待命').evaluate().isNotEmpty,
      isTrue,
    );
    expect(find.text('实时吞吐示波器'), findsOneWidget);
    expect(find.text('启动隧道'), findsOneWidget);
  });
}
