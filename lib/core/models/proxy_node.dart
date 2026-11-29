class ProxyNode {
  const ProxyNode({
    required this.tag,
    required this.protocol,
    this.server = '',
    this.serverPort = 0,
    this.transport = '',
    this.tlsEnabled = false,
    this.realityEnabled = false,
    this.latencyMs,
    this.testing = false,
    this.outboundConfig = const {},
  });

  final String tag;
  final String protocol;
  final String server;
  final int serverPort;
  final String transport;
  final bool tlsEnabled;
  final bool realityEnabled;
  final int? latencyMs;
  final bool testing;
  final Map<String, dynamic> outboundConfig;

  String get displayProtocol {
    final normalized = protocol.toLowerCase();
    return switch (normalized) {
      'vless' => realityEnabled ? 'VLESS Reality' : 'VLESS',
      'vmess' => 'VMess',
      'trojan' => 'Trojan',
      'shadowsocks' || 'ss' => 'Shadowsocks',
      'hysteria2' || 'hy2' => 'Hysteria2',
      'tuic' => 'TUIC',
      'wireguard' => 'WireGuard',
      'selector' => 'Selector',
      'urltest' || 'url-test' => 'URLTest',
      'direct' => 'Direct',
      _ => protocol.toUpperCase(),
    };
  }

  String get endpointLabel {
    if (server.isEmpty) return displayProtocol;
    if (serverPort <= 0) return server;
    return server.contains(':') ? '[$server]:$serverPort' : '$server:$serverPort';
  }

  ProxyNode copyWith({
    String? tag,
    String? protocol,
    String? server,
    int? serverPort,
    String? transport,
    bool? tlsEnabled,
    bool? realityEnabled,
    int? latencyMs,
    bool clearLatency = false,
    bool? testing,
    Map<String, dynamic>? outboundConfig,
  }) {
    return ProxyNode(
      tag: tag ?? this.tag,
      protocol: protocol ?? this.protocol,
      server: server ?? this.server,
      serverPort: serverPort ?? this.serverPort,
      transport: transport ?? this.transport,
      tlsEnabled: tlsEnabled ?? this.tlsEnabled,
      realityEnabled: realityEnabled ?? this.realityEnabled,
      latencyMs: clearLatency ? null : (latencyMs ?? this.latencyMs),
      testing: testing ?? this.testing,
      outboundConfig: outboundConfig ?? this.outboundConfig,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tag': tag,
      'protocol': protocol,
      'server': server,
      'serverPort': serverPort,
      'transport': transport,
      'tlsEnabled': tlsEnabled,
      'realityEnabled': realityEnabled,
      'latencyMs': latencyMs,
      'outboundConfig': outboundConfig,
    };
  }

  factory ProxyNode.fromJson(Map<String, dynamic> json) {
    return ProxyNode(
      tag: (json['tag'] as String?) ?? 'Untitled',
      protocol: (json['protocol'] as String?) ?? 'direct',
      server: (json['server'] as String?) ?? '',
      serverPort: (json['serverPort'] as num?)?.toInt() ?? 0,
      transport: transportString(json['transport']),
      tlsEnabled: (json['tlsEnabled'] as bool?) ?? false,
      realityEnabled: (json['realityEnabled'] as bool?) ?? false,
      latencyMs: (json['latencyMs'] as num?)?.toInt(),
      outboundConfig: Map<String, dynamic>.from(
        (json['outboundConfig'] as Map?) ?? const {},
      ),
    );
  }

  static String transportString(Object? value) =>
      value is String ? value : '';

  /// Normalizes a `tls` map so it is accepted by the bundled sing-box core.
  ///
  /// Subscriptions commonly ship a Clash‑Meta style `tls` block whose keys are
  /// not part of sing-box's `OutboundTLSOptions` schema (e.g.
  /// `certificate_sha256`), which makes sing-box reject the whole config with
  /// `json: unknown field "certificate_sha256"`. We drop every key that is not
  /// a recognised sing-box TLS field instead of failing the import.
  static Map<String, dynamic>? sanitizeTls(Object? tls) {
    if (tls is! Map) return null;
    const allowed = <String>{
      'enabled',
      'engine',
      'disable_sni',
      'server_name',
      'insecure',
      'alpn',
      'min_version',
      'max_version',
      'cipher_suites',
      'curve_preferences',
      'certificate',
      'certificate_path',
      'certificate_public_key_sha256',
      'client_certificate',
      'client_certificate_path',
      'client_key',
      'client_key_path',
      'fragment',
      'fragment_fallback_delay',
      'record_fragment',
      'spoof',
      'spoof_method',
      'kernel_tx',
      'kernel_rx',
      'handshake_timeout',
      'ech',
      'utls',
      'reality',
    };
    final result = <String, dynamic>{};
    for (final entry in tls.entries) {
      final key = entry.key.toString();
      if (allowed.contains(key)) {
        result[key] = entry.value;
      }
    }
    return result;
  }

  /// Returns a copy of [outbound] with its `tls` block sanitized.
  static Map<String, dynamic> sanitizeOutbound(Map<String, dynamic> outbound) {
    final result = Map<String, dynamic>.from(outbound);
    if (result.containsKey('tls')) {
      final clean = sanitizeTls(result['tls']);
      if (clean == null) {
        result.remove('tls');
      } else {
        result['tls'] = clean;
      }
    }
    return result;
  }

  factory ProxyNode.fromSingBoxOutbound(Map<String, dynamic> outbound) {
    final type = (outbound['type'] as String?) ?? 'unknown';
    final tag = (outbound['tag'] as String?) ?? type;
    final server = (outbound['server'] as String?) ?? '';
    final serverPort = (outbound['server_port'] as num?)?.toInt() ?? 0;
    final tls = outbound['tls'];
    final tlsMap = tls is Map ? Map<String, dynamic>.from(tls) : null;
    final tlsEnabled = (tlsMap?['enabled'] as bool?) ?? false;
    final realityMap = tlsMap?['reality'];
    final realityEnabled =
        realityMap is Map && ((realityMap['enabled'] as bool?) ?? false);
    final transportMap = outbound['transport'];
    final transportType =
        transportMap is Map ? ((transportMap['type'] as String?) ?? '') : '';

    return ProxyNode(
      tag: tag,
      protocol: type,
      server: server,
      serverPort: serverPort,
      transport: transportType,
      tlsEnabled: tlsEnabled,
      realityEnabled: realityEnabled,
      outboundConfig: sanitizeOutbound(outbound),
    );
  }
}

class ProxyGroup {
  const ProxyGroup({
    required this.name,
    required this.type,
    required this.now,
    required this.all,
  });

  final String name;
  final String type;
  final String now;
  final List<String> all;

  bool get isSelectable =>
      type.toLowerCase() == 'selector' || type.toLowerCase() == 'select';

  ProxyGroup copyWith({
    String? name,
    String? type,
    String? now,
    List<String>? all,
  }) {
    return ProxyGroup(
      name: name ?? this.name,
      type: type ?? this.type,
      now: now ?? this.now,
      all: all ?? this.all,
    );
  }
}
