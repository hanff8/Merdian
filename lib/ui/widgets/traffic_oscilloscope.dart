import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/telemetry_snapshot.dart';
import '../theme/meridian_theme.dart';

class TrafficOscilloscope extends StatelessWidget {
  const TrafficOscilloscope({
    super.key,
    required this.samples,
    required this.currentDownBps,
    required this.currentUpBps,
    required this.totalDownBytes,
    required this.totalUpBytes,
    required this.activeConnectionsCount,
  });

  final List<TrafficSample> samples;
  final int currentDownBps;
  final int currentUpBps;
  final int totalDownBytes;
  final int totalUpBytes;
  final int activeConnectionsCount;

  int _computeCeilingBps() {
    var peak = 64 * 1024; // 64 KB/s minimum floor scale
    for (final s in samples) {
      if (s.downlinkBps > peak) peak = s.downlinkBps;
      if (s.uplinkBps > peak) peak = s.uplinkBps;
    }
    // Round up to a clean instrument step
    final steps = <int>[
      64 * 1024,
      256 * 1024,
      512 * 1024,
      1024 * 1024,
      2 * 1024 * 1024,
      5 * 1024 * 1024,
      10 * 1024 * 1024,
      25 * 1024 * 1024,
      50 * 1024 * 1024,
      100 * 1024 * 1024,
    ];
    for (final step in steps) {
      if (peak <= step) return step;
    }
    return ((peak / (50 * 1024 * 1024)).ceil()) * 50 * 1024 * 1024;
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ceilingBps = _computeCeilingBps();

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
                '实时吞吐示波器',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: mc.inkPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '60s 采样窗口',
                style: MeridianTheme.mono(size: 11, color: mc.inkMuted),
              ),
              const Spacer(),
              _TraceLegendDot(color: mc.accent, label: '下行'),
              const SizedBox(width: 12),
              _TraceLegendDot(color: mc.signalUp, label: '上行'),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _MetricReadoutTile(
                label: '实时下行',
                value: formatBytes(currentDownBps, perSecond: true),
                accentColor: mc.accent,
              ),
              _MetricReadoutTile(
                label: '实时上行',
                value: formatBytes(currentUpBps, perSecond: true),
                accentColor: mc.signalUp,
              ),
              _MetricReadoutTile(
                label: '累计接收',
                value: formatBytes(totalDownBytes),
              ),
              _MetricReadoutTile(
                label: '累计发送',
                value: formatBytes(totalUpBytes),
              ),
              _MetricReadoutTile(
                label: '并发连接',
                value: '$activeConnectionsCount',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            height: 176,
            decoration: BoxDecoration(
              color: mc.surfaceRecessed,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: mc.border),
            ),
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _OscilloscopePainter(
                      samples: samples,
                      ceilingBps: ceilingBps,
                      downColor: mc.accent,
                      upColor: mc.signalUp,
                      gridColor: mc.border,
                    ),
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 2,
                  child: Text(
                    formatBytes(ceilingBps, perSecond: true),
                    style: MeridianTheme.mono(size: 10, color: mc.inkMuted),
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 76,
                  child: Text(
                    formatBytes(ceilingBps ~/ 2, perSecond: true),
                    style: MeridianTheme.mono(size: 10, color: mc.inkMuted),
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 2,
                  child: Text(
                    '0 B/s',
                    style: MeridianTheme.mono(size: 10, color: mc.inkMuted),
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

class _TraceLegendDot extends StatelessWidget {
  const _TraceLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: mc.inkSecondary),
        ),
      ],
    );
  }
}

class _MetricReadoutTile extends StatelessWidget {
  const _MetricReadoutTile({
    required this.label,
    required this.value,
    this.accentColor,
  });

  final String label;
  final String value;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      constraints: const BoxConstraints(minWidth: 108),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: mc.inkMuted),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: MeridianTheme.mono(
              size: 13.5,
              weight: FontWeight.w600,
              color: accentColor ?? mc.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _OscilloscopePainter extends CustomPainter {
  const _OscilloscopePainter({
    required this.samples,
    required this.ceilingBps,
    required this.downColor,
    required this.upColor,
    required this.gridColor,
  });

  final List<TrafficSample> samples;
  final int ceilingBps;
  final Color downColor;
  final Color upColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.65)
      ..strokeWidth = 0.8;

    // 4 horizontal reticle lines
    for (var i = 1; i < 4; i++) {
      final y = size.height * (i / 4.0);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 6 vertical 10-second reticle lines
    for (var i = 1; i < 6; i++) {
      final x = size.width * (i / 6.0);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    if (samples.length < 2 || ceilingBps <= 0) return;

    _drawTrace(
      canvas: canvas,
      size: size,
      values: samples.map((s) => s.downlinkBps).toList(),
      strokeColor: downColor,
      fillAlphaTop: 0.22,
    );
    _drawTrace(
      canvas: canvas,
      size: size,
      values: samples.map((s) => s.uplinkBps).toList(),
      strokeColor: upColor,
      fillAlphaTop: 0.12,
    );
  }

  void _drawTrace({
    required Canvas canvas,
    required Size size,
    required List<int> values,
    required Color strokeColor,
    required double fillAlphaTop,
  }) {
    final count = values.length;
    final dx = size.width / (count - 1);
    final linePath = Path();
    final fillPath = Path();

    for (var i = 0; i < count; i++) {
      final x = i * dx;
      final normalized = math.min(1.0, math.max(0.0, values[i] / ceilingBps));
      final y = size.height - (normalized * (size.height - 6)) - 2;
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          strokeColor.withValues(alpha: fillAlphaTop),
          strokeColor.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = strokeColor
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(linePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _OscilloscopePainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.ceilingBps != ceilingBps ||
        oldDelegate.downColor != downColor ||
        oldDelegate.upColor != upColor;
  }
}
