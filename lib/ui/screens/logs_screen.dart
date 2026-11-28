import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../state/app_controller.dart';
import '../theme/meridian_theme.dart';

class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  String _levelFilter = 'all';
  String _keyword = '';
  final DateFormat _timeFmt = DateFormat('HH:mm:ss');

  Color _colorForLevel(String level, MeridianColors mc) {
    final l = level.toLowerCase();
    if (l.contains('err') || l.contains('fatal') || l.contains('panic')) {
      return mc.danger;
    }
    if (l.contains('warn')) return mc.warning;
    if (l.contains('debug') || l.contains('trace')) return mc.inkMuted;
    return mc.signalUp;
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ctrl = widget.controller;
    final q = _keyword.trim().toLowerCase();

    final entries = ctrl.logs.reversed.where((item) {
      if (_levelFilter != 'all' &&
          !item.level.toLowerCase().contains(_levelFilter)) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.message.toLowerCase().contains(q) ||
          item.source.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in const [
                    ('all', '全部级别'),
                    ('info', 'Info'),
                    ('warn', 'Warn'),
                    ('err', 'Error'),
                    ('debug', 'Debug'),
                  ])
                    ChoiceChip(
                      label: Text(
                        item.$2,
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: _levelFilter == item.$1,
                      onSelected: (_) =>
                          setState(() => _levelFilter = item.$1),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      onChanged: (v) => setState(() => _keyword = v),
                      decoration: InputDecoration(
                        hintText: '搜索日志内容...',
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 16,
                          color: mc.inkMuted,
                        ),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: entries.isEmpty
                        ? null
                        : () {
                            final text = entries
                                .map(
                                  (e) =>
                                      '[${_timeFmt.format(e.timestamp)}] [${e.level.toUpperCase()}] (${e.source}) ${e.message}',
                                )
                                .join('\n');
                            Clipboard.setData(ClipboardData(text: text));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('已复制筛选日志到剪贴板')),
                            );
                          },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('复制', style: TextStyle(fontSize: 12.5)),
                  ),
                  OutlinedButton.icon(
                    onPressed: ctrl.logs.isEmpty ? null : ctrl.clearLogs,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                    label: const Text('清空', style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: mc.surfaceRecessed,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: mc.border),
              ),
              child: entries.isEmpty
                  ? Center(
                      child: Text(
                        '暂无匹配的内核日志记录',
                        style: TextStyle(color: mc.inkMuted, fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final log = entries[index];
                        final lvlColor = _colorForLevel(log.level, mc);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3.5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _timeFmt.format(log.timestamp),
                                style: MeridianTheme.mono(
                                  size: 11.5,
                                  color: mc.inkMuted,
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 50,
                                child: Text(
                                  log.level.toUpperCase(),
                                  style: MeridianTheme.mono(
                                    size: 11,
                                    weight: FontWeight.w700,
                                    color: lvlColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: SelectableText(
                                  log.message,
                                  style: MeridianTheme.mono(
                                    size: 11.8,
                                    color: mc.inkPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                log.source,
                                style: MeridianTheme.mono(
                                  size: 10.5,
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
