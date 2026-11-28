import 'dart:io';

enum RoutingMode {
  rule('rule', '规则分流', '国内与局域网直连，海外流量走选中策略'),
  global('global', '全局代理', '所有出站流量统一经过全局节点转发'),
  direct('direct', '全局直连', '所有流量直接连接目标服务器，不经代理');

  const RoutingMode(this.apiValue, this.label, this.summary);
  final String apiValue;
  final String label;
  final String summary;

  static RoutingMode fromApi(String? value) {
    return RoutingMode.values.firstWhere(
      (mode) => mode.apiValue == value?.toLowerCase(),
      orElse: () => RoutingMode.rule,
    );
  }
}

enum EngineDriverPreference {
  auto('auto', '自动选择 (推荐)', '桌面端优先使用内嵌 libbox FFI，移动端使用系统 VPN 隧道'),
  embeddedFfi('ffi', '内嵌 Go 核心 (FFI)', '通过 dart:ffi 直接加载 libboxcore 动态库，单应用即开即用'),
  externalProcess('process', '外部 sing-box 进程', '调用独立 sing-box 可执行文件，便于自行替换核心版本'),
  mobileTunnel('mobile', '系统 VPN 扩展 (libbox)', 'Android VpnService / iOS PacketTunnelProvider 原生隧道');

  const EngineDriverPreference(this.id, this.label, this.description);
  final String id;
  final String label;
  final String description;

  static EngineDriverPreference fromId(String? id) {
    return EngineDriverPreference.values.firstWhere(
      (item) => item.id == id,
      orElse: () => EngineDriverPreference.auto,
    );
  }
}

enum TunStack {
  system('system', 'System 栈'),
  gvisor('gvisor', 'gVisor 栈'),
  mixed('mixed', 'Mixed 混合栈');

  const TunStack(this.value, this.label);
  final String value;
  final String label;

  static TunStack fromValue(String? value) {
    return TunStack.values.firstWhere(
      (item) => item.value == value,
      orElse: () => TunStack.mixed,
    );
  }
}

class AppSettings {
  const AppSettings({
    this.mixedPort = 7890,
    this.clashApiPort = 19090,
    this.clashApiSecret = 'meridian-local-token',
    this.routingMode = RoutingMode.rule,
    this.systemProxyEnabled = false,
    this.tunEnabled = false,
    this.tunStack = TunStack.mixed,
    this.tunMtu = 9000,
    this.tunStrictRoute = true,
    this.bypassLanAndChina = true,
    this.allowLan = false,
    this.remoteDns = 'https://1.1.1.1/dns-query',
    this.directDns = '223.5.5.5',
    this.latencyTestUrl = 'https://www.gstatic.com/generate_204',
    this.latencyTimeoutMs = 5000,
    this.enginePreference = EngineDriverPreference.auto,
    this.externalBinaryPath = '',
    this.customLibraryPath = '',
    this.logLevel = 'info',
    this.darkMode = false,
  });

  final int mixedPort;
  final int clashApiPort;
  final String clashApiSecret;
  final RoutingMode routingMode;
  final bool systemProxyEnabled;
  final bool tunEnabled;
  final TunStack tunStack;
  final int tunMtu;
  final bool tunStrictRoute;
  final bool bypassLanAndChina;
  final bool allowLan;
  final String remoteDns;
  final String directDns;
  final String latencyTestUrl;
  final int latencyTimeoutMs;
  final EngineDriverPreference enginePreference;
  final String externalBinaryPath;
  final String customLibraryPath;
  final String logLevel;
  final bool darkMode;

  bool get isMobilePlatform => Platform.isAndroid || Platform.isIOS;

  String get clashApiAddress => '127.0.0.1:$clashApiPort';

  AppSettings copyWith({
    int? mixedPort,
    int? clashApiPort,
    String? clashApiSecret,
    RoutingMode? routingMode,
    bool? systemProxyEnabled,
    bool? tunEnabled,
    TunStack? tunStack,
    int? tunMtu,
    bool? tunStrictRoute,
    bool? bypassLanAndChina,
    bool? allowLan,
    String? remoteDns,
    String? directDns,
    String? latencyTestUrl,
    int? latencyTimeoutMs,
    EngineDriverPreference? enginePreference,
    String? externalBinaryPath,
    String? customLibraryPath,
    String? logLevel,
    bool? darkMode,
  }) {
    return AppSettings(
      mixedPort: mixedPort ?? this.mixedPort,
      clashApiPort: clashApiPort ?? this.clashApiPort,
      clashApiSecret: clashApiSecret ?? this.clashApiSecret,
      routingMode: routingMode ?? this.routingMode,
      systemProxyEnabled: systemProxyEnabled ?? this.systemProxyEnabled,
      tunEnabled: tunEnabled ?? this.tunEnabled,
      tunStack: tunStack ?? this.tunStack,
      tunMtu: tunMtu ?? this.tunMtu,
      tunStrictRoute: tunStrictRoute ?? this.tunStrictRoute,
      bypassLanAndChina: bypassLanAndChina ?? this.bypassLanAndChina,
      allowLan: allowLan ?? this.allowLan,
      remoteDns: remoteDns ?? this.remoteDns,
      directDns: directDns ?? this.directDns,
      latencyTestUrl: latencyTestUrl ?? this.latencyTestUrl,
      latencyTimeoutMs: latencyTimeoutMs ?? this.latencyTimeoutMs,
      enginePreference: enginePreference ?? this.enginePreference,
      externalBinaryPath: externalBinaryPath ?? this.externalBinaryPath,
      customLibraryPath: customLibraryPath ?? this.customLibraryPath,
      logLevel: logLevel ?? this.logLevel,
      darkMode: darkMode ?? this.darkMode,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'mixedPort': mixedPort,
      'clashApiPort': clashApiPort,
      'clashApiSecret': clashApiSecret,
      'routingMode': routingMode.apiValue,
      'systemProxyEnabled': systemProxyEnabled,
      'tunEnabled': tunEnabled,
      'tunStack': tunStack.value,
      'tunMtu': tunMtu,
      'tunStrictRoute': tunStrictRoute,
      'bypassLanAndChina': bypassLanAndChina,
      'allowLan': allowLan,
      'remoteDns': remoteDns,
      'directDns': directDns,
      'latencyTestUrl': latencyTestUrl,
      'latencyTimeoutMs': latencyTimeoutMs,
      'enginePreference': enginePreference.id,
      'externalBinaryPath': externalBinaryPath,
      'customLibraryPath': customLibraryPath,
      'logLevel': logLevel,
      'darkMode': darkMode,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      mixedPort: (json['mixedPort'] as num?)?.toInt() ?? 7890,
      clashApiPort: (json['clashApiPort'] as num?)?.toInt() ?? 19090,
      clashApiSecret:
          (json['clashApiSecret'] as String?) ?? 'meridian-local-token',
      routingMode: RoutingMode.fromApi(json['routingMode'] as String?),
      systemProxyEnabled: (json['systemProxyEnabled'] as bool?) ?? false,
      tunEnabled: (json['tunEnabled'] as bool?) ?? false,
      tunStack: TunStack.fromValue(json['tunStack'] as String?),
      tunMtu: (json['tunMtu'] as num?)?.toInt() ?? 9000,
      tunStrictRoute: (json['tunStrictRoute'] as bool?) ?? true,
      bypassLanAndChina: (json['bypassLanAndChina'] as bool?) ?? true,
      allowLan: (json['allowLan'] as bool?) ?? false,
      remoteDns:
          (json['remoteDns'] as String?) ?? 'https://1.1.1.1/dns-query',
      directDns: (json['directDns'] as String?) ?? '223.5.5.5',
      latencyTestUrl: (json['latencyTestUrl'] as String?) ??
          'https://www.gstatic.com/generate_204',
      latencyTimeoutMs: (json['latencyTimeoutMs'] as num?)?.toInt() ?? 5000,
      enginePreference:
          EngineDriverPreference.fromId(json['enginePreference'] as String?),
      externalBinaryPath: (json['externalBinaryPath'] as String?) ?? '',
      customLibraryPath: (json['customLibraryPath'] as String?) ?? '',
      logLevel: (json['logLevel'] as String?) ?? 'info',
      darkMode: (json['darkMode'] as bool?) ?? false,
    );
  }
}
