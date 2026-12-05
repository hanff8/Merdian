import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/config/builtin_template.dart';
import 'package:merdian/core/config/config_importer.dart';
import 'package:merdian/core/config/config_synthesizer.dart';
import 'package:merdian/core/config/dns_route_builder.dart';
import 'package:merdian/core/config/outbound_graph.dart';
import 'package:merdian/core/engine/ffi_engine.dart';
import 'package:merdian/core/models/app_settings.dart';
import 'package:merdian/core/models/profile_entry.dart';
import 'package:merdian/core/models/proxy_node.dart';

/// 「不覆盖」时配置文件是运行时的唯一真源：GUI 必须能从配置反向读出
/// 五个页签的内容。这些用例锁定三件事：
///   1. 精简合成 → 反向导入是往返一致的（不会因为导入把设置改乱）；
///   2. 出站 tag 不叫 proxy 的原生配置，导入后用户规则写的是真实 tag，
///      整份配置能通过真实内核 start（check 不校验引用完整性）；
///   3. 界面无法表达的规则进 unsupported，而不是被静默丢弃。

ProfileEntry _profile() {
  return ProfileEntry(
    id: 'p',
    name: 'demo',
    kind: ProfileKind.subscription,
    updatedAt: DateTime(2026, 1, 1),
    nodes: const [
      ProxyNode(
        tag: 'hk-01',
        protocol: 'vless',
        server: 'hk.example.net',
        serverPort: 443,
        outboundConfig: {
          'type': 'vless',
          'tag': 'hk-01',
          'server': 'hk.example.net',
          'server_port': 443,
          'uuid': '11111111-1111-1111-1111-111111111111',
        },
      ),
    ],
  );
}

ProfileEntry _rawProfile(Map<String, dynamic> raw) {
  return ProfileEntry(
    id: 'raw',
    name: 'raw',
    kind: ProfileKind.localConfig,
    updatedAt: DateTime(2026, 1, 1),
    rawSingBoxJson: jsonEncode(raw),
  );
}

Map<String, dynamic> _decode(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

List<Map<String, dynamic>> _routeRules(Map<String, dynamic> config) =>
    (((config['route'] as Map)['rules'] as List? ?? const []))
        .cast<Map<String, dynamic>>();

void main() {
  group('反向导入：精简合成的往返一致', () {
    test('ConfigSynthesizer.buildConfigMap → 导入 → 五个页签字段与原设置一致', () {
      const original = AppSettings(
        dnsEnabled: true,
        dnsFinal: 'dns-remote',
        dnsIndependentCache: true,
        remoteDns: 'https://1.1.1.1/dns-query',
        directDns: '223.5.5.5',
        routeFinal: 'proxy',
        routeAutoDetectInterface: true,
      );

      final config = ConfigSynthesizer.buildConfigMap(
        profile: _profile(),
        settings: original,
      );
      final result = importDnsRouteFromConfig(config, original);
      final imported = result.settings;

      // 页签 1：DNS 设置
      expect(imported.dnsEnabled, original.dnsEnabled);
      expect(imported.dnsFinal, original.dnsFinal);
      expect(imported.dnsIndependentCache, original.dnsIndependentCache);
      expect(imported.remoteDns, original.remoteDns);
      expect(imported.directDns, original.directDns);
      // 页签 2：DNS 规则（含内置三条的 id，绕过开关与「恢复默认」继续有效）
      expect(
        imported.dnsRules.map((r) => r.id),
        original.dnsRules.map((r) => r.id),
      );
      expect(
        imported.dnsRules.map((r) => r.toJson()),
        original.dnsRules.map((r) => r.toJson()),
      );
      // 页签 3：路由策略
      expect(imported.routeFinal, original.routeFinal);
      expect(imported.routeAutoDetectInterface, original.routeAutoDetectInterface);
      // 页签 4：路由规则
      expect(
        imported.routeRules.map((r) => r.toJson()),
        original.routeRules.map((r) => r.toJson()),
      );
      // 真实 tag 与默认值一致，说明生成的配置确实用了约定名。
      expect(imported.routeProxyOutboundTag, 'proxy');
      expect(imported.dnsRemoteServerTag, 'dns-remote');
      expect(imported.dnsDirectServerTag, 'dns-direct');
      expect(imported.dnsLocalServerTag, 'dns-local');
      // 导入即「以配置文件为准」。
      expect(imported.overrideProfileDnsRoute, isFalse);
      // 没有无法表达的规则。
      expect(result.unsupportedDnsRules, isEmpty);
      expect(result.unsupportedRouteRules, isEmpty);

      // 再合成一次，输出应与导入前完全一致（往返闭环）。
      final resynthesized = ConfigSynthesizer.buildConfigMap(
        profile: _profile(),
        settings: imported,
      );
      expect(jsonEncode(resynthesized['dns']), jsonEncode(config['dns']));
      expect(jsonEncode(resynthesized['route']), jsonEncode(config['route']));
    });

    test('关闭绕过开关时也不把内置规则重复导回', () {
      const original = AppSettings(bypassLanAndChina: false);
      final config = ConfigSynthesizer.buildConfigMap(
        profile: _profile(),
        settings: original,
      );
      final imported = importDnsRouteFromConfig(config, original).settings;
      // 关闭绕过开关后，内置的国内直连 / 私有网段规则不参与合成，因此导入
      // 结果里也不应该出现它们。
      expect(imported.dnsRules.any((r) => r.id == 'dns-cn-direct'), isFalse);
      expect(imported.routeRules.any((r) => r.id == 'route-cn-direct'), isFalse);
    });
  });

  group('真实出站 tag', () {
    // 出站 tag 与 App 的约定名完全不同，也没有 dns-local 之外的服务器。
    Map<String, dynamic> nativeConfig() => {
          'outbounds': [
            {'type': 'direct', 'tag': '直连'},
            {
              'type': 'vless',
              'tag': '我的节点',
              'server': 'hk.example.net',
              'server_port': 443,
              'uuid': '11111111-1111-1111-1111-111111111111',
            },
          ],
          'dns': {
            'servers': [
              {'type': 'udp', 'tag': 'dns-direct', 'server': '223.5.5.5'},
              {
                'type': 'https',
                'tag': 'dns-remote',
                'server': '1.1.1.1',
                'path': '/dns-query',
                'detour': '我的节点',
                'tls': {'enabled': true, 'server_name': 'cloudflare-dns.com'},
              },
              {'type': 'local', 'tag': 'dns-local'},
            ],
            'rules': [
              {'domain_suffix': ['.cn'], 'server': 'dns-direct'},
            ],
            'final': 'dns-remote',
          },
          'route': {
            'rules': [
              {'domain_suffix': ['my.example'], 'outbound': '我的节点'},
              {'domain_suffix': ['blocked.example'], 'action': 'reject'},
            ],
            'final': '我的节点',
          },
        };

    test('导入后 routeProxyOutboundTag 是真实 tag，buildRouteRules 不再写 proxy', () {
      final result = importDnsRouteFromConfig(
        nativeConfig(),
        const AppSettings(),
      );
      final imported = result.settings;

      expect(imported.routeProxyOutboundTag, '我的节点');
      // route.final 指向非 direct 出站 → 原样记 tag。
      expect(imported.routeFinal, '我的节点');
      // DNS server 的 tag 名字是约定名，所以保持默认；地址被还原。
      expect(imported.directDns, '223.5.5.5');
      expect(imported.remoteDns, 'https://1.1.1.1/dns-query');
      expect(imported.dnsFinal, 'dns-remote');

      // 用户规则：代理动作写出真实 tag，拒绝动作保留。
      final built = buildRouteRules(
        imported.routeRules,
        proxyTag: imported.effectiveRouteProxyOutboundTag,
      );
      expect(
        built.any((r) =>
            (r['domain_suffix'] as List?)?.contains('my.example') == true &&
            r['outbound'] == '我的节点'),
        isTrue,
      );
      expect(built.any((r) => r['outbound'] == 'proxy'), isFalse);
      expect(built.any((r) => r['action'] == 'reject'), isTrue);

      // 整份配置经 applySettingsOverlay(override=false) 后没有悬空引用。
      final cfg = _decode(
        ConfigSynthesizer.synthesize(
          profile: _rawProfile(nativeConfig()),
          settings: imported,
        ),
      );
      expect(findOutboundGraphIssues(cfg), isEmpty);
      for (final rule in _routeRules(cfg)) {
        final target = rule['outbound'];
        if (target != null) {
          expect(
            (cfg['outbounds'] as List).map((o) => o['tag']),
            contains(target),
          );
        }
      }
    });

    test(
      '导入后的配置能通过真实内核 start（不校验引用的 check 不够）',
      // 内核启动后会 chdir 到 workDir 且 stop 后不切回，目录在本进程内
      // 无法删除；复用固定目录，交给系统临时目录清理。
      () async {
        final engine = FfiSingBoxEngine();
        if (!await engine.isAvailable()) return;

        final result = importDnsRouteFromConfig(
          nativeConfig(),
          // 避开默认端口，防止与本机正在运行的 Merdian 实例冲突。
          const AppSettings(mixedPort: 47893, clashApiPort: 49093),
        );
        final cfg = ConfigSynthesizer.synthesize(
          profile: _rawProfile(nativeConfig()),
          settings: result.settings,
        );
        final decoded = _decode(cfg);
        expect(decoded['route'], isNotNull);
        expect(
          ((decoded['route'] as Map)['rules'] as List)
              .cast<Map<String, dynamic>>()
              .any((r) => r['outbound'] == 'proxy'),
          isFalse,
          reason: '配置里没有 proxy 这个出站，写出来就是悬空引用',
        );

        final dir = Directory(
          '${Directory.current.path}${Platform.pathSeparator}'
          'test${Platform.pathSeparator}tmp_importer_start',
        );
        if (!dir.existsSync()) dir.createSync(recursive: true);
        await engine.start(cfg, workDir: dir.path);
        await engine.stop();
      },
      timeout: const Timeout(Duration(seconds: 120)),
    );
  });

  group('无法表达的规则', () {
    test('带 type: host 的 DNS 规则进 unsupported，而不是丢失', () {
      final config = {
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
            // DnsRule 没有 type 字段，无法表达。
            {
              'type': 'host',
              'domain_suffix': ['pinned.example'],
              'server': 'dns-direct',
            },
            // 可以表达：正常映射。
            {'domain_suffix': ['ok.example'], 'server': 'dns-direct'},
            // DnsRule 没有 rewrite_ttl / client_subnet。
            {
              'domain_suffix': ['ttl.example'],
              'server': 'dns-direct',
              'rewrite_ttl': 60,
            },
          ],
          'final': 'dns-direct',
        },
      };

      final result = importDnsRouteFromConfig(config, const AppSettings());

      expect(result.unsupportedDnsRules.length, 2);
      expect(
        result.unsupportedDnsRules.map((r) => (r['domain_suffix'] as List).first),
        containsAll(['pinned.example', 'ttl.example']),
      );
      // 原始条目完整保留（运行时仍按原配置生效）。
      expect(result.unsupportedDnsRules.first['type'], 'host');
      expect(result.unsupportedDnsRules.last['rewrite_ttl'], 60);
      // 能表达的规则仍然进了 GUI。
      expect(
        result.settings.dnsRules.any(
          (r) => r.domainSuffixes.contains('ok.example'),
        ),
        isTrue,
      );
      expect(
        result.settings.dnsRules.any(
          (r) => r.domainSuffixes.contains('pinned.example'),
        ),
        isFalse,
      );
    });

    test('路由规则里的 network / 其它 action 进 unsupported', () {
      final config = {
        'outbounds': [
          {'type': 'direct', 'tag': 'direct'},
        ],
        'route': {
          'rules': [
            {'network': 'udp', 'outbound': 'direct'},
            {'domain_suffix': ['ok.example'], 'outbound': 'direct'},
            {'domain_suffix': ['sniff.example'], 'action': 'sniff', 'inbound': ['x']},
          ],
          'final': 'direct',
        },
      };
      final result = importDnsRouteFromConfig(config, const AppSettings());
      expect(result.unsupportedRouteRules.length, 2);
      expect(
        result.settings.routeRules.any(
          (r) => r.domainSuffixes.contains('ok.example'),
        ),
        isTrue,
      );
    });
  });

  group('内置分组模板反向导入', () {
    test('BuiltinTemplate.buildMap → 导入不崩、不产生悬空引用', () {
      const settings = AppSettings();
      final config = BuiltinTemplate.buildMap(
        profile: _profile(),
        settings: settings,
      );
      final result = importDnsRouteFromConfig(config, settings);
      final imported = result.settings;

      // 分组模板的代理出站叫 connect，导入后必须记成真实 tag。
      expect(imported.routeProxyOutboundTag, 'connect');
      // final 兜底是 final 选择器，不是 direct 类型 → 原样记 tag。
      expect(imported.routeFinal, 'final');
      expect(imported.dnsEnabled, isTrue);

      // 导入的规则全部指向配置里真实存在的出站 / 服务器。
      final outboundTags = {
        for (final o in config['outbounds'] as List) o['tag'] as String,
      };
      final serverTags = {
        for (final s in (config['dns'] as Map)['servers'] as List)
          s['tag'] as String,
      };
      final built = buildRouteRules(
        imported.routeRules,
        proxyTag: imported.effectiveRouteProxyOutboundTag,
      );
      for (final rule in built) {
        final target = rule['outbound'];
        if (target != null) expect(outboundTags, contains(target));
      }
      for (final rule in buildDnsRules(imported.dnsRules)) {
        final server = rule['server'];
        if (server != null) expect(serverTags, contains(server));
      }

      // 直接拿导入结果去合成精简配置会留下 `final` 这种只属于分组模板的
      // 兜底 tag，所以切回无 raw JSON 的配置时必须先 reset。
      final regenerated = ConfigSynthesizer.buildConfigMap(
        profile: _profile(),
        settings: resetDnsRouteTagsToGenerated(imported),
      );
      expect(findOutboundGraphIssues(regenerated), isEmpty);
    });

    test('切回设置生成的配置时，真实 tag 与悬空引用一起复位', () {
      final imported = importDnsRouteFromConfig(
        BuiltinTemplate.buildMap(profile: _profile(), settings: const AppSettings()),
        const AppSettings(),
      ).settings;
      expect(imported.routeProxyOutboundTag, 'connect');
      expect(imported.routeFinal, 'final');

      final reset = resetDnsRouteTagsToGenerated(imported);
      expect(reset.routeProxyOutboundTag, 'proxy');
      expect(reset.dnsRemoteServerTag, 'dns-remote');
      expect(reset.dnsDirectServerTag, 'dns-direct');
      expect(reset.dnsLocalServerTag, 'dns-local');
      // `final` 不在精简配置里，兜底退回代理。
      expect(reset.routeFinal, 'proxy');
      expect(reset.dnsFinal, 'dns-remote');
      // 用户的规则内容保持不变，只是目标 tag 复位。
      expect(
        reset.routeRules.map((r) => r.id),
        imported.routeRules.map((r) => r.id),
      );
      expect(
        ConfigSynthesizer.buildConfigMap(profile: _profile(), settings: reset),
        isNotNull,
      );
      expect(
        findOutboundGraphIssues(
          ConfigSynthesizer.buildConfigMap(
            profile: _profile(),
            settings: reset,
          ),
        ),
        isEmpty,
      );
    });
  });

  group('AppSettings 新增字段', () {
    test('默认值与序列化往返', () {
      const settings = AppSettings();
      expect(settings.routeProxyOutboundTag, 'proxy');
      expect(settings.dnsRemoteServerTag, 'dns-remote');
      expect(settings.dnsDirectServerTag, 'dns-direct');
      expect(settings.dnsLocalServerTag, 'dns-local');

      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.routeProxyOutboundTag, 'proxy');
      expect(restored.dnsRemoteServerTag, 'dns-remote');
      expect(restored.dnsDirectServerTag, 'dns-direct');
      expect(restored.dnsLocalServerTag, 'dns-local');

      // 旧 settings.json 没有这些键时回落到默认值。
      final legacy = AppSettings.fromJson(const {'mixedPort': 7890});
      expect(legacy.routeProxyOutboundTag, 'proxy');
      expect(legacy.dnsDirectServerTag, 'dns-direct');
    });

    test('空 tag 回落到默认值，不会写出空 outbound', () {
      const settings = AppSettings(routeProxyOutboundTag: '  ');
      expect(settings.effectiveRouteProxyOutboundTag, 'proxy');
      final built = buildRouteRules(
        const [
          RouteRule(
            id: 'r',
            name: 'r',
            domainSuffixes: ['a.example'],
            action: RouteRuleAction.proxy,
          ),
        ],
        proxyTag: settings.effectiveRouteProxyOutboundTag,
      );
      expect(built.single['outbound'], 'proxy');
    });
  });
}
