import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/profile_entry.dart';
import '../parser/share_uri_parser.dart';

class StorageService {
  StorageService({String? overrideBaseDir}) : _overrideBaseDir = overrideBaseDir;

  static const MethodChannel _mobileChannel = MethodChannel(
    'dev.meridian.singbox/vpn',
  );

  final String? _overrideBaseDir;
  String? _resolvedBaseDir;

  Future<String> getBaseDir() async {
    if (_resolvedBaseDir != null) return _resolvedBaseDir!;
    if (_overrideBaseDir != null && _overrideBaseDir.isNotEmpty) {
      await Directory('$_overrideBaseDir/runtime').create(recursive: true);
      _resolvedBaseDir = _overrideBaseDir;
      return _overrideBaseDir;
    }

    String dirPath;
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final nativeDir = await _mobileChannel.invokeMethod<String>(
          'getDataDir',
        );
        dirPath = (nativeDir != null && nativeDir.isNotEmpty)
            ? nativeDir
            : '${Directory.systemTemp.path}/dev.meridian.singbox';
      } catch (_) {
        dirPath = '${Directory.systemTemp.path}/dev.meridian.singbox';
      }
    } else if (Platform.isMacOS) {
      final home = Platform.environment['HOME'] ?? Directory.current.path;
      dirPath = '$home/Library/Application Support/dev.meridian.singbox';
    } else if (Platform.isWindows) {
      final appData =
          Platform.environment['APPDATA'] ?? Directory.systemTemp.path;
      dirPath = '$appData\\dev.meridian.singbox';
    } else {
      final xdg = Platform.environment['XDG_DATA_HOME'];
      final home = Platform.environment['HOME'] ?? Directory.current.path;
      dirPath = (xdg != null && xdg.isNotEmpty)
          ? '$xdg/dev.meridian.singbox'
          : '$home/.local/share/dev.meridian.singbox';
    }

    await Directory('$dirPath/runtime').create(recursive: true);
    _resolvedBaseDir = dirPath;
    return dirPath;
  }

  Future<String> getRuntimeWorkDir() async {
    final base = await getBaseDir();
    final work = '$base/runtime';
    await Directory(work).create(recursive: true);
    return work;
  }

  Future<AppSettings> loadSettings() async {
    final base = await getBaseDir();
    final file = File('$base/settings.json');
    if (!file.existsSync()) {
      return const AppSettings();
    }
    try {
      final raw = await file.readAsString();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AppSettings.fromJson(map);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final base = await getBaseDir();
    final file = File('$base/settings.json');
    final tmp = File('$base/settings.json.tmp');
    await tmp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(settings.toJson()),
    );
    await tmp.rename(file.path);
  }

  Future<String?> loadActiveProfileId() async {
    final base = await getBaseDir();
    final file = File('$base/active_profile.txt');
    if (!file.existsSync()) return null;
    final id = (await file.readAsString()).trim();
    return id.isEmpty ? null : id;
  }

  Future<void> saveActiveProfileId(String id) async {
    final base = await getBaseDir();
    final file = File('$base/active_profile.txt');
    await file.writeAsString(id);
  }

  Future<List<ProfileEntry>> loadProfiles() async {
    final base = await getBaseDir();
    final indexFile = File('$base/profiles.json');
    if (!indexFile.existsSync()) {
      return _seedStarterProfiles();
    }
    try {
      final raw = await indexFile.readAsString();
      final list = jsonDecode(raw) as List<dynamic>;
      final entries = list
          .whereType<Map>()
          .map((item) => ProfileEntry.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      if (entries.isEmpty) {
        return _seedStarterProfiles();
      }
      return entries;
    } catch (_) {
      return _seedStarterProfiles();
    }
  }

  Future<void> saveProfiles(List<ProfileEntry> profiles) async {
    final base = await getBaseDir();
    final indexFile = File('$base/profiles.json');
    final tmp = File('$base/profiles.json.tmp');
    final encoded = const JsonEncoder.withIndent(
      '  ',
    ).convert(profiles.map((p) => p.toJson()).toList());
    await tmp.writeAsString(encoded);
    await tmp.rename(indexFile.path);
  }

  Future<List<ProfileEntry>> _seedStarterProfiles() async {
    const starterPayload = '''
vless://7c8d9e0f-1a2b-4c3d-8e9f-0a1b2c3d4e5f@hk-eqx-01.meridian.example:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.cloudflare.com&fp=chrome&pbk=mK7vR2xP9qL4wN8zB5tY1cF6hJ3dG0sA7uE2iO4pQ8A&sid=6ba85179e30d4fc2#香港%20Equinix%20Reality%2001
hysteria2://meridian-hy2-secret@tyo-bbix-02.meridian.example:8443?sni=tyo-bbix-02.meridian.example&alpn=h3#东京%20BBIX%20Hysteria2
trojan://meridian-trojan-pass@sgp-ntt-01.meridian.example:443?security=tls&sni=sgp-ntt-01.meridian.example&type=ws&path=%2Fws-stream&host=sgp-ntt-01.meridian.example#新加坡%20NTT%20Trojan
ss://YWVzLTI1Ni1nY206bWVyaWRpYW4tc3MtMjU2LWtleQ@lax-cn2-01.meridian.example:8388#洛杉矶%20GIA%20Shadowsocks
vless://3f4a5b6c-7d8e-4f9a-8b1c-2d3e4f5a6b7c@fra-decix-01.meridian.example:443?encryption=none&security=tls&sni=fra-decix-01.meridian.example&type=grpc&serviceName=meridian-tun#法兰克福%20DE-CIX%20gRPC
''';

    final parsed = ShareUriParser.parsePayload(starterPayload);
    final expireSec =
        DateTime.now().add(const Duration(days: 28)).millisecondsSinceEpoch ~/
            1000;
    final starterEntry = ProfileEntry(
      id: 'starter-global-mesh',
      name: '示例多协议节点组',
      kind: ProfileKind.builtIn,
      updatedAt: DateTime.now(),
      nodes: parsed.nodes,
      selectedOutboundTag:
          parsed.nodes.isNotEmpty ? parsed.nodes.first.tag : 'direct',
      quota: SubscriptionQuota(
        uploadBytes: 4 * 1024 * 1024 * 1024,
        downloadBytes: 38 * 1024 * 1024 * 1024,
        totalBytes: 200 * 1024 * 1024 * 1024,
        expireEpochSec: expireSec,
      ),
    );

    await saveProfiles([starterEntry]);
    await saveActiveProfileId(starterEntry.id);
    return [starterEntry];
  }
}
