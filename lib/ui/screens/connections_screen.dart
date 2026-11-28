import 'package:flutter/material.dart';

import '../../core/models/telemetry_snapshot.dart';
import '../../state/app_controller.dart';
import '../theme/meridian_theme.dart';

class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  String _query = '';
  String _networkFilter = 'ALL';

  String _formatAge(DateTime start) {
    final diff = DateTime.now().difference(start);
    if (diff.inSeconds < 60) return '${diff.inSeconds.clamp(0, 59)}s';
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ${(diff.inSeconds % 60).toString().padLeft(2, '0')}s';
    }
    return '${diff.inHours}h ${(diff.inMinutes % 60)}m';
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ctrl = widget.controller;
    final all = ctrl.connections;
    final q = _query.trim().toLowerCase();

    final filtered = all.where((conn) {
      if (_networkFilter != 'ALL' && conn.network != _networkFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return conn.destination.toLowerCase().contains(q) ||
          conn.rule.toLowerCase().contains(q) ||
          conn.chains.any((c) => c.toLowerCase().contains(q)) ||
          conn.processName.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '活动会话追踪',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: mc.inkPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: mc.surface,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: mc.border),
                    ),
                    child: Text(
                      '活动 ${filtered.length} / 总计 ${all.length}',
                      style: MeridianTheme.mono(
                        size: 11.5,
                        color: mc.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final net in const ['ALL', 'TCP', 'UDP'])
                    ChoiceChip(
                      label: Text(
                        net == 'ALL' ? '全部协议' : net,
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: _networkFilter == net,
                      onSelected: (_) => setState(() => _networkFilter = net),
                      visualDensity: VisualDensity.compact,
                    ),
                  SizedBox(
                    width: 230,
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: '过滤目标主机 / 规则 / 进程...',
                        prefixIcon: Icon(
                          Icons.filter_list_rounded,
                          size: 16,
                          color: mc.inkMuted,
                        ),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: all.isEmpty ? null : ctrl.closeAllConnections,
                    icon: const Icon(Icons.clear_all_rounded, size: 16),
                    label: const Text('断开全部', style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: mc.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: mc.border),
              ),
              child: !ctrl.isConnected
                  ? Center(
                      child: Text(
                        '隧道未启动 · 启动后将通过 Clash API 实时展示活动连接与规则命中链路',
                        style: TextStyle(color: mc.inkMuted, fontSize: 13),
                      ),
                    )
                  : filtered.isEmpty
                      ? Center(
                          child: Text(
                            '当前暂无活动连接',
                            style: TextStyle(color: mc.inkMuted, fontSize: 13),
                          ),
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: mc.border),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            final isUdp = item.network == 'UDP';
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isUdp
                                          ? mc.warningSoft
                                          : mc.accentSoft,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      item.network,
                                      style: MeridianTheme.mono(
                                        size: 10.5,
                                        weight: FontWeight.w700,
                                        color: isUdp ? mc.warning : mc.accent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 4,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.destination,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: MeridianTheme.mono(
                                            size: 12.5,
                                            weight: FontWeight.w600,
                                            color: mc.inkPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          [
                                            if (item.processName.isNotEmpty)
                                              item.processName,
                                            item.rule,
                                          ].join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: mc.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      item.chains.reversed.join(' › '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: mc.inkSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 148,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '↓ ${formatBytes(item.downloadBytes)}  ↑ ${formatBytes(item.uploadBytes)}',
                                          style: MeridianTheme.mono(
                                            size: 11,
                                            color: mc.inkPrimary,
                                          ),
                                        ),
                                        Text(
                                          _formatAge(item.startTime),
                                          style: MeridianTheme.mono(
                                            size: 10.5,
                                            color: mc.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    tooltip: '终止此连接',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        ctrl.closeConnection(item.id),
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: mc.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
