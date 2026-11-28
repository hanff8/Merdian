import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/telemetry_snapshot.dart';
import 'sing_box_engine.dart';

class SubprocessSingBoxEngine implements SingBoxEngine {
  SubprocessSingBoxEngine({this.customBinaryPath = ''});

  String customBinaryPath;
  Process? _process;
  DateTime? _startedAt;
  String? _lastError;
  String _cachedVersion = '';
  int _seq = 0;
  final List<CoreLogEntry> _pendingLogs = [];

  @override
  String get driverId => 'process';

  @override
  String get driverLabel => '外部 sing-box 进程';

  static String? resolveBinaryPath({String customPath = ''}) {
    if (customPath.trim().isNotEmpty && File(customPath.trim()).existsSync()) {
      return customPath.trim();
    }

    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = <String>[
      if (Platform.isWindows) ...[
        '$exeDir\\sing-box.exe',
        'C:\\Program Files\\sing-box\\sing-box.exe',
      ] else ...[
        '$exeDir/sing-box',
        '/opt/homebrew/bin/sing-box',
        '/usr/local/bin/sing-box',
        '/usr/bin/sing-box',
      ],
    ];

    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }

    // Check PATH via which/where
    try {
      final result = Process.runSync(
        Platform.isWindows ? 'where' : 'which',
        const ['sing-box'],
      );
      if (result.exitCode == 0) {
        final firstLine = '${result.stdout}'.split(RegExp(r'[\r\n]+')).first.trim();
        if (firstLine.isNotEmpty && File(firstLine).existsSync()) {
          return firstLine;
        }
      }
    } catch (_) {}
    return null;
  }

  String _requireBinary() {
    final path = resolveBinaryPath(customPath: customBinaryPath);
    if (path == null) {
      throw Exception('未检测到外部 sing-box 可执行文件，请在设置中指定路径或切换为内嵌核心');
    }
    return path;
  }

  @override
  Future<bool> isAvailable() async {
    if (Platform.isAndroid || Platform.isIOS) return false;
    return resolveBinaryPath(customPath: customBinaryPath) != null;
  }

  @override
  Future<String> getCoreVersion() async {
    if (_cachedVersion.isNotEmpty) return _cachedVersion;
    final bin = resolveBinaryPath(customPath: customBinaryPath);
    if (bin == null) return '';
    try {
      final res = await Process.run(bin, const ['version']);
      if (res.exitCode == 0) {
        final out = '${res.stdout}'.trim();
        final match = RegExp(r'sing-box version\s+([^\s]+)').firstMatch(out);
        _cachedVersion = match?.group(1) ?? out.split('\n').first;
        return _cachedVersion;
      }
    } catch (_) {}
    return '';
  }

  @override
  Future<void> checkConfig(String configJson, {required String workDir}) async {
    final bin = _requireBinary();
    await Directory(workDir).create(recursive: true);
    final checkFile = File('$workDir/check-config.json');
    await checkFile.writeAsString(configJson);
    final res = await Process.run(
      bin,
      ['check', '-c', checkFile.path, '-D', workDir],
    );
    if (res.exitCode != 0) {
      final errText = '${res.stderr}\n${res.stdout}'.trim();
      throw Exception('sing-box check 失败: $errText');
    }
  }

  @override
  Future<void> start(String configJson, {required String workDir}) async {
    await stop();
    final bin = _requireBinary();
    await Directory(workDir).create(recursive: true);
    final runtimeFile = File('$workDir/runtime-config.json');
    await runtimeFile.writeAsString(configJson);

    final proc = await Process.start(
      bin,
      ['run', '-c', runtimeFile.path, '-D', workDir, '--disable-color'],
      workingDirectory: workDir,
    );

    _process = proc;
    _startedAt = DateTime.now();
    _lastError = null;

    proc.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => _pushLog('info', line));
    proc.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => _pushLog('info', line));

    proc.exitCode.then((code) {
      if (_process == proc) {
        _process = null;
        if (code != 0) {
          _lastError = 'sing-box 进程退出 (code $code)';
          _pushLog('error', _lastError!);
        }
      }
    });

    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (_process == null) {
      throw Exception(_lastError ?? 'sing-box 进程启动后立即退出');
    }
  }

  @override
  Future<void> reload(String configJson, {required String workDir}) async {
    await start(configJson, workDir: workDir);
  }

  @override
  Future<void> stop() async {
    final proc = _process;
    _process = null;
    _startedAt = null;
    if (proc != null) {
      proc.kill(ProcessSignal.sigterm);
      await proc.exitCode.timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          proc.kill(ProcessSignal.sigkill);
          return -9;
        },
      );
    }
  }

  @override
  Future<EngineRuntimeStatus> getStatus() async {
    return EngineRuntimeStatus(
      running: _process != null,
      driverName: driverLabel,
      coreVersion: await getCoreVersion(),
      startedAt: _startedAt,
      lastError: _lastError,
    );
  }

  @override
  Future<List<CoreLogEntry>> drainEngineLogs() async {
    if (_pendingLogs.isEmpty) return const [];
    final copy = List<CoreLogEntry>.from(_pendingLogs);
    _pendingLogs.clear();
    return copy;
  }

  void _pushLog(String fallbackLevel, String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    var level = fallbackLevel;
    final lower = trimmed.toLowerCase();
    if (lower.contains('error') || lower.contains('fatal')) {
      level = 'error';
    } else if (lower.contains('warn')) {
      level = 'warn';
    } else if (lower.contains('debug')) {
      level = 'debug';
    }
    _seq++;
    _pendingLogs.add(
      CoreLogEntry(
        sequence: _seq,
        timestamp: DateTime.now(),
        level: level,
        message: trimmed,
        source: 'sing-box-cli',
      ),
    );
    if (_pendingLogs.length > 500) {
      _pendingLogs.removeRange(0, _pendingLogs.length - 500);
    }
  }
}
