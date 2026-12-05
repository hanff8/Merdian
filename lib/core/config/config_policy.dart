import 'dart:convert';

import '../models/app_settings.dart';
import 'dns_route_builder.dart';

/// 配置策略：所有配置合成路径（精简合成、分组增强模板、原生 JSON、
/// 订阅模板）共用的「设置 → sing-box 配置」规则。
///
/// 单一真源：[AppSettings] 是运行时配置、配置预览与部署配置的唯一设置来源。
/// 以前精简合成与分组模板各写一套 DNS/路由，导致同一项设置在两条路径下
/// 表现不一致（例如 DNS 最终出口、国内直连开关、用户路由规则）。这里把
/// 规则组装集中到一处，任何合成器都只调用本文件的函数。
///
/// 配置来源。生成类配置（App 自己拼装的 DNS/路由）已经完整应用了设置；
/// 原生 JSON 与自定义模板则只做「主机级设置覆盖 + 用户规则合并」。
enum ConfigOrigin { generated, raw, template }

/// 「绕过局域网与中国大陆地址」关闭后不再生效的内置规则 id。
const String _cnDnsRuleId = 'dns-cn-direct';
const String _cnRouteRuleId = 'route-cn-direct';

/// 实际生效的 DNS 规则。
///
/// 关闭绕过开关时，内置的国内直连/局域网解析规则不再参与匹配，
/// 其余用户规则保持不变。
List<DnsRule> effectiveDnsRules(AppSettings settings) {
  final enabled =
      settings.dnsRules.where((rule) => rule.enabled).toList(growable: false);
  if (settings.bypassLanAndChina) return enabled;
  return enabled
      .where((rule) => rule.id != _cnDnsRuleId && !rule.ipIsPrivate)
      .toList(growable: false);
}

/// 实际生效的路由规则。关闭绕过开关时移除内置的国内直连与私有网段规则。
List<RouteRule> effectiveRouteRules(AppSettings settings) {
  final enabled = settings.routeRules
      .where((rule) => rule.enabled)
      .toList(growable: false);
  if (settings.bypassLanAndChina) return enabled;
  return enabled
      .where((rule) => rule.id != _cnRouteRuleId && !rule.ipIsPrivate)
      .toList(growable: false);
}

/// 用户可编辑的 DNS 规则（已按绕过开关与启用状态过滤）。
List<Map<String, dynamic>> userDnsRules(AppSettings settings) =>
    buildDnsRules(effectiveDnsRules(settings));

/// 用户可编辑的路由规则（已按绕过开关与启用状态过滤）。
List<Map<String, dynamic>> userRouteRules(AppSettings settings) =>
    buildRouteRules(effectiveRouteRules(settings));

/// 路由规则的固定前缀，按「最具体 → 最宽泛」排列：
/// sniff → hijack-dns → 私有网段直连 → Clash 模式。
List<Map<String, dynamic>> routeRulePrelude(
  AppSettings settings, {
  required bool hasNodes,
}) {
  return <Map<String, dynamic>>[
    {'action': 'sniff'},
    {'protocol': 'dns', 'action': 'hijack-dns'},
    if (settings.bypassLanAndChina)
      {'ip_is_private': true, 'outbound': 'direct'},
    {'clash_mode': 'direct', 'outbound': 'direct'},
    if (hasNodes) {'clash_mode': 'global', 'outbound': 'proxy'},
  ];
}

/// DNS 规则的固定前缀：Clash 模式先于用户规则决定解析入口。
List<Map<String, dynamic>> dnsRulePrelude(
  AppSettings settings, {
  required bool hasNodes,
  String directTag = 'dns-direct',
  String remoteTag = 'dns-remote',
}) {
  return <Map<String, dynamic>>[
    {'clash_mode': 'direct', 'server': directTag},
    if (hasNodes) {'clash_mode': 'global', 'server': remoteTag},
  ];
}

/// 最终 DNS 出口。
///
/// 关闭国内直连后，不再把兜底打到直连 DNS；没有节点时仍退回直连 DNS。
String effectiveDnsFinal(
  AppSettings settings, {
  required bool hasNodes,
  String directTag = 'dns-direct',
  String remoteTag = 'dns-remote',
}) {
  if (!hasNodes) return directTag;
  if (!settings.bypassLanAndChina && settings.dnsFinal == directTag) {
    return remoteTag;
  }
  return settings.dnsFinal;
}

/// 最终出站：直连模式下无条件直连，其余情况使用设置值。
String effectiveRouteFinal(AppSettings settings) =>
    settings.routingMode == RoutingMode.direct ? 'direct' : settings.routeFinal;

/// App 托管的入站：Mixed 代理 + 可选 TUN。
List<Map<String, dynamic>> buildAppInbounds(AppSettings settings) {
  return <Map<String, dynamic>>[
    {
      'type': 'mixed',
      'tag': 'mixed-in',
      'listen': settings.allowLan ? '0.0.0.0' : '127.0.0.1',
      'listen_port': settings.mixedPort,
    },
    if (settings.tunEnabled) tunInbound(settings),
  ];
}

/// TUN 入站定义（运行时与所有模板共用）。
Map<String, dynamic> tunInbound(AppSettings settings) => {
      'type': 'tun',
      'tag': 'tun-in',
      'address': const ['172.19.0.1/30', 'fdfe:dcba:9876::1/126'],
      'mtu': settings.tunMtu,
      'auto_route': true,
      'strict_route': settings.tunStrictRoute,
      'stack': settings.tunStack.value,
    };

/// direct 出站是否「空」：除 type/tag/default 之外没有任何拨号选项。
///
/// sing-box 在 `common/dialer/detour.go` 中规定：DNS server 的 `detour`
/// 指向一个空的 direct 出站时直接报错
/// `detour to an empty direct outbound makes no sense`，内核启动失败。
/// 只有出站真的带了 bind_interface / routing_mark 等拨号字段时，
/// `detour: direct` 才有意义。
///
/// 采用白名单而非黑名单：只有明确认识的拨号字段才算「非空」，
/// 未知字段（含 Clash 专有字段）不会让一个实际为空的出站被误判为非空。
bool isEmptyDirectOutbound(Map outbound) {
  if (outbound['type'] != 'direct') return false;
  for (final key in outbound.keys) {
    final field = key.toString();
    if (_directDialFields.contains(field)) {
      final value = outbound[key];
      if (value != null && value != false && value != '' && value != 0) {
        return false;
      }
    }
  }
  return true;
}

/// 让 direct 出站「非空」的拨号字段（DialerOptions 的子集）。
const Set<String> _directDialFields = {
  'bind_interface',
  'inet4_bind_address',
  'inet6_bind_address',
  'routing_mark',
  'reuse_addr',
  'connect_timeout',
  'tcp_fast_open',
  'tcp_multi_path',
  'udp_fragment',
  'domain_resolver',
  'domain_strategy',
  'fallback_delay',
  'detour',
};

/// 给 DNS server 填 `detour`：目标为空 direct 出站时返回 null。
///
/// DNS 经由空 direct 出站没有任何效果，还会被内核拒绝；
/// 调用方据此省略 detour 字段，而不是写入。目标出站不存在时原样返回，
/// 由出站引用图校验负责报告悬空引用。
String? resolveDnsDetour(String? outbound, Iterable<Map> outbounds) {
  if (outbound == null || outbound.isEmpty) return null;
  for (final item in outbounds) {
    if (item['tag'] == outbound) {
      return isEmptyDirectOutbound(item) ? null : outbound;
    }
  }
  return outbound;
}

/// Clash API 控制面设置（运行时与所有模板共用）。
Map<String, dynamic> clashApiSettings(AppSettings settings) => {
      'external_controller': settings.clashApiAddress,
      'secret': settings.clashApiSecret,
      'default_mode': settings.routingMode.apiValue,
    };

/// 从设置里的 DNS 地址生成 sing-box v1.14 DNS server 条目。
///
/// 支持 `https://`（DoH）、`tls://`（DoT）与 `udp://`/`host:port`。
/// 所有合成器共用本函数，避免分组模板与精简配置生成不同的 DNS 结构。
///
/// DoH 的 `tls.server_name` 会把已知公共 DNS 的裸 IP 反查成证书域名
/// （例如 1.1.1.1 → cloudflare-dns.com）。用户常把远程 DNS 填成
/// `https://1.1.1.1/dns-query`，若直接把 IP 当作 SNI，证书校验会失败，
/// 整个 DNS 解析都会挂掉。
Map<String, dynamic> buildDnsServer({
  required String spec,
  required String tag,
  String? detour,
  String? domainResolver,
}) {
  final trimmed = spec.trim();
  final lower = trimmed.toLowerCase();

  if (lower.startsWith('https://') || lower.startsWith('tls://')) {
    final isHttps = lower.startsWith('https://');
    final uri = Uri.parse(trimmed);
    final serverHost = uri.host.isEmpty ? '1.1.1.1' : uri.host;
    final isIp = _looksLikeIp(serverHost);
    final path = uri.path.isEmpty || uri.path == '/' ? '/dns-query' : uri.path;
    return {
      'type': isHttps ? 'https' : 'tls',
      'tag': tag,
      'server': serverHost,
      if (uri.hasPort) 'server_port': uri.port,
      if (isHttps) 'path': path,
      'tls': {
        'enabled': true,
        'server_name': _dohServerName(serverHost),
      },
      'detour': ?detour,
      if (!isIp && domainResolver != null) 'domain_resolver': domainResolver,
    };
  }

  final cleanHost = trimmed
      .replaceFirst(RegExp(r'^udp://', caseSensitive: false), '')
      .trim();
  final parts = cleanHost.split(':');
  final host = parts.first.isEmpty ? '223.5.5.5' : parts.first;
  final port = parts.length == 2 ? int.tryParse(parts[1]) : null;
  final isIp = _looksLikeIp(host);

  return {
    'type': 'udp',
    'tag': tag,
    'server': host,
    if (port != null && port > 0) 'server_port': port,
    'detour': ?detour,
    if (!isIp && domainResolver != null) 'domain_resolver': domainResolver,
  };
}

bool _looksLikeIp(String host) {
  final ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');
  return ipv4.hasMatch(host) || host.contains(':');
}

/// 已知公共 DNS 的 IP → 证书域名。
String _dohServerName(String host) {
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
  return _looksLikeIp(host) ? 'cloudflare-dns.com' : host;
}

/// 把当前设置覆盖到任意配置上，返回新的 Map（不修改入参）。
///
/// 覆盖范围：
///   * `log.level` —— 内核日志级别；
///   * `inbounds` —— 保留配置自有的其它入站，替换 Mixed/TUN 为当前设置；
///   * `experimental.clash_api` —— 始终跟随 App 设置；
///   * `dns` / `route` —— 对原生 JSON 与自定义模板追加用户规则并校准
///     最终出口/自动探测。生成类配置已由各自合成器应用过，不需要重复。
Map<String, dynamic> applySettingsOverlay(
  Map<String, dynamic> input,
  AppSettings settings, {
  ConfigOrigin origin = ConfigOrigin.generated,
}) {
  final root = _deepCopy(input);

  final log = root['log'] is Map
      ? Map<String, dynamic>.from(root['log'] as Map)
      : <String, dynamic>{};
  log['level'] = settings.logLevel;
  log['timestamp'] = true;
  root['log'] = log;

  final inbounds = <Map<String, dynamic>>[
    for (final inbound in _asMapList(root['inbounds']))
      if (inbound['type'] != 'mixed' && inbound['type'] != 'tun') inbound,
    ...buildAppInbounds(settings),
  ];
  root['inbounds'] = inbounds;

  final experimental = root['experimental'] is Map
      ? Map<String, dynamic>.from(root['experimental'] as Map)
      : <String, dynamic>{};
  final clashApi = experimental['clash_api'] is Map
      ? Map<String, dynamic>.from(experimental['clash_api'] as Map)
      : <String, dynamic>{};
  // 只覆盖 App 管理的字段，保留模板自带的 external_ui 等扩展项。
  clashApi.addAll(clashApiSettings(settings));
  experimental['clash_api'] = clashApi;
  root['experimental'] = experimental;

  if (!settings.dnsEnabled) {
    root.remove('dns');
    // 原生 JSON / 模板可能残留 default_domain_resolver；DNS 关闭后它指向
    // 不存在的 server，会被内核拒绝。
    final route = root['route'];
    if (route is Map && route.containsKey('default_domain_resolver')) {
      final copy = Map<String, dynamic>.from(route)
        ..remove('default_domain_resolver');
      root['route'] = copy;
    }
  } else if (origin != ConfigOrigin.generated) {
    _overlayDns(root, settings);
  }

  _overlayRoute(root, settings);
  return root;
}

void _overlayDns(Map<String, dynamic> root, AppSettings settings) {
  final dns = root['dns'];
  if (dns is! Map) return;

  final map = Map<String, dynamic>.from(dns);
  final servers = _asMapList(map['servers']);
  final serverTags = <String>{
    for (final server in servers)
      if (server['tag'] is String) server['tag'] as String,
  };
  final rules = _asMapList(map['rules']);
  final seen = <String>{for (final rule in rules) _canonical(rule)};

  for (final rule in userDnsRules(settings)) {
    final server = rule['server'];
    // 自定义模板的服务器 tag 可能与 App 设置不同，找不到就跳过，
    // 避免生成一条指向不存在服务器的 DNS 规则。
    if (server is String && server.isNotEmpty && !serverTags.contains(server)) {
      continue;
    }
    if (seen.add(_canonical(rule))) rules.add(rule);
  }
  map['rules'] = rules;

  if (serverTags.contains(settings.dnsFinal)) {
    map['final'] = settings.dnsFinal;
  }
  if (settings.dnsIndependentCache) {
    map['independent_cache'] = true;
  } else {
    map.remove('independent_cache');
  }
  root['dns'] = map;
}

void _overlayRoute(Map<String, dynamic> root, AppSettings settings) {
  final route = root['route'] is Map
      ? Map<String, dynamic>.from(root['route'] as Map)
      : <String, dynamic>{};
  route['auto_detect_interface'] = settings.routeAutoDetectInterface;

  final rules = _asMapList(route['rules']);
  final seen = <String>{for (final rule in rules) _canonical(rule)};
  final outboundTags = <String>{
    for (final outbound in _asMapList(root['outbounds']))
      if (outbound['tag'] is String) outbound['tag'] as String,
  };

  for (final rule in userRouteRules(settings)) {
    final target = rule['outbound'];
    if (target is String && target.isNotEmpty && !outboundTags.contains(target)) {
      continue;
    }
    if (seen.add(_canonical(rule))) rules.add(rule);
  }
  route['rules'] = rules;

  final wanted = effectiveRouteFinal(settings);
  if (settings.routingMode == RoutingMode.direct ||
      outboundTags.contains(wanted) ||
      route['final'] == null) {
    route['final'] = wanted;
  }
  root['route'] = route;
}

Map<String, dynamic> _deepCopy(Map<String, dynamic> value) =>
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>;

List<Map<String, dynamic>> _asMapList(Object? value) {
  if (value is! List) return <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

String _canonical(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => key.toString()).toList()..sort();
    final joined = keys
        .map((key) => '${jsonEncode(key)}:${_canonical(value[key])}')
        .join(',');
    return '{$joined}';
  }
  if (value is List) {
    return '[${value.map(_canonical).join(',')}]';
  }
  return jsonEncode(value);
}
