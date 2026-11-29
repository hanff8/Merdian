/// OpenWrt 远程部署相关设置。
///
/// 仅保存连接参数与认证材料；密码只允许通过构造函数或 [copyWith] 注入，
/// 任何序列化结果都不应被写入日志。
class OpenWrtDeploySettings {
  const OpenWrtDeploySettings({
    this.host = '192.168.31.1',
    this.user = 'root',
    this.password = '',
    this.port = 22,
    this.remoteConfigPath = '/etc/sing-box/config.json',
    this.serviceName = 'sing-box',
    this.timeoutSeconds = 20,
  });

  final String host;
  final String user;
  final String password;
  final int port;
  final String remoteConfigPath;
  final String serviceName;
  final int timeoutSeconds;

  /// SSH 目标，格式为 user@host。
  String get sshTarget => '$user@$host';

  OpenWrtDeploySettings copyWith({
    String? host,
    String? user,
    String? password,
    int? port,
    String? remoteConfigPath,
    String? serviceName,
    int? timeoutSeconds,
  }) {
    return OpenWrtDeploySettings(
      host: host ?? this.host,
      user: user ?? this.user,
      password: password ?? this.password,
      port: port ?? this.port,
      remoteConfigPath: remoteConfigPath ?? this.remoteConfigPath,
      serviceName: serviceName ?? this.serviceName,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'host': host,
      'user': user,
      'password': password,
      'port': port,
      'remoteConfigPath': remoteConfigPath,
      'serviceName': serviceName,
      'timeoutSeconds': timeoutSeconds,
    };
  }

  factory OpenWrtDeploySettings.fromJson(Map<String, dynamic> json) {
    return OpenWrtDeploySettings(
      host: (json['host'] as String?) ?? '192.168.31.1',
      user: (json['user'] as String?) ?? 'root',
      password: (json['password'] as String?) ?? '',
      port: (json['port'] as num?)?.toInt() ?? 22,
      remoteConfigPath: (json['remoteConfigPath'] as String?) ??
          '/etc/sing-box/config.json',
      serviceName: (json['serviceName'] as String?) ?? 'sing-box',
      timeoutSeconds: (json['timeoutSeconds'] as num?)?.toInt() ?? 20,
    );
  }
}
