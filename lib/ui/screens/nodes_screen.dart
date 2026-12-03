import 'package:flutter/material.dart';

import '../../core/models/proxy_node.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';
import '../widgets/merdian_components.dart';

enum _NodeSortMode {
  original('默认顺序'),
  latency('延迟升序'),
  alphabetical('名称排序');

  const _NodeSortMode(this.label);
  final String label;
}

class NodesScreen extends StatefulWidget {
  const NodesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<NodesScreen> createState() => _NodesScreenState();
}

class _NodesScreenState extends State<NodesScreen> {
  String _selectedGroupName = 'proxy';
  String _searchQuery = '';
  _NodeSortMode _sortMode = _NodeSortMode.original;
  bool _sortHovered = false;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ctrl = widget.controller;
    final groups = ctrl.displayGroups;

    if (groups.isEmpty) {
      return const MerdianEmptyState(
        icon: Icons.hub_outlined,
        title: '当前配置暂无可用节点组',
        subtitle: '请前往「订阅与配置」导入远程订阅或分享链接后重试',
      );
    }

    final activeGroup = groups.firstWhere(
      (g) => g.name == _selectedGroupName,
      orElse: () => groups.first,
    );

    final query = _searchQuery.trim().toLowerCase();
    var filteredTags = activeGroup.all.where((tag) {
      if (query.isEmpty) return true;
      if (tag.toLowerCase().contains(query)) return true;
      final meta = ctrl.findNodeByTag(tag);
      if (meta == null) return false;
      return meta.displayProtocol.toLowerCase().contains(query) ||
          meta.server.toLowerCase().contains(query);
    }).toList();

    if (_sortMode == _NodeSortMode.latency) {
      filteredTags.sort((a, b) {
        final da = ctrl.latencyForTag(a) ?? 999999;
        final db = ctrl.latencyForTag(b) ?? 999999;
        return da.compareTo(db);
      });
    } else if (_sortMode == _NodeSortMode.alphabetical) {
      filteredTags.sort((a, b) => a.compareTo(b));
    }

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MerdianPageHeader(
            title: '节点矩阵',
            subtitle: '按策略组切换出站端点，点击延迟胶囊可单独测速',
            badge: MerdianPill(
              text: '${activeGroup.name} · ${filteredTags.length}/${activeGroup.all.length}',
            ),
            actions: [
              FilledButton.tonalIcon(
                onPressed: ctrl.isBatchTesting
                    ? null
                    : () => ctrl.testAllNodesDelay(
                          activeGroup.all.where((t) => t != 'auto').toList(),
                        ),
                icon: ctrl.isBatchTesting
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 1.8),
                      )
                    : const Icon(Icons.network_check_rounded, size: 15),
                label: Text(
                  ctrl.isBatchTesting ? '正在并发测速...' : '测速本组节点',
                  style: const TextStyle(fontSize: 13),
                ),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Group tabs
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final group in groups)
                _GroupTabPill(
                  name: group.name,
                  type: group.type,
                  count: group.all.length,
                  selected: group.name == activeGroup.name,
                  onTap: () => setState(() => _selectedGroupName = group.name),
                ),
            ],
          ),
          const SizedBox(height: 12),
          // Filter & sort toolbar
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: TextStyle(fontSize: 13, color: mc.inkPrimary),
                  decoration: InputDecoration(
                    hintText: '搜索节点名称、协议或域名...',
                    hintStyle: TextStyle(fontSize: 13, color: mc.inkMuted),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 16,
                      color: mc.inkMuted,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide(color: mc.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide(color: mc.accent, width: 1.4),
                    ),
                  ),
                ),
              ),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _sortHovered = true),
                onExit: (_) => setState(() => _sortHovered = false),
                child: PopupMenuButton<_NodeSortMode>(
                  initialValue: _sortMode,
                  onSelected: (mode) => setState(() => _sortMode = mode),
                  itemBuilder: (context) => _NodeSortMode.values
                      .map(
                        (m) => PopupMenuItem(
                          value: m,
                          child: Text(
                            m.label,
                            style: TextStyle(
                              fontSize: 13,
                              color: m == _sortMode
                                  ? mc.accent
                                  : mc.inkPrimary,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: _sortHovered ? mc.surfaceHover : mc.surface,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: _sortHovered ? mc.borderStrong : mc.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sort_rounded,
                          size: 15,
                          color: _sortHovered ? mc.accent : mc.inkSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _sortMode.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: mc.inkPrimary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.expand_more_rounded,
                          size: 15,
                          color: mc.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 1020
                    ? 3
                    : (constraints.maxWidth >= 600 ? 2 : 1);

                if (filteredTags.isEmpty) {
                  return const MerdianEmptyState(
                    icon: Icons.search_off_rounded,
                    title: '没有匹配的节点',
                    subtitle: '尝试清空搜索关键词或切换到其他策略组',
                  );
                }

                return GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisExtent: 92,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: filteredTags.length,
                  itemBuilder: (context, index) {
                    final tag = filteredTags[index];
                    final node = ctrl.findNodeByTag(tag);
                    final isSelected = activeGroup.now == tag;
                    final delay = ctrl.latencyForTag(tag);
                    final testing = ctrl.isTestingTag(tag);

                    return _NodeMatrixCard(
                      tag: tag,
                      node: node,
                      selected: isSelected,
                      selectable: activeGroup.isSelectable,
                      delayMs: delay,
                      testing: testing,
                      onSelect: activeGroup.isSelectable
                          ? () => ctrl.selectOutbound(
                                groupName: activeGroup.name,
                                outboundTag: tag,
                              )
                          : null,
                      onTestDelay: () => ctrl.testNodeDelay(tag),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupTabPill extends StatefulWidget {
  const _GroupTabPill({
    required this.name,
    required this.type,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String type;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_GroupTabPill> createState() => _GroupTabPillState();
}

class _GroupTabPillState extends State<_GroupTabPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final selected = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                width: 7,
                height: 7,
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
              const SizedBox(width: 7),
              Text(
                widget.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? mc.accent : mc.inkPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                widget.type,
                style: MerdianTheme.mono(
                  size: 10.5,
                  color: selected ? mc.accent : mc.inkMuted,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: selected ? mc.surface : mc.surfaceHover,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: selected
                        ? mc.accent.withValues(alpha: 0.25)
                        : mc.borderSubtle,
                  ),
                ),
                child: Text(
                  '${widget.count}',
                  style: MerdianTheme.mono(
                    size: 10.5,
                    weight: FontWeight.w600,
                    color: selected ? mc.accent : mc.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NodeMatrixCard extends StatefulWidget {
  const _NodeMatrixCard({
    required this.tag,
    required this.node,
    required this.selected,
    required this.selectable,
    required this.delayMs,
    required this.testing,
    required this.onSelect,
    required this.onTestDelay,
  });

  final String tag;
  final ProxyNode? node;
  final bool selected;
  final bool selectable;
  final int? delayMs;
  final bool testing;
  final VoidCallback? onSelect;
  final VoidCallback onTestDelay;

  @override
  State<_NodeMatrixCard> createState() => _NodeMatrixCardState();
}

class _NodeMatrixCardState extends State<_NodeMatrixCard> {
  bool _hovered = false;
  bool _badgeHovered = false;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final tag = widget.tag;
    final node = widget.node;
    final selected = widget.selected;
    final delayMs = widget.delayMs;
    final selectable = widget.selectable;

    final protocol = node?.displayProtocol ??
        (tag == 'auto'
            ? 'URLTest 自动选优'
            : (tag == 'direct' ? 'Direct 直连' : 'Outbound'));
    final endpoint = node != null && node.server.isNotEmpty
        ? node.endpointLabel
        : (tag == 'auto' ? '周期性低延迟探测' : '绕过代理由本机直接出站');

    final features = <String>[
      if (node?.realityEnabled == true) 'Reality',
      if (node?.tlsEnabled == true && node?.realityEnabled != true) 'TLS',
      if (node != null && node.transport.isNotEmpty)
        node.transport.toUpperCase(),
    ];

    return MouseRegion(
      cursor: selectable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.onSelect,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: selected
                  ? Color.alphaBlend(
                      mc.accent.withValues(alpha: 0.06),
                      mc.surface,
                    )
                  : (_hovered ? mc.surfaceHover : mc.surface),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? mc.accent
                    : (_hovered ? mc.borderStrong : mc.border),
                width: selected ? 1.3 : 1.0,
              ),
              boxShadow: MerdianTheme.cardShadowFor(mc),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          color: mc.inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _badgeHovered = true),
                      onExit: (_) => setState(() => _badgeHovered = false),
                      child: GestureDetector(
                        onTap: widget.onTestDelay,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: mc.latencyBg(delayMs),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: _badgeHovered
                                  ? mc.borderStrong
                                  : (delayMs != null
                                      ? mc.latencyColor(delayMs)
                                          .withValues(alpha: 0.3)
                                      : mc.borderSubtle),
                            ),
                          ),
                          child: widget.testing
                              ? SizedBox(
                                  width: 11,
                                  height: 11,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.6,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      mc.accent,
                                    ),
                                  ),
                                )
                              : Text(
                                  delayMs != null ? '$delayMs ms' : '测速',
                                  style: MerdianTheme.mono(
                                    size: 10.5,
                                    weight: FontWeight.w600,
                                    color: mc.latencyColor(delayMs),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    _NodeTagChip(
                      text: protocol,
                      fg: mc.inkSecondary,
                      bg: mc.surfaceRecessed,
                      borderColor: mc.borderSubtle,
                    ),
                    for (final feat in features) ...[
                      const SizedBox(width: 5),
                      _NodeTagChip(
                        text: feat,
                        fg: mc.accent,
                        bg: mc.accentSoft,
                        borderColor: mc.accent.withValues(alpha: 0.22),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        endpoint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: MerdianTheme.mono(
                          size: 10.5,
                          color: mc.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 节点卡片内的微型标签：统一圆角 7 的胶囊。
class _NodeTagChip extends StatelessWidget {
  const _NodeTagChip({
    required this.text,
    required this.fg,
    required this.bg,
    required this.borderColor,
  });

  final String text;
  final Color fg;
  final Color bg;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: MerdianTheme.mono(size: 10.5, color: fg),
      ),
    );
  }
}
