import 'dart:convert';
import 'dart:io';

/// Runs the TUN-capable sing-box core in a short-lived root process on macOS.
///
/// macOS only lets a process open a utun interface when that process is
/// privileged. The GUI deliberately stays unprivileged, so enabling TUN asked
/// the user for administrator rights through `osascript` and hands the config
/// to `merdian-tun-helper`. Control still flows over the ordinary Clash API.
class MacosTunHelper {
  MacosTunHelper({String? helperPath}) : _helperOverride = helperPath;

  final String? _helperOverride;

  static const String helperFileName = 'merdian-tun-helper';

  bool get isSupported => Platform.isMacOS;

  String _join(String dir, String name) =>
      '$dir/${name.startsWith('/') ? name.substring(1) : name}';

  String _parent(String path) {
    final index = path.lastIndexOf('/');
    return index <= 0 ? '/' : path.substring(0, index);
  }

  Future<String> resolveHelperPath() async {
    final override = _helperOverride;
    if (override != null && override.isNotEmpty) return override;

    final executable = Platform.resolvedExecutable;
    final candidates = <String>[
      _join(_join(_parent(_parent(executable)), 'Resources'), helperFileName),
      _join(_parent(executable), helperFileName),
      _join(_join(Directory.current.path, 'native/macos'), helperFileName),
      '/usr/local/bin/$helperFileName',
    ];
    for (final candidate in candidates) {
      if (await File(candidate).exists()) return candidate;
    }
    throw Exception(
      '找不到 TUN 助手 ($helperFileName)，请先运行 scripts/build_core.sh macos',
    );
  }

  String configPathFor(String workDir) => _join(workDir, 'tun-config.json');
  String logPathFor(String workDir) => _join(workDir, 'tun-helper.log');
  String pidPathFor(String workDir) => _join(workDir, 'tun-helper.pid');

  /// Writes the TUN config and starts the privileged helper.
  ///
  /// The macOS authentication dialog appears here because `osascript` is
  /// asked to run the shell command "with administrator privileges".
  Future<String> start({
    required String workDir,
    required String configJson,
  }) async {
    final helper = await resolveHelperPath();
    await Directory(workDir).create(recursive: true);

    final configPath = configPathFor(workDir);
    final logPath = logPathFor(workDir);
    final pidPath = pidPathFor(workDir);
    await File(configPath).writeAsString(configJson);

    final shellCommand = [
      'umask 022',
      'nohup ${_quote(helper)} -config ${_quote(configPath)} '
          '-workdir ${_quote(workDir)} > ${_quote(logPath)} 2>&1 < /dev/null &',
      'echo \$! > ${_quote(pidPath)}',
    ].join('; ');

    final result = await _runWithAdmin(shellCommand);
    if (result.exitCode != 0) {
      throw Exception(_describeFailure(result.stderr));
    }

    for (var attempt = 0; attempt < 30; attempt++) {
      final pidFile = File(pidPath);
      if (await pidFile.exists()) {
        final pid = int.tryParse((await pidFile.readAsString()).trim());
        if (pid != null && pid > 0) return logPath;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw Exception('管理员已授权，但 TUN 助手未写出进程号，请查看 $logPath');
  }

  /// Stops the privileged helper. Requires another administrator approval.
  Future<void> stop(String workDir) async {
    final pidPath = pidPathFor(workDir);
    // Keep $PID for the shell to expand; only the path is quoted by Dart.
    final script = 'if [ -f ${_quote(pidPath)} ]; then '
        'PID=\$(cat ${_quote(pidPath)}); '
        'kill "\$PID" 2>/dev/null || true; '
        'rm -f ${_quote(pidPath)}; '
        'fi';
    final result = await _runWithAdmin(script);
    if (result.exitCode != 0) {
      throw Exception(_describeFailure(result.stderr));
    }
  }

  Future<bool> isRunning(String workDir) async {
    final pidPath = pidPathFor(workDir);
    final pidFile = File(pidPath);
    if (!await pidFile.exists()) return false;
    final pid = int.tryParse((await pidFile.readAsString()).trim());
    if (pid == null || pid <= 0) return false;
    final probe = await Process.run('kill', ['-0', '$pid']);
    return probe.exitCode == 0;
  }

  Future<String> readLogTail(String workDir, {int lines = 120}) async {
    final logPath = logPathFor(workDir);
    if (!await File(logPath).exists()) return '';
    final result = await Process.run('tail', ['-n', '$lines', logPath]);
    return result.exitCode == 0 ? '${result.stdout}' : '';
  }

  Future<ProcessResult> _runWithAdmin(String shellCommand) {
    final encoded = base64.encode(utf8.encode(shellCommand));
    final appleScript =
        'do shell script "echo $encoded | /usr/bin/base64 -D | /bin/bash" '
        'with administrator privileges';
    return Process.run('osascript', ['-e', appleScript]);
  }

  String _quote(String value) => "'${value.replaceAll("'", "'\"'\"'")}'";

  String _describeFailure(String raw) {
    final text = raw.trim();
    if (text.toLowerCase().contains('user canceled') ||
        text.contains('已取消') ||
        text.toLowerCase().contains('cancelled')) {
      return '已取消管理员授权，TUN 模式未开启';
    }
    return text.isEmpty ? '管理员授权失败' : text;
  }
}
