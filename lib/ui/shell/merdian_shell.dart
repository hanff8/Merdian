import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/models/telemetry_snapshot.dart';
import '../../state/app_controller.dart';
import '../screens/connections_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/logs_screen.dart';
import '../screens/nodes_screen.dart';
import '../screens/profiles_screen.dart';
import '../screens/routing_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/substore_screen.dart';
import '../screens/template_deploy_screen.dart';
import '../theme/merdian_theme.dart';
import 'app_title_bar.dart';

class MerdianShell extends StatefulWidget {
  const MerdianShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MerdianShell> createState() => _MerdianShellState();
}

class _MerdianShellState extends State<MerdianShell> {
  int _selectedIndex = 0;

  Widget _buildActivePage() {
    final ctrl = widget.controller;
    return switch (_selectedIndex) {
      0 => DashboardScreen(
          controller: ctrl,
          onOpenNodes: () => setState(() => _selectedIndex = 1),
          onOpenProfiles: () => setState(() => _selectedIndex = 2),
        ),
      1 => NodesScreen(controller: ctrl),
      2 => ProfilesScreen(controller: ctrl),
      3 => ConnectionsScreen(controller: ctrl),
      4 => LogsScreen(controller: ctrl),
      5 => RoutingScreen(controller: ctrl),
      6 => SettingsScreen(controller: ctrl),
      7 => TemplateDeployScreen(controller: ctrl),
      8 => SubStoreScreen(controller: ctrl),
      _ => DashboardScreen(
          controller: ctrl,
          onOpenNodes: () => setState(() => _selectedIndex = 1),
          onOpenProfiles: () => setState(() => _selectedIndex = 2),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ctrl = widget.controller;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 820;

        if (isDesktop) {
          return DragToResizeArea(
            child: Column(
              children: [
                const AppTitleBar(title: 'Merdian'),
                Expanded(
                  child: Scaffold(
            backgroundColor: mc.canvas,
            body: Row(
              children: [
                _DesktopSidebar(
                  controller: ctrl,
                  selectedIndex: _selectedIndex,
                  onSelect: (idx) => setState(() => _selectedIndex = idx),
                ),
                VerticalDivider(width: 1, thickness: 1, color: mc.border),
                Expanded(
                  child: Column(
                    children: [
                      if (!kIsWeb && Platform.isMacOS)
                        const SizedBox(height: 10),
                      Expanded(child: _buildActivePage()),
                    ],
                  ),
                ),
              ],
                  ),
                ),
                ),
              ],
            ),
          );
        }

        // Mobile / Compact Adaptive Layout
        final navIndex = _selectedIndex == 7
            ? 6
            : (_selectedIndex > 5 ? 0 : _selectedIndex);
        // 移动端无 Sub-Store destination（index 8），归 0 避免越界。
        return Scaffold(
          backgroundColor: mc.canvas,
          appBar: AppBar(
            backgroundColor: mc.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 16,
            title: Row(
              children: [
                _BrandMarkIcon(color: mc.accent),
                const SizedBox(width: 9),
                Text(
                  'Merdian',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: ctrl.isConnected
                        ? mc.signalUpSoft
                        : mc.surfaceRecessed,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    ctrl.lifecycleState.label,
                    style: MerdianTheme.mono(
                      size: 10.5,
                      weight: FontWeight.w600,
                      color: ctrl.isConnected ? mc.signalUp : mc.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: '切换亮暗主题',
                onPressed: ctrl.toggleDarkMode,
                icon: Icon(
                  ctrl.settings.darkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  size: 19,
                ),
              ),
              IconButton(
                tooltip: '核心设置',
                onPressed: () => setState(() => _selectedIndex = 6),
                icon: Icon(
                  Icons.settings_outlined,
                  size: 19,
                  color: _selectedIndex == 6 ? mc.accent : mc.inkSecondary,
                ),
              ),
              const SizedBox(width: 6),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: mc.border),
            ),
          ),
          body: _buildActivePage(),
          bottomNavigationBar: NavigationBar(
            selectedIndex: navIndex,
            backgroundColor: mc.surface,
            indicatorColor: mc.accentSoft,
            height: 64,
            onDestinationSelected: (idx) =>
                setState(() => _selectedIndex = idx == 6 ? 7 : idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.tune_rounded),
                label: '控制台',
              ),
              NavigationDestination(
                icon: Icon(Icons.hub_outlined),
                label: '节点',
              ),
              NavigationDestination(
                icon: Icon(Icons.layers_outlined),
                label: '订阅',
              ),
              NavigationDestination(
                icon: Icon(Icons.swap_horiz_rounded),
                label: '连接',
              ),
              NavigationDestination(
                icon: Icon(Icons.terminal_rounded),
                label: '日志',
              ),
              NavigationDestination(
                icon: Icon(Icons.alt_route_rounded),
                label: '路由',
              ),
              NavigationDestination(
                icon: Icon(Icons.cloud_upload_outlined),
                label: '模板与部署',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.controller,
    required this.selectedIndex,
    required this.onSelect,
  });

  final AppController controller;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final topInset = (!kIsWeb && Platform.isMacOS) ? 34.0 : 18.0;

    final items = <(IconData, String, String?)>[
      (Icons.tune_rounded, '控制台', null),
      (
        Icons.hub_outlined,
        '节点矩阵',
        '${controller.activeNodes.length}',
      ),
      (
        Icons.layers_outlined,
        '订阅与配置',
        '${controller.profiles.length}',
      ),
      (
        Icons.swap_horiz_rounded,
        '实时连接',
        controller.connections.isNotEmpty
            ? '${controller.connections.length}'
            : null,
      ),
      (Icons.terminal_rounded, '内核日志', null),
      (Icons.alt_route_rounded, '路由与 DNS', null),
      (Icons.settings_outlined, '核心设置', null),
      (Icons.cloud_upload_outlined, '模板与部署', null),
      (Icons.dns_outlined, 'Sub-Store', null),
    ];

    return Container(
      width: 224,
      color: mc.sidebarBg,
      padding: EdgeInsets.fromLTRB(12, topInset, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                _BrandMarkIcon(color: mc.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Merdian',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: mc.inkPrimary,
                        ),
                      ),
                      Text(
                        'sing-box 网络终端',
                        style: TextStyle(fontSize: 11, color: mc.inkMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: controller.settings.darkMode ? '切换浅色主题' : '切换暗色主题',
                  visualDensity: VisualDensity.compact,
                  onPressed: controller.toggleDarkMode,
                  icon: Icon(
                    controller.settings.darkMode
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 17,
                    color: mc.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < items.length; i++) ...[
            _SidebarNavButton(
              icon: items[i].$1,
              label: items[i].$2,
              badge: items[i].$3,
              selected: selectedIndex == i,
              onTap: () => onSelect(i),
            ),
            const SizedBox(height: 4),
          ],
          const Spacer(),
          // Bottom Live Telemetry Status Dock
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: mc.surface,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: mc.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: controller.isConnected
                            ? mc.signalUp
                            : mc.inkMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        controller.lifecycleState.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: mc.inkPrimary,
                        ),
                      ),
                    ),
                    Text(
                      ':${controller.settings.mixedPort}',
                      style: MerdianTheme.mono(
                        size: 11,
                        color: mc.inkMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '↓ ${formatBytes(controller.currentDownBps, perSecond: true)}',
                      style: MerdianTheme.mono(
                        size: 11,
                        color: mc.accent,
                      ),
                    ),
                    Text(
                      '↑ ${formatBytes(controller.currentUpBps, perSecond: true)}',
                      style: MerdianTheme.mono(
                        size: 11,
                        color: mc.signalUp,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavButton extends StatelessWidget {
  const _SidebarNavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Material(
      color: selected ? mc.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? mc.border : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? mc.accent : mc.inkSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? mc.inkPrimary : mc.inkSecondary,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? mc.accentSoft : mc.surfaceRecessed,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    badge!,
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

class _BrandMarkIcon extends StatelessWidget {
  const _BrandMarkIcon({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.alt_route_rounded,
        size: 17,
        color: Colors.white,
      ),
    );
  }
}
