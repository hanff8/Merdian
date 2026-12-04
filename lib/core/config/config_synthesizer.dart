import 'dart:convert';

import '../models/app_settings.dart';
import '../models/profile_entry.dart';
import '../models/proxy_node.dart';
import 'builtin_template.dart';
import 'dns_route_builder.dart';

class ConfigSynthesizer {
  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  static String synthesize({
    required ProfileEntry profile,
    required AppSettings settings,
  }) {
    if (profile.hasRawJson) {
      return _patchRawConfig(profile.rawSingBoxJson!, settings);
    }
    // 分组增强模板：出站按国家/地区与应用分组，DNS 与路由更完整。
    // 默认关闭，保持既有行为；用户在设置里显式开启后生效。
    if (settings.groupedTemplate) {
      return BuiltinTemplate.synthesize(profile: profile, settings: settings);
    }
    final map = buildConfigMap(profile: profile, settings: settings);
    return _prettyEncoder.convert(map);
  }

  static Map<String, dynamic> buildConfigMap({
    required ProfileEntry profile,
    required AppSettings settings,
  }) {
    final nodeOutbounds = profile.nodes
        .map((n) => ProxyNode.sanitizeOutbound(
              Map<String, dynamic>.from(n.outboundConfig),
            ))
        .where((m) => m.isNotEmpty && (m['tag'] as String?)?.isNotEmpty == true)
        .toList();

    final nodeTags = nodeOutbounds.map((m) => m['tag'] as String).toList();
    final hasNodes = nodeTags.isNotEmpty;

    final selectorMembers = <String>[
      if (hasNodes) 'auto',
      ...nodeTags,
      'direct',
    ];

    String defaultOutbound = 'direct';
    if (profile.selectedOutboundTag.isNotEmpty &&
        selectorMembers.contains(profile.selectedOutboundTag)) {
      defaultOutbound = profile.selectedOutboundTag;
    } else if (hasNodes) {
      defaultOutbound = nodeTags.first;
    }

    final outbounds = <Map<String, dynamic>>[
      {
        'type': 'selector',
        'tag': 'proxy',
        'outbounds': selectorMembers,
        'default': defaultOutbound,
        'interrupt_exist_connections': false,
      },
      if (hasNodes)
        {
          'type': 'urltest',
          'tag': 'auto',
          'outbounds': nodeTags,
          'url': settings.latencyTestUrl,
          'interval': '3m',
          'tolerance': 50,
        },
      ...nodeOutbounds,
      {
        'type': 'direct',
        'tag': 'direct',
      },
    ];

    final inbounds = <Map<String, dynamic>>[
      {
        'type': 'mixed',
        'tag': 'mixed-in',
        'listen': settings.allowLan ? '0.0.0.0' : '127.0.0.1',
        'listen_port': settings.mixedPort,
      },
      if (settings.tunEnabled) _tunInbound(settings),
    ];

    final dnsServers = <Map<String, dynamic>>[
      _buildDnsServer(
        spec: settings.directDns,
        tag: 'dns-direct',
      ),
      if (hasNodes)
        _buildDnsServer(
          spec: settings.remoteDns,
          tag: 'dns-remote',
          detour: 'proxy',
          domainResolver: 'dns-direct',
        ),
      {
        'type': 'local',
        'tag': 'dns-local',
      },
    ];

    // DNS rules are driven by the structured `settings.dnsRules`. We prepend a
    // clash_mode based base rule so that the Clash switch (rule/global/direct)
    // still steers DNS before the user-ordered rules apply.
    final dnsRules = <Map<String, dynamic>>[
      {
        'clash_mode': 'direct',
        'server': 'dns-direct',
      },
      if (hasNodes)
        {
          'clash_mode': 'global',
          'server': 'dns-remote',
        },
      ...buildDnsRules(settings.dnsRules),
    ];

    // Route rules. Order matters — most-specific first, catch-all last:
    //   sniff → hijack-dns → ip_is_private→direct → clash_mode direct→direct
    //   → clash_mode global→proxy → user route rules → final.
    //
    // The user route rules (default: private-direct, CN-domain-direct) provide
    // the real rule-based split so that in `rule` mode only overseas traffic
    // falls through to `route.final` (proxy) — previously every unmatched flow
    // hit proxy, which made "rule mode" behave like a global proxy.
    final routeRules = <Map<String, dynamic>>[
      {
        'action': 'sniff',
      },
      {
        'protocol': 'dns',
        'action': 'hijack-dns',
      },
      {
        'ip_is_private': true,
        'outbound': 'direct',
      },
      {
        'clash_mode': 'direct',
        'outbound': 'direct',
      },
      {
        'clash_mode': 'global',
        'outbound': 'proxy',
      },
      ...buildRouteRules(settings.routeRules),
    ];

    final dnsFinal = hasNodes ? settings.dnsFinal : 'dns-direct';
    final routeFinal = settings.routingMode == RoutingMode.direct
        ? 'direct'
        : settings.routeFinal;

    return {
      'log': {
        'level': settings.logLevel,
        'timestamp': true,
      },
      // dnsEnabled=false: 省略整个 dns 块（sing-box 会退回系统/直连解析，
      // 避免因缺少自定义 DNS 服务器导致解析失败）。这是二选一的退化策略，
      // 选择了「省略 dns 块」而非「仅保留 local」，语义更贴近“关闭 DNS 接管”。
      if (settings.dnsEnabled)
        'dns': {
          'servers': dnsServers,
          'rules': dnsRules,
          'final': dnsFinal,
          if (settings.dnsIndependentCache) 'independent_cache': true,
        },
      'inbounds': inbounds,
      'outbounds': outbounds,
      'route': {
        'auto_detect_interface': settings.routeAutoDetectInterface,
        'default_domain_resolver': 'dns-direct',
        'rules': routeRules,
        'final': routeFinal,
      },
      'experimental': {
        'clash_api': {
          'external_controller': settings.clashApiAddress,
          'secret': settings.clashApiSecret,
          'default_mode': settings.routingMode.apiValue,
        },
      },
    };
  }

  static String _patchRawConfig(String rawJson, AppSettings settings) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) {
      throw const FormatException('配置文件根节点必须是 JSON 对象');
    }
    final root = Map<String, dynamic>.from(decoded);

    // Subscriptions imported as raw sing-box JSON can still carry Clash‑Meta
    // style `tls` keys (e.g. `certificate_sha256`) that sing-box v1.14 rejects
    // with `json: unknown field ...`. Sanitize every outbound's `tls` block so
    // the raw-config path stays valid.
    if (root['outbounds'] is List) {
      root['outbounds'] = (root['outbounds'] as List)
          .whereType<Map>()
          .map((o) => ProxyNode.sanitizeOutbound(Map<String, dynamic>.from(o)))
          .toList();
    }

    final experimental = root['experimental'] is Map
        ? Map<String, dynamic>.from(root['experimental'] as Map)
        : <String, dynamic>{};
    final clashApi = experimental['clash_api'] is Map
        ? Map<String, dynamic>.from(experimental['clash_api'] as Map)
        : <String, dynamic>{};

    clashApi['external_controller'] = settings.clashApiAddress;
    clashApi['secret'] = settings.clashApiSecret;
    clashApi['default_mode'] ??= settings.routingMode.apiValue;
    experimental['clash_api'] = clashApi;
    root['experimental'] = experimental;

    final inbounds = <Map<String, dynamic>>[
      if (root['inbounds'] is List)
        ...(root['inbounds'] as List).whereType<Map>().map(
              (item) => Map<String, dynamic>.from(item),
            ),
    ];
    inbounds.removeWhere((item) => item['type'] == 'tun');
    if (settings.tunEnabled) inbounds.add(_tunInbound(settings));
    root['inbounds'] = inbounds;

    return _prettyEncoder.convert(root);
  }

  static Map<String, dynamic> _tunInbound(AppSettings settings) {
    return {
      'type': 'tun',
      'tag': 'tun-in',
      'address': const [
        '172.19.0.1/30',
        'fdfe:dcba:9876::1/126',
      ],
      'mtu': settings.tunMtu,
      'auto_route': true,
      'strict_route': settings.tunStrictRoute,
      'stack': settings.tunStack.value,
    };
  }

  static Map<String, dynamic> _buildDnsServer({
    required String spec,
    required String tag,
    String? detour,
    String? domainResolver,
  }) {
    final trimmed = spec.trim();
    if (trimmed.toLowerCase().startsWith('https://')) {
      final uri = Uri.parse(trimmed);
      final serverHost = uri.host.isEmpty ? '1.1.1.1' : uri.host;
      final isIp = _looksLikeIp(serverHost);
      return {
        'type': 'https',
        'tag': tag,
        'server': serverHost,
        if (uri.hasPort) 'server_port': uri.port,
        if (uri.path.isNotEmpty && uri.path != '/') 'path': uri.path,
        'tls': {
          'enabled': true,
          'server_name': serverHost,
        },
        'detour': ?detour,
        if (!isIp && domainResolver != null) 'domain_resolver': domainResolver,
      };
    }

    if (trimmed.toLowerCase().startsWith('tls://')) {
      final uri = Uri.parse(trimmed);
      final serverHost = uri.host.isEmpty ? '1.1.1.1' : uri.host;
      final isIp = _looksLikeIp(serverHost);
      return {
        'type': 'tls',
        'tag': tag,
        'server': serverHost,
        if (uri.hasPort) 'server_port': uri.port,
        'tls': {
          'enabled': true,
          'server_name': serverHost,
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

  static bool _looksLikeIp(String host) {
    final ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');
    return ipv4.hasMatch(host) || host.contains(':');
  }
}
