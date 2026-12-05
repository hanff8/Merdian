import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:merdian/core/config/app_grouper.dart';
import 'package:merdian/core/config/builtin_template.dart';
import 'package:merdian/core/config/node_grouper.dart';
import 'package:merdian/core/engine/ffi_engine.dart';
import 'package:merdian/core/models/app_settings.dart';
import 'package:merdian/core/models/profile_entry.dart';
import 'package:merdian/core/models/proxy_node.dart';

/// 内置模板的结构与合法性测试。
///
/// 关键一条：用真实的 boxcore 内核跑 `check config`。模板是给 sing-box
/// 直接吃的，字段写错不会在 Dart 层暴露，只有内核能判定。

ProfileEntry _profile() {
  const nodes = <ProxyNode>[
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
      tag: '香港 IEPL 02',
      protocol: 'vless',
      server: 'hk2.example.net',
      serverPort: 443,
      outboundConfig: {
        'type': 'vless',
        'tag': '香港 IEPL 02',
        'server': 'hk2.example.net',
        'server_port': 443,
        'uuid': '11111111-1111-1111-1111-111111111112',
      },
    ),
    ProxyNode(
      tag: 'JP-Tokyo-01',
      protocol: 'trojan',
      server: 'jp1.example.net',
      serverPort: 443,
      outboundConfig: {
        'type': 'trojan',
        'tag': 'JP-Tokyo-01',
        'server': 'jp1.example.net',
        'server_port': 443,
        'password': 'pass',
      },
    ),
    ProxyNode(
      tag: 'US-LA-01',
      protocol: 'vmess',
      server: 'us1.example.net',
      serverPort: 443,
      outboundConfig: {
        'type': 'vmess',
        'tag': 'US-LA-01',
        'server': 'us1.example.net',
        'server_port': 443,
        'uuid': '22222222-2222-2222-2222-222222222222',
      },
    ),
    ProxyNode(
      tag: '未识别节点 X',
      protocol: 'shadowsocks',
      server: 'x.example.net',
      serverPort: 8388,
      outboundConfig: {
        'type': 'shadowsocks',
        'tag': '未识别节点 X',
        'server': 'x.example.net',
        'server_port': 8388,
        'method': 'aes-256-gcm',
        'password': 'p',
      },
    ),
  ];

  return ProfileEntry(
    id: 'p',
    name: 'demo',
    kind: ProfileKind.subscription,
    updatedAt: DateTime(2026, 1, 1),
    nodes: nodes,
  );
}

Map<String, dynamic> _build({bool tun = false, String? remoteDns}) {
  final cfg = BuiltinTemplate.synthesize(
    profile: _profile(),
    settings: AppSettings(
      tunEnabled: tun,
      remoteDns: remoteDns ?? 'https://1.1.1.1/dns-query',
    ),
  );
  return jsonDecode(cfg) as Map<String, dynamic>;
}

List<String> _tags(Map<String, dynamic> m) =>
    (m['outbounds'] as List).map((e) => e['tag'] as String).toList();

void main() {
  group('节点地区识别', () {
    test('中文名与缩写都能识别', () {
      expect(regionOfTag('香港 IEPL 01'), 'hk');
      expect(regionOfTag('HK-01'), 'hk');
      expect(regionOfTag('JP-Tokyo-01'), 'jp');
      expect(regionOfTag('美国 洛杉矶'), 'us');
      expect(regionOfTag('Singapore 02'), 'sg');
    });

    test('短缩写不会误命中长单词', () {
      // russia 里含 "us"，不能判成美国
      expect(regionOfTag('Russia Moscow'), 'ru');
      expect(regionOfTag('Turin'), isNot('tr'));
    });

    test('无法识别的节点返回 null', () {
      expect(regionOfTag('未识别节点 X'), isNull);
      expect(regionOfTag('node-01'), isNull);
    });

    test('分组按地区聚合且保持顺序', () {
      final groups = groupByRegion([
        '香港 IEPL 01',
        'JP-Tokyo-01',
        '香港 IEPL 02',
        '未识别节点 X',
      ]);
      final labels = groups.keys.map((g) => g.label).toList();
      expect(labels, ['香港', '日本']);
      expect(groups.values.first.length, 2);
    });
  });

  group('应用分组', () {
    test('常见服务都有覆盖', () {
      final ids = appCatalog.map((a) => a.id).toList();
      for (final expected in ['streaming', 'ai', 'social', 'dev', 'google']) {
        expect(ids, contains(expected));
      }
    });

    test('每个分组都有域名且不重复', () {
      final seen = <String>{};
      for (final group in appCatalog) {
        expect(group.domains, isNotEmpty, reason: '${group.id} 没有域名');
        expect(group.label, isNotEmpty);
        for (final d in group.domains) {
          expect(seen.add(d), isTrue, reason: '$d 在多个分组重复');
        }
      }
    });
  });

  group('模板结构', () {
    test('每个识别出的地区都有 selector 与 urltest', () {
      final tags = _tags(_build());
      expect(tags, contains('region-hk'));
      expect(tags, contains('region-hk-auto'));
      expect(tags, contains('region-jp'));
      expect(tags, contains('region-us'));
      // 未识别的节点不产生地区组
      expect(tags.where((t) => t.contains('region-') && t.contains('null')),
          isEmpty);
    });

    test('每个应用分组都有 selector', () {
      final tags = _tags(_build());
      for (final app in appCatalog) {
        expect(tags, contains('app-${app.id}'));
      }
    });

    test('顶层 proxy 只包含地区与节点入口，不包含应用分组', () {
      final m = _build();
      final proxy = (m['outbounds'] as List)
          .firstWhere((e) => e['tag'] == 'proxy') as Map<String, dynamic>;
      final members = (proxy['outbounds'] as List).cast<String>();
      expect(members, contains('auto'));
      expect(members, contains('region-hk'));
      expect(members, contains('direct'));
      // app-* 会切到 proxy；proxy 再包含 app-* 就会形成策略回环。
      expect(members.where((t) => t.startsWith('app-')), isEmpty);
    });

    test('DNS 国内外分离', () {
      final servers =
          ((_build()['dns'] as Map)['servers'] as List).cast<Map>();
      final tags = servers.map((s) => s['tag']).toList();
      expect(tags, contains('dns-direct'));
      expect(tags, contains('dns-remote'));
      expect(tags, contains('dns-local'));
    });

    test('DoH 的 SNI 必须是域名而非裸 IP', () {
      for (final entry in {
        'https://1.1.1.1/dns-query': 'cloudflare-dns.com',
        'https://8.8.8.8/dns-query': 'dns.google',
        'https://223.5.5.5/dns-query': 'dns.alidns.com',
        'https://dns.google/dns-query': 'dns.google',
      }.entries) {
        final servers = ((_build(remoteDns: entry.key)['dns'] as Map)['servers']
                as List)
            .cast<Map>();
        final remote = servers.firstWhere((s) => s['tag'] == 'dns-remote');
        final sni = (remote['tls'] as Map)['server_name'];
        expect(sni, entry.value, reason: '${entry.key} 的 SNI 不正确');
      }
    });

    test('路由规则包含应用分组与国内直连', () {
      final rules =
          ((_build()['route'] as Map)['rules'] as List).cast<Map>();
      final outbounds = rules.map((r) => r['outbound']).toList();
      expect(outbounds, contains('app-streaming'));
      expect(outbounds, contains('app-ai'));
      expect(outbounds, contains('direct'));
      // 第一条必须是 sniff
      expect(rules.first['action'], 'sniff');
    });

    test('关闭 DNS 时不输出 dns 块', () {
      final cfg = BuiltinTemplate.synthesize(
        profile: _profile(),
        settings: const AppSettings(dnsEnabled: false),
      );
      final m = jsonDecode(cfg) as Map<String, dynamic>;
      expect(m.containsKey('dns'), isFalse);
      // DNS 关闭后 route 不能再引用 dns-direct，否则内核校验失败。
      final route = m['route'] as Map;
      expect(route.containsKey('default_domain_resolver'), isFalse);
    });
  });

  group('真实内核校验', () {
    test('普通模式与 TUN 模式都能通过 sing-box check', () async {
      final engine = FfiSingBoxEngine();
      if (!await engine.isAvailable()) {
        // 无内核时跳过，不把环境缺失当成失败
        return;
      }
      for (final tun in [false, true]) {
        final cfg = BuiltinTemplate.synthesize(
          profile: _profile(),
          settings: AppSettings(tunEnabled: tun),
        );
        final dir = Directory.systemTemp.createTempSync('sb_template_check');
        try {
          await engine.checkConfig(cfg, workDir: dir.path);
        } finally {
          dir.deleteSync(recursive: true);
        }
      }
    }, timeout: const Timeout(Duration(seconds: 120)));
  });
}
