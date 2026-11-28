import 'dart:io';

class SystemProxyState {
  const SystemProxyState({
    required this.enabled,
    this.host = '',
    this.port = 0,
    this.services = const [],
  });

  final bool enabled;
  final String host;
  final int port;
  final List<String> services;
}

class SystemProxyManager {
  static const List<String> _defaultBypass = <String>[
    '127.0.0.1',
    'localhost',
    '*.local',
    '10.0.0.0/8',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '100.64.0.0/10',
  ];

  bool get isSupportedOnCurrentPlatform =>
      Platform.isMacOS || Platform.isWindows || Platform.isLinux;

  Future<void> enable({
    String host = '127.0.0.1',
    required int port,
  }) async {
    if (Platform.isMacOS) {
      await _enableMacOS(host, port);
    } else if (Platform.isWindows) {
      await _enableWindows(host, port);
    } else if (Platform.isLinux) {
      await _enableLinux(host, port);
    }
  }

  Future<void> disable() async {
    if (Platform.isMacOS) {
      await _disableMacOS();
    } else if (Platform.isWindows) {
      await _disableWindows();
    } else if (Platform.isLinux) {
      await _disableLinux();
    }
  }

  Future<SystemProxyState> queryState() async {
    if (Platform.isMacOS) {
      return _queryMacOS();
    }
    if (Platform.isWindows) {
      return _queryWindows();
    }
    if (Platform.isLinux) {
      return _queryLinux();
    }
    return const SystemProxyState(enabled: false);
  }

  // ---------------------------------------------------------------------------
  // macOS via networksetup
  // ---------------------------------------------------------------------------

  Future<List<String>> _listMacOSHardwareServices() async {
    final res = await Process.run('networksetup', const [
      '-listallnetworkservices',
    ]);
    if (res.exitCode != 0) return const [];
    final lines = '${res.stdout}'.split('\n');
    final services = <String>[];
    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('An asterisk')) continue;
      if (line.startsWith('*')) continue; // Disabled network service
      final lower = line.toLowerCase();
      if (lower.contains('thunderbolt bridge') ||
          lower.contains('bluetooth') ||
          lower.contains('iphone usb')) {
        continue;
      }
      services.add(line);
    }
    return services;
  }

  Future<void> _enableMacOS(String host, int port) async {
    final services = await _listMacOSHardwareServices();
    if (services.isEmpty) {
      throw Exception('未找到可用的 macOS 网络服务');
    }
    final portStr = '$port';
    for (final service in services) {
      await Process.run('networksetup', [
        '-setwebproxy',
        service,
        host,
        portStr,
      ]);
      await Process.run('networksetup', [
        '-setsecurewebproxy',
        service,
        host,
        portStr,
      ]);
      await Process.run('networksetup', [
        '-setsocksfirewallproxy',
        service,
        host,
        portStr,
      ]);
      await Process.run('networksetup', [
        '-setproxybypassdomains',
        service,
        ..._defaultBypass,
      ]);
      await Process.run('networksetup', ['-setwebproxystate', service, 'on']);
      await Process.run('networksetup', [
        '-setsecurewebproxystate',
        service,
        'on',
      ]);
      await Process.run('networksetup', [
        '-setsocksfirewallproxystate',
        service,
        'on',
      ]);
    }
  }

  Future<void> _disableMacOS() async {
    final services = await _listMacOSHardwareServices();
    for (final service in services) {
      await Process.run('networksetup', ['-setwebproxystate', service, 'off']);
      await Process.run('networksetup', [
        '-setsecurewebproxystate',
        service,
        'off',
      ]);
      await Process.run('networksetup', [
        '-setsocksfirewallproxystate',
        service,
        'off',
      ]);
    }
  }

  Future<SystemProxyState> _queryMacOS() async {
    final services = await _listMacOSHardwareServices();
    for (final service in services) {
      final res = await Process.run('networksetup', ['-getwebproxy', service]);
      if (res.exitCode != 0) continue;
      final out = '${res.stdout}';
      final enabled = RegExp(
        r'^Enabled:\s*Yes',
        multiLine: true,
      ).hasMatch(out);
      if (enabled) {
        final serverMatch = RegExp(
          r'^Server:\s*(.+)$',
          multiLine: true,
        ).firstMatch(out);
        final portMatch = RegExp(
          r'^Port:\s*(\d+)',
          multiLine: true,
        ).firstMatch(out);
        return SystemProxyState(
          enabled: true,
          host: serverMatch?.group(1)?.trim() ?? '127.0.0.1',
          port: int.tryParse(portMatch?.group(1) ?? '') ?? 0,
          services: services,
        );
      }
    }
    return SystemProxyState(enabled: false, services: services);
  }

  // ---------------------------------------------------------------------------
  // Windows via HKCU Internet Settings registry
  // ---------------------------------------------------------------------------

  static const String _winRegKey =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';

  Future<void> _enableWindows(String host, int port) async {
    await Process.run('reg', [
      'add',
      _winRegKey,
      '/v',
      'ProxyEnable',
      '/t',
      'REG_DWORD',
      '/d',
      '1',
      '/f',
    ]);
    await Process.run('reg', [
      'add',
      _winRegKey,
      '/v',
      'ProxyServer',
      '/t',
      'REG_SZ',
      '/d',
      '$host:$port',
      '/f',
    ]);
    await Process.run('reg', [
      'add',
      _winRegKey,
      '/v',
      'ProxyOverride',
      '/t',
      'REG_SZ',
      '/d',
      'localhost;127.*;10.*;172.16.*;192.168.*;<local>',
      '/f',
    ]);
  }

  Future<void> _disableWindows() async {
    await Process.run('reg', [
      'add',
      _winRegKey,
      '/v',
      'ProxyEnable',
      '/t',
      'REG_DWORD',
      '/d',
      '0',
      '/f',
    ]);
  }

  Future<SystemProxyState> _queryWindows() async {
    final res = await Process.run('reg', [
      'query',
      _winRegKey,
      '/v',
      'ProxyEnable',
    ]);
    if (res.exitCode != 0) return const SystemProxyState(enabled: false);
    final enabled = '${res.stdout}'.contains('0x1');
    return SystemProxyState(enabled: enabled);
  }

  // ---------------------------------------------------------------------------
  // Linux via gsettings (GNOME / Ubuntu / Fedora)
  // ---------------------------------------------------------------------------

  Future<void> _enableLinux(String host, int port) async {
    final portStr = '$port';
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy',
      'mode',
      'manual',
    ]);
    for (final proto in const ['http', 'https', 'socks']) {
      await Process.run('gsettings', [
        'set',
        'org.gnome.system.proxy.$proto',
        'host',
        host,
      ]);
      await Process.run('gsettings', [
        'set',
        'org.gnome.system.proxy.$proto',
        'port',
        portStr,
      ]);
    }
  }

  Future<void> _disableLinux() async {
    await Process.run('gsettings', [
      'set',
      'org.gnome.system.proxy',
      'mode',
      'none',
    ]);
  }

  Future<SystemProxyState> _queryLinux() async {
    try {
      final res = await Process.run('gsettings', const [
        'get',
        'org.gnome.system.proxy',
        'mode',
      ]);
      if (res.exitCode == 0 && '${res.stdout}'.contains('manual')) {
        return const SystemProxyState(enabled: true);
      }
    } catch (_) {}
    return const SystemProxyState(enabled: false);
  }
}
