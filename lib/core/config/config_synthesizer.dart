import 'dart:convert';

import '../models/app_settings.dart';
import '../models/profile_entry.dart';
import '../models/proxy_node.dart';
import 'builtin_template.dart';
import 'config_policy.dart';
import 'subscribe_template.dart';
import 'subscribe_template_synthesizer.dart';

/// 运行时配置的唯一合成入口。
///
/// 所有需要「当前生效配置」的地方（运行核心、订阅页的「检视运行配置」、
/// 模板预览/部署）都应经过这里，保证展示的配置与应用设置始终一致。
class ConfigSynthesizer {
  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  static String synthesize({
    required ProfileEntry profile,
    required AppSettings settings,
    SubscribeTemplate? template,
    Map<String, List<ProxyNode>> groups = const {},
  }) {
    // 任务 1：模板生成的配置可以成为运行配置。传入模板时与模板页使用
    // 同一个合成器，再叠加主机级设置，避免「预览 / 部署 / 运行」三份配置
    // 各说各话。
    if (template != null) {
      return synthesizeTemplate(
        template: template,
        profile: profile,
        settings: settings,
        groups: groups,
      ).configJson;
    }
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

  /// 按订阅模板生成配置，并应用当前设置。
  ///
  /// 模板页预览、导入运行配置、OpenWrt 部署都使用该入口，确保生成的
  /// JSON 与运行时完全一致。
  static TemplateSynthesizeResult synthesizeTemplate({
    required SubscribeTemplate template,
    required ProfileEntry profile,
    required AppSettings settings,
    Map<String, List<ProxyNode>> groups = const {},
  }) {
    // 模板合成器内部已应用设置覆盖（见 SubscribeTemplateSynthesizer），
    // 这里只作为运行配置的统一入口转发，保证模板页与核心加载的是同一份。
    return SubscribeTemplateSynthesizer().synthesize(
      template: template,
      profile: profile,
      settings: settings,
      groups: groups,
    );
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

    final inbounds = buildAppInbounds(settings);

    final dnsServers = <Map<String, dynamic>>[
      // 不写 detour: 'direct'：下面的 direct 出站没有任何拨号选项，
      // sing-box 会拒绝「detour to an empty direct outbound」。不写 detour
      // 时 DNS 默认就是直连出去，效果相同。
      buildDnsServer(
        spec: settings.directDns,
        tag: 'dns-direct',
      ),
      if (hasNodes)
        buildDnsServer(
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

    // DNS 规则由设置（结构化 dnsRules + 绕过开关）驱动，这里只补
    // Clash 模式前缀，保证模式切换先于用户规则生效。
    final dnsRules = <Map<String, dynamic>>[
      ...dnsRulePrelude(settings, hasNodes: hasNodes),
      ...userDnsRules(settings),
    ];

    // Route rules. Order matters — most-specific first, catch-all last:
    //   sniff → hijack-dns → ip_is_private→direct → clash_mode direct→direct
    //   → clash_mode global→proxy → user route rules → final.
    //
    // 与内置的分组增强模板（模板页）共用同一套前缀/用户规则，
    // 设置改动在各合成路径下保持一致。
    final routeRules = <Map<String, dynamic>>[
      ...routeRulePrelude(settings, hasNodes: hasNodes),
      ...userRouteRules(settings),
    ];

    final dnsFinal = effectiveDnsFinal(settings, hasNodes: hasNodes);
    final routeFinal = effectiveRouteFinal(settings);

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
        // DNS 关闭时不能引用不存在的 dns-direct，否则内核校验失败。
        if (settings.dnsEnabled) 'default_domain_resolver': 'dns-direct',
        'rules': routeRules,
        'final': routeFinal,
      },
      'experimental': {
        'clash_api': clashApiSettings(settings),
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

    // 原生 JSON 也跟随 App 设置：日志级别、Mixed/TUN 入站、Clash API、
    // DNS/路由的最终出口与用户规则。这样「检视运行配置」与核心实际加载
    // 的配置一致，而不再是两份互不相干的 JSON。
    final patched = applySettingsOverlay(
      root,
      settings,
      origin: ConfigOrigin.raw,
    );
    return _prettyEncoder.convert(patched);
  }
}
