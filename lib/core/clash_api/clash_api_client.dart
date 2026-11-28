import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/app_settings.dart';
import '../models/proxy_node.dart';
import '../models/telemetry_snapshot.dart';

class ConnectionsSnapshot {
  const ConnectionsSnapshot({
    required this.uploadTotalBytes,
    required this.downloadTotalBytes,
    required this.connections,
  });

  final int uploadTotalBytes;
  final int downloadTotalBytes;
  final List<ActiveConnection> connections;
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

  Future<int?> testDelay(
    String proxyName, {
    required String testUrl,
    int timeoutMs = 5000,
  }) async {
    final encoded = Uri.encodeComponent(proxyName);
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
      if (resp.statusCode != 200) return null;
      final map = jsonDecode(resp.body);
      if (map is Map) {
        final delay = (map['delay'] as num?)?.toInt();
        if (delay != null && delay > 0) return delay;
      }
    } catch (_) {
      return null;
    }
    return null;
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
    );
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
