import 'package:flutter/material.dart';

import '../../core/models/app_settings.dart';
import '../../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/signal_conduit_card.dart';
import '../widgets/traffic_oscilloscope.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenNodes,
    required this.onOpenProfiles,
  });

  final AppController controller;
  final VoidCallback onOpenNodes;
  final VoidCallback onOpenProfiles;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final settings = controller.settings;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (controller.errorBanner != null || controller.infoBanner != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _AlertBanner(
                message: controller.errorBanner ?? controller.infoBanner!,
                isError: controller.errorBanner != null,
                onDismiss: controller.clearBanners,
              ),
            ),
          SignalConduitCard(
            controller: controller,
            onOpenNodes: onOpenNodes,
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide = constraints.maxWidth >= 860;
              final oscilloscope = TrafficOscilloscope(
                samples: controller.trafficHistory,
                currentDownBps: controller.currentDownBps,
                currentUpBps: controller.currentUpBps,
                totalDownBytes: controller.sessionDownloadBytes,
                totalUpBytes: controller.sessionUploadBytes,
                activeConnectionsCount: controller.connections.length,
              );

              final controlsDeck = _QuickControlDeck(
                controller: controller,
                onOpenProfiles: onOpenProfiles,
              );

              if (sideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: oscilloscope),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: controlsDeck),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  oscilloscope,
                  const SizedBox(height: 16),
                  controlsDeck,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _QuickNodesDeck(
            controller: controller,
            onOpenNodes: onOpenNodes,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '本地监听 Mixed 127.0.0.1:${settings.mixedPort}',
                style: MeridianTheme.mono(size: 11.5, color: mc.inkMuted),
              ),
              const SizedBox(width: 16),
              Text(
                'Clash API ${settings.clashApiAddress}',
                style: MeridianTheme.mono(size: 11.5, color: mc.inkMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final fg = isError ? mc.danger : mc.accent;
    final bg = isError ? mc.dangerSoft : mc.accentSoft;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: mc.inkPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: Icon(Icons.close_rounded, size: 16, color: mc.inkSecondary),
            visualDensity: VisualDensity.compact,
            tooltip: '关闭提示',
          ),
        ],
      ),
    );
  }
}

class _QuickControlDeck extends StatelessWidget {
  const _QuickControlDeck({
    required this.controller,
    required this.onOpenProfiles,
  });

  final AppController controller;
  final VoidCallback onOpenProfiles;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final settings = controller.settings;
    final activeProfile = controller.activeProfile;

    return Container(
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mc.border),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '路由与接管控制',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: mc.inkPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: mc.surfaceRecessed,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: mc.border),
            ),
            child: Row(
              children: RoutingMode.values.map((mode) {
                final selected = settings.routingMode == mode;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => controller.setRoutingMode(mode),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: selected ? mc.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: selected
                            ? Border.all(color: mc.borderStrong)
                            : Border.all(color: Colors.transparent),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        mode.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? mc.accent : mc.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            settings.routingMode.summary,
            style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
          ),
          const SizedBox(height: 14),
          _SwitchInstrumentTile(
            title: '系统代理',
            subtitle: settings.isMobilePlatform
                ? '移动端通过 VPN 代理自动注入'
                : '接管系统 HTTP / HTTPS / SOCKS5 (:${settings.mixedPort})',
            value: settings.isMobilePlatform
                ? controller.isConnected
                : settings.systemProxyEnabled,
            onChanged: settings.isMobilePlatform
                ? null
                : (val) => controller.toggleSystemProxy(val),
          ),
          const SizedBox(height: 10),
          _SwitchInstrumentTile(
            title: 'TUN 虚拟网卡',
            subtitle: settings.isMobilePlatform
                ? 'VpnService / NetworkExtension 三层隧道'
                : '三层全局流量接管 (${settings.tunStack.label} · MTU ${settings.tunMtu})',
            value: settings.isMobilePlatform ? true : settings.tunEnabled,
            onChanged: settings.isMobilePlatform
                ? null
                : (val) => controller.toggleTunMode(val),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: mc.surfaceRecessed,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: mc.border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.layers_outlined,
                  size: 17,
                  color: mc.inkSecondary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '活动配置源',
                        style: TextStyle(fontSize: 11, color: mc.inkMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeProfile?.name ?? '未选择配置',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: mc.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onOpenProfiles,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('管理订阅', style: TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchInstrumentTile extends StatelessWidget {
  const _SwitchInstrumentTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: value ? mc.accent.withValues(alpha: 0.4) : mc.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: mc.inkSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: value,
            activeTrackColor: mc.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _QuickNodesDeck extends StatelessWidget {
  const _QuickNodesDeck({
    required this.controller,
    required this.onOpenNodes,
  });

  final AppController controller;
  final VoidCallback onOpenNodes;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final nodes = controller.activeNodes;
    final selectedTag = controller.currentPrimaryOutboundTag;

    return Container(
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mc.border),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '出站节点快速矩阵',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: mc.inkPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '共 ${nodes.length} 个端点',
                style: MeridianTheme.mono(size: 11.5, color: mc.inkMuted),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: controller.isBatchTesting
                    ? null
                    : () => controller.testAllNodesDelay(),
                icon: controller.isBatchTesting
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 1.8),
                      )
                    : const Icon(Icons.speed_rounded, size: 15),
                label: Text(
                  controller.isBatchTesting ? '测速中' : '批量测速',
                  style: const TextStyle(fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: mc.borderStrong),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onOpenNodes,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('全部节点', style: TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _QuickNodeChip(
                tag: 'auto',
                protocol: 'URLTest 自动选优',
                selected: selectedTag == 'auto',
                delayMs: controller.latencyForTag('auto'),
                onTap: () => controller.selectOutbound(
                  groupName: 'proxy',
                  outboundTag: 'auto',
                ),
              ),
              ...nodes.take(6).map(
                    (node) => _QuickNodeChip(
                      tag: node.tag,
                      protocol: node.displayProtocol,
                      selected: selectedTag == node.tag,
                      delayMs: controller.latencyForTag(node.tag),
                      testing: controller.isTestingTag(node.tag),
                      onTap: () => controller.selectOutbound(
                        groupName: 'proxy',
                        outboundTag: node.tag,
                      ),
                    ),
                  ),
              _QuickNodeChip(
                tag: 'direct',
                protocol: '本地直连',
                selected: selectedTag == 'direct',
                delayMs: controller.latencyForTag('direct'),
                onTap: () => controller.selectOutbound(
                  groupName: 'proxy',
                  outboundTag: 'direct',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickNodeChip extends StatelessWidget {
  const _QuickNodeChip({
    required this.tag,
    required this.protocol,
    required this.selected,
    required this.onTap,
    this.delayMs,
    this.testing = false,
  });

  final String tag;
  final String protocol;
  final bool selected;
  final int? delayMs;
  final bool testing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 175, maxWidth: 250),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? mc.accentSoft : mc.surfaceRecessed,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? mc.accent : mc.border,
              width: selected ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: selected ? mc.accent : mc.borderStrong,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: mc.inkPrimary,
                      ),
                    ),
                    Text(
                      protocol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: mc.inkMuted),
                    ),
                  ],
                ),
              ),
              if (testing) ...[
                const SizedBox(width: 8),
                const SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(strokeWidth: 1.6),
                ),
              ] else if (delayMs != null) ...[
                const SizedBox(width: 8),
                Text(
                  '$delayMs ms',
                  style: MeridianTheme.mono(
                    size: 11,
                    weight: FontWeight.w600,
                    color: mc.latencyColor(delayMs),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
