import 'package:flutter/material.dart';

import '../../core/config/dns_route_builder.dart';
import '../../core/models/app_settings.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';

/// DNS 与路由的集中配置页。
///
/// 包含四个 tab：
///   1. DNS 设置   —— 总开关、最终 DNS、独立缓存、远程/直连 DNS
///   2. DNS 规则   —— 结构化规则卡片（启用 / 编辑 / 删除 / 排序 / 恢复默认）
///   3. 路由策略   —— 最终出站、自动探测出口网卡
///   4. 路由规则   —— 结构化规则卡片（启用 / 编辑 / 删除 / 排序 / 恢复默认）
///
/// 所有持久化都通过 [AppController.updateSettings] 完成；本页不直接写 storage。
class RoutingScreen extends StatefulWidget {
  const RoutingScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<RoutingScreen> createState() => _RoutingScreenState();
}

class _RoutingScreenState extends State<RoutingScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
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
    final mc = context.mc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DNS 与路由',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: mc.inkPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '分别配置域名解析策略与出站路由规则，未命中的流量由各自的最终出口承接',
                style: TextStyle(fontSize: 12.5, color: mc.inkSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: mc.surfaceRecessed,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: mc.border),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: mc.surface,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: mc.border),
            ),
            labelColor: mc.inkPrimary,
            unselectedLabelColor: mc.inkSecondary,
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: const TextStyle(fontSize: 13),
            padding: const EdgeInsets.all(4),
            tabs: const [
              Tab(text: 'DNS 设置'),
              Tab(text: 'DNS 规则'),
              Tab(text: '路由策略'),
              Tab(text: '路由规则'),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildDnsSettingsTab(),
              _buildDnsRulesTab(),
              _buildRouteStrategyTab(),
              _buildRouteRulesTab(),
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
          title: 'DNS 解析总控',
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('启用自定义 DNS', style: TextStyle(fontSize: 13.5)),
              subtitle: Text(
                '关闭后仅使用系统默认解析，不应用下方任何 DNS 规则',
                style: TextStyle(fontSize: 12, color: mc.inkSecondary),
              ),
              value: s.dnsEnabled,
              onChanged: (v) =>
                  _persist(s.copyWith(dnsEnabled: v)),
            ),
            Divider(height: 4, color: mc.border),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('独立 DNS 缓存', style: TextStyle(fontSize: 13.5)),
              subtitle: Text(
                '为不同解析路径维护独立缓存，避免本地与远程结果相互污染',
                style: TextStyle(fontSize: 12, color: mc.inkSecondary),
              ),
              value: s.dnsIndependentCache,
              onChanged: (v) =>
                  _persist(s.copyWith(dnsIndependentCache: v)),
            ),
          ],
        ),
        const SizedBox(height: 16),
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
            const SizedBox(height: 8),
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
            const SizedBox(height: 14),
            _ReadOnlyField(
              label: '远程代理 DNS',
              value: s.remoteDns,
            ),
            const SizedBox(height: 10),
            _ReadOnlyField(
              label: '国内直连 DNS',
              value: s.directDns,
            ),
            const SizedBox(height: 8),
            Text(
              '远程 / 直连 DNS 服务器地址在「核心设置 · DNS 解析与连通性探测」中修改。',
              style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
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
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        _RulesToolbar(
          count: rules.length,
          onAdd: _addDnsRule,
          onRestore: _restoreDefaultDnsRules,
          addLabel: '新增 DNS 规则',
        ),
        const SizedBox(height: 14),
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
            const SizedBox(height: 10),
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
            const SizedBox(height: 8),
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
        const SizedBox(height: 16),
        _SectionCard(
          title: '接口探测',
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                '自动探测出口网络接口',
                style: TextStyle(fontSize: 13.5),
              ),
              subtitle: Text(
                '自动绑定默认网卡，避免多网卡环境下流量从错误接口发出',
                style: TextStyle(fontSize: 12, color: mc.inkSecondary),
              ),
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
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        _RulesToolbar(
          count: rules.length,
          onAdd: _addRouteRule,
          onRestore: _restoreDefaultRouteRules,
          addLabel: '新增路由规则',
        ),
        const SizedBox(height: 14),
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
            const SizedBox(height: 10),
          ],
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
              title: Text(title, style: const TextStyle(fontSize: 15)),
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
                                style: const TextStyle(fontSize: 12.5),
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
                        style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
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
              title: Text(title, style: const TextStyle(fontSize: 15)),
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
                                style: const TextStyle(fontSize: 12.5),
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
                        style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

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
        Text(label, style: TextStyle(fontSize: 12, color: mc.inkSecondary)),
        const SizedBox(height: 3),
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
    return Row(
      children: [
        Text(
          '共 $count 条规则',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: mc.inkSecondary,
          ),
        ),
        const Spacer(),
        OutlinedButton.icon(
          onPressed: onRestore,
          icon: const Icon(Icons.restore_rounded, size: 16),
          label: const Text('恢复默认'),
        ),
        const SizedBox(width: 10),
        FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded, size: 17),
          label: Text(addLabel),
        ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 18),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: mc.border),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: mc.inkMuted),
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
    return Container(
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: mc.border),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          Switch.adaptive(
            value: enabled,
            activeTrackColor: accentColor,
            onChanged: onToggle,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: MerdianTheme.mono(
                    size: 11.5,
                    color: mc.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '上移',
            visualDensity: VisualDensity.compact,
            onPressed: onMoveUp,
            icon: Icon(
              Icons.keyboard_arrow_up_rounded,
              size: 19,
              color: onMoveUp == null ? mc.inkMuted.withValues(alpha: 0.4) : mc.inkSecondary,
            ),
          ),
          IconButton(
            tooltip: '下移',
            visualDensity: VisualDensity.compact,
            onPressed: onMoveDown,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 19,
              color: onMoveDown == null
                  ? mc.inkMuted.withValues(alpha: 0.4)
                  : mc.inkSecondary,
            ),
          ),
          IconButton(
            tooltip: '编辑',
            visualDensity: VisualDensity.compact,
            onPressed: onEdit,
            icon: Icon(Icons.edit_outlined, size: 18, color: mc.inkSecondary),
          ),
          IconButton(
            tooltip: '删除',
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline_rounded, size: 18, color: mc.danger),
          ),
        ],
      ),
    );
  }
}
