enum TunnelLifecycleState {
  disconnected('未连接'),
  starting('正在启动'),
  connected('运行中'),
  stopping('正在停止'),
  error('异常中断');

  const TunnelLifecycleState(this.label);
  final String label;

  bool get isBusy =>
      this == TunnelLifecycleState.starting ||
      this == TunnelLifecycleState.stopping;
}

class TrafficSample {
  const TrafficSample({
    required this.timestamp,
    required this.uplinkBps,
    required this.downlinkBps,
  });

  final DateTime timestamp;
  final int uplinkBps;
  final int downlinkBps;
}

class ActiveConnection {
  const ActiveConnection({
    required this.id,
    required this.network,
    required this.type,
    required this.destination,
    required this.rule,
    required this.chains,
    required this.uploadBytes,
    required this.downloadBytes,
    required this.startTime,
    this.processName = '',
    this.uploadSpeed = 0,
    this.downloadSpeed = 0,
  });

  final String id;
  final String network;
  final String type;
  final String destination;
  final String rule;
  final List<String> chains;
  final int uploadBytes;
  final int downloadBytes;
  final DateTime startTime;
  final String processName;

  /// 实时上传/下载速度（字节/秒），由控制器对相邻两次采样差分得到。
  final int uploadSpeed;
  final int downloadSpeed;

  String get primaryChain => chains.isNotEmpty ? chains.first : 'direct';

  ActiveConnection copyWith({int? uploadSpeed, int? downloadSpeed}) {
    return ActiveConnection(
      id: id,
      network: network,
      type: type,
      destination: destination,
      rule: rule,
      chains: chains,
      uploadBytes: uploadBytes,
      downloadBytes: downloadBytes,
      startTime: startTime,
      processName: processName,
      uploadSpeed: uploadSpeed ?? this.uploadSpeed,
      downloadSpeed: downloadSpeed ?? this.downloadSpeed,
    );
  }

  factory ActiveConnection.fromClashJson(Map<String, dynamic> json) {
    final meta = (json['metadata'] as Map?) ?? const {};
    final host = (meta['host'] as String?)?.trim() ?? '';
    final dstIp = (meta['destinationIP'] as String?)?.trim() ?? '';
    final dstPort = '${meta['destinationPort'] ?? ''}'.trim();
    final target = host.isNotEmpty ? host : dstIp;
    final destination = dstPort.isNotEmpty && target.isNotEmpty
        ? '$target:$dstPort'
        : (target.isNotEmpty ? target : 'unknown');
    final chainsRaw = (json['chains'] as List?) ?? const [];
    final rule = (json['rule'] as String?) ?? '';
    final rulePayload = (json['rulePayload'] as String?) ?? '';
    final combinedRule = rulePayload.isNotEmpty ? '$rule ($rulePayload)' : rule;
    final processPath = (meta['processPath'] as String?) ??
        (meta['process'] as String?) ??
        '';
    final processName = processPath.contains('/')
        ? processPath.split('/').last
        : (processPath.contains(r'\')
            ? processPath.split(r'\').last
            : processPath);

    return ActiveConnection(
      id: (json['id'] as String?) ?? '',
      network: ((meta['network'] as String?) ?? 'tcp').toUpperCase(),
      type: (meta['type'] as String?) ?? 'Inbound',
      destination: destination,
      rule: combinedRule.isEmpty ? 'Match' : combinedRule,
      chains: chainsRaw.map((e) => '$e').toList(),
      uploadBytes: (json['upload'] as num?)?.toInt() ?? 0,
      downloadBytes: (json['download'] as num?)?.toInt() ?? 0,
      startTime: DateTime.tryParse((json['start'] as String?) ?? '') ??
          DateTime.now(),
      processName: processName,
    );
  }
}

class CoreLogEntry {
  const CoreLogEntry({
    required this.sequence,
    required this.timestamp,
    required this.level,
    required this.message,
    this.source = 'sing-box',
  });

  final int sequence;
  final DateTime timestamp;
  final String level;
  final String message;
  final String source;
}

class EngineRuntimeStatus {
  const EngineRuntimeStatus({
    required this.running,
    required this.driverName,
    this.coreVersion = '',
    this.startedAt,
    this.memoryBytes = 0,
    this.lastError,
  });

  final bool running;
  final String driverName;
  final String coreVersion;
  final DateTime? startedAt;
  final int memoryBytes;
  final String? lastError;
}

String formatBytes(int bytes, {bool perSecond = false}) {
  final suffix = perSecond ? '/s' : '';
  if (bytes < 1024) return '$bytes B$suffix';
  const units = ['KB', 'MB', 'GB', 'TB'];
  double value = bytes / 1024.0;
  int unitIndex = 0;
  while (value >= 1024.0 && unitIndex < units.length - 1) {
    value /= 1024.0;
    unitIndex++;
  }
  final precision = value >= 100 ? 0 : (value >= 10 ? 1 : 2);
  return '${value.toStringAsFixed(precision)} ${units[unitIndex]}$suffix';
}
