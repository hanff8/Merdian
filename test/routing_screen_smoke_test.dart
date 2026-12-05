import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/models/profile_entry.dart';
import 'package:merdian/core/storage/storage_service.dart';
import 'package:merdian/state/app_controller.dart';
import 'package:merdian/ui/screens/routing_screen.dart';
import 'package:merdian/ui/theme/merdian_theme.dart';

/// 带原生 JSON 配置的控制器：初始化会反向导入，unsupported 列表非空。
///
/// 必须在 setUpAll 里建：`testWidgets` 的 fake-async 不会推进真实文件 IO。
late AppController _unsupportedController;

void main() {
  setUpAll(() async {
    final dir = Directory(
      '${Directory.systemTemp.path}/merdian_routing_unsupported',
    );
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final storage = StorageService(overrideBaseDir: dir.path);
    await storage.saveProfiles([
      ProfileEntry(
        id: 'raw',
        name: 'raw',
        kind: ProfileKind.localConfig,
        updatedAt: DateTime(2026, 1, 1),
        rawSingBoxJson: jsonEncode({
          'outbounds': [
            {'type': 'direct', 'tag': 'direct'},
            {
              'type': 'vless',
              'tag': 'node',
              'server': 'hk.example.net',
              'server_port': 443,
              'uuid': '11111111-1111-1111-1111-111111111111',
            },
          ],
          'dns': {
            'servers': [
              {'type': 'udp', 'tag': 'dns-direct', 'server': '223.5.5.5'},
              {'type': 'local', 'tag': 'dns-local'},
            ],
            'rules': [
              // DnsRule 没有 type 字段。
              {
                'type': 'host',
                'domain_suffix': ['pinned.example'],
                'server': 'dns-direct',
              },
            ],
            'final': 'dns-direct',
          },
          'route': {
            'rules': [
              {'domain_suffix': ['ok.example'], 'outbound': 'node'},
              {'network': 'udp', 'outbound': 'node'},
            ],
            'final': 'node',
          },
        }),
      ),
    ]);
    await storage.saveActiveProfileId('raw');
    _unsupportedController = AppController(storage: storage);
    await _unsupportedController.initialize();
  });

  tearDownAll(() => _unsupportedController.dispose());

  testWidgets('RoutingScreen renders all five tabs without error',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/merdian-routing-smoke'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MerdianTheme.build(dark: false),
        home: Scaffold(body: RoutingScreen(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    // Tab 1: DNS 设置
    expect(find.text('DNS 设置'), findsWidgets);

    // Tab 2: DNS 规则
    await tester.tap(find.text('DNS 规则').first);
    await tester.pumpAndSettle();

    // Tab 3: 路由策略
    await tester.tap(find.text('路由策略').first);
    await tester.pumpAndSettle();

    // Tab 4: 路由规则
    await tester.tap(find.text('路由规则').first);
    await tester.pumpAndSettle();

    // Tab 5: 路由编辑（尚无配置时显示引导）
    await tester.tap(find.text('路由编辑').first);
    await tester.pumpAndSettle();

    expect(find.text('暂无可编辑的配置'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DNS 设置页签提供「覆盖原配置」开关并写回设置', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/merdian-routing-smoke'),
    );
    addTearDown(controller.dispose);
    expect(controller.settings.overrideProfileDnsRoute, isFalse);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MerdianTheme.build(dark: false),
        home: Scaffold(body: RoutingScreen(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('覆盖原配置的 DNS 与路由'), findsOneWidget);

    await tester.tap(find.byType(Switch).first);
    // updateSettings 里有真实文件 IO，testWidgets 的 fake-async 不会推进它。
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    expect(controller.settings.overrideProfileDnsRoute, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('配置文件自带但界面无法编辑的规则会提示用户', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final controller = _unsupportedController;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MerdianTheme.build(dark: false),
        home: Scaffold(body: RoutingScreen(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('DNS 规则').first);
    await tester.pumpAndSettle();
    expect(
      find.text('有 1 条配置文件自带的规则无法在界面中编辑，运行时仍按原配置生效'),
      findsOneWidget,
    );

    await tester.tap(find.text('路由规则').first);
    await tester.pumpAndSettle();
    expect(
      find.text('有 1 条配置文件自带的规则无法在界面中编辑，运行时仍按原配置生效'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('路由编辑页签顶部说明它编辑的是模板草稿', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/merdian-routing-smoke'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MerdianTheme.build(dark: false),
        home: Scaffold(body: RoutingScreen(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('路由编辑').first);
    await tester.pumpAndSettle();

    expect(
      find.text('此页编辑的是「模板与部署」的配置草稿，不直接影响当前运行配置'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('路由编辑页签共享模板生成的配置草稿', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final controller = AppController(
      storage: StorageService(overrideBaseDir: '/tmp/merdian-routing-smoke'),
    );
    addTearDown(controller.dispose);

    controller.templateConfig.controller.text = const JsonEncoder.withIndent(
      '  ',
    ).convert(<String, dynamic>{
      'outbounds': [
        {
          'type': 'selector',
          'tag': 'proxy',
          'outbounds': ['direct'],
        },
        {'type': 'direct', 'tag': 'direct'},
      ],
      'route': {
        'rules': [
          {
            'domain_suffix': ['.cn'],
            'outbound': 'direct',
          },
        ],
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MerdianTheme.build(dark: false),
        home: Scaffold(body: RoutingScreen(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('路由编辑').first);
    await tester.pumpAndSettle();

    expect(find.text('策略组'), findsOneWidget);
    expect(find.text('路由规则'), findsWidgets);
    expect(find.text('proxy'), findsWidgets);
    expect(find.textContaining('domain_suffix: .cn'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
