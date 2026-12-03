import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/app_settings.dart';
import '../../core/models/telemetry_snapshot.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';
import '../widgets/merdian_components.dart';
import '../widgets/traffic_oscilloscope.dart';

/// 首页总览。布局参考 Clash Verge Rev：左侧环形吞吐大卡 + 右侧快捷开关与
/// 当前出站，下方为实时示波器与节点矩阵。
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
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final hero = _TrafficHeroCard(controller: controller);
              final side = _SideStack(
                controller: controller,
                onOpenProfiles: onOpenProfiles,
              );

              if (wide) {
                return SizedBox(
                  height: 236,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 6, child: hero),
                      const SizedBox(width: 14),
                      Expanded(flex: 5, child: side),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 236, child: hero),
                  const SizedBox(height: 14),
                  SizedBox(height: 236, child: side),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          TrafficOscilloscope(
            samples: controller.trafficHistory,
            currentDownBps: controller.currentDownBps,
            currentUpBps: controller.currentUpBps,
            totalDownBytes: controller.sessionDownloadBytes,
            totalUpBytes: controller.sessionUploadBytes,
            activeConnectionsCount: controller.connections.length,
          ),
          const SizedBox(height: 14),
          _QuickNodesDeck(controller: controller, onOpenNodes: onOpenNodes),
          const SizedBox(height: 12),
          _FooterPills(controller: controller),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 主卡：环形吞吐 + 主开关
// -----------------------------------------------------------------------------

class _TrafficHeroCard extends StatelessWidget {
  const _TrafficHeroCard({required this.controller});

  final AppController controller;

  int _peakBps() {
    var peak = 0;
    for (final s in controller.trafficHistory) {
      if (s.downlinkBps > peak) peak = s.downlinkBps;
      if (s.uplinkBps > peak) peak = s.uplinkBps;
    }
    return peak;
  }

  String _uptime() {
    final started = controller.engineStatus.startedAt;
    if (!controller.isConnected || started == null) return '--:--:--';
    final d = DateTime.now().difference(started);
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final state = controller.lifecycleState;
    final connected = controller.isConnected;
    final busy = state.isBusy;
    final settings = controller.settings;
    final version = controller.engineStatus.coreVersion;
    final driver = controller.engineStatus.driverName;

    final statusColor = switch (state) {
      TunnelLifecycleState.connected => mc.signalUp,
      TunnelLifecycleState.starting ||
      TunnelLifecycleState.stopping =>
        mc.warning,
      TunnelLifecycleState.error => mc.danger,
      TunnelLifecycleState.disconnected => mc.inkMuted,
    };

    final down = controller.currentDownBps;
    final up = controller.currentUpBps;
    final total = down + up;
    final share = total <= 0 ? 0.0 : down / total;

    final wash = statusColor.withValues(alpha: connected ? 0.07 : 0.03);

    return MerdianCard(
      highlighted: connected,
      highlightColor: mc.signalUp,
      backgroundGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.alphaBlend(wash, mc.surface), mc.surface],
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: connected
                      ? [
                          BoxShadow(
                            color: mc.signalUp.withValues(alpha: 0.5),
                            blurRadius: 7,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                state.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: mc.inkPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$driver${version.isNotEmpty ? ' · v$version' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
                ),
              ),
              const Spacer(),
              MerdianPill(
                icon: Icons.schedule_rounded,
                text: _uptime(),
                fg: connected ? mc.inkSecondary : mc.inkMuted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 132,
                  height: 132,
                  child: _FlowRing(
                    downShare: share,
                    totalBps: total,
                    active: connected && total > 0,
                    peakBps: _peakBps(),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RateLine(
                        label: '下行',
                        value: formatBytes(down, perSecond: true),
                        color: mc.accent,
                      ),
                      const SizedBox(height: 8),
                      _RateLine(
                        label: '上行',
                        value: formatBytes(up, perSecond: true),
                        color: mc.signalUp,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '累计 ↓ ${formatBytes(controller.sessionDownloadBytes)}'
                        '   ↑ ${formatBytes(controller.sessionUploadBytes)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
                      ),
                      const SizedBox(height: 14),
                      _PrimaryPowerButton(
                        connected: connected,
                        busy: busy,
                        onPressed: () => controller.toggleTunnel(),
                        fullWidth: true,
                        hint: settings.isMobilePlatform
                            ? 'VPN 隧道'
                            : 'Mixed :${settings.mixedPort}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RateLine extends StatelessWidget {
  const _RateLine({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Container(
          width: 3,
          height: 14,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Text(label, style: TextStyle(fontSize: 11.5, color: mc.inkMuted)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MerdianTheme.mono(
              size: 19,
              weight: FontWeight.w600,
              color: mc.inkPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _PrimaryPowerButton extends StatelessWidget {
  const _PrimaryPowerButton({
    required this.connected,
    required this.busy,
    required this.onPressed,
    required this.hint,
    this.fullWidth = false,
  });

  final bool connected;
  final bool busy;
  final VoidCallback onPressed;
  final String hint;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final fg = connected ? mc.danger : mc.accent;
    final bg = connected ? mc.dangerSoft : mc.accent;
    final label = busy
        ? '处理中…'
        : connected
            ? '断开连接'
            : '启动代理';

    return MouseRegion(
      cursor: busy ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: busy ? null : onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: fullWidth ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: connected ? bg : mc.accent,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: connected ? fg.withValues(alpha: 0.4) : Colors.transparent,
            ),
            boxShadow: connected
                ? null
                : [
                    BoxShadow(
                      color: mc.accent.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (busy)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    valueColor: AlwaysStoppedAnimation(
                      connected ? fg : Colors.white,
                    ),
                  ),
                )
              else
                Icon(
                  connected
                      ? Icons.power_settings_new_rounded
                      : Icons.play_arrow_rounded,
                  size: 16,
                  color: connected ? fg : Colors.white,
                ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: connected ? fg : Colors.white,
                  ),
                ),
              ),
              if (!connected && !busy) ...[
                const SizedBox(width: 8),
                // 窄屏（360dp 安卓）下提示徽章可能放不下，允许它收缩。
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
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

// -----------------------------------------------------------------------------
// 环形吞吐表
// -----------------------------------------------------------------------------

class _FlowRing extends StatelessWidget {
  const _FlowRing({
    required this.downShare,
    required this.totalBps,
    required this.active,
    required this.peakBps,
  });

  final double downShare;
  final int totalBps;
  final bool active;
  final int peakBps;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final saturated = peakBps > 0 ? (totalBps / peakBps).clamp(0.0, 1.0) : 0.0;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: active ? 1 : 0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      builder: (context, glow, _) {
        return CustomPaint(
          painter: _FlowRingPainter(
            downShare: downShare,
            saturation: saturated,
            trackColor: mc.surfaceRecessed,
            borderColor: mc.borderSubtle,
            downColor: mc.accent,
            upColor: mc.signalUp,
            idleColor: mc.borderStrong,
            glow: active ? glow : 0,
            glowColor: mc.accent,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatBytes(totalBps, perSecond: true),
                  maxLines: 1,
                  style: MerdianTheme.mono(
                    size: 15,
                    weight: FontWeight.w600,
                    color: active ? mc.inkPrimary : mc.inkMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  active ? '总吞吐' : '空闲',
                  style: TextStyle(fontSize: 10.5, color: mc.inkMuted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FlowRingPainter extends CustomPainter {
  _FlowRingPainter({
    required this.downShare,
    required this.saturation,
    required this.trackColor,
    required this.borderColor,
    required this.downColor,
    required this.upColor,
    required this.idleColor,
    required this.glow,
    required this.glowColor,
  });

  final double downShare;
  final double saturation;
  final Color trackColor;
  final Color borderColor;
  final Color downColor;
  final Color upColor;
  final Color idleColor;
  final double glow;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outerRadius = size.shortestSide / 2;
    const stroke = 9.0;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;

    final ringRect = Rect.fromCircle(
      center: center,
      radius: outerRadius - stroke / 2 - 1,
    );
    canvas.drawArc(ringRect, 0, math.pi * 2, false, track);

    final hairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = borderColor;
    canvas.drawCircle(
      center,
      outerRadius - stroke - 5,
      hairline,
    );

    if (saturation <= 0.001) {
      final idle = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = idleColor;
      canvas.drawArc(ringRect, -math.pi / 2, math.pi * 0.34, false, idle);
      return;
    }

    final sweep = math.pi * 2 * saturation;

    if (glow > 0.01) {
      final bloom = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 5
        ..strokeCap = StrokeCap.round
        ..color = glowColor.withValues(alpha: 0.12 * glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawArc(ringRect, -math.pi / 2, sweep, false, bloom);
    }

    final downPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = downColor;
    canvas.drawArc(
      ringRect,
      -math.pi / 2,
      sweep * downShare,
      false,
      downPaint,
    );

    if (downShare < 0.999) {
      final upPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = upColor;
      canvas.drawArc(
        ringRect,
        -math.pi / 2 + sweep * downShare + 0.03,
        math.max(0.0, sweep * (1 - downShare) - 0.03),
        false,
        upPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_FlowRingPainter old) =>
      old.downShare != downShare ||
      old.saturation != saturation ||
      old.glow != glow ||
      old.downColor != downColor ||
      old.upColor != upColor;
}

// -----------------------------------------------------------------------------
// 右侧：快捷开关 + 当前出站
// -----------------------------------------------------------------------------

class _SideStack extends StatelessWidget {
  const _SideStack({required this.controller, required this.onOpenProfiles});

  final AppController controller;
  final VoidCallback onOpenProfiles;

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;
    final mobile = settings.isMobilePlatform;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _QuickToggleTile(
                  icon: Icons.public_rounded,
                  title: '系统代理',
                  caption: mobile
                      ? 'VPN 自动注入'
                      : 'HTTP / SOCKS5 :${settings.mixedPort}',
                  value: mobile
                      ? controller.isConnected
                      : settings.systemProxyEnabled,
                  readOnly: mobile,
                  onChanged: (v) => controller.toggleSystemProxy(v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickToggleTile(
                  icon: Icons.vpn_lock_rounded,
                  title: 'TUN 网卡',
                  caption: mobile
                      ? '三层隧道接管'
                      : '${settings.tunStack.label} · MTU ${settings.tunMtu}',
                  value: mobile ? true : settings.tunEnabled,
                  readOnly: mobile,
                  onChanged: (v) => controller.toggleTunMode(v),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: _QuickToggleTile(
            icon: Icons.alt_route_rounded,
            title: '路由模式',
            caption: settings.routingMode.summary,
            value: settings.routingMode != RoutingMode.direct,
            onChanged: null,
            trailing: _RoutingModeSelector(
              value: settings.routingMode,
              onChanged: controller.setRoutingMode,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _CurrentOutboundBar(
          controller: controller,
          onTap: onOpenProfiles,
        ),
      ],
    );
  }
}

class _QuickToggleTile extends StatelessWidget {
  const _QuickToggleTile({
    required this.icon,
    required this.title,
    required this.caption,
    required this.value,
    required this.onChanged,
    this.readOnly = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String caption;
  final bool value;

  /// 只读状态：移动端由 VPN 接管，开关不可点，但仍应展示真实的
  /// 移动端说明文案，而不是笼统的「当前平台不适用」。
  final bool readOnly;
  final ValueChanged<bool>? onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final on = value;
    final interactive = !readOnly && onChanged != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: on
            ? Color.alphaBlend(
                mc.accent.withValues(alpha: 0.06),
                mc.surface,
              )
            : mc.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: on ? mc.accent.withValues(alpha: 0.38) : mc.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: on ? mc.accentSoft : mc.surfaceRecessed,
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 14,
                  color: on ? mc.accent : mc.inkSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: readOnly ? mc.inkSecondary : mc.inkPrimary,
                  ),
                ),
              ),
              if (trailing != null)
                trailing!
              else
                _CompactSwitch(
                  value: on,
                  enabled: interactive,
                  onChanged: onChanged,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: mc.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _CompactSwitch extends StatelessWidget {
  const _CompactSwitch({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final trackColor = !enabled
        ? mc.surfaceRecessed
        : value
            ? mc.accent
            : mc.borderStrong;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled && onChanged != null ? () => onChanged!(!value) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 34,
          height: 19,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(999),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: enabled ? Colors.white : mc.inkMuted,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoutingModeSelector extends StatelessWidget {
  const _RoutingModeSelector({required this.value, required this.onChanged});

  final RoutingMode value;
  final ValueChanged<RoutingMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return PopupMenuButton<RoutingMode>(
      tooltip: '切换路由模式',
      initialValue: value,
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final mode in RoutingMode.values)
          PopupMenuItem<RoutingMode>(
            value: mode,
            child: Row(
              children: [
                Icon(
                  mode == value
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 15,
                  color: mode == value ? mc.accent : mc.inkMuted,
                ),
                const SizedBox(width: 8),
                Text(mode.label, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value.label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: mc.accent,
            ),
          ),
          const SizedBox(width: 1),
          Icon(Icons.expand_more_rounded, size: 15, color: mc.accent),
        ],
      ),
    );
  }
}

class _CurrentOutboundBar extends StatelessWidget {
  const _CurrentOutboundBar({required this.controller, required this.onTap});

  final AppController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final tag = controller.currentPrimaryOutboundTag;
    final node = controller.currentPrimaryNode;
    final delay = controller.latencyForTag(tag);
    final connected = controller.isConnected;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
          decoration: BoxDecoration(
            color: mc.surfaceRecessed,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: mc.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: connected ? mc.signalUpSoft : mc.surface,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: connected
                        ? mc.signalUp.withValues(alpha: 0.3)
                        : mc.borderSubtle,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.bolt_rounded,
                  size: 14,
                  color: connected ? mc.signalUp : mc.inkMuted,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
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
                        fontWeight: FontWeight.w600,
                        color: mc.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      node != null
                          ? '${node.displayProtocol} · ${node.endpointLabel}'
                          : '策略自动转发',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: mc.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (delay != null && delay > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: mc.latencyBg(delay),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '$delay ms',
                    style: MerdianTheme.mono(
                      size: 10,
                      weight: FontWeight.w600,
                      color: mc.latencyColor(delay),
                    ),
                  ),
                )
              else
                Text(
                  '未测速',
                  style: TextStyle(fontSize: 10.5, color: mc.inkMuted),
                ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: mc.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterPills extends StatelessWidget {
  const _FooterPills({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final settings = controller.settings;
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        MerdianPill(
          icon: Icons.lan_outlined,
          text: 'Mixed 127.0.0.1:${settings.mixedPort}',
          fg: mc.inkMuted,
        ),
        MerdianPill(
          icon: Icons.api_rounded,
          text: 'Clash API ${settings.clashApiAddress}',
          fg: mc.inkMuted,
        ),
        MerdianPill(
          icon: Icons.hub_outlined,
          text: '${controller.activeNodes.length} 个节点',
          fg: mc.inkMuted,
        ),
        MerdianPill(
          icon: Icons.swap_horiz_rounded,
          text: '${controller.connections.length} 条连接',
          fg: mc.inkMuted,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 提示条
// -----------------------------------------------------------------------------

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
        borderRadius: BorderRadius.circular(10),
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

// -----------------------------------------------------------------------------
// 节点快速矩阵
// -----------------------------------------------------------------------------

class _QuickNodesDeck extends StatelessWidget {
  const _QuickNodesDeck({required this.controller, required this.onOpenNodes});

  final AppController controller;
  final VoidCallback onOpenNodes;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final nodes = controller.activeNodes;
    final selectedTag = controller.currentPrimaryOutboundTag;

    return MerdianCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // 窄屏（<420dp）下带文字的按钮会把标题行撑破，
              // 折叠成纯图标按钮，语义通过 tooltip 保留。
              final compact = constraints.maxWidth < 420;
              return MerdianSectionHeader(
                icon: Icons.hub_outlined,
                iconColor: mc.accent,
                title: '出站节点快速矩阵',
                badge:
                    compact ? null : MerdianPill(text: '${nodes.length} 个端点'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (compact)
                      IconButton(
                        tooltip: controller.isBatchTesting ? '测速中' : '批量测速',
                        visualDensity: VisualDensity.compact,
                        onPressed: controller.isBatchTesting
                            ? null
                            : () => controller.testAllNodesDelay(),
                        icon: controller.isBatchTesting
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                ),
                              )
                            : const Icon(Icons.speed_rounded, size: 16),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: controller.isBatchTesting
                            ? null
                            : () => controller.testAllNodesDelay(),
                        icon: controller.isBatchTesting
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                ),
                              )
                            : const Icon(Icons.speed_rounded, size: 15),
                        label: Text(
                          controller.isBatchTesting ? '测速中' : '批量测速',
                          style: const TextStyle(fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          minimumSize: const Size(0, 32),
                        ),
                      ),
                    const SizedBox(width: 8),
                    if (compact)
                      IconButton(
                        tooltip: '全部节点',
                        visualDensity: VisualDensity.compact,
                        onPressed: onOpenNodes,
                        icon: const Icon(Icons.chevron_right_rounded, size: 18),
                      )
                    else
                      TextButton(
                        onPressed: onOpenNodes,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('全部节点', style: TextStyle(fontSize: 12.5)),
                            SizedBox(width: 2),
                            Icon(Icons.chevron_right_rounded, size: 16),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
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

class _QuickNodeChip extends StatefulWidget {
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
  State<_QuickNodeChip> createState() => _QuickNodeChipState();
}

class _QuickNodeChipState extends State<_QuickNodeChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final selected = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            constraints: const BoxConstraints(minWidth: 180, maxWidth: 255),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? mc.accentSoft
                  : (_hovered ? mc.surfaceHover : mc.surfaceRecessed),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: selected
                    ? mc.accent
                    : (_hovered ? mc.borderStrong : mc.borderSubtle),
                width: selected ? 1.3 : 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected ? mc.accent : mc.borderStrong,
                    shape: BoxShape.circle,
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: mc.accent.withValues(alpha: 0.5),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.tag,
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
                        widget.protocol,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: mc.inkMuted),
                      ),
                    ],
                  ),
                ),
                if (widget.testing) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 11,
                    height: 11,
                    child: CircularProgressIndicator(strokeWidth: 1.6),
                  ),
                ] else if (widget.delayMs != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: mc.latencyBg(widget.delayMs),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '${widget.delayMs} ms',
                      style: MerdianTheme.mono(
                        size: 10.5,
                        weight: FontWeight.w600,
                        color: mc.latencyColor(widget.delayMs),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
