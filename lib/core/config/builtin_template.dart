import 'dart:convert';

import '../models/app_settings.dart';
import '../models/profile_entry.dart';
import '../models/proxy_node.dart';
import 'app_grouper.dart';
import 'config_policy.dart';
import 'node_grouper.dart';

/// 内置模板生成器。
///
/// 在 [ConfigSynthesizer] 的基础上，额外产出：
///   * 国家/地区分组（每个地区一个 selector + 一个 urltest）
///   * 应用分组（流媒体 / AI / 社交 …，每个分组一个 selector）
///   * 完整的 DNS 分流（国内外分别解析，避免污染与泄漏）
///   * 完整的路由规则（应用 → 地区 → 兜底）
///
/// 设计取舍：
///   - 应用分组默认全部指向 `proxy`，用户可在 Clash 面板里把某个分组
///     改到特定地区（例如流媒体改到日本、AI 改到美国）。
///   - 地区分组内部是 urltest，自动选该地区延迟最低的节点；
///     某个地区没有节点时整组省略，不生成空组。
///   - 所有分组都是 `selector`，保证在 Clash API 里可手动切换。
class BuiltinTemplate {
  BuiltinTemplate._();

  /// 生成完整的 sing-box 配置 JSON。
  static String synthesize({
    required ProfileEntry profile,
    required AppSettings settings,
    bool includeRegionGroups = true,
    bool includeAppGroups = true,
  }) {
    final map = buildMap(
      profile: profile,
      settings: settings,
      includeRegionGroups: includeRegionGroups,
      includeAppGroups: includeAppGroups,
    );
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static Map<String, dynamic> buildMap({
    required ProfileEntry profile,
    required AppSettings settings,
    bool includeRegionGroups = true,
    bool includeAppGroups = true,
  }) {
    final nodeOutbounds = profile.nodes
        .map((n) => ProxyNode.sanitizeOutbound(
              Map<String, dynamic>.from(n.outboundConfig),
            ))
        .where((m) => m.isNotEmpty && (m['tag'] as String?)?.isNotEmpty == true)
        .toList();

    final nodeTags = nodeOutbounds.map((m) => m['tag'] as String).toList();
    final hasNodes = nodeTags.isNotEmpty;

    final regions = includeRegionGroups
        ? groupByRegion(nodeTags)
        : const <RegionGroup, List<String>>{};
    final apps = includeAppGroups ? appCatalog : const <AppGroup>[];

    // ---- outbounds ------------------------------------------------------
    final outbounds = <Map<String, dynamic>>[];

    // 顶层代理选择器：地区组 + 单节点，统一从这里切。
    // 应用分组不能放进 master：app-* 已经可以切到 proxy，若 proxy 再包含
    // app-*，两组会互相引用，在 Clash 面板里表现为「策略回环」。
    final proxyMembers = <String>[
      if (hasNodes) 'auto',
      if (regions.isNotEmpty) 'region-auto',
      ...regions.keys.map((r) => 'region-${r.id}'),
      ...nodeTags,
      'direct',
    ];
    outbounds.add({
      'type': 'selector',
      'tag': 'proxy',
      'outbounds': proxyMembers,
      'default': hasNodes ? 'auto' : 'direct',
      'interrupt_exist_connections': false,
    });

    if (hasNodes) {
      outbounds.add({
        'type': 'urltest',
        'tag': 'auto',
        'outbounds': nodeTags,
        'url': settings.latencyTestUrl,
        'interval': '3m',
        'tolerance': 50,
      });
    }

    // 地区自动选优：把所有地区组再包一层，选出整体最快的地区
    if (regions.length > 1) {
      outbounds.add({
        'type': 'urltest',
        'tag': 'region-auto',
        'outbounds': regions.keys.map((r) => 'region-${r.id}').toList(),
        'url': settings.latencyTestUrl,
        'interval': '5m',
        'tolerance': 50,
      });
    }

    // 每个地区：selector 包一层 urltest，便于手动固定某地区
    for (final entry in regions.entries) {
      final region = entry.key;
      final members = entry.value;
      final testTag = 'region-${region.id}-auto';
      outbounds.add({
        'type': 'urltest',
        'tag': testTag,
        'outbounds': members,
        'url': settings.latencyTestUrl,
        'interval': '3m',
        'tolerance': 50,
      });
      outbounds.add({
        'type': 'selector',
        'tag': 'region-${region.id}',
        'outbounds': [testTag, ...members],
        'default': testTag,
        'interrupt_exist_connections': false,
      });
    }

    // 每个应用分组：默认指向 proxy，用户可改到任一地区组
    final appSwitchTargets = <String>[
      'proxy',
      if (regions.isNotEmpty) 'region-auto',
      ...regions.keys.map((r) => 'region-${r.id}'),
      'direct',
    ];
    for (final app in apps) {
      outbounds.add({
        'type': 'selector',
        'tag': 'app-${app.id}',
        'outbounds': appSwitchTargets,
        'default': 'proxy',
        'interrupt_exist_connections': false,
      });
    }

    outbounds.addAll(nodeOutbounds);
    outbounds.add({'type': 'direct', 'tag': 'direct'});

    // ---- inbounds -------------------------------------------------------
    // 与精简合成共用同一份入站定义，设置改动在两种模式下表现一致。
    final inbounds = buildAppInbounds(settings);

    // ---- DNS ------------------------------------------------------------
    // 与精简合成共用 DNS server 构造：国内 UDP 直连、国外 DoH 走代理。
    // DoH 的 SNI 处理见 config_policy.buildDnsServer。
    final dnsServers = <Map<String, dynamic>>[
      buildDnsServer(
        spec: settings.directDns,
        tag: 'dns-direct',
        detour: 'direct',
      ),
      if (hasNodes)
        buildDnsServer(
          spec: settings.remoteDns,
          tag: 'dns-remote',
          detour: 'proxy',
          domainResolver: 'dns-direct',
        ),
      {'type': 'local', 'tag': 'dns-local'},
    ];

    // 应用分组域名先于通用规则：保证解锁/原生 IP 判定走远程解析。
    // 通用规则与「路由与 DNS」页中的结构化 dnsRules 完全同源。
    final dnsRules = <Map<String, dynamic>>[
      if (hasNodes)
        for (final app in apps)
          {
            'domain_suffix': app.domains,
            'server': 'dns-remote',
          },
      ...dnsRulePrelude(settings, hasNodes: hasNodes),
      ...userDnsRules(settings),
    ];

    // ---- Route ----------------------------------------------------------
    final routeRules = <Map<String, dynamic>>[
      ...routeRulePrelude(settings, hasNodes: hasNodes),
      // 应用分组：域名命中即交给对应出站
      for (final app in apps)
        {
          'domain_suffix': app.domains,
          'outbound': 'app-${app.id}',
        },
      // 用户在「路由与 DNS」页编辑的结构化规则（默认含国内域名直连）。
      ...userRouteRules(settings),
      // 国内 CIDR 兜底：只在国内直连开启时加入。
      if (settings.bypassLanAndChina)
        {'ip_cidr': _chinaCidrs, 'outbound': 'direct'},
    ];

    final dnsFinal = effectiveDnsFinal(settings, hasNodes: hasNodes);
    final routeFinal = effectiveRouteFinal(settings);

    return {
      'log': {
        'level': settings.logLevel,
        'timestamp': true,
      },
      if (settings.dnsEnabled)
        'dns': {
          'servers': dnsServers,
          'rules': dnsRules,
          'final': dnsFinal,
          if (settings.dnsIndependentCache) 'independent_cache': true,
          'strategy': 'prefer_ipv4',
        },
      'inbounds': inbounds,
      'outbounds': outbounds,
      'route': {
        'auto_detect_interface': settings.routeAutoDetectInterface,
        // DNS 关闭时不能引用不存在的 dns-direct，否则内核校验失败。
        if (settings.dnsEnabled) 'default_domain_resolver': 'dns-direct',
        'rules': routeRules,
        'final': routeFinal,
      },
      'experimental': {
        'clash_api': clashApiSettings(settings),
        'cache_file': {
          'enabled': true,
          'path': 'cache.db',
        },
      },
    };
  }

  /// 国内主要 CIDR 段（用于兜底直连）。
  ///
  /// 只列大段，精确判定交给域名规则；这里的作用是防止
  /// 某些国内服务用 IP 直连时被误送进代理。
  static const List<String> _chinaCidrs = [
    '10.0.0.0/8',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '100.64.0.0/10',
    '127.0.0.0/8',
    '169.254.0.0/16',
    '1.0.1.0/24',
    '1.0.2.0/23',
    '1.0.8.0/21',
    '1.0.32.0/19',
    '1.1.0.0/24',
    '1.1.2.0/23',
    '1.1.4.0/22',
    '1.2.0.0/23',
    '14.0.0.0/8',
    '27.0.0.0/8',
    '36.0.0.0/8',
    '39.0.0.0/8',
    '42.0.0.0/8',
    '49.0.0.0/8',
    '58.0.0.0/8',
    '59.0.0.0/8',
    '60.0.0.0/8',
    '61.0.0.0/8',
    '101.0.0.0/8',
    '106.0.0.0/8',
    '110.0.0.0/8',
    '111.0.0.0/8',
    '112.0.0.0/8',
    '113.0.0.0/8',
    '114.0.0.0/8',
    '115.0.0.0/8',
    '116.0.0.0/8',
    '117.0.0.0/8',
    '118.0.0.0/8',
    '119.0.0.0/8',
    '120.0.0.0/8',
    '121.0.0.0/8',
    '122.0.0.0/8',
    '123.0.0.0/8',
    '124.0.0.0/8',
    '125.0.0.0/8',
    '171.0.0.0/8',
    '175.0.0.0/8',
    '180.0.0.0/8',
    '182.0.0.0/8',
    '183.0.0.0/8',
    '202.96.0.0/12',
    '210.0.0.0/8',
    '211.0.0.0/8',
    '218.0.0.0/8',
    '219.0.0.0/8',
    '220.0.0.0/8',
    '221.0.0.0/8',
    '222.0.0.0/8',
    '223.0.0.0/8',
  ];
}
