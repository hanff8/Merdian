import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/storage/storage_service.dart';
import 'package:merdian/state/app_controller.dart';
import 'package:merdian/ui/shell/merdian_shell.dart';
import 'package:merdian/ui/theme/merdian_theme.dart';

void main() {
  testWidgets('Merdian shell renders the instrument console with a cold controller',
      (WidgetTester tester) async {
    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/merdian-widget-test'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: MerdianTheme.build(dark: false),
        home: MerdianShell(controller: controller),
      ),
    );
    await tester.pump();

    expect(find.text('Merdian'), findsOneWidget);
    expect(find.text('控制台'), findsOneWidget);
    expect(find.text('未连接'), findsAtLeastNWidgets(1));
    expect(find.text('实时吞吐示波器'), findsOneWidget);
    expect(find.text('启动代理'), findsOneWidget);
    expect(find.text('系统代理'), findsOneWidget);
    expect(find.text('路由模式'), findsOneWidget);
  });
}
