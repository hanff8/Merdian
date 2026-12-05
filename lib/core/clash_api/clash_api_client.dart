import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/app_settings.dart';
import '../models/proxy_node.dart';
import '../models/dns_query_result.dart';
import '../models/telemetry_snapshot.dart';

class ConnectionsSnapshot {
  const ConnectionsSnapshot({
    required this.uploadTotalBytes,
    required this.downloadTotalBytes,
    required this.connections,
    this.memoryBytes = 0,
  });

  final int uploadTotalBytes;
  final int downloadTotalBytes;
  final List<ActiveConnection> connections;

  /// sing-box Clash API 在 `/connections` 里原生返回的当前内核内存占用。
  ///
  /// FFI、外部进程、macOS TUN 助手与移动端 VPN 共用同一套 Clash API，
  /// 因此这是全平台一致的内核内存来源；0 表示该版本/接口未提供。
  final int memoryBytes;
}

class ProxiesSnapshot {
  const ProxiesSnapshot({
    required this.groups,
    required this.delaysMs,
  });

  final List<ProxyGroup> groups;
  final Map<String, int> delaysMs;
}

class ClashApiClient {
  ClashApiClient({
    required this.address,
    required this.secret,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  String address;
  String secret;
  final http.Client _http;

  WebSocket? _trafficSocket;
  WebSocket? _logSocket;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (secret.isNotEmpty) 'Authorization': 'Bearer $secret',
      };

  Uri _httpUri(String path, [Map<String, String>? query]) {
    return Uri.http(address, path, query);
  }

  Uri _wsUri(String path, [Map<String, String>? query]) {
    final merged = <String, String>{
      ...?query,
      if (secret.isNotEmpty) 'token': secret,
    };
    return Uri(
      scheme: 'ws',
      host: address.split(':').first,
      port: int.tryParse(address.split(':').last) ?? 19090,
      path: path,
      queryParameters: merged.isEmpty ? null : merged,
    );
  }

  Future<bool> ping() async {
    try {
      final resp = await _http
          .get(_httpUri('/version'), headers: _headers)
          .timeout(const Duration(milliseconds: 1200));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<String> fetchVersion() async {
    final resp = await _http
        .get(_httpUri('/version'), headers: _headers)
        .timeout(const Duration(seconds: 2));
    if (resp.statusCode != 200) return '';
    final map = jsonDecode(resp.body);
    if (map is Map) {
      return '${map['version'] ?? ''}'.trim();
    }
    return '';
  }

  Future<ProxiesSnapshot> fetchProxies() async {
    final resp = await _http
        .get(_httpUri('/proxies'), headers: _headers)
        .timeout(const Duration(seconds: 3));
    if (resp.statusCode != 200) {
      throw Exception('获取策略组失败 (${resp.statusCode})');
    }

    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    final proxiesMap = (decoded is Map ? decoded['proxies'] : null);
    if (proxiesMap is! Map) {
      return const ProxiesSnapshot(groups: [], delaysMs: {});
    }

    final groups = <ProxyGroup>[];
    final delays = <String, int>{};

    proxiesMap.forEach((key, value) {
      if (value is! Map) return;
      final name = '$key';
      final type = '${value['type'] ?? ''}';
      final now = '${value['now'] ?? ''}';
      final allRaw = value['all'];

      final history = value['history'];
      if (history is List && history.isNotEmpty) {
        final last = history.last;
        if (last is Map) {
          final delay = (last['delay'] as num?)?.toInt() ?? 0;
          if (delay > 0) {
            delays[name] = delay;
          }
        }
      }

      if (allRaw is List) {
        groups.add(
          ProxyGroup(
            name: name,
            type: type,
            now: now,
            all: allRaw.map((e) => '$e').toList(),
          ),
        );
      }
    });

    groups.sort((a, b) {
      if (a.name == 'proxy') return -1;
      if (b.name == 'proxy') return 1;
      if (a.name == 'GLOBAL') return 1;
      if (b.name == 'GLOBAL') return -1;
      return a.name.compareTo(b.name);
    });

    return ProxiesSnapshot(groups: groups, delaysMs: delays);
  }

  Future<void> selectOutbound({
    required String groupName,
    required String outboundName,
  }) async {
    final encoded = Uri.encodeComponent(groupName);
    final resp = await _http
        .put(
          _httpUri('/proxies/$encoded'),
          headers: _headers,
          body: jsonEncode({'name': outboundName}),
        )
        .timeout(const Duration(seconds: 3));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('切换节点失败: HTTP ${resp.statusCode}');
    }
  }

  /// Error phrases emitted by Clash-compatible APIs when the requested name is
  /// not an actual outbound/proxy (e.g. it is a group, or already gone). These
  /// are expected and must be skipped quietly rather than treated as failures.
  static const List<String> _notAProxyPhrases = [
    'not a valid proxy',
    'no such proxy',
    'proxy not found',
    'not found',
    'is a group',
    'not a valid',
  ];

  /// Heuristic: a tag/name is "safe to probe" as an individual outbound.
  ///
  /// Group/selector containers (auto/urltest/selector/GLOBAL/'proxy'/'direct')
  /// have no direct latency of their own and the /delay endpoint may 400 on
  /// them, so they are skipped. Empty/whitespace names are also skipped.
  static bool isProbeableName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    switch (trimmed.toLowerCase()) {
      case 'proxy':
      case 'global':
      case 'direct':
      case 'auto':
      case 'select':
      case 'selector':
      case 'urltest':
      case 'fallback':
      case 'load-balance':
      case 'reject':
      case 'block':
      case 'dns-out':
        return false;
    }
    return true;
  }

  /// URI path segment for a proxy name. `Uri.encodeComponent` percent-encodes
  /// emoji, spaces, parentheses, slashes and CJK, which is what the Clash
  /// `/proxies/{name}` endpoint expects. Kept as a named helper so the same
  /// encoding is used by single and batch probing.
  static String encodeProxyName(String name) => Uri.encodeComponent(name);

  /// Whether an error response body describes a "not a proxy" situation that
  /// should be skipped quietly (group member mismatch, stale tag, etc).
  static bool _isNotAProxyBody(String body) {
    final lower = body.toLowerCase();
    for (final phrase in _notAProxyPhrases) {
      if (lower.contains(phrase)) return true;
    }
    return false;
  }

  /// Probe the latency of a single outbound via the Clash
  /// `GET /proxies/{name}/delay` endpoint.
  ///
  /// Returns the measured delay in milliseconds, or `null` when the probe could
  /// not produce a usable result. This method never throws: timeouts, non-200
  /// responses, malformed JSON, "not a valid proxy" error bodies and socket
  /// errors all resolve to `null`.
  Future<int?> testDelay(
    String proxyName, {
    required String testUrl,
    int timeoutMs = 5000,
  }) async {
    final name = proxyName.trim();
    if (name.isEmpty) return null;
    final encoded = encodeProxyName(name);
    try {
      final resp = await _http
          .get(
            _httpUri('/proxies/$encoded/delay', {
              'url': testUrl,
              'timeout': '$timeoutMs',
            }),
            headers: _headers,
          )
          .timeout(Duration(milliseconds: timeoutMs + 1200));

      // Non-200 (400/404/502/...) → no result. If the body says the target is
      // not a proxy, that is expected; either way we just return null quietly.
      if (resp.statusCode != 200) return null;

      final map = jsonDecode(utf8.decode(resp.bodyBytes));
      if (map is Map) {
        final error = map['error'];
        if (error is String && _isNotAProxyBody(error)) return null;
        final delay = (map['delay'] as num?)?.toInt();
        if (delay != null && delay > 0) return delay;
      }
    } catch (_) {
      // Timeout, socket error, malformed JSON — never propagate.
      return null;
    }
    return null;
  }

  /// Probe many outbounds concurrently, returning `{name: delayMs}` for each
  /// successful probe only.
  ///
  /// - Runs at most [concurrency] probes in flight at once (clamped to >= 1).
  /// - A single outbound failing/timing out never aborts the batch; failures
  ///   are simply absent from the result map.
  /// - Non-probeable names (groups/selectors, blanks) are skipped up front.
  /// - Duplicated names are de-duplicated (first occurrence wins).
  ///
  /// The returned map uses the ORIGINAL (untrimmed) name as key so the caller
  /// can match results back to its own tag list verbatim.
  Future<Map<String, int>> testDelayBatch(
    List<String> names, {
    required String testUrl,
    int timeoutMs = 5000,
    int concurrency = 8,
  }) async {
    final results = <String, int>{};
    if (names.isEmpty) return results;

    // Preserve original name -> trimmed probe name; skip blanks/groups/dupes.
    final probeTargets = <MapEntry<String, String>>[];
    final seen = <String>{};
    for (final raw in names) {
      final trimmed = raw.trim();
      if (!isProbeableName(trimmed)) continue;
      if (!seen.add(trimmed)) continue;
      probeTargets.add(MapEntry(raw, trimmed));
    }
    if (probeTargets.isEmpty) return results;

    final limit = concurrency < 1 ? 1 : concurrency;

    for (var i = 0; i < probeTargets.length; i += limit) {
      final chunk = probeTargets.skip(i).take(limit);
      final chunkResults = await Future.wait(
        chunk.map((entry) async {
          final delay = await testDelay(
            entry.value,
            testUrl: testUrl,
            timeoutMs: timeoutMs,
          );
          return MapEntry<String, int?>(entry.key, delay);
        }),
      );
      for (final r in chunkResults) {
        final delay = r.value;
        if (delay != null && delay > 0) {
          results[r.key] = delay;
        }
      }
    }

    return results;
  }

  Future<void> setRoutingMode(RoutingMode mode) async {
    final resp = await _http
        .patch(
          _httpUri('/configs'),
          headers: _headers,
          body: jsonEncode({'mode': mode.apiValue}),
        )
        .timeout(const Duration(seconds: 3));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('切换分流模式失败 (${resp.statusCode})');
    }
  }

  Future<ConnectionsSnapshot> fetchConnections() async {
    final resp = await _http
        .get(_httpUri('/connections'), headers: _headers)
        .timeout(const Duration(seconds: 3));
    if (resp.statusCode != 200) {
      return const ConnectionsSnapshot(
        uploadTotalBytes: 0,
        downloadTotalBytes: 0,
        connections: [],
      );
    }

    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is! Map) {
      return const ConnectionsSnapshot(
        uploadTotalBytes: 0,
        downloadTotalBytes: 0,
        connections: [],
      );
    }

    final upTotal = (decoded['uploadTotal'] as num?)?.toInt() ?? 0;
    final downTotal = (decoded['downloadTotal'] as num?)?.toInt() ?? 0;
    final memory = (decoded['memory'] as num?)?.toInt() ?? 0;
    final listRaw = decoded['connections'];
    final connections = <ActiveConnection>[];
    if (listRaw is List) {
      for (final item in listRaw.whereType<Map>()) {
        connections.add(
          ActiveConnection.fromClashJson(Map<String, dynamic>.from(item)),
        );
      }
    }

    return ConnectionsSnapshot(
      uploadTotalBytes: upTotal,
      downloadTotalBytes: downTotal,
      connections: connections,
      memoryBytes: memory,
    );
  }

  /// 通过 Clash API `/dns/query` 让内核真正解析一次域名。
  ///
  /// sing-box 端点（experimental/clashapi/dns.go）:
  /// GET /dns/query?name=DOMAIN&type=TYPE（type 取值如 A、AAAA、CNAME 等）
  Future<DnsQueryResult> queryDns({
    required String name,
    String type = 'A',
  }) async {
    final resp = await _http
        .get(
          _httpUri('/dns/query', {'name': name, 'type': type}),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    final body = utf8.decode(resp.bodyBytes, allowMalformed: true);
    if (resp.statusCode != 200) {
      throw Exception(_dnsErrorText(body) ?? 'DNS 查询失败 (${resp.statusCode})');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw Exception('DNS 查询返回了无法解析的内容');
    }
    return DnsQueryResult.fromJson(Map<String, dynamic>.from(decoded));
  }

  String? _dnsErrorText(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final err = decoded['error'] ?? decoded['message'];
        if (err != null && '$err'.trim().isNotEmpty) return '$err'.trim();
      }
    } catch (_) {}
    return null;
  }

  Future<void> closeConnection(String id) async {
    await _http
        .delete(_httpUri('/connections/$id'), headers: _headers)
        .timeout(const Duration(seconds: 3));
  }

  Future<void> closeAllConnections() async {
    await _http
        .delete(_httpUri('/connections'), headers: _headers)
        .timeout(const Duration(seconds: 3));
  }

  Future<void> startTrafficStream({
    required void Function(int upBps, int downBps) onTraffic,
  }) async {
    await stopTrafficStream();
    try {
      final ws = await WebSocket.connect(
        _wsUri('/traffic').toString(),
        headers: _headers,
      ).timeout(const Duration(seconds: 3));
      _trafficSocket = ws;
      ws.listen(
        (event) {
          try {
            final text = event is String ? event : utf8.decode(event as List<int>);
            final map = jsonDecode(text);
            if (map is Map) {
              final up = (map['up'] as num?)?.toInt() ?? 0;
              final down = (map['down'] as num?)?.toInt() ?? 0;
              onTraffic(up, down);
            }
          } catch (_) {}
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {}
  }

  Future<void> startLogStream({
    required String level,
    required void Function(String level, String payload) onLog,
  }) async {
    await stopLogStream();
    try {
      final ws = await WebSocket.connect(
        _wsUri('/logs', {'level': level}).toString(),
        headers: _headers,
      ).timeout(const Duration(seconds: 3));
      _logSocket = ws;
      ws.listen(
        (event) {
          try {
            final text = event is String ? event : utf8.decode(event as List<int>);
            final map = jsonDecode(text);
            if (map is Map) {
              final type = '${map['type'] ?? 'info'}';
              final payload = '${map['payload'] ?? ''}'.trim();
              if (payload.isNotEmpty) {
                onLog(type, payload);
              }
            }
          } catch (_) {}
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {}
  }

  Future<void> stopTrafficStream() async {
    final ws = _trafficSocket;
    _trafficSocket = null;
    if (ws != null) {
      try {
        await ws.close();
      } catch (_) {}
    }
  }

  Future<void> stopLogStream() async {
    final ws = _logSocket;
    _logSocket = null;
    if (ws != null) {
      try {
        await ws.close();
      } catch (_) {}
    }
  }

  Future<void> closeStreams() async {
    await stopTrafficStream();
    await stopLogStream();
  }
}
