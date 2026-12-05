import 'package:flutter/material.dart';

import '../../core/config/dns_route_builder.dart';
import '../../core/models/app_settings.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';
import '../widgets/merdian_components.dart';
import '../widgets/route_config_editor.dart';

/// DNS 与路由的集中配置页。
///
/// 包含五个 tab：
///   1. DNS 设置   —— 总开关、最终 DNS、独立缓存、远程/直连 DNS
///   2. DNS 规则   —— 结构化规则卡片（启用 / 编辑 / 删除 / 排序 / 恢复默认）
///   3. 路由策略   —— 最终出站、自动探测出口网卡
///   4. 路由规则   —— 结构化规则卡片（启用 / 编辑 / 删除 / 排序 / 恢复默认）
///   5. 路由编辑   —— 「模板与部署」生成的配置草稿中，策略组与 route.rules 编辑
///
/// 前四个 tab 的持久化都通过 [AppController.updateSettings] 完成，本页不直接写
/// storage；「路由编辑」直接修改与「模板与部署」共享的配置草稿。
class RoutingScreen extends StatefulWidget {
  const RoutingScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<RoutingScreen> createState() => _RoutingScreenState();
}

class _RoutingScreenState extends State<RoutingScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _tabLabels = [
    'DNS 设置',
    'DNS 规则',
    '路由策略',
    '路由规则',
    '路由编辑',
  ];

  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  AppSettings get _settings => widget.controller.settings;

  Future<void> _persist(AppSettings updated) async {
    await widget.controller.updateSettings(updated, reloadCore: true);
    if (!mounted) return;
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // DNS 规则操作
  // ---------------------------------------------------------------------------

  Future<void> _addDnsRule() async {
    final rule = await _showDnsRuleDialog(
      title: '新增 DNS 规则',
      initial: DnsRule(
        id: 'dns-${DateTime.now().millisecondsSinceEpoch}',
        name: '',
        domainSuffixes: const [],
        domainKeywords: const [],
        geosite: const [],
        server: _settings.dnsFinal,
        enabled: true,
      ),
    );
    if (rule == null) return;
    final rules = List<DnsRule>.from(_settings.dnsRules)..add(rule);
    await _persist(_settings.copyWith(dnsRules: rules));
  }

  Future<void> _editDnsRule(DnsRule rule) async {
    final updated = await _showDnsRuleDialog(
      title: '编辑 DNS 规则',
      initial: rule,
    );
    if (updated == null) return;
    final rules = [
      for (final r in _settings.dnsRules) r.id == rule.id ? updated : r,
    ];
    await _persist(_settings.copyWith(dnsRules: rules));
  }

  Future<void> _toggleDnsRule(DnsRule rule, bool enabled) async {
    final rules = [
      for (final r in _settings.dnsRules)
        r.id == rule.id ? r.copyWith(enabled: enabled) : r,
    ];
    await _persist(_settings.copyWith(dnsRules: rules));
  }

  Future<void> _deleteDnsRule(DnsRule rule) async {
    final rules =
        _settings.dnsRules.where((r) => r.id != rule.id).toList(growable: false);
    await _persist(_settings.copyWith(dnsRules: rules));
  }

  Future<void> _moveDnsRule(int from, int to) async {
    final rules = List<DnsRule>.from(_settings.dnsRules);
    if (to < 0 || to >= rules.length) return;
    final item = rules.removeAt(from);
    rules.insert(to, item);
    await _persist(_settings.copyWith(dnsRules: rules));
  }

  Future<void> _restoreDefaultDnsRules() async {
    final rules = DnsRouteDefaults.dnsRules();
    await _persist(_settings.copyWith(dnsRules: rules));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已恢复默认 DNS 规则')),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 路由规则操作
  // ---------------------------------------------------------------------------

  Future<void> _addRouteRule() async {
    final rule = await _showRouteRuleDialog(
      title: '新增路由规则',
      initial: RouteRule(
        id: 'route-${DateTime.now().millisecondsSinceEpoch}',
        name: '',
        domainSuffixes: const [],
        domainKeywords: const [],
        ipCidrs: const [],
        geoip: const [],
        inboundTags: const [],
        action: RouteRuleAction.proxy,
        enabled: true,
      ),
    );
    if (rule == null) return;
    final rules = List<RouteRule>.from(_settings.routeRules)..add(rule);
    await _persist(_settings.copyWith(routeRules: rules));
  }

  Future<void> _editRouteRule(RouteRule rule) async {
    final updated = await _showRouteRuleDialog(
      title: '编辑路由规则',
      initial: rule,
    );
    if (updated == null) return;
    final rules = [
      for (final r in _settings.routeRules) r.id == rule.id ? updated : r,
    ];
    await _persist(_settings.copyWith(routeRules: rules));
  }

  Future<void> _toggleRouteRule(RouteRule rule, bool enabled) async {
    final rules = [
      for (final r in _settings.routeRules)
        r.id == rule.id ? r.copyWith(enabled: enabled) : r,
    ];
    await _persist(_settings.copyWith(routeRules: rules));
  }

  Future<void> _deleteRouteRule(RouteRule rule) async {
    final rules = _settings.routeRules
        .where((r) => r.id != rule.id)
        .toList(growable: false);
    await _persist(_settings.copyWith(routeRules: rules));
  }

  Future<void> _moveRouteRule(int from, int to) async {
    final rules = List<RouteRule>.from(_settings.routeRules);
    if (to < 0 || to >= rules.length) return;
    final item = rules.removeAt(from);
    rules.insert(to, item);
    await _persist(_settings.copyWith(routeRules: rules));
  }

  Future<void> _restoreDefaultRouteRules() async {
    final rules = DnsRouteDefaults.routeRules();
    await _persist(_settings.copyWith(routeRules: rules));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已恢复默认路由规则')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 22, 22, 0),
          child: MerdianPageHeader(
            title: 'DNS 与路由',
            subtitle: '分别配置域名解析策略与出站路由规则，未命中的流量由各自的最终出口承接',
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _SegmentedTabBar(
              controller: _tabController,
              labels: _tabLabels,
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildDnsSettingsTab(),
              _buildDnsRulesTab(),
              _buildRouteStrategyTab(),
              _buildRouteRulesTab(),
              _buildRouteEditorTab(),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: DNS 设置
  // ---------------------------------------------------------------------------

  Widget _buildDnsSettingsTab() {
    final mc = context.mc;
    final s = _settings;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        _SectionCard(
          title: '原配置的 DNS 与路由',
          children: [
            _ToggleRow(
              title: '覆盖原配置的 DNS 与路由',
              subtitle:
                  '开启后运行时配置的 DNS 与路由规则完全由本页设置生成，忽略导入配置文件中的对应部分；'
                  '关闭时在本页规则之外保留原配置自带的规则',
              value: s.overrideProfileDnsRoute,
              onChanged: (v) =>
                  _persist(s.copyWith(overrideProfileDnsRoute: v)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'DNS 解析总控',
          children: [
            _ToggleRow(
              title: '启用自定义 DNS',
              subtitle: '关闭后仅使用系统默认解析，不应用下方任何 DNS 规则',
              value: s.dnsEnabled,
              onChanged: (v) => _persist(s.copyWith(dnsEnabled: v)),
            ),
            const SizedBox(height: 10),
            _ToggleRow(
              title: '独立 DNS 缓存',
              subtitle: '为不同解析路径维护独立缓存，避免本地与远程结果相互污染',
              value: s.dnsIndependentCache,
              onChanged: (v) => _persist(s.copyWith(dnsIndependentCache: v)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: '最终 DNS 与服务器',
          children: [
            Text(
              '最终 DNS（未命中任何 DNS 规则时使用）',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: mc.inkPrimary,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _dnsFinalOrDefault(s.dnsFinal),
              decoration: const InputDecoration(labelText: '最终 DNS 出口'),
              items: _dnsFinalOptions(s.dnsFinal)
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) {
                if (v != null) _persist(s.copyWith(dnsFinal: v));
              },
            ),
            const SizedBox(height: 10),
            _ReadOnlyField(
              label: '远程代理 DNS',
              value: s.remoteDns,
            ),
            const SizedBox(height: 10),
            _ReadOnlyField(
              label: '国内直连 DNS',
              value: s.directDns,
            ),
            const SizedBox(height: 10),
            Text(
              '远程 / 直连 DNS 服务器地址在「核心设置 · DNS 解析与连通性探测」中修改。',
              style: TextStyle(fontSize: 10.5, color: mc.inkMuted),
            ),
          ],
        ),
      ],
    );
  }

  List<String> _dnsFinalOptions(String current) {
    const base = ['dns-remote', 'dns-direct', 'dns-local'];
    if (base.contains(current)) return base;
    return [current, ...base];
  }

  String _dnsFinalOrDefault(String v) =>
      v.isEmpty ? 'dns-remote' : v;

  // ---------------------------------------------------------------------------
  // Tab 2: DNS 规则
  // ---------------------------------------------------------------------------

  Widget _buildDnsRulesTab() {
    final mc = context.mc;
    final rules = _settings.dnsRules;
    final unsupported = widget.controller.unsupportedDnsRules;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        if (unsupported.isNotEmpty) ...[
          _UnsupportedRulesNotice(count: unsupported.length),
          const SizedBox(height: 12),
        ],
        _RulesToolbar(
          count: rules.length,
          onAdd: _addDnsRule,
          onRestore: _restoreDefaultDnsRules,
          addLabel: '新增 DNS 规则',
        ),
        const SizedBox(height: 12),
        if (rules.isEmpty)
          _EmptyHint(text: '尚无 DNS 规则，可新增或恢复默认规则。')
        else
          for (var i = 0; i < rules.length; i++) ...[
            _RuleCard(
              title: rules[i].name.isEmpty ? '未命名 DNS 规则' : rules[i].name,
              subtitle: _dnsRuleSummary(rules[i]),
              enabled: rules[i].enabled,
              onToggle: (v) => _toggleDnsRule(rules[i], v),
              onEdit: () => _editDnsRule(rules[i]),
              onDelete: () => _deleteDnsRule(rules[i]),
              onMoveUp: i == 0 ? null : () => _moveDnsRule(i, i - 1),
              onMoveDown:
                  i == rules.length - 1 ? null : () => _moveDnsRule(i, i + 1),
              accentColor: mc.accent,
            ),
            if (i != rules.length - 1) const SizedBox(height: 12),
          ],
      ],
    );
  }

  String _dnsRuleSummary(DnsRule r) {
    final parts = <String>[];
    if (r.domainSuffixes.isNotEmpty) {
      parts.add('域名后缀 ${r.domainSuffixes.length}');
    }
    if (r.domainKeywords.isNotEmpty) {
      parts.add('关键字 ${r.domainKeywords.length}');
    }
    if (r.geosite.isNotEmpty) {
      parts.add('geosite ${r.geosite.join(", ")}');
    }
    if (r.ipIsPrivate) parts.add('私有 IP');
    if (r.clashMode != null) parts.add('clash_mode=${r.clashMode}');
    final criteria = parts.isEmpty ? '匹配全部' : parts.join(' · ');
    return '$criteria → ${r.server}';
  }

  // ---------------------------------------------------------------------------
  // Tab 3: 路由策略
  // ---------------------------------------------------------------------------

  Widget _buildRouteStrategyTab() {
    final mc = context.mc;
    final s = _settings;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        _SectionCard(
          title: '默认出站策略',
          children: [
            Text(
              '最终出站（未命中任何路由规则时使用）',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: mc.inkPrimary,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _routeFinalOrDefault(s.routeFinal),
              decoration: const InputDecoration(labelText: '最终出站'),
              items: _routeFinalOptions(s.routeFinal)
                  .map(
                    (v) => DropdownMenuItem(
                      value: v,
                      child: Text(_routeFinalLabel(v)),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) _persist(s.copyWith(routeFinal: v));
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: '接口探测',
          children: [
            _ToggleRow(
              title: '自动探测出口网络接口',
              subtitle: '自动绑定默认网卡，避免多网卡环境下流量从错误接口发出',
              value: s.routeAutoDetectInterface,
              onChanged: (v) =>
                  _persist(s.copyWith(routeAutoDetectInterface: v)),
            ),
          ],
        ),
      ],
    );
  }

  List<String> _routeFinalOptions(String current) {
    const base = ['proxy', 'direct'];
    if (base.contains(current)) return base;
    return [current, ...base];
  }

  String _routeFinalOrDefault(String v) => v.isEmpty ? 'proxy' : v;

  String _routeFinalLabel(String v) {
    switch (v) {
      case 'proxy':
        return '代理（proxy）';
      case 'direct':
        return '直连（direct）';
      default:
        return v;
    }
  }

  // ---------------------------------------------------------------------------
  // Tab 4: 路由规则
  // ---------------------------------------------------------------------------

  Widget _buildRouteRulesTab() {
    final mc = context.mc;
    final rules = _settings.routeRules;
    final unsupported = widget.controller.unsupportedRouteRules;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        if (unsupported.isNotEmpty) ...[
          _UnsupportedRulesNotice(count: unsupported.length),
          const SizedBox(height: 12),
        ],
        _RulesToolbar(
          count: rules.length,
          onAdd: _addRouteRule,
          onRestore: _restoreDefaultRouteRules,
          addLabel: '新增路由规则',
        ),
        const SizedBox(height: 12),
        if (rules.isEmpty)
          _EmptyHint(text: '尚无路由规则，可新增或恢复默认规则。')
        else
          for (var i = 0; i < rules.length; i++) ...[
            _RuleCard(
              title: rules[i].name.isEmpty ? '未命名路由规则' : rules[i].name,
              subtitle: _routeRuleSummary(rules[i]),
              enabled: rules[i].enabled,
              onToggle: (v) => _toggleRouteRule(rules[i], v),
              onEdit: () => _editRouteRule(rules[i]),
              onDelete: () => _deleteRouteRule(rules[i]),
              onMoveUp: i == 0 ? null : () => _moveRouteRule(i, i - 1),
              onMoveDown: i == rules.length - 1
                  ? null
                  : () => _moveRouteRule(i, i + 1),
              accentColor: mc.signalUp,
            ),
            if (i != rules.length - 1) const SizedBox(height: 12),
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 5: 路由编辑（模板草稿）
  // ---------------------------------------------------------------------------

  /// 第 5 个页签编辑的是「模板与部署」共享的配置草稿，和当前运行配置无关。
  /// 只加一行说明，语义保持原样。
  Widget _buildRouteEditorTab() {
    final mc = context.mc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
          child: Text(
            '此页编辑的是「模板与部署」的配置草稿，不直接影响当前运行配置',
            style: TextStyle(fontSize: 11.5, height: 1.5, color: mc.inkMuted),
          ),
        ),
        Expanded(
          child: RouteConfigEditor(
            controller: widget.controller.templateConfig.controller,
          ),
        ),
      ],
    );
  }

  String _routeRuleSummary(RouteRule r) {
    final parts = <String>[];
    if (r.sniff) parts.add('sniff 嗅探');
    if (r.hijackDns) parts.add('hijack-dns');
    if (r.ipIsPrivate) parts.add('私有 IP');
    if (r.domainSuffixes.isNotEmpty) {
      parts.add('后缀 ${r.domainSuffixes.length}');
    }
    if (r.domainKeywords.isNotEmpty) {
      parts.add('关键字 ${r.domainKeywords.length}');
    }
    if (r.ipCidrs.isNotEmpty) parts.add('IP ${r.ipCidrs.length}');
    if (r.geoip.isNotEmpty) parts.add('geoip ${r.geoip.join(", ")}');
    if (r.inboundTags.isNotEmpty) {
      parts.add('入口 ${r.inboundTags.join(", ")}');
    }
    if (r.clashMode != null) parts.add('clash_mode=${r.clashMode}');
    final criteria = parts.isEmpty ? '匹配全部' : parts.join(' · ');
    return '$criteria → ${_routeActionLabel(r.action)}';
  }

  String _routeActionLabel(RouteRuleAction a) {
    switch (a) {
      case RouteRuleAction.proxy:
        return '代理';
      case RouteRuleAction.direct:
        return '直连';
      case RouteRuleAction.reject:
        return '拒绝';
      case RouteRuleAction.block:
        return '阻断';
    }
  }

  // ---------------------------------------------------------------------------
  // DNS 规则编辑对话框
  // ---------------------------------------------------------------------------

  Future<DnsRule?> _showDnsRuleDialog({
    required String title,
    required DnsRule initial,
  }) {
    final nameCtrl = TextEditingController(text: initial.name);
    final suffixesCtrl =
        TextEditingController(text: initial.domainSuffixes.join(', '));
    final keywordsCtrl =
        TextEditingController(text: initial.domainKeywords.join(', '));
    final geositeCtrl = TextEditingController(text: initial.geosite.join(', '));
    final serverCtrl = TextEditingController(text: initial.server);
    var action = initial.action;

    return showDialog<DnsRule>(
      context: context,
      builder: (ctx) {
        final mc = ctx.mc;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ctx.mc.inkPrimary,
                ),
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: '规则名称'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: suffixesCtrl,
                        decoration: const InputDecoration(
                          labelText: '域名后缀（逗号分隔）',
                          hintText: '.cn, baidu.com',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: keywordsCtrl,
                        decoration: const InputDecoration(
                          labelText: '域名关键字（逗号分隔）',
                          hintText: 'google, youtube',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: geositeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'geosite 分组（逗号分隔，可选）',
                          hintText: 'cn, geolocation-!cn',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: serverCtrl,
                        decoration: const InputDecoration(
                          labelText: '目标 DNS 出口',
                          hintText: 'dns-remote / dns-direct / dns-local',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '动作',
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
                          for (final a in DnsRuleAction.values)
                            ChoiceChip(
                              label: Text(
                                a.label,
                                style: const TextStyle(fontSize: 13),
                              ),
                              selected: action == a,
                              onSelected: (_) =>
                                  setDialogState(() => action = a),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '留空的条件不参与匹配；全部留空表示匹配所有域名。',
                        style: TextStyle(fontSize: 10.5, color: mc.inkMuted),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    final rule = initial.copyWith(
                      name: nameCtrl.text.trim(),
                      domainSuffixes: _splitCsv(suffixesCtrl.text),
                      domainKeywords: _splitCsv(keywordsCtrl.text),
                      geosite: _splitCsv(geositeCtrl.text),
                      server: serverCtrl.text.trim().isEmpty
                          ? initial.server
                          : serverCtrl.text.trim(),
                      action: action,
                    );
                    Navigator.of(ctx).pop(rule);
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      nameCtrl.dispose();
      suffixesCtrl.dispose();
      keywordsCtrl.dispose();
      geositeCtrl.dispose();
      serverCtrl.dispose();
    });
  }

  // ---------------------------------------------------------------------------
  // 路由规则编辑对话框
  // ---------------------------------------------------------------------------

  Future<RouteRule?> _showRouteRuleDialog({
    required String title,
    required RouteRule initial,
  }) {
    final nameCtrl = TextEditingController(text: initial.name);
    final suffixesCtrl =
        TextEditingController(text: initial.domainSuffixes.join(', '));
    final keywordsCtrl =
        TextEditingController(text: initial.domainKeywords.join(', '));
    final ipCtrl = TextEditingController(text: initial.ipCidrs.join(', '));
    final geoipCtrl = TextEditingController(text: initial.geoip.join(', '));
    final inboundCtrl = TextEditingController(text: initial.inboundTags.join(', '));
    var action = initial.action;

    return showDialog<RouteRule>(
      context: context,
      builder: (ctx) {
        final mc = ctx.mc;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ctx.mc.inkPrimary,
                ),
              ),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: '规则名称'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: suffixesCtrl,
                        decoration: const InputDecoration(
                          labelText: '域名后缀（逗号分隔）',
                          hintText: '.cn, qq.com',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: keywordsCtrl,
                        decoration: const InputDecoration(
                          labelText: '域名关键字（逗号分隔）',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: ipCtrl,
                        decoration: const InputDecoration(
                          labelText: 'IP CIDR（逗号分隔）',
                          hintText: '10.0.0.0/8, 192.168.0.0/16',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: geoipCtrl,
                        decoration: const InputDecoration(
                          labelText: 'geoip 分组（逗号分隔，可选）',
                          hintText: 'cn, private',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: inboundCtrl,
                        decoration: const InputDecoration(
                          labelText: '入站标签（逗号分隔，可选）',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '动作',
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
                          for (final a in RouteRuleAction.values)
                            ChoiceChip(
                              label: Text(
                                _routeActionLabel(a),
                                style: const TextStyle(fontSize: 13),
                              ),
                              selected: action == a,
                              onSelected: (_) =>
                                  setDialogState(() => action = a),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '留空的条件不参与匹配；全部留空表示匹配所有流量。',
                        style: TextStyle(fontSize: 10.5, color: mc.inkMuted),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    final rule = initial.copyWith(
                      name: nameCtrl.text.trim(),
                      domainSuffixes: _splitCsv(suffixesCtrl.text),
                      domainKeywords: _splitCsv(keywordsCtrl.text),
                      ipCidrs: _splitCsv(ipCtrl.text),
                      geoip: _splitCsv(geoipCtrl.text),
                      inboundTags: _splitCsv(inboundCtrl.text),
                      action: action,
                    );
                    Navigator.of(ctx).pop(rule);
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      nameCtrl.dispose();
      suffixesCtrl.dispose();
      keywordsCtrl.dispose();
      ipCtrl.dispose();
      geoipCtrl.dispose();
      inboundCtrl.dispose();
    });
  }

  List<String> _splitCsv(String raw) {
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}

// -----------------------------------------------------------------------------
// 共用小组件
// -----------------------------------------------------------------------------

/// 紧凑分段控件：与首页工具栏保持一致的圆角与密度，仅做视觉分页。
class _SegmentedTabBar extends StatefulWidget {
  const _SegmentedTabBar({required this.controller, required this.labels});

  final TabController controller;
  final List<String> labels;

  @override
  State<_SegmentedTabBar> createState() => _SegmentedTabBarState();
}

class _SegmentedTabBarState extends State<_SegmentedTabBar> {
  int? _hovered;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: mc.border),
      ),
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final active = widget.controller.index;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 3),
                _tab(mc, i, i == active),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _tab(MerdianColors mc, int index, bool selected) {
    final hovered = _hovered == index;
    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = index),
        onExit: (_) {
          if (_hovered == index) setState(() => _hovered = null);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.controller.animateTo(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? mc.surface
                  : hovered
                      ? mc.surfaceHover
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: selected ? mc.border : Colors.transparent,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: mc.cardShadow,
                        blurRadius: 5,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              widget.labels[index],
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected || hovered ? mc.inkPrimary : mc.inkSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return MerdianCard(
      radius: 12,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MerdianSectionHeader(title: title),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

/// 统一设置行：左侧标题与说明，右侧开关对齐到卡片右缘。
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: mc.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Switch.adaptive(
          value: value,
          activeTrackColor: mc.accent,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: mc.inkSecondary,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: mc.surfaceRecessed,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: mc.border),
          ),
          child: Text(
            value.isEmpty ? '—' : value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MerdianTheme.mono(size: 12, color: mc.inkPrimary),
          ),
        ),
      ],
    );
  }
}

class _RulesToolbar extends StatelessWidget {
  const _RulesToolbar({
    required this.count,
    required this.onAdd,
    required this.onRestore,
    required this.addLabel,
  });

  final int count;
  final VoidCallback onAdd;
  final VoidCallback onRestore;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        MerdianPill(
          icon: Icons.format_list_bulleted_rounded,
          text: '共 $count 条规则',
          fg: mc.inkSecondary,
          mono: false,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: onRestore,
              icon: const Icon(Icons.restore_rounded, size: 15),
              label: const Text('恢复默认', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 32),
              ),
            ),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(addLabel, style: const TextStyle(fontSize: 13)),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 32),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 配置文件自带、但界面无法编辑的规则提示。
///
/// 这些规则运行时仍然按原配置生效（不会因为界面上看不到就消失），
/// 所以必须显式告诉用户，避免「界面上没有 = 不生效」的误解。
class _UnsupportedRulesNotice extends StatelessWidget {
  const _UnsupportedRulesNotice({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: mc.warningSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mc.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 15, color: mc.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '有 $count 条配置文件自带的规则无法在界面中编辑，运行时仍按原配置生效',
              style: TextStyle(fontSize: 11.5, height: 1.5, color: mc.inkSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return MerdianCard(
      radius: 12,
      padding: const EdgeInsets.all(16),
      child: MerdianEmptyState(
        icon: Icons.alt_route_rounded,
        title: text,
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.accentColor,
  });

  final String title;
  final String subtitle;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final parts = subtitle.split(' → ');
    final criteria = parts.first;
    final target = parts.length > 1 ? parts.sublist(1).join(' → ') : null;

    final tint = enabled ? accentColor : mc.inkMuted;
    return MerdianCard(
      radius: 12,
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: enabled
                  ? accentColor.withValues(alpha: 0.12)
                  : mc.surfaceRecessed,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: enabled
                    ? accentColor.withValues(alpha: 0.26)
                    : mc.borderSubtle,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.alt_route_rounded, size: 16, color: tint),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: enabled ? mc.inkPrimary : mc.inkSecondary,
                        ),
                      ),
                    ),
                    if (target != null) ...[
                      const SizedBox(width: 8),
                      MerdianPill(
                        text: target,
                        fg: tint,
                        bg: enabled
                            ? accentColor.withValues(alpha: 0.12)
                            : mc.surfaceRecessed,
                        borderColor: enabled
                            ? accentColor.withValues(alpha: 0.3)
                            : mc.borderSubtle,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  criteria,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MerdianTheme.mono(
                    size: 11.5,
                    color: enabled ? mc.inkSecondary : mc.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: enabled,
            activeTrackColor: accentColor,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: onToggle,
          ),
          const SizedBox(width: 6),
          _RuleIconButton(
            tooltip: '上移',
            icon: Icons.keyboard_arrow_up_rounded,
            onPressed: onMoveUp,
          ),
          _RuleIconButton(
            tooltip: '下移',
            icon: Icons.keyboard_arrow_down_rounded,
            onPressed: onMoveDown,
          ),
          const SizedBox(width: 5),
          Container(width: 1, height: 15, color: mc.borderSubtle),
          const SizedBox(width: 3),
          _RuleIconButton(
            tooltip: '编辑',
            icon: Icons.edit_outlined,
            onPressed: onEdit,
          ),
          _RuleIconButton(
            tooltip: '删除',
            icon: Icons.delete_outline_rounded,
            onPressed: onDelete,
            tone: mc.danger,
          ),
        ],
      ),
    );
  }
}

/// 规则卡片行内操作按钮：统一尺寸、悬停底色与点击手势。
class _RuleIconButton extends StatefulWidget {
  const _RuleIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.tone,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? tone;

  @override
  State<_RuleIconButton> createState() => _RuleIconButtonState();
}

class _RuleIconButtonState extends State<_RuleIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final enabled = widget.onPressed != null;
    final baseColor = widget.tone ?? mc.inkSecondary;
    final color = enabled
        ? (_hovered ? (widget.tone ?? mc.inkPrimary) : baseColor)
        : mc.inkMuted.withValues(alpha: 0.4);

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: enabled && _hovered
                  ? (widget.tone ?? mc.inkSecondary).withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}
