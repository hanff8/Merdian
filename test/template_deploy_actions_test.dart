import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/config/subscribe_template.dart';
import 'package:merdian/core/models/app_settings.dart';
import 'package:merdian/core/models/profile_entry.dart';
import 'package:merdian/core/models/proxy_node.dart';
import 'package:merdian/core/storage/storage_service.dart';
import 'package:merdian/state/app_controller.dart';
import 'package:merdian/ui/screens/template_deploy_screen.dart';
import 'package:merdian/ui/theme/merdian_theme.dart';

/// 「模板与部署」页的模板预览与「导入为当前配置」测试。
///
/// 覆盖两条用户可见需求：
///   1. 预览模板本体（名称 / 描述 / 来源 / 字节数 / 完整 JSON）；
///   2. 把生成后的配置导入「订阅与配置」并自动生效。
ProfileEntry _profile() => ProfileEntry(
      id: 'p',
      name: 'demo',
      kind: ProfileKind.subscription,
      updatedAt: DateTime(2026, 1, 1),
      nodes: const [
        ProxyNode(
          tag: '香港 IEPL 01',
          protocol: 'vless',
          server: 'hk1.example.net',
          serverPort: 443,
          outboundConfig: {
            'type': 'vless',
            'tag': '香港 IEPL 01',
            'server': 'hk1.example.net',
            'server_port': 443,
            'uuid': '11111111-1111-1111-1111-111111111111',
          },
        ),
        ProxyNode(
          tag: '日本 东京 01',
          protocol: 'trojan',
          server: 'jp1.example.net',
          serverPort: 443,
          outboundConfig: {
            'type': 'trojan',
            'tag': '日本 东京 01',
            'server': 'jp1.example.net',
            'server_port': 443,
            'password': 'p',
          },
        ),
      ],
    );

Future<void> _settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _pumpPage(WidgetTester tester, AppController controller) async {
  tester.view.physicalSize = const Size(1400, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(MaterialApp(
    theme: MerdianTheme.build(dark: false),
    home: Scaffold(body: TemplateDeployScreen(controller: controller)),
  ));
  await _settle(tester);
}

void main() {
  late AppController controller;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory(
      '${Directory.systemTemp.path}/merdian_deploy_actions_'
      '${DateTime.now().millisecondsSinceEpoch}',
    );
    tempDir.createSync(recursive: true);
    final storage = StorageService(overrideBaseDir: tempDir.path);
    final settings = await storage.loadSettings();
    await storage.saveSettings(
      settings.copyWith(
        enginePreference: EngineDriverPreference.externalProcess,
      ),
    );
    await storage.saveTemplates(SubscribeTemplateCatalog.builtIns);
    await storage.saveProfiles([_profile()]);
    await storage.saveActiveProfileId('p');

    controller = AppController(
      storage: StorageService(overrideBaseDir: tempDir.path),
    );
    await controller.initialize();
  });

  tearDownAll(() async {
    controller.dispose();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets('路由编辑页签已从本页移除', (tester) async {
    await _pumpPage(tester, controller);

    expect(find.text('模板生成'), findsOneWidget);
    expect(find.text('OpenWrt 部署'), findsOneWidget);
    expect(find.text('路由编辑'), findsNothing);
  });

  testWidgets('预览模板展示名称、描述、来源、字节数与完整 JSON', (tester) async {
    await _pumpPage(tester, controller);

    await tester.tap(find.text('预览模板'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('模板预览 · TUN 完整模板'),
      findsOneWidget,
    );
    expect(find.text('内置模板'), findsOneWidget);
    expect(find.textContaining('字节数'), findsOneWidget);
    // 模板 JSON 以 SelectableText 渲染，应包含 TUN 入站字段。
    final previewTexts = tester.widgetList<SelectableText>(
      find.byType(SelectableText),
    );
    expect(
      previewTexts.any((widget) => widget.data?.contains('"tun-in"') ?? false),
      isTrue,
      reason: '预览应展示模板本体的完整 JSON',
    );

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
  });

  testWidgets('分组模板预览展示动态生成说明与当前配置参考', (tester) async {
    await _pumpPage(tester, controller);

    await tester.tap(find.textContaining('内置 · TUN 完整模板'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('分组增强模板').last);
    await _settle(tester);

    await tester.tap(find.text('预览模板'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('按当前配置中的节点动态生成地区组与应用组'),
      findsOneWidget,
    );
    expect(find.text('当前已生成配置（参考）'), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
  });

  testWidgets('导入为当前配置写入订阅与配置并设为当前', (tester) async {
    await _pumpPage(tester, controller);

    final before = controller.profiles.length;
    await tester.tap(find.text('导入为当前配置'));
    await _settle(tester);

    expect(controller.profiles.length, before + 1);
    final imported = controller.profiles.last;
    expect(imported.name, contains('模板配置'));
    expect(controller.activeProfile?.id, imported.id);
    expect(
      find.textContaining('并设为当前配置'),
      findsOneWidget,
      reason: '导入成功应给出提示',
    );
  });
}
