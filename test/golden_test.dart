import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sing_box_gui/core/storage/storage_service.dart';
import 'package:sing_box_gui/state/app_controller.dart';
import 'package:sing_box_gui/ui/shell/meridian_shell.dart';
import 'package:sing_box_gui/ui/theme/meridian_theme.dart';

void main() {
  testWidgets('render dashboard golden', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/meridian-golden-test'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MeridianTheme.build(dark: false),
        home: MeridianShell(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('golden/dashboard_light.png'),
    );
  });

  testWidgets('render dashboard golden in dark mode', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/meridian-golden-test-dark'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MeridianTheme.build(dark: true),
        home: MeridianShell(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('golden/dashboard_dark.png'),
    );
  });
}
