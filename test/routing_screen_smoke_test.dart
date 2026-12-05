import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/storage/storage_service.dart';
import 'package:merdian/state/app_controller.dart';
import 'package:merdian/ui/screens/routing_screen.dart';
import 'package:merdian/ui/theme/merdian_theme.dart';

void main() {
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
