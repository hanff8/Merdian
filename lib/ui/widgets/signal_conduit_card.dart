import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/models/telemetry_snapshot.dart';
import '../../state/app_controller.dart';
import '../theme/meridian_theme.dart';

class SignalConduitCard extends StatefulWidget {
  const SignalConduitCard({
    super.key,
    required this.controller,
    required this.onOpenNodes,
  });

  final AppController controller;
  final VoidCallback onOpenNodes;

  @override
  State<SignalConduitCard> createState() => _SignalConduitCardState();
}

class _SignalConduitCardState extends State<SignalConduitCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  Timer? _uptimeTicker;

  @override
  void initState() {
    super.initState();
    _syncAnimations();
    widget.controller.addListener(_syncAnimations);
  }

  void _syncAnimations() {
    if (!mounted) return;
    if (widget.controller.isConnected) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
      _uptimeTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
      }
      _uptimeTicker?.cancel();
      _uptimeTicker = null;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncAnimations);
    _uptimeTicker?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  String _formatUptime() {
    final started = widget.controller.engineStatus.startedAt;
    if (!widget.controller.isConnected || started == null) {
      return '00:00:00';
    }
    final diff = DateTime.now().difference(started);
    final h = diff.inHours.toString().padLeft(2, '0');
    final m = (diff.inMinutes % 60).toString().padLeft(2, '0');
    final s = (diff.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ctrl = widget.controller;
    final state = ctrl.lifecycleState;
    final connected = ctrl.isConnected;
    final settings = ctrl.settings;
    final primaryTag = ctrl.currentPrimaryOutboundTag;
    final primaryNode = ctrl.currentPrimaryNode;
    final delay = ctrl.latencyForTag(primaryTag);
    final version = ctrl.engineStatus.coreVersion;

    final statusColor = switch (state) {
      TunnelLifecycleState.connected => mc.signalUp,
      TunnelLifecycleState.starting ||
      TunnelLifecycleState.stopping =>
        mc.warning,
      TunnelLifecycleState.error => mc.danger,
      TunnelLifecycleState.disconnected => mc.inkMuted,
    };

    return Container(
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: connected ? mc.accent.withValues(alpha: 0.45) : mc.border,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 740;

          final headerRow = Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                connected ? '实时信号链路已建立' : '信号链路待命',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: mc.inkPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: mc.surfaceRecessed,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: mc.border),
                ),
                child: Text(
                  '${ctrl.engineStatus.driverName}'
                  '${version.isNotEmpty ? " · v$version" : ""}',
                  style: MeridianTheme.mono(size: 11, color: mc.inkSecondary),
                ),
              ),
              const Spacer(),
              Text(
                '会话时长 ',
                style: TextStyle(fontSize: 12, color: mc.inkMuted),
              ),
              Text(
                _formatUptime(),
                style: MeridianTheme.mono(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: connected ? mc.inkPrimary : mc.inkMuted,
                ),
              ),
            ],
          );

          final stageInbound = _ConduitStageBox(
            label: '本地入站',
            title: 'Mixed :${settings.mixedPort}',
            subtitle: [
              if (settings.systemProxyEnabled) '系统代理已接管' else '仅监听端口',
              if (settings.tunEnabled || settings.isMobilePlatform) 'TUN 已挂载',
            ].join(' · '),
            badgeText: settings.allowLan ? 'LAN 开放' : '127.0.0.1',
            active: connected,
          );

          final stageRouter = _ConduitStageBox(
            label: '分流引擎',
            title: settings.routingMode.label,
            subtitle: settings.bypassLanAndChina ? '国内与局域网直连' : '全量规则匹配',
            badgeText: 'DNS 防污染',
            active: connected,
          );

          final stageOutbound = _ConduitStageBox(
            label: '当前出站 (点击切换)',
            title: primaryTag,
            subtitle: primaryNode != null
                ? '${primaryNode.displayProtocol} · ${primaryNode.endpointLabel}'
                : '策略转发',
            badgeText: delay != null ? '$delay ms' : '测速待命',
            badgeColor: delay != null ? mc.latencyColor(delay) : null,
            badgeBg: delay != null ? mc.latencyBg(delay) : null,
            active: connected,
            onTap: widget.onOpenNodes,
          );

          final powerControl = _PowerEngageControl(
            state: state,
            onPressed: ctrl.toggleTunnel,
            fullWidth: !isWide,
          );

          if (isWide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerRow,
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 3, child: stageInbound),
                    SizedBox(
                      width: 34,
                      height: 44,
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) => CustomPaint(
                          painter: _SignalLinkPainter(
                            progress: _pulseController.value,
                            active: connected,
                            lineColor: mc.borderStrong,
                            pulseColor: mc.accent,
                          ),
                        ),
                      ),
                    ),
                    Expanded(flex: 3, child: stageRouter),
                    SizedBox(
                      width: 34,
                      height: 44,
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) => CustomPaint(
                          painter: _SignalLinkPainter(
                            progress: (_pulseController.value + 0.45) % 1.0,
                            active: connected,
                            lineColor: mc.borderStrong,
                            pulseColor: mc.signalUp,
                          ),
                        ),
                      ),
                    ),
                    Expanded(flex: 4, child: stageOutbound),
                    const SizedBox(width: 18),
                    powerControl,
                  ],
                ),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              headerRow,
              const SizedBox(height: 14),
              stageInbound,
              const SizedBox(height: 8),
              stageRouter,
              const SizedBox(height: 8),
              stageOutbound,
              const SizedBox(height: 14),
              powerControl,
            ],
          );
        },
      ),
    );
  }
}

class _ConduitStageBox extends StatelessWidget {
  const _ConduitStageBox({
    required this.label,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.active,
    this.badgeColor,
    this.badgeBg,
    this.onTap,
  });

  final String label;
  final String title;
  final String subtitle;
  final String badgeText;
  final bool active;
  final Color? badgeColor;
  final Color? badgeBg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: active ? mc.borderStrong : mc.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: mc.inkMuted,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeBg ?? mc.surface,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: mc.border),
                ),
                child: Text(
                  badgeText,
                  style: MeridianTheme.mono(
                    size: 10.5,
                    weight: FontWeight.w600,
                    color: badgeColor ?? mc.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MeridianTheme.tabular(
              size: 14.5,
              weight: FontWeight.w700,
              color: mc.inkPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: mc.inkSecondary),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

class _PowerEngageControl extends StatelessWidget {
  const _PowerEngageControl({
    required this.state,
    required this.onPressed,
    required this.fullWidth,
  });

  final TunnelLifecycleState state;
  final VoidCallback onPressed;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final connected = state == TunnelLifecycleState.connected;
    final busy = state.isBusy;

    final bgColor = connected ? mc.signalUp : mc.accent;
    final label = switch (state) {
      TunnelLifecycleState.connected => '断开隧道',
      TunnelLifecycleState.starting => '正在启动',
      TunnelLifecycleState.stopping => '正在断开',
      TunnelLifecycleState.error => '重新启动',
      TunnelLifecycleState.disconnected => '启动隧道',
    };

    return SizedBox(
      width: fullWidth ? double.infinity : 142,
      height: fullWidth ? 46 : 74,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: fullWidth
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else
                    Icon(
                      connected
                          ? Icons.power_settings_new_rounded
                          : Icons.bolt_rounded,
                      size: 19,
                    ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  else
                    Icon(
                      connected
                          ? Icons.power_settings_new_rounded
                          : Icons.bolt_rounded,
                      size: 22,
                    ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SignalLinkPainter extends CustomPainter {
  const _SignalLinkPainter({
    required this.progress,
    required this.active,
    required this.lineColor,
    required this.pulseColor,
  });

  final double progress;
  final bool active;
  final Color lineColor;
  final Color pulseColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final basePaint = Paint()
      ..color = active ? pulseColor.withValues(alpha: 0.35) : lineColor
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(2, cy), Offset(size.width - 2, cy), basePaint);

    // Draw chevron arrowhead in the center
    final midX = size.width / 2 + 2;
    final arrowPaint = Paint()
      ..color = active ? pulseColor : lineColor
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final chevron = Path()
      ..moveTo(midX - 4, cy - 4)
      ..lineTo(midX + 1, cy)
      ..lineTo(midX - 4, cy + 4);
    canvas.drawPath(chevron, arrowPaint);

    if (active) {
      final px = 2 + (size.width - 4) * progress;
      final glowPaint = Paint()
        ..color = pulseColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.fill;
      final dotPaint = Paint()
        ..color = pulseColor
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(px, cy), 5.0, glowPaint);
      canvas.drawCircle(Offset(px, cy), 2.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignalLinkPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.active != active ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.pulseColor != pulseColor;
  }
}
