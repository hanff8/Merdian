import 'dart:convert';

import '../models/app_settings.dart';
import '../models/profile_entry.dart';
import '../models/proxy_node.dart';
import 'app_grouper.dart';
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

    // 顶层代理选择器：所有地区组 + 应用组 + 单节点，统一从这里切。
    final proxyMembers = <String>[
      if (hasNodes) 'auto',
      if (regions.isNotEmpty) 'region-auto',
      ...regions.keys.map((r) => 'region-${r.id}'),
      ...apps.map((a) => 'app-${a.id}'),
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
    final inbounds = <Map<String, dynamic>>[
      {
        'type': 'mixed',
        'tag': 'mixed-in',
        'listen': settings.allowLan ? '0.0.0.0' : '127.0.0.1',
        'listen_port': settings.mixedPort,
      },
      if (settings.tunEnabled) _tunInbound(settings),
    ];

    // ---- DNS ------------------------------------------------------------
    final dnsServers = <Map<String, dynamic>>[
      // 国内：明文 UDP 走直连，避免 TLS 握手被墙
      {
        'type': 'udp',
        'tag': 'dns-cn',
        'server': settings.directDns,
        'detour': 'direct',
      },
      // 国外：DoH 走代理，防污染
      //
      // 注意 server_name 必须用域名而非 IP：用户常把 remoteDns 配成
      // https://1.1.1.1/dns-query，若把 1.1.1.1 直接塞进 tls.server_name，
      // 证书校验会因为 CN 不匹配而失败。裸 IP 一律回落到对应的标准域名。
      if (hasNodes)
        {
          'type': 'https',
          'tag': 'dns-remote',
          'server': _dohHost(settings.remoteDns),
          'server_port': 443,
          'path': _dohPath(settings.remoteDns),
          'tls': {
            'enabled': true,
            'server_name': _dohServerName(settings.remoteDns),
          },
          'detour': 'proxy',
          'domain_resolver': 'dns-cn',
        },
      {'type': 'local', 'tag': 'dns-local'},
    ];

    final dnsRules = <Map<String, dynamic>>[
      // 本地/私有域名：系统解析，不出网
      {
        'domain_suffix': ['.local', '.lan', '.internal', '.home.arpa'],
        'server': 'dns-local',
      },
      // 国内域名：走国内 DNS，直连解析
      {
        'domain_suffix': _chinaDomains,
        'server': 'dns-cn',
      },
      // 应用分组域名：一律走远程 DNS，保证解锁/原生 IP 判定正确
      if (hasNodes)
        for (final app in apps)
          {
            'domain_suffix': app.domains,
            'server': 'dns-remote',
          },
      // Clash 模式开关优先
      {'clash_mode': 'direct', 'server': 'dns-cn'},
      if (hasNodes) {'clash_mode': 'global', 'server': 'dns-remote'},
    ];

    // ---- Route ----------------------------------------------------------
    final routeRules = <Map<String, dynamic>>[
      {'action': 'sniff'},
      {'protocol': 'dns', 'action': 'hijack-dns'},
      // 私有地址直连
      {'ip_is_private': true, 'outbound': 'direct'},
      // Clash 模式
      {'clash_mode': 'direct', 'outbound': 'direct'},
      {'clash_mode': 'global', 'outbound': 'proxy'},
      // 应用分组：域名命中即交给对应出站
      for (final app in apps)
        {
          'domain_suffix': app.domains,
          'outbound': 'app-${app.id}',
        },
      // 国内域名与 IP 直连
      {'domain_suffix': _chinaDomains, 'outbound': 'direct'},
      {'ip_cidr': _chinaCidrs, 'outbound': 'direct'},
    ];

    final dnsFinal = hasNodes ? 'dns-remote' : 'dns-cn';
    final routeFinal =
        settings.routingMode == RoutingMode.direct ? 'direct' : 'proxy';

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
        'default_domain_resolver': 'dns-cn',
        'rules': routeRules,
        'final': routeFinal,
      },
      'experimental': {
        'clash_api': {
          'external_controller': settings.clashApiAddress,
          'secret': settings.clashApiSecret,
          'default_mode': settings.routingMode.apiValue,
        },
        'cache_file': {
          'enabled': true,
          'path': 'cache.db',
        },
      },
    };
  }

  /// 从 DoH URL 里取主机名；传入裸 IP 时原样返回。
  static String _dohHost(String spec) {
    final trimmed = spec.trim();
    if (trimmed.isEmpty) return '1.1.1.1';
    if (!trimmed.contains('://')) return trimmed;
    final uri = Uri.tryParse(trimmed);
    return uri?.host.isNotEmpty == true ? uri!.host : '1.1.1.1';
  }

  /// DoH 的 TLS server_name。
  ///
  /// 用户可能填 `https://1.1.1.1/dns-query` 这种裸 IP 形式，但证书是签给
  /// 域名的，server_name 传 IP 会校验失败。这里对已知公共 DNS 的 IP 做
  /// 反查，其余情况若本就是域名则直接用。
  static String _dohServerName(String spec) {
    final host = _dohHost(spec);
    const knownIps = <String, String>{
      '1.1.1.1': 'cloudflare-dns.com',
      '1.0.0.1': 'cloudflare-dns.com',
      '8.8.8.8': 'dns.google',
      '8.8.4.4': 'dns.google',
      '9.9.9.9': 'dns.quad9.net',
      '149.112.112.112': 'dns.quad9.net',
      '208.67.222.222': 'doh.opendns.com',
      '208.67.220.220': 'doh.opendns.com',
      '223.5.5.5': 'dns.alidns.com',
      '119.29.29.29': 'doh.pub',
    };
    final mapped = knownIps[host];
    if (mapped != null) return mapped;
    // 已经是域名就直接用；无法判断时退回 cloudflare 的标准域名
    return _isIpv4(host) ? 'cloudflare-dns.com' : host;
  }

  static bool _isIpv4(String value) =>
      RegExp(r'^[0-9]{1,3}([.][0-9]{1,3}){3}$').hasMatch(value);

  /// 从 DoH URL 里取路径，默认 `/dns-query`。
  static String _dohPath(String spec) {
    final uri = Uri.tryParse(spec.trim());
    if (uri == null || uri.path.isEmpty) return '/dns-query';
    return uri.path;
  }

  static Map<String, dynamic> _tunInbound(AppSettings settings) => {
        'type': 'tun',
        'tag': 'tun-in',
        'address': ['172.19.0.1/30', 'fdfe:dcba:9876::1/126'],
        'mtu': settings.tunMtu,
        'auto_route': true,
        'strict_route': settings.tunStrictRoute,
        'stack': settings.tunStack.value,
      };

  /// 常见国内域名。与 [DnsRouteDefaults.chinaDomainSuffixes] 同源思路，
  /// 但这里只保留高频项，模板可读性优先。
  static const List<String> _chinaDomains = [
    '.cn',
    'baidu.com',
    'bdstatic.com',
    'qq.com',
    'tencent.com',
    'weixin.qq.com',
    'wechat.com',
    'taobao.com',
    'tmall.com',
    'alipay.com',
    'aliyun.com',
    'alicdn.com',
    'jd.com',
    '163.com',
    '126.net',
    'bilibili.com',
    'hdslb.com',
    'douyin.com',
    'bytedance.com',
    'zhihu.com',
    'weibo.com',
    'sina.com.cn',
    'xiaohongshu.com',
    'meituan.com',
    'dianping.com',
    'pinduoduo.com',
    'mi.com',
    'xiaomi.com',
    'huawei.com',
    'csdn.net',
    'gitee.com',
    '12306.cn',
  ];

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
