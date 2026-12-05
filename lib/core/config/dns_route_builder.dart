// DNS / Route structured rule models, default rule sets, and the builders
// that turn those structured models into sing-box v1.14 `dns.rules` and
// `route.rules` map entries.
//
// Contract (see .team/CONTRACT.md):
//   - DnsRule / RouteRule models with fixed field names and toJson/fromJson.
//   - DnsRouteDefaults.dnsRules() / DnsRouteDefaults.routeRules() are the single
//     source of defaults (UI "restore defaults" calls these too).
//   - dnRuleToSingBox() / routeRuleToSingBox() produce合法 sing-box rules.
//
// Pure Dart, no third-party dependencies.

/// Action of a DNS rule. Maps to a sing-box DNS rule `action`:
///   - routeServer  -> route to `server` (implicit, the default behaviour)
///   - route        -> `action: 'route'` with `server`
///   - reject       -> `action: 'reject'`
///
/// 旧的 `direct` 动作已删除：它输出 `{action: 'route', server: <直连服务器>}`，
/// 与 `route` 逐字节相同，保留两个值只会让界面出现两个行为一样的选项。
/// 旧 settings.json 里的 `direct` 由 [DnsRuleAction.fromId] 回退到 `route`。
enum DnsRuleAction {
  routeServer('route_server', '指定服务器'),
  route('route', '路由到服务器'),
  reject('reject', '拒绝解析');

  const DnsRuleAction(this.id, this.label);
  final String id;
  final String label;

  static DnsRuleAction fromId(String? id) {
    // 兼容旧数据：`direct` 曾经是 `route` 的别名。
    if (id == 'direct') return DnsRuleAction.route;
    return DnsRuleAction.values.firstWhere(
      (item) => item.id == id,
      orElse: () => DnsRuleAction.routeServer,
    );
  }
}

class DnsRule {
  const DnsRule({
    required this.id,
    required this.name,
    this.domainSuffixes = const [],
    this.domainKeywords = const [],
    this.geosite = const [],
    this.server = 'dns-remote',
    this.action = DnsRuleAction.routeServer,
    this.enabled = true,
    this.clashMode,
    this.ipIsPrivate = false,
  });

  final String id;
  final String name;
  final List<String> domainSuffixes;
  final List<String> domainKeywords;
  final List<String> geosite;
  final String server;
  final DnsRuleAction action;
  final bool enabled;

  /// `clash_mode` matcher (e.g. "direct"/"global"), honoured when non-null.
  final String? clashMode;

  /// `ip_is_private: true` matcher (private / LAN destination).
  final bool ipIsPrivate;

  DnsRule copyWith({
    String? id,
    String? name,
    List<String>? domainSuffixes,
    List<String>? domainKeywords,
    List<String>? geosite,
    String? server,
    DnsRuleAction? action,
    bool? enabled,
    String? clashMode,
    Object? clashModeOverride = _unset,
    bool? ipIsPrivate,
  }) {
    return DnsRule(
      id: id ?? this.id,
      name: name ?? this.name,
      domainSuffixes: domainSuffixes ?? this.domainSuffixes,
      domainKeywords: domainKeywords ?? this.domainKeywords,
      geosite: geosite ?? this.geosite,
      server: server ?? this.server,
      action: action ?? this.action,
      enabled: enabled ?? this.enabled,
      clashMode: identical(clashModeOverride, _unset)
          ? (clashMode ?? this.clashMode)
          : clashModeOverride as String?,
      ipIsPrivate: ipIsPrivate ?? this.ipIsPrivate,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'domainSuffixes': domainSuffixes,
        'domainKeywords': domainKeywords,
        'geosite': geosite,
        'server': server,
        'action': action.id,
        'enabled': enabled,
        'clashMode': clashMode,
        'ipIsPrivate': ipIsPrivate,
      };

  factory DnsRule.fromJson(Map<String, dynamic> json) {
    return DnsRule(
      id: (json['id'] as String?) ?? 'dns-rule',
      name: (json['name'] as String?) ?? 'DNS 规则',
      domainSuffixes: _stringList(json['domainSuffixes']),
      domainKeywords: _stringList(json['domainKeywords']),
      geosite: _stringList(json['geosite']),
      server: (json['server'] as String?) ?? 'dns-remote',
      action: DnsRuleAction.fromId(json['action'] as String?),
      enabled: (json['enabled'] as bool?) ?? true,
      clashMode: json['clashMode'] as String?,
      ipIsPrivate: (json['ipIsPrivate'] as bool?) ?? false,
    );
  }
}

/// Action of a route rule. Maps to a sing-box route `action` or `outbound`:
///   - proxy  -> `outbound: 'proxy'` (the selector)
///   - direct -> `outbound: 'direct'`
///   - reject -> `action: 'reject'`
///
/// 旧的 `block` 动作已删除：它和 `reject` 输出逐字节相同。旧 settings.json
/// 里的 `block` 由 [RouteRuleAction.fromId] 回退到 `reject`。
enum RouteRuleAction {
  proxy('proxy', '代理'),
  direct('direct', '直连'),
  reject('reject', '拒绝');

  const RouteRuleAction(this.id, this.label);
  final String id;
  final String label;

  static RouteRuleAction fromId(String? id) {
    // 兼容旧数据：`block` 曾经是 `reject` 的别名。
    if (id == 'block') return RouteRuleAction.reject;
    return RouteRuleAction.values.firstWhere(
      (item) => item.id == id,
      orElse: () => RouteRuleAction.proxy,
    );
  }
}

class RouteRule {
  const RouteRule({
    required this.id,
    required this.name,
    this.domainSuffixes = const [],
    this.domainKeywords = const [],
    this.ipCidrs = const [],
    this.geoip = const [],
    this.inboundTags = const [],
    this.action = RouteRuleAction.proxy,
    this.enabled = true,
    // Special matchers that are not part of the 4 configurable list fields but
    // are needed to reproduce the built-in sniff / hijack-dns / ip_is_private
    // behaviour as first-class, editable rules.
    this.sniff = false,
    this.hijackDns = false,
    this.ipIsPrivate = false,
    this.clashMode,
  });

  final String id;
  final String name;
  final List<String> domainSuffixes;
  final List<String> domainKeywords;
  final List<String> ipCidrs;
  final List<String> geoip;
  final List<String> inboundTags;
  final RouteRuleAction action;
  final bool enabled;

  /// `action: 'sniff'` rule (protocol sniffing).
  final bool sniff;

  /// `action: 'hijack-dns'` rule (protocol == dns).
  final bool hijackDns;

  /// `ip_is_private: true` matcher.
  final bool ipIsPrivate;

  /// `clash_mode` matcher (e.g. "direct"/"global"), honoured when non-null.
  final String? clashMode;

  RouteRule copyWith({
    String? id,
    String? name,
    List<String>? domainSuffixes,
    List<String>? domainKeywords,
    List<String>? ipCidrs,
    List<String>? geoip,
    List<String>? inboundTags,
    RouteRuleAction? action,
    bool? enabled,
    bool? sniff,
    bool? hijackDns,
    bool? ipIsPrivate,
    String? clashMode,
    bool clearClashMode = false,
  }) {
    return RouteRule(
      id: id ?? this.id,
      name: name ?? this.name,
      domainSuffixes: domainSuffixes ?? this.domainSuffixes,
      domainKeywords: domainKeywords ?? this.domainKeywords,
      ipCidrs: ipCidrs ?? this.ipCidrs,
      geoip: geoip ?? this.geoip,
      inboundTags: inboundTags ?? this.inboundTags,
      action: action ?? this.action,
      enabled: enabled ?? this.enabled,
      sniff: sniff ?? this.sniff,
      hijackDns: hijackDns ?? this.hijackDns,
      ipIsPrivate: ipIsPrivate ?? this.ipIsPrivate,
      clashMode: clearClashMode ? null : (clashMode ?? this.clashMode),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'domainSuffixes': domainSuffixes,
        'domainKeywords': domainKeywords,
        'ipCidrs': ipCidrs,
        'geoip': geoip,
        'inboundTags': inboundTags,
        'action': action.id,
        'enabled': enabled,
        'sniff': sniff,
        'hijackDns': hijackDns,
        'ipIsPrivate': ipIsPrivate,
        'clashMode': clashMode,
      };

  factory RouteRule.fromJson(Map<String, dynamic> json) {
    return RouteRule(
      id: (json['id'] as String?) ?? 'route-rule',
      name: (json['name'] as String?) ?? '路由规则',
      domainSuffixes: _stringList(json['domainSuffixes']),
      domainKeywords: _stringList(json['domainKeywords']),
      ipCidrs: _stringList(json['ipCidrs']),
      geoip: _stringList(json['geoip']),
      inboundTags: _stringList(json['inboundTags']),
      action: RouteRuleAction.fromId(json['action'] as String?),
      enabled: (json['enabled'] as bool?) ?? true,
      sniff: (json['sniff'] as bool?) ?? false,
      hijackDns: (json['hijackDns'] as bool?) ?? false,
      ipIsPrivate: (json['ipIsPrivate'] as bool?) ?? false,
      clashMode: json['clashMode'] as String?,
    );
  }
}

/// Single source of default rule sets (UI "restore defaults" uses these).
class DnsRouteDefaults {
  const DnsRouteDefaults._();

  static const List<String> chinaDomainSuffixes = [
    '.cn',
    '.中国',
    '.local',
    '.lan',
    '.internal',
    // Portals / search / social
    'baidu.com',
    'bdstatic.com',
    'qq.com',
    'tencent.com',
    'weixin.qq.com',
    'weibo.com',
    'sina.com.cn',
    'sina.com',
    'sohu.com',
    'zhihu.com',
    'douban.com',
    'xiaohongshu.com',
    // E-commerce / payment
    'taobao.com',
    'tmall.com',
    'alibaba.com',
    'alipay.com',
    'aliyun.com',
    'jd.com',
    'pinduoduo.com',
    'meituan.com',
    'dianping.com',
    // Media / video / music
    'bilibili.com',
    'hdslb.com',
    'iqiyi.com',
    'youku.com',
    'douyin.com',
    'bytedance.com',
    'kuaishou.com',
    '163.com',
    '126.net',
    'netease.com',
    'qqmusic.qq.com',
    'xiami.com',
    // Devices / cloud / CDN
    'xiaomi.com',
    'mi.com',
    'miui.com',
    'huawei.com',
    'hicloud.com',
    'oppo.com',
    'vivo.com',
    'wechat.com',
    'wechatpay.cn',
  ];

  /// Default DNS rules (>= 3 per contract).
  static const List<DnsRule> defaultDnsRules = [
    DnsRule(
      id: 'dns-cn-direct',
      name: '国内域名直连解析',
      domainSuffixes: chinaDomainSuffixes,
      server: 'dns-direct',
      action: DnsRuleAction.routeServer,
    ),
    DnsRule(
      id: 'dns-global-remote',
      name: '海外流量远程解析',
      server: 'dns-remote',
      action: DnsRuleAction.routeServer,
      clashMode: 'global',
    ),
    DnsRule(
      id: 'dns-private-local',
      name: '本地/私有网络',
      domainSuffixes: ['.local', '.lan'],
      server: 'dns-local',
      action: DnsRuleAction.routeServer,
      ipIsPrivate: true,
    ),
  ];

  /// Default route rules.
  ///
  /// NOTE: sniff / hijack-dns / ip_is_private→direct are emitted by
  /// `config_synthesizer.buildConfigMap` as fixed base rules (before the
  /// clash_mode rules). They are intentionally NOT repeated here, otherwise
  /// the synthesized route.rules would contain duplicate sniff/hijack rules.
  /// The default user-editable rule set is just the CN-domain-direct split so
  /// that `rule` mode actually sends domestic domains direct (previously all
  /// unmatched traffic fell through to proxy = a de-facto global proxy).
  static const List<RouteRule> defaultRouteRules = [
    RouteRule(
      id: 'route-cn-direct',
      name: '国内域名直连',
      domainSuffixes: chinaDomainSuffixes,
      action: RouteRuleAction.direct,
    ),
  ];

  /// Returns a fresh, mutable copy of the default DNS rules.
  static List<DnsRule> dnsRules() => List<DnsRule>.of(defaultDnsRules);

  /// Returns a fresh, mutable copy of the default route rules.
  static List<RouteRule> routeRules() => List<RouteRule>.of(defaultRouteRules);
}

// ---------------------------------------------------------------------------
// sing-box v1.14 rule builders
// ---------------------------------------------------------------------------

/// Sentinel used by copyWith to distinguish "not provided" from "clear".
const Object _unset = Object();

/// Coerces a decoded JSON value into a `List<String>`, tolerating null.
List<String> _stringList(Object? value) {
  if (value is List) {
    return value.map((e) => e.toString()).toList();
  }
  return const [];
}

/// Builds the `dns.rules` entries for [rules] (sing-box v1.14 shape).
///
/// Each enabled rule emits a matcher plus a `server` (for route_server/route)
/// or an `action`.  Returns an empty list when no enabled rules exist.
///
/// `DnsRule.geosite` **不输出**：它会被写成 `rule_set: [...]`，而精简合成
/// 从不生成 `route.rule_set` 定义，内核 start 直接报 `rule-set not found`。
/// 字段本身保留是为了让旧 settings.json 还能解析；这类规则在配置里只剩
/// 其他匹配条件，若除了 geosite 之外没有任何条件则整条跳过——否则会变成
/// 一条「匹配全部」的 DNS 规则，静默劫持所有解析。
List<Map<String, dynamic>> buildDnsRules(List<DnsRule> rules) {
  final out = <Map<String, dynamic>>[];
  for (final rule in rules) {
    if (!rule.enabled) continue;
    final entry = <String, dynamic>{};
    if (rule.domainSuffixes.isNotEmpty) {
      entry['domain_suffix'] = rule.domainSuffixes;
    }
    if (rule.domainKeywords.isNotEmpty) {
      entry['domain_keyword'] = rule.domainKeywords;
    }
    if (rule.ipIsPrivate) {
      entry['ip_is_private'] = true;
    }
    if (rule.clashMode != null && rule.clashMode!.isNotEmpty) {
      entry['clash_mode'] = rule.clashMode;
    }
    // geosite 是唯一条件：丢了它规则就没有匹配条件，跳过而不是放行全部。
    if (entry.isEmpty && rule.geosite.isNotEmpty) continue;
    switch (rule.action) {
      case DnsRuleAction.routeServer:
        // Default sing-box behaviour: a bare `server` field routes the query.
        entry['server'] = rule.server;
      case DnsRuleAction.route:
        entry['action'] = 'route';
        entry['server'] = rule.server;
      case DnsRuleAction.reject:
        entry['action'] = 'reject';
    }
    out.add(entry);
  }
  return out;
}

/// Builds the `route.rules` entries for [rules] (sing-box v1.14 shape).
///
/// sniff / hijack-dns become `action` rules; everything else gets a matcher
/// plus either an `outbound` (proxy/direct) or an `action: 'reject'`.
///
/// [proxyTag] 是「代理」动作要写出的出站 tag。精简配置里就是 `proxy`，
/// 导入的原生配置里可能是任意名字（见 `AppSettings.routeProxyOutboundTag`）。
/// [directTag] 同理：导入配置的直连出站常常不叫 `direct`，写死会留下悬空
/// 引用，规则在混合模式下会被整条丢弃。
///
/// `RouteRule.geoip` **不输出**：sing-box 1.12 起移除了 geoip 数据库，
/// `geoip: [...]` 会让内核报 `geoip database is deprecated ... removed`。
/// 字段保留只是为了兼容旧 settings.json；`ip_cidr` 仍然是可用写法。
List<Map<String, dynamic>> buildRouteRules(
  List<RouteRule> rules, {
  String proxyTag = 'proxy',
  String directTag = 'direct',
}) {
  final out = <Map<String, dynamic>>[];
  for (final rule in rules) {
    if (!rule.enabled) continue;
    final entry = <String, dynamic>{};

    if (rule.sniff) {
      entry['action'] = 'sniff';
      out.add(entry);
      continue;
    }
    if (rule.hijackDns) {
      entry['protocol'] = 'dns';
      entry['action'] = 'hijack-dns';
      out.add(entry);
      continue;
    }

    if (rule.ipIsPrivate) {
      entry['ip_is_private'] = true;
    }
    if (rule.ipCidrs.isNotEmpty) {
      entry['ip_cidr'] = rule.ipCidrs;
    }
    if (rule.domainSuffixes.isNotEmpty) {
      entry['domain_suffix'] = rule.domainSuffixes;
    }
    if (rule.domainKeywords.isNotEmpty) {
      entry['domain_keyword'] = rule.domainKeywords;
    }
    if (rule.inboundTags.isNotEmpty) {
      entry['inbound'] = rule.inboundTags;
    }
    if (rule.clashMode != null && rule.clashMode!.isNotEmpty) {
      entry['clash_mode'] = rule.clashMode;
    }
    // geoip 是唯一条件：丢掉它规则就没有匹配条件了，跳过而不是匹配全部。
    if (entry.isEmpty && rule.geoip.isNotEmpty) continue;

    switch (rule.action) {
      case RouteRuleAction.proxy:
        entry['outbound'] = proxyTag;
      case RouteRuleAction.direct:
        entry['outbound'] = directTag;
      case RouteRuleAction.reject:
        entry['action'] = 'reject';
    }
    out.add(entry);
  }
  return out;
}
