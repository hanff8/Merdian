import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/config/builtin_template.dart';
import 'package:merdian/core/config/outbound_graph.dart';
import 'package:merdian/core/config/subscribe_template.dart';
import 'package:merdian/core/config/subscribe_template_synthesizer.dart';
import 'package:merdian/core/models/app_settings.dart';
import 'package:merdian/core/models/profile_entry.dart';
import 'package:merdian/core/models/proxy_node.dart';

/// 出站引用图测试：内置模板与订阅模板不能出现悬空引用或策略回环。
///
/// 覆盖三类模板来源：
///   1. [BuiltinTemplate] 直接生成的地区 + 应用分组配置；
///   2. 内置静态模板 tun-full / rule-lite 经 [SubscribeTemplateSynthesizer] 合成；
///   3. 分组增强模板（动态）经合成器走一遍。
/// 最后再造两个坏配置，确认检测器本身能发现悬空引用与环。

const _nodes = <ProxyNode>[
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
  ProxyNode(
    tag: '美国 洛杉矶 01',
    protocol: 'vmess',
    server: 'us1.example.net',
    serverPort: 443,
    outboundConfig: {
      'type': 'vmess',
      'tag': '美国 洛杉矶 01',
      'server': 'us1.example.net',
      'server_port': 443,
      'uuid': '22222222-2222-2222-2222-222222222222',
    },
  ),
];

ProfileEntry _profile() => ProfileEntry(
      id: 'p',
      name: 'demo',
      kind: ProfileKind.subscription,
      updatedAt: DateTime(2026, 1, 1),
      nodes: _nodes,
    );

Map<String, dynamic> _synthesizeTemplate(
  String id, {
  Map<String, List<ProxyNode>> groups = const {},
}) {
  final template = SubscribeTemplateCatalog.builtIns.firstWhere(
    (t) => t.id == id,
  );
  final result = const SubscribeTemplateSynthesizer().synthesize(
    template: template,
    profile: _profile(),
    settings: const AppSettings(),
    groups: groups,
  );
  return jsonDecode(result.configJson) as Map<String, dynamic>;
}

Map<String, dynamic> _outbound(Map<String, dynamic> config, String tag) {
  return (config['outbounds'] as List)
      .firstWhere((o) => o is Map && o['tag'] == tag) as Map<String, dynamic>;
}

List<String> _members(Map<String, dynamic> config, String tag) {
  return (_outbound(config, tag)['outbounds'] as List).cast<String>();
}

void main() {
  group('内置分组模板', () {
    late Map<String, dynamic> config;

    setUp(() {
      config = BuiltinTemplate.buildMap(
        profile: _profile(),
        settings: const AppSettings(),
      );
    });

    test('出站引用图无悬空引用与环', () {
      expect(findOutboundGraphIssues(config), isEmpty);
    });

    test('顶层 proxy 不包含 app-*，避免与 app 组互相引用', () {
      final members = _members(config, 'proxy');
      expect(members.where((t) => t.startsWith('app-')), isEmpty);
      expect(members, containsAll(['auto', 'region-hk', 'region-jp', 'region-us']));
    });

    test('应用分组仍可切到 proxy 与地区组', () {
      final members = _members(config, 'app-streaming');
      expect(members, contains('proxy'));
      expect(members, contains('region-auto'));
      expect(members, contains('region-hk'));
      expect(members, contains('direct'));
    });
  });

  group('内置静态模板合成后引用图健康', () {
    test('tun-full', () {
      // netflix 组带 include 过滤（sg/tw 关键字）：分组里要有命中节点，
      // 否则合成器会按「展开后为空」回退成原占位符文本。
      final config = _synthesizeTemplate(
        'tun-full',
        groups: {
          'all': _nodes,
          '机场1': const [
            ProxyNode(
              tag: '新加坡 01',
              protocol: 'trojan',
              server: 'sg.example.net',
              serverPort: 443,
              outboundConfig: {
                'type': 'trojan',
                'tag': '新加坡 01',
                'server': 'sg.example.net',
                'server_port': 443,
                'password': 'p',
              },
            ),
          ],
          '机场2': const [
            ProxyNode(
              tag: '台湾 02',
              protocol: 'trojan',
              server: 'tw.example.net',
              serverPort: 443,
              outboundConfig: {
                'type': 'trojan',
                'tag': '台湾 02',
                'server': 'tw.example.net',
                'server_port': 443,
                'password': 'p',
              },
            ),
          ],
        },
      );
      expect(findOutboundGraphIssues(config), isEmpty);
      expect(_members(config, 'netflix'), contains('新加坡 01'));
    });

    test('rule-lite', () {
      final config = _synthesizeTemplate('rule-lite', groups: {'all': _nodes});
      expect(findOutboundGraphIssues(config), isEmpty);
    });

    test('grouped（动态）', () {
      final config = _synthesizeTemplate('grouped');
      expect(findOutboundGraphIssues(config), isEmpty);
      expect(_members(config, 'proxy').where((t) => t.startsWith('app-')),
          isEmpty);
    });
  });

  group('检测器能发现坏配置', () {
    test('分组引用不存在的 tag', () {
      final config = <String, dynamic>{
        'outbounds': [
          {
            'type': 'selector',
            'tag': 'proxy',
            'outbounds': ['missing-node', 'direct'],
          },
          {'type': 'direct', 'tag': 'direct'},
        ],
        'route': {
          'rules': <dynamic>[],
          'final': 'proxy',
        },
      };
      final issues = findOutboundGraphIssues(config);
      expect(issues.any((i) => i.contains('missing-node')), isTrue);
    });

    test('分组之间成环', () {
      final config = <String, dynamic>{
        'outbounds': [
          {
            'type': 'selector',
            'tag': 'proxy',
            'outbounds': ['app-streaming', 'direct'],
          },
          {
            'type': 'selector',
            'tag': 'app-streaming',
            'outbounds': ['proxy'],
          },
          {'type': 'direct', 'tag': 'direct'},
        ],
        'route': {
          'rules': <dynamic>[],
          'final': 'proxy',
        },
      };
      final issues = findOutboundGraphIssues(config);
      expect(
        issues.any(
          (i) =>
              i.contains('循环') &&
              i.contains('proxy') &&
              i.contains('app-streaming'),
        ),
        isTrue,
      );
    });

    test('路由规则与 final 指向不存在的 tag，无 outbound 的规则跳过', () {
      final config = <String, dynamic>{
        'outbounds': [
          {'type': 'direct', 'tag': 'direct'},
        ],
        'route': {
          'rules': [
            {'action': 'sniff'},
            {'clash_mode': 'direct'},
            {'domain': ['example.com'], 'outbound': 'nope'},
          ],
          'final': 'ghost',
        },
      };
      final issues = findOutboundGraphIssues(config);
      expect(issues.any((i) => i.contains('nope')), isTrue);
      expect(issues.any((i) => i.contains('ghost')), isTrue);
      // 只有第三条规则带 outbound，前两条不应产生问题。
      expect(issues.where((i) => i.contains('路由规则')), hasLength(1));
    });
  });
}
