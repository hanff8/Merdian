import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/config/builtin_template.dart';
import 'package:merdian/core/config/config_policy.dart';
import 'package:merdian/core/config/config_synthesizer.dart';
import 'package:merdian/core/config/dns_route_builder.dart';
import 'package:merdian/core/config/subscribe_template.dart';
import 'package:merdian/core/models/app_settings.dart';
import 'package:merdian/core/models/profile_entry.dart';
import 'package:merdian/core/models/proxy_node.dart';

/// 任务 4：配置单一真源与设置全覆盖。
///
/// 这些用例锁定两件事：
///   1. 「检视运行配置」/ 精简合成 / 分组模板 / 原生 JSON / 订阅模板
///      都应用同一套 AppSettings，不存在某条路径忽略某项设置；
///   2. 「绕过局域网与中国大陆地址」等设置真正影响最终配置。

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

Map<String, dynamic> _config(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

List<Map<String, dynamic>> _rules(Map<String, dynamic> config) =>
    ((config['route'] as Map)['rules'] as List)
        .cast<Map<String, dynamic>>();

List<Map<String, dynamic>> _dnsRules(Map<String, dynamic> config) =>
    (((config['dns'] as Map)['rules'] as List))
        .cast<Map<String, dynamic>>();

void main() {
  group('绕过局域网与中国大陆地址', () {
    test('关闭时不再输出私有网段与国内直连规则', () {
      const settings = AppSettings(bypassLanAndChina: false);
      final cfg = _config(
        ConfigSynthesizer.synthesize(profile: _profile(), settings: settings),
      );

      expect(_rules(cfg).any((r) => r['ip_is_private'] == true), isFalse);
      expect(
        _rules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('.cn') == true),
        isFalse,
      );
      expect(
        _dnsRules(cfg).any((r) =>
            r['server'] == 'dns-direct' && r['domain_suffix'] != null),
        isFalse,
        reason: '关闭后不应再有国内域名走直连 DNS',
      );
      // 兜底 DNS 也不应打到已停用的直连 DNS。
      expect((cfg['dns'] as Map)['final'], 'dns-remote');
    });

    test('开启时包含私有网段与国内直连规则', () {
      const settings = AppSettings(bypassLanAndChina: true);
      final cfg = _config(
        ConfigSynthesizer.synthesize(profile: _profile(), settings: settings),
      );

      expect(_rules(cfg).any((r) => r['ip_is_private'] == true), isTrue);
      expect(
        _rules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('.cn') == true),
        isTrue,
      );
      expect(
        _dnsRules(cfg).any((r) => r['server'] == 'dns-direct'),
        isTrue,
      );
    });
  });

  group('设置全覆盖（默认合成）', () {
    test('每一项影响配置的设置都进入最终 JSON', () {
      const settings = AppSettings(
        mixedPort: 8123,
        allowLan: true,
        tunEnabled: true,
        tunStack: TunStack.gvisor,
        tunMtu: 1400,
        tunStrictRoute: false,
        clashApiPort: 19999,
        clashApiSecret: 'unit-secret',
        routingMode: RoutingMode.global,
        logLevel: 'debug',
        dnsFinal: 'dns-local',
        dnsIndependentCache: false,
        routeFinal: 'direct',
        routeAutoDetectInterface: false,
        bypassLanAndChina: false,
      );
      final cfg = _config(
        ConfigSynthesizer.synthesize(profile: _profile(), settings: settings),
      );

      expect((cfg['log'] as Map)['level'], 'debug');

      final inbounds = (cfg['inbounds'] as List).cast<Map>();
      final mixed = inbounds.firstWhere((i) => i['type'] == 'mixed');
      expect(mixed['listen'], '0.0.0.0');
      expect(mixed['listen_port'], 8123);
      final tun = inbounds.firstWhere((i) => i['type'] == 'tun');
      expect(tun['mtu'], 1400);
      expect(tun['stack'], 'gvisor');
      expect(tun['strict_route'], false);

      final api = (cfg['experimental'] as Map)['clash_api'] as Map;
      expect(api['external_controller'], '127.0.0.1:19999');
      expect(api['secret'], 'unit-secret');
      expect(api['default_mode'], 'global');

      final dns = cfg['dns'] as Map;
      expect(dns['final'], 'dns-local');
      expect(dns.containsKey('independent_cache'), isFalse);

      final route = cfg['route'] as Map;
      expect(route['auto_detect_interface'], false);
      expect(route['final'], 'direct');
    });

    test('路由与 DNS 页的自定义规则进入运行配置', () {
      const settings = AppSettings(
        routeRules: [
          RouteRule(
            id: 'custom-route',
            name: '自定义代理',
            domainSuffixes: ['only-this.example'],
            action: RouteRuleAction.proxy,
          ),
        ],
        dnsRules: [
          DnsRule(
            id: 'custom-dns',
            name: '自定义解析',
            domainSuffixes: ['only-this.example'],
            server: 'dns-remote',
          ),
        ],
      );
      final cfg = _config(
        ConfigSynthesizer.synthesize(profile: _profile(), settings: settings),
      );

      expect(
        _rules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('only-this.example') ==
                true &&
            r['outbound'] == 'proxy'),
        isTrue,
      );
      expect(
        _dnsRules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('only-this.example') ==
                true &&
            r['server'] == 'dns-remote'),
        isTrue,
      );
    });
  });

  group('设置全覆盖（分组增强模板）', () {
    test('分组模板同样遵循自定义规则、最终出口与日志级别', () {
      const settings = AppSettings(
        logLevel: 'warn',
        routeFinal: 'direct',
        dnsFinal: 'dns-local',
        routeRules: [
          RouteRule(
            id: 'custom-route',
            name: '自定义代理',
            domainSuffixes: ['only-this.example'],
            action: RouteRuleAction.proxy,
          ),
        ],
        dnsRules: [
          DnsRule(
            id: 'custom-dns',
            name: '自定义解析',
            domainSuffixes: ['only-this.example'],
            server: 'dns-remote',
          ),
        ],
      );
      final cfg = _config(
        BuiltinTemplate.synthesize(profile: _profile(), settings: settings),
      );

      expect((cfg['log'] as Map)['level'], 'warn');
      expect((cfg['route'] as Map)['final'], 'final');
      expect((cfg['dns'] as Map)['final'], 'dns-local');
      expect(
        _rules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('only-this.example') ==
                true &&
            r['outbound'] == 'connect'),
        isTrue,
      );
      expect(
        _dnsRules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('only-this.example') ==
                true),
        isTrue,
      );
    });

    test('关闭绕过开关后分组模板也不再国内直连', () {
      const settings = AppSettings(bypassLanAndChina: false);
      final cfg = _config(
        BuiltinTemplate.synthesize(profile: _profile(), settings: settings),
      );

      expect(_rules(cfg).any((r) => r['ip_is_private'] == true), isFalse);
      expect(_rules(cfg).any((r) => r['ip_cidr'] != null), isFalse);
      expect(
        _rules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('.cn') == true),
        isFalse,
      );
    });
  });

  group('原生 JSON 与订阅模板', () {
    test('原生 JSON 跟随 App 设置，同时保留模板扩展字段', () {
      final profile = _rawProfile({
        'log': {'level': 'info', 'timestamp': false},
        'inbounds': [
          {'type': 'mixed', 'tag': 'mixed-in', 'listen_port': 1},
        ],
        'outbounds': [
          {'type': 'selector', 'tag': 'proxy', 'outbounds': ['direct']},
          {'type': 'direct', 'tag': 'direct'},
        ],
        'route': {
          'rules': [],
          'final': 'proxy',
        },
        'experimental': {
          'clash_api': {
            'external_controller': '127.0.0.1:9090',
            'external_ui': 'ui',
          },
        },
      });
      const settings = AppSettings(
        mixedPort: 7777,
        logLevel: 'trace',
        tunEnabled: true,
        routingMode: RoutingMode.direct,
        routeRules: [
          RouteRule(
            id: 'custom-route',
            name: '自定义直连',
            domainSuffixes: ['direct-this.example'],
            action: RouteRuleAction.direct,
          ),
        ],
      );
      final cfg = _config(
        ConfigSynthesizer.synthesize(profile: profile, settings: settings),
      );

      expect((cfg['log'] as Map)['level'], 'trace');
      final inbounds = (cfg['inbounds'] as List).cast<Map>();
      final mixed = inbounds.firstWhere((i) => i['type'] == 'mixed');
      expect(mixed['listen_port'], 7777);
      expect(inbounds.any((i) => i['type'] == 'tun'), isTrue);
      final api = (cfg['experimental'] as Map)['clash_api'] as Map;
      expect(api['external_ui'], 'ui', reason: '模板扩展字段不能被覆盖丢失');
      expect(api['external_controller'], '127.0.0.1:19090');
      expect((cfg['route'] as Map)['final'], 'direct');
      expect(
        _rules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('direct-this.example') ==
                true),
        isTrue,
      );
    });

    test('订阅模板生成结果与运行时使用同一套设置', () {
      const template = SubscribeTemplate(
        id: 't',
        name: 't',
        description: '',
        configJson:
            '{"outbounds":[{"type":"selector","tag":"proxy","outbounds":["{all}"]},{"type":"direct","tag":"direct"}],"route":{"rules":[],"final":"proxy"}}',
      );
      const settings = AppSettings(
        mixedPort: 8899,
        logLevel: 'warn',
        routeFinal: 'direct',
        dnsFinal: 'dns-local',
        routeRules: [
          RouteRule(
            id: 'custom-route',
            name: '自定义代理',
            domainSuffixes: ['template.example'],
            action: RouteRuleAction.proxy,
          ),
        ],
      );
      final result = ConfigSynthesizer.synthesizeTemplate(
        template: template,
        profile: _profile(),
        settings: settings,
      );
      final cfg = _config(result.configJson);

      expect(result.nodeCount, 1);
      expect((cfg['log'] as Map)['level'], 'warn');
      final mixed = ((cfg['inbounds'] as List).cast<Map>())
          .firstWhere((i) => i['type'] == 'mixed');
      expect(mixed['listen_port'], 8899);
      expect((cfg['route'] as Map)['final'], 'direct');
      expect(
        _rules(cfg).any((r) =>
            (r['domain_suffix'] as List?)?.contains('template.example') ==
                true),
        isTrue,
      );
    });
  });

  test('精简合成与分组模板共享同一套用户规则', () {
    const settings = AppSettings();
    final plain = _config(
      ConfigSynthesizer.synthesize(profile: _profile(), settings: settings),
    );
    final grouped = _config(
      BuiltinTemplate.synthesize(profile: _profile(), settings: settings),
    );

    final plainCn = _rules(plain).firstWhere(
      (r) => (r['domain_suffix'] as List?)?.contains('.cn') == true,
    );
    expect(_rules(grouped).map(jsonEncode), contains(jsonEncode(plainCn)));

    final plainDns = _dnsRules(plain).firstWhere(
      (r) => r['server'] == 'dns-direct',
    );
    expect(_dnsRules(grouped).map(jsonEncode), contains(jsonEncode(plainDns)));
  });

  group('DNS detour 不得指向空的 direct 出站', () {
    // sing-box 1.12+ 在启动时拒绝 `detour: direct` 且 direct 出站没有任何
    // 拨号选项的 DNS server（detour to an empty direct outbound makes no sense），
    // check config 不会报，只有 start 才失败。
    Map<String, dynamic> serverByTag(Map<String, dynamic> cfg, String tag) {
      final servers = ((cfg['dns'] as Map)['servers'] as List)
          .cast<Map<String, dynamic>>();
      return servers.firstWhere((s) => s['tag'] == tag);
    }

    test('精简合成的 dns-direct 不含 detour 字段', () {
      final cfg = _config(
        ConfigSynthesizer.synthesize(profile: _profile(), settings: const AppSettings()),
      );
      expect(serverByTag(cfg, 'dns-direct').containsKey('detour'), isFalse);
      // 经由代理的远程 DNS 仍然带 detour。
      expect(serverByTag(cfg, 'dns-remote')['detour'], 'proxy');
    });

    test('分组模板的 dns-direct 同样不含 detour 字段', () {
      final cfg = _config(
        BuiltinTemplate.synthesize(profile: _profile(), settings: const AppSettings()),
      );
      expect(serverByTag(cfg, 'dns-direct').containsKey('detour'), isFalse);
      expect(serverByTag(cfg, 'dns-remote')['detour'], 'connect');
    });

    test('isEmptyDirectOutbound 只认带拨号字段的 direct 为非空', () {
      expect(isEmptyDirectOutbound({'type': 'direct', 'tag': 'direct'}), isTrue);
      expect(
        isEmptyDirectOutbound({
          'type': 'direct',
          'tag': 'direct',
          'bind_interface': 'en0',
        }),
        isFalse,
      );
      expect(
        isEmptyDirectOutbound({
          'type': 'direct',
          'tag': 'direct',
          'routing_mark': 255,
        }),
        isFalse,
      );
      // 值为空的拨号字段不算非空。
      expect(
        isEmptyDirectOutbound({
          'type': 'direct',
          'tag': 'direct',
          'bind_interface': '',
        }),
        isTrue,
      );
      // 未知字段（如 Clash 专有字段）不会让空出站被误判为非空。
      expect(
        isEmptyDirectOutbound({
          'type': 'direct',
          'tag': 'direct',
          'ip-version': 'ipv4-prefer',
        }),
        isTrue,
      );
      // 非 direct 出站永远不是「空 direct」。
      expect(isEmptyDirectOutbound({'type': 'block', 'tag': 'block'}), isFalse);
    });

    test('resolveDnsDetour 对空 direct 返回 null，其余保留', () {
      const outbounds = [
        {'type': 'direct', 'tag': 'direct'},
        {'type': 'direct', 'tag': 'direct-lan', 'bind_interface': 'en0'},
        {'type': 'selector', 'tag': 'proxy'},
      ];
      expect(resolveDnsDetour('direct', outbounds), isNull);
      expect(resolveDnsDetour('direct-lan', outbounds), 'direct-lan');
      expect(resolveDnsDetour('proxy', outbounds), 'proxy');
      expect(resolveDnsDetour(null, outbounds), isNull);
    });
  });
}
