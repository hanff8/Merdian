import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/engine/ffi_engine.dart';
import '../../core/engine/subprocess_engine.dart';
import '../../core/models/app_settings.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';
import 'routing_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _mixedPortCtrl;
  late TextEditingController _clashPortCtrl;
  late TextEditingController _tunMtuCtrl;
  late TextEditingController _remoteDnsCtrl;
  late TextEditingController _directDnsCtrl;
  late TextEditingController _testUrlCtrl;
  late TextEditingController _externalBinCtrl;
  late TextEditingController _customLibCtrl;

  late EngineDriverPreference _enginePref;
  late TunStack _tunStack;
  late bool _tunStrictRoute;
  late bool _bypassChina;
  late bool _allowLan;
  late String _logLevel;

  @override
  void initState() {
    super.initState();
    _loadFromSettings(widget.controller.settings);
  }

  void _loadFromSettings(AppSettings s) {
    _mixedPortCtrl = TextEditingController(text: '${s.mixedPort}');
    _clashPortCtrl = TextEditingController(text: '${s.clashApiPort}');
    _tunMtuCtrl = TextEditingController(text: '${s.tunMtu}');
    _remoteDnsCtrl = TextEditingController(text: s.remoteDns);
    _directDnsCtrl = TextEditingController(text: s.directDns);
    _testUrlCtrl = TextEditingController(text: s.latencyTestUrl);
    _externalBinCtrl = TextEditingController(text: s.externalBinaryPath);
    _customLibCtrl = TextEditingController(text: s.customLibraryPath);
    _enginePref = s.enginePreference;
    _tunStack = s.tunStack;
    _tunStrictRoute = s.tunStrictRoute;
    _bypassChina = s.bypassLanAndChina;
    _allowLan = s.allowLan;
    _logLevel = s.logLevel;
  }

  @override
  void dispose() {
    _mixedPortCtrl.dispose();
    _clashPortCtrl.dispose();
    _tunMtuCtrl.dispose();
    _remoteDnsCtrl.dispose();
    _directDnsCtrl.dispose();
    _testUrlCtrl.dispose();
    _externalBinCtrl.dispose();
    _customLibCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAll() async {
    final current = widget.controller.settings;
    final mixedPort =
        int.tryParse(_mixedPortCtrl.text.trim()) ?? current.mixedPort;
    final clashPort =
        int.tryParse(_clashPortCtrl.text.trim()) ?? current.clashApiPort;
    final mtu = int.tryParse(_tunMtuCtrl.text.trim()) ?? current.tunMtu;

    final updated = current.copyWith(
      mixedPort: mixedPort.clamp(1024, 65535),
      clashApiPort: clashPort.clamp(1024, 65535),
      tunMtu: mtu.clamp(1280, 65535),
      remoteDns: _remoteDnsCtrl.text.trim().isEmpty
          ? 'https://1.1.1.1/dns-query'
          : _remoteDnsCtrl.text.trim(),
      directDns: _directDnsCtrl.text.trim().isEmpty
          ? '223.5.5.5'
          : _directDnsCtrl.text.trim(),
      latencyTestUrl: _testUrlCtrl.text.trim().isEmpty
          ? 'https://www.gstatic.com/generate_204'
          : _testUrlCtrl.text.trim(),
      externalBinaryPath: _externalBinCtrl.text.trim(),
      customLibraryPath: _customLibCtrl.text.trim(),
      enginePreference: _enginePref,
      tunStack: _tunStack,
      tunStrictRoute: _tunStrictRoute,
      bypassLanAndChina: _bypassChina,
      allowLan: _allowLan,
      logLevel: _logLevel,
    );

    await widget.controller.updateSettings(updated, reloadCore: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('核心与网络参数已保存生效')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final isMobile = Platform.isAndroid || Platform.isIOS;
    final detectedFfi = FfiSingBoxEngine.resolveLibraryPath(
      customPath: _customLibCtrl.text,
    );
    final detectedBin = SubprocessSingBoxEngine.resolveBinaryPath(
      customPath: _externalBinCtrl.text,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '核心参数与系统设置',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: mc.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '调整 sing-box 运行驱动、入站监听、TUN 协议栈、防污染 DNS 与界面外观',
                      style: TextStyle(fontSize: 12.5, color: mc.inkSecondary),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _saveAll,
                icon: const Icon(Icons.check_rounded, size: 17),
                label: const Text('保存并应用'),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // DNS & 路由 快捷入口
          _SettingsSectionCard(
            title: 'DNS 与路由',
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DNS 设置 / DNS 规则 / 路由策略 / 路由规则',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: mc.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '在独立页面集中配置域名解析与出站路由规则',
                          style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            backgroundColor: mc.canvas,
                            appBar: AppBar(
                              backgroundColor: mc.surface,
                              surfaceTintColor: Colors.transparent,
                              elevation: 0,
                              title: Text(
                                'DNS 与路由',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: mc.inkPrimary,
                                ),
                              ),
                            ),
                            body: SafeArea(
                              child: RoutingScreen(
                                controller: widget.controller,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.alt_route_rounded, size: 17),
                    label: const Text('打开 DNS 与路由'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Appearance & Engine Section
          _SettingsSectionCard(
            title: '界面与核心驱动',
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '深海仪器盘暗色主题',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: mc.inkPrimary,
                          ),
                        ),
                        Text(
                          widget.controller.settings.darkMode
                              ? '当前：深海暗色高对比面板'
                              : '当前：冷调阳极铝浅色面板',
                          style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: widget.controller.settings.darkMode,
                    activeTrackColor: mc.accent,
                    onChanged: (_) => widget.controller.toggleDarkMode(),
                  ),
                ],
              ),
              if (!isMobile) ...[
                Divider(height: 24, color: mc.border),
                Text(
                  '桌面端核心运行模式',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final pref in const [
                      EngineDriverPreference.auto,
                      EngineDriverPreference.embeddedFfi,
                      EngineDriverPreference.externalProcess,
                    ])
                      ChoiceChip(
                        label: Text(
                          pref.label,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        selected: _enginePref == pref,
                        onSelected: (_) => setState(() => _enginePref = pref),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '内嵌动态库检测: ${detectedFfi ?? "未找到 (可通过 ./scripts/build_core.sh 构建)"}',
                  style: MerdianTheme.mono(size: 11.5, color: mc.inkSecondary),
                ),
                const SizedBox(height: 3),
                Text(
                  '外部可执行文件: ${detectedBin ?? "PATH 中未检测到 sing-box"}',
                  style: MerdianTheme.mono(size: 11.5, color: mc.inkMuted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customLibCtrl,
                        decoration: const InputDecoration(
                          labelText: '自定义 libboxcore 动态库路径 (可选)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _externalBinCtrl,
                        decoration: const InputDecoration(
                          labelText: '自定义外部 sing-box 可执行路径 (可选)',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // Inbound Ports & Control Plane
          _SettingsSectionCard(
            title: '入站端口与控制面',
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _mixedPortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Mixed 混合代理端口 (HTTP + SOCKS5)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _clashPortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Clash API 本地控制端口',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _logLevel,
                      decoration: const InputDecoration(labelText: '内核日志级别'),
                      items: const [
                        DropdownMenuItem(value: 'debug', child: Text('Debug')),
                        DropdownMenuItem(value: 'info', child: Text('Info')),
                        DropdownMenuItem(value: 'warn', child: Text('Warn')),
                        DropdownMenuItem(value: 'error', child: Text('Error')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _logLevel = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('允许局域网设备接入 (0.0.0.0)', style: TextStyle(fontSize: 13.5)),
                subtitle: Text(
                  '开启后同一局域网下的手机或终端可共享当前设备代理端口',
                  style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                ),
                value: _allowLan,
                onChanged: (v) => setState(() => _allowLan = v),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // TUN & Routing
          _SettingsSectionCard(
            title: 'TUN 虚拟网卡与路由策略',
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<TunStack>(
                      initialValue: _tunStack,
                      decoration: const InputDecoration(labelText: 'TUN TCP/IP 协议栈'),
                      items: TunStack.values
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _tunStack = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _tunMtuCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'TUN MTU'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('绕过局域网与中国大陆地址 (CN Direct)', style: TextStyle(fontSize: 13.5)),
                subtitle: Text(
                  '自动对私有网段、.cn 域名与常用国内服务启用本地直连与国内 DNS 解析',
                  style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                ),
                value: _bypassChina,
                onChanged: (v) => setState(() => _bypassChina = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('严格路由防泄漏 (strict_route)', style: TextStyle(fontSize: 13.5)),
                subtitle: Text(
                  '防止开启 TUN 时系统多网卡环境产生 DNS 或 UDP 旁路泄漏',
                  style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                ),
                value: _tunStrictRoute,
                onChanged: (v) => setState(() => _tunStrictRoute = v),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // DNS & URL Test
          _SettingsSectionCard(
            title: 'DNS 解析与连通性探测',
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _remoteDnsCtrl,
                      decoration: const InputDecoration(
                        labelText: '远程代理 DNS (支持 https://, tls://, udp)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _directDnsCtrl,
                      decoration: const InputDecoration(
                        labelText: '国内直连 DNS',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _testUrlCtrl,
                decoration: const InputDecoration(
                  labelText: '延迟测速基准 URL (HTTP 204)',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: mc.border),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: mc.inkPrimary,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
