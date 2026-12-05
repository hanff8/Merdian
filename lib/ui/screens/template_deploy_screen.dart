import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/route_editor.dart';
import '../../core/config/subscribe_template.dart';
import '../../core/config/template_fetcher.dart';
import '../../core/config/subscribe_template_synthesizer.dart';
import '../../core/deploy/openwrt_deployer.dart';
import '../../core/models/deploy_settings.dart';
import '../../core/models/profile_entry.dart';
import '../../core/models/proxy_node.dart';
import '../../core/storage/storage_service.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';
import '../widgets/merdian_components.dart';

/// 订阅模板生成与 OpenWrt 部署界面。
///
/// 模板与部署配置均通过 [StorageService] 持久化到本机应用数据目录；
/// 本页不改动全局核心状态，仅读取 [AppController] 的当前配置与设置。
class TemplateDeployScreen extends StatefulWidget {
  const TemplateDeployScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<TemplateDeployScreen> createState() => _TemplateDeployScreenState();
}

class _TemplateDeployScreenState extends State<TemplateDeployScreen> {
  // 复用 controller 的存储实例，避免测试环境读到真实用户目录。
  StorageService get _storage => widget.controller.storage;

  /// 与「路由与 DNS · 路由编辑」共用的配置草稿。
  TextEditingController get _jsonController =>
      widget.controller.templateConfig.controller;
  final TextEditingController _hostController =
      TextEditingController(text: '192.168.31.1');
  final TextEditingController _userController =
      TextEditingController(text: 'root');
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _portController =
      TextEditingController(text: '22');
  final TextEditingController _pathController =
      TextEditingController(text: '/etc/sing-box/config.json');
  final TextEditingController _serviceController =
      TextEditingController(text: 'sing-box');

  List<SubscribeTemplate> _templates = const [];
  String? _selectedTemplateId;
  int _nodeCount = 0;
  List<String> _groupTags = const [];
  List<String> _warnings = const [];
  int _timeoutSeconds = 30;
  int _selectedTab = 0;

  bool _loadingTemplates = true;
  bool _generating = false;
  bool _deploying = false;
  bool _copied = false;
  Timer? _copyResetTimer;
  _DeployOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _copyResetTimer?.cancel();
    _hostController.dispose();
    _userController.dispose();
    _passwordController.dispose();
    _portController.dispose();
    _pathController.dispose();
    _serviceController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    try {
      final templates = await _storage.loadTemplates();
      final settings = await _storage.loadDeploySettings();
      if (!mounted) return;
      _templates = templates;
      final draft = widget.controller.templateConfig;
      final draftTemplateId = draft.selectedTemplateId;
      final hasDraft = draft.hasConfig;
      _selectedTemplateId = hasDraft &&
              templates.any((template) => template.id == draftTemplateId)
          ? draftTemplateId
          : (templates.isNotEmpty ? templates.first.id : null);
      // 进入页面即渲染一次预览，用户不用先点「生成配置」；
      // 但已有草稿（可能已在路由页编辑过）时不覆盖，并恢复上次的生成摘要。
      if (hasDraft) {
        _nodeCount = draft.nodeCount;
        _groupTags = draft.groupTags;
        _warnings = draft.warnings;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _generateConfig(silent: true);
        });
      }
      _hostController.text = settings.host;
      _userController.text = settings.user;
      _passwordController.text = settings.password;
      _portController.text = settings.port.toString();
      _pathController.text = settings.remoteConfigPath;
      _serviceController.text = settings.serviceName;
      _timeoutSeconds = settings.timeoutSeconds;
      setState(() => _loadingTemplates = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingTemplates = false);
      _showError('加载本机模板或部署设置失败：$e');
    }
  }

  /// 按订阅前缀把当前节点整理为模板合成器需要的分组映射。
  Map<String, List<ProxyNode>> _buildGroups(ProfileEntry profile) {
    final groups = <String, List<ProxyNode>>{};
    for (final node in profile.nodes) {
      final config = node.outboundConfig;
      final prefix = config['subscription_prefix'] ??
          config['group_prefix'] ??
          config['prefix'] ??
          config['节点前缀'];
      var key = prefix is String && prefix.trim().isNotEmpty
          ? prefix.trim()
          : '默认分组';
      if (prefix == null) {
        final parts = node.tag.split('|');
        if (parts.length > 1 && parts.first.trim().isNotEmpty) {
          key = parts.first.trim();
        }
      }
      groups.putIfAbsent(key, () => <ProxyNode>[]).add(node);
    }
    return groups;
  }

  SubscribeTemplate? _selectedTemplate() {
    for (final template in _templates) {
      if (template.id == _selectedTemplateId) return template;
    }
    return _templates.isEmpty ? null : _templates.first;
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _showInfo(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// 生成配置。[silent] 为 true 时不弹成功提示，用于自动预览。
  Future<void> _generateConfig({bool silent = false}) async {
    final template = _selectedTemplate();
    if (template == null) {
      _showError('请先导入或选择一个模板');
      return;
    }
    final profile = widget.controller.activeProfile;
    if (profile == null) {
      _showError('请先在「订阅」页选择配置文件');
      return;
    }
    setState(() => _generating = true);
    try {
      final result = SubscribeTemplateSynthesizer().synthesize(
        template: template,
        profile: profile,
        settings: widget.controller.settings,
        groups: _buildGroups(profile),
      );
      _jsonController.text = result.configJson;
      final draft = widget.controller.templateConfig;
      draft.selectedTemplateId = template.id;
      draft.nodeCount = result.nodeCount;
      draft.groupTags = List<String>.from(result.groupTags);
      draft.warnings = List<String>.from(result.warnings);
      if (!mounted) return;
      setState(() {
        _nodeCount = result.nodeCount;
        _groupTags = List<String>.from(result.groupTags);
        _warnings = List<String>.from(result.warnings);
        _copied = false;
      });
      if (!silent) _showInfo('配置已生成');
    } catch (e) {
      _showError('生成配置失败：$e');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  void _markCopied() {
    if (!mounted) return;
    setState(() => _copied = true);
    _copyResetTimer?.cancel();
    _copyResetTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _copyJson() async {
    final text = _jsonController.text;
    if (text.trim().isEmpty) {
      _showError('当前没有可复制的配置 JSON');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _markCopied();
    _showInfo('配置 JSON 已复制');
  }

  void _formatJson() {
    final raw = _jsonController.text.trim();
    if (raw.isEmpty) {
      _showError('当前没有可格式化的配置 JSON');
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      _jsonController.text = const JsonEncoder.withIndent('  ').convert(decoded);
      _showInfo('配置已格式化');
    } catch (e) {
      _showError('JSON 格式无效：$e');
    }
  }

  Future<void> _previewConfig() async {
    final raw = _jsonController.text;
    if (raw.trim().isEmpty) {
      _showError('请先在模板页生成配置');
      return;
    }
    String formatted;
    try {
      formatted = const JsonEncoder.withIndent('  ').convert(jsonDecode(raw));
    } catch (_) {
      formatted = raw;
    }
    final host = _hostController.text.trim();
    final port = _portController.text.trim();
    final target = port.isEmpty ? host : '$host:$port';
    final byteLength = utf8.encode(formatted).length;
    await showDialog<void>(
      context: context,
      builder: (context) => _PreviewDialog(
        configText: formatted,
        target: target,
        remoteConfigPath: _pathController.text.trim(),
        serviceName: _serviceController.text.trim(),
        byteLength: byteLength,
      ),
    );
  }

  void _clearJson() {
    setState(() {
      widget.controller.templateConfig.reset();
      _nodeCount = 0;
      _groupTags = const [];
      _warnings = const [];
      _copied = false;
    });
  }

  Future<void> _importTemplate() async {
    final input = TextEditingController();
    try {
      final payload = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('导入模板 JSON'),
            content: SizedBox(
              width: double.maxFinite,
              child: TextField(
                controller: input,
                minLines: 8,
                maxLines: 12,
                style: MerdianTheme.mono(size: 12),
                decoration: const InputDecoration(
                  labelText: '模板 JSON',
                  hintText: '粘贴模板对象或 sing-box 配置 JSON',
                  alignLabelWithHint: true,
                ),
              ),
            ),
            actions: [
              _ConsoleButton(
                label: '取消',
                icon: Icons.close_outlined,
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
              _ConsoleButton(
                label: '保存',
                icon: Icons.check_outlined,
                filled: true,
                onPressed: () => Navigator.of(dialogContext).pop(input.text),
              ),
            ],
          );
        },
      );
      if (payload == null || payload.trim().isEmpty) return;
      final decoded = jsonDecode(payload);
      if (decoded is! Map) {
        throw const FormatException('模板 JSON 根节点必须是对象');
      }
      final map = Map<String, dynamic>.from(decoded);
      final configRaw = map['configJson'];
      final configJson = configRaw is String
          ? configRaw
          : const JsonEncoder.withIndent('  ').convert(configRaw ?? map);
      final name = (map['name'] as String?)?.trim();
      final template = SubscribeTemplate(
        id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
        name: (name == null || name.isEmpty)
            ? '自定义模板 ${_templates.length + 1}'
            : name,
        description: (map['description'] as String?) ?? '用户导入的自定义模板',
        configJson: configJson,
        isBuiltIn: false,
      );
      final updated = <SubscribeTemplate>[
        ..._templates.where((item) => item.id != template.id),
        template,
      ];
      await _storage.saveTemplates(updated);
      if (!mounted) return;
      setState(() {
        _templates = updated;
        _selectedTemplateId = template.id;
      });
      _showInfo('模板已导入并设为当前模板');
    } on FormatException catch (e) {
      _showError('模板 JSON 格式错误：$e');
    } catch (e) {
      _showError('导入模板失败：$e');
    } finally {
      input.dispose();
    }
  }

  /// 从远程 URL 拉取模板并保存为自定义模板。
  Future<void> _importTemplateFromUrl() async {
    final input = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('从 URL 导入模板'),
          content: SizedBox(
            width: double.maxFinite,
            child: TextField(
              controller: input,
              autofocus: true,
              style: MerdianTheme.mono(size: 12),
              decoration: const InputDecoration(
                labelText: '模板 URL',
                hintText: 'https://example.com/template.json',
                alignLabelWithHint: true,
              ),
            ),
          ),
          actions: [
            _ConsoleButton(
              label: '取消',
              icon: Icons.close_outlined,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            _ConsoleButton(
              label: '拉取',
              icon: Icons.cloud_download_outlined,
              filled: true,
              onPressed: () {
                final text = input.text.trim();
                Navigator.of(dialogContext).pop(text.isEmpty ? null : text);
              },
            ),
          ],
        );
      },
    );
    input.dispose();
    if (url == null || url.trim().isEmpty) return;

    _showInfo('正在从 URL 拉取模板…');
    try {
      final result = await TemplateFetcher().fetchTemplate(url);
      final template = SubscribeTemplate(
        id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
        name: result.name.isEmpty
            ? '自定义模板 ${_templates.length + 1}'
            : result.name,
        description: result.description,
        configJson: result.configJson,
        isBuiltIn: false,
      );
      final updated = <SubscribeTemplate>[
        ..._templates.where((item) => item.id != template.id),
        template,
      ];
      await _storage.saveTemplates(updated);
      if (!mounted) return;
      setState(() {
        _templates = updated;
        _selectedTemplateId = template.id;
      });
      _showInfo('远程模板已导入并设为当前模板');
    } on TemplateFetchException catch (e) {
      _showError(e.isNetwork ? '网络错误：${e.message}' : '模板格式错误：${e.message}');
    } catch (e) {
      _showError('从 URL 导入模板失败：$e');
    }
  }

  OpenWrtDeploySettings? _readDeploySettings() {
    final port = int.tryParse(_portController.text.trim());
    if (port == null || port <= 0 || port > 65535) {
      _showError('SSH 端口必须是 1 到 65535 之间的数字');
      return null;
    }
    return OpenWrtDeploySettings.fromJson(<String, dynamic>{
      'host': _hostController.text.trim(),
      'user': _userController.text.trim(),
      'password': _passwordController.text,
      'port': port,
      'remoteConfigPath': _pathController.text.trim(),
      'serviceName': _serviceController.text.trim(),
      'timeoutSeconds': _timeoutSeconds,
    });
  }

  Future<void> _saveDeploySettingsOnly() async {
    final settings = _readDeploySettings();
    if (settings == null) return;
    try {
      await _storage.saveDeploySettings(settings);
      _showInfo('部署设置已仅保存在本机');
    } catch (e) {
      _showError('保存部署设置失败：$e');
    }
  }

  String _redactOutput(String value) {
    final secret = _passwordController.text;
    if (secret.isEmpty) return value;
    return value.replaceAll(secret, '[已隐藏]');
  }

  void _recordOutcome(String label, DeployResult result) {
    if (!mounted) return;
    setState(() {
      _outcome = _DeployOutcome(
        label: label,
        success: result.success,
        exitCode: result.exitCode,
        stdout: _redactOutput(result.stdout),
        stderr: _redactOutput(result.stderr),
      );
    });
  }

  void _recordException(String label, Object error) {
    if (!mounted) return;
    setState(() {
      _outcome = _DeployOutcome(
        label: label,
        success: false,
        exitCode: null,
        stdout: '',
        stderr: _redactOutput(error.toString()),
      );
    });
  }

  Future<void> _runDeploy({
    required String label,
    required Future<DeployResult> Function(OpenWrtDeployer deployer) action,
    bool confirm = false,
  }) async {
    if (confirm) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('确认$label？'),
          content: const Text('这将影响 OpenWrt 设备上的 sing-box 服务状态。'),
          actions: [
            _ConsoleButton(
              label: '取消',
              icon: Icons.close_outlined,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            _ConsoleButton(
              label: '确认',
              icon: Icons.check_outlined,
              filled: true,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    final settings = _readDeploySettings();
    if (settings == null) return;
    setState(() => _deploying = true);
    try {
      await _storage.saveDeploySettings(settings);
      final deployer = OpenWrtDeployer(settings: settings, runner: null);
      final result = await action(deployer);
      if (!mounted) return;
      _recordOutcome(label, result);
    } catch (e) {
      _showError('$label 失败：$e');
      _recordException(label, e);
    } finally {
      if (mounted) setState(() => _deploying = false);
    }
  }

  void _runWithConfig({
    required String label,
    required Future<DeployResult> Function(
      OpenWrtDeployer deployer,
      String configJson,
    )
    action,
  }) {
    final configJson = _jsonController.text;
    if (configJson.trim().isEmpty) {
      _showError('请先在模板页生成配置 JSON');
      return;
    }
    _runDeploy(
      label: label,
      action: (deployer) => action(deployer, configJson),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 22, 22, 0),
          child: MerdianPageHeader(
            title: '模板与部署',
            subtitle: '选模板生成配置，再推送到 OpenWrt 设备',
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _TabStrip(
              labels: const <String>['模板生成', 'OpenWrt 部署', '路由编辑'],
              selectedIndex: _selectedTab,
              onSelect: (index) => setState(() => _selectedTab = index),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: IndexedStack(
            index: _selectedTab,
            children: [
              _TemplateTab(
                loading: _loadingTemplates,
                generating: _generating,
                copied: _copied,
                templates: _templates,
                selectedTemplateId: _selectedTemplateId,
                selectedTemplate: _selectedTemplate(),
                nodeCount: _nodeCount,
                groupTags: _groupTags,
                warnings: _warnings,
                jsonController: _jsonController,
                onSelectTemplate: (value) {
                  setState(() => _selectedTemplateId = value);
                  // 切模板立即刷新预览，不必再点生成。
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _generateConfig(silent: true);
                  });
                },
                onGenerate: _generateConfig,
                onImport: _importTemplate,
                onImportFromUrl: _importTemplateFromUrl,
                onCopyJson: _copyJson,
                onFormatJson: _formatJson,
                onClearJson: _clearJson,
              ),
              _DeployTab(
                hostController: _hostController,
                portController: _portController,
                userController: _userController,
                passwordController: _passwordController,
                pathController: _pathController,
                serviceController: _serviceController,
                enabled: !_deploying,
                deploying: _deploying,
                outcome: _outcome,
                onSaveSettings: _saveDeploySettingsOnly,
                onTestConnection: () => _runDeploy(
                  label: '测试连接',
                  action: (deployer) => deployer.checkConnection(),
                ),
                onPushAndStart: () => _runWithConfig(
                  label: '推送并启动',
                  action: (deployer, config) =>
                      deployer.deployAndStart(config),
                ),
                onPushConfig: () => _runWithConfig(
                  label: '推送配置',
                  action: (deployer, config) => deployer.pushConfig(config),
                ),
                onPreview: _previewConfig,
                onStart: () => _runDeploy(
                  label: '启动服务',
                  action: (deployer) => deployer.controlService('start'),
                ),
                onStop: () => _runDeploy(
                  label: '停止服务',
                  confirm: true,
                  action: (deployer) => deployer.controlService('stop'),
                ),
                onRestart: () => _runDeploy(
                  label: '重启服务',
                  confirm: true,
                  action: (deployer) => deployer.controlService('restart'),
                ),
                onStatus: () => _runDeploy(
                  label: '查询状态',
                  action: (deployer) => deployer.serviceStatus(),
                ),
              ),
              _RouteTab(jsonController: _jsonController),
            ],
          ),
        ),
      ],
    );
  }
}

class _DeployOutcome {
  const _DeployOutcome({
    required this.label,
    required this.success,
    this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final String label;
  final bool success;
  final int? exitCode;
  final String stdout;
  final String stderr;
}

class _TabStrip extends StatelessWidget {
  const _TabStrip({
    required this.labels,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: mc.surfaceRecessed,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: mc.border, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              _FocusableTab(
                label: labels[i],
                selected: selectedIndex == i,
                onTap: () => onSelect(i),
              ),
              if (i != labels.length - 1) const SizedBox(width: 3),
            ],
          ],
        ),
      ),
    );
  }
}

class _FocusableTab extends StatefulWidget {
  const _FocusableTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FocusableTab> createState() => _FocusableTabState();
}

class _FocusableTabState extends State<_FocusableTab> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;
  bool _hovered = false;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final borderColor = _focused
        ? mc.accent
        : widget.selected
            ? mc.border
            : Colors.transparent;
    return Focus(
      focusNode: _focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.space) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: widget.selected
                    ? mc.surface
                    : (_hovered ? mc.surfaceHover : Colors.transparent),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: borderColor, width: _focused ? 1.4 : 1),
                boxShadow: widget.selected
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
                widget.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      widget.selected ? FontWeight.w600 : FontWeight.w500,
                  color: widget.selected || _hovered
                      ? mc.inkPrimary
                      : mc.inkSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelCard extends StatelessWidget {
  const _PanelCard({
    required this.children,
    this.header,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget? header;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mc.border, width: 1),
        boxShadow: MerdianTheme.cardShadowFor(mc),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          ...children,
        ],
      ),
    );
  }
}

class _CardHeading extends StatelessWidget {
  const _CardHeading({required this.title, this.description});

  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Semantics(
      header: true,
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
          if (description != null) ...[
            const SizedBox(height: 4),
            Text(
              description!,
              style: TextStyle(fontSize: 11.5, color: mc.inkSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _DesktopBadge extends StatelessWidget {
  const _DesktopBadge({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: mc.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: mc.inkSecondary),
          ),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: MerdianTheme.tabular(
                size: 11.5,
                weight: FontWeight.w600,
                color: mc.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconActionButton extends StatefulWidget {
  const _IconActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  State<_IconActionButton> createState() => _IconActionButtonState();
}

class _IconActionButtonState extends State<_IconActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.active
                  ? mc.signalUpSoft
                  : (_hovered ? mc.surfaceHover : Colors.transparent),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(
              widget.icon,
              size: 16,
              color: widget.active
                  ? mc.signalUp
                  : (_hovered ? mc.inkPrimary : mc.inkSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConsoleButton extends StatelessWidget {
  const _ConsoleButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = false,
    this.tone,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final style = ButtonStyle(
      animationDuration: const Duration(milliseconds: 150),
      mouseCursor: WidgetStateProperty.resolveWith<MouseCursor>((states) {
        if (states.contains(WidgetState.disabled)) return SystemMouseCursors.basic;
        return SystemMouseCursors.click;
      }),
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: mc.accent, width: 1.4);
        }
        if (states.contains(WidgetState.disabled)) {
          return BorderSide(color: mc.border);
        }
        return BorderSide(
          color: filled ? mc.accent.withValues(alpha: 0) : mc.border,
          width: 1,
        );
      }),
      backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) return mc.surfaceRecessed;
        if (states.contains(WidgetState.hovered) && !filled) return mc.surfaceHover;
        return filled ? mc.accent : mc.surface;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) return mc.inkMuted;
        if (filled) return onPrimary;
        return tone ?? mc.inkPrimary;
      }),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.pressed)) {
          return mc.accentSoft;
        }
        return null;
      }),
      textStyle: WidgetStateProperty.all<TextStyle?>(
        const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
        const EdgeInsets.symmetric(horizontal: 13),
      ),
      minimumSize: WidgetStateProperty.all<Size>(const Size(0, 32)),
      shape: WidgetStateProperty.all<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      elevation: WidgetStateProperty.all<double>(0),
    );
    final iconWidget = Icon(
      icon,
      size: 16,
      color: onPressed == null
          ? mc.inkMuted
          : (filled ? onPrimary : (tone ?? mc.inkSecondary)),
    );
    return filled
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: iconWidget,
            label: Text(label),
            style: style,
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: iconWidget,
            label: Text(label),
            style: style,
          );
  }
}

class _TemplateSelect extends StatefulWidget {
  const _TemplateSelect({
    required this.value,
    required this.templates,
    required this.onChanged,
  });

  final String value;
  final List<SubscribeTemplate> templates;
  final ValueChanged<String?> onChanged;

  @override
  State<_TemplateSelect> createState() => _TemplateSelectState();
}

class _TemplateSelectState extends State<_TemplateSelect> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: mc.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _hovered ? mc.borderStrong : mc.border,
            width: 1,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: widget.value,
            isExpanded: true,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: mc.inkSecondary,
            ),
            style: TextStyle(
              fontSize: 13,
              color: mc.inkPrimary,
              fontWeight: FontWeight.w500,
            ),
            dropdownColor: mc.surface,
            menuMaxHeight: 280,
            items: widget.templates
                .map(
                  (template) => DropdownMenuItem<String>(
                    value: template.id,
                    child: Text(
                      (template.isBuiltIn ? '内置 · ' : '自定义 · ') +
                          template.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: widget.onChanged,
          ),
        ),
      ),
    );
  }
}

class _TemplateTab extends StatelessWidget {
  const _TemplateTab({
    required this.loading,
    required this.generating,
    required this.copied,
    required this.templates,
    required this.selectedTemplateId,
    required this.selectedTemplate,
    required this.nodeCount,
    required this.groupTags,
    required this.warnings,
    required this.jsonController,
    required this.onSelectTemplate,
    required this.onGenerate,
    required this.onImport,
    required this.onImportFromUrl,
    required this.onCopyJson,
    required this.onFormatJson,
    required this.onClearJson,
  });

  final bool loading;
  final bool generating;
  final bool copied;
  final List<SubscribeTemplate> templates;
  final String? selectedTemplateId;
  final SubscribeTemplate? selectedTemplate;
  final int nodeCount;
  final List<String> groupTags;
  final List<String> warnings;
  final TextEditingController jsonController;
  final ValueChanged<String> onSelectTemplate;
  final VoidCallback onGenerate;
  final VoidCallback onImport;
  final VoidCallback onImportFromUrl;
  final VoidCallback onCopyJson;
  final VoidCallback onFormatJson;
  final VoidCallback onClearJson;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final groupLabel = groupTags.isEmpty ? '无' : groupTags.join('、');
    final hasJson = jsonController.text.trim().isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        _PanelCard(
          header: const _CardHeading(
            title: '选择模板',
            description: '模板来源：内置模板 / Sub-Store / 本地导入。选择后生成配置。',
          ),
          children: [
            const SizedBox(height: 10),
            if (loading)
              Text(
                '正在读取本机模板…',
                style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
              )
            else if (templates.isEmpty)
              Text(
                '暂无可用模板，请先导入模板 JSON。',
                style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '模板',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: mc.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _TemplateSelect(
                          value: selectedTemplateId ?? templates.first.id,
                          templates: templates,
                          onChanged: (value) {
                            if (value != null) onSelectTemplate(value);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 22),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ConsoleButton(
                          label: generating ? '生成中…' : '生成配置',
                          icon: Icons.auto_awesome_outlined,
                          filled: true,
                          onPressed: generating || loading ? null : onGenerate,
                        ),
                        const SizedBox(width: 8),
                        _ConsoleButton(
                          label: '导入模板',
                          icon: Icons.file_upload_outlined,
                          onPressed: generating ? null : onImport,
                        ),
                        const SizedBox(width: 8),
                        _ConsoleButton(
                          label: '从 URL 导入',
                          icon: Icons.cloud_download_outlined,
                          onPressed: generating ? null : onImportFromUrl,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            Text(
              selectedTemplate?.description ?? '导入模板后将在此显示说明。',
              style: TextStyle(
                fontSize: 11.5,
                color: selectedTemplate == null ? mc.inkMuted : mc.inkSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _PanelCard(
          padding: EdgeInsets.zero,
          header: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: mc.border, width: 1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '配置预览',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: mc.inkPrimary,
                        ),
                      ),
                      _DesktopBadge(label: '节点数', value: '$nodeCount'),
                      _DesktopBadge(label: '策略组', value: groupLabel),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _IconActionButton(
                      icon: copied ? Icons.check_rounded : Icons.copy_all_outlined,
                      tooltip: copied ? '已复制' : '复制',
                      active: copied,
                      onPressed: onCopyJson,
                    ),
                    _IconActionButton(
                      icon: Icons.format_align_left_outlined,
                      tooltip: '格式化 JSON',
                      onPressed: onFormatJson,
                    ),
                    _IconActionButton(
                      icon: Icons.delete_outline,
                      tooltip: '清空',
                      onPressed: onClearJson,
                    ),
                  ],
                ),
              ],
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (warnings.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: mc.warningSoft,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: mc.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '生成提示',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: mc.warning,
                            ),
                          ),
                          for (final warning in warnings)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                warning,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: mc.inkPrimary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _CodeEditor(controller: jsonController, hasContent: hasJson),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CodeEditor extends StatelessWidget {
  const _CodeEditor({required this.controller, required this.hasContent});

  final TextEditingController controller;
  final bool hasContent;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      height: 360,
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mc.border, width: 1),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: TextField(
                controller: controller,
                minLines: null,
                maxLines: null,
                expands: true,
                keyboardType: TextInputType.multiline,
                style: MerdianTheme.mono(size: 12.5, height: 1.5),
                cursorColor: mc.accent,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  filled: false,
                ),
              ),
            ),
          ),
          if (!hasContent)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.data_object_outlined,
                        size: 28,
                        color: mc.inkMuted.withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '尚未生成配置',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: mc.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '选择模板后点击「生成配置」，结果会显示在这里。',
                        style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DeployTab extends StatelessWidget {
  const _DeployTab({
    required this.hostController,
    required this.portController,
    required this.userController,
    required this.passwordController,
    required this.pathController,
    required this.serviceController,
    required this.enabled,
    required this.deploying,
    required this.outcome,
    required this.onSaveSettings,
    required this.onTestConnection,
    required this.onPushAndStart,
    required this.onPushConfig,
    required this.onPreview,
    required this.onStart,
    required this.onStop,
    required this.onRestart,
    required this.onStatus,
  });

  final TextEditingController hostController;
  final TextEditingController portController;
  final TextEditingController userController;
  final TextEditingController passwordController;
  final TextEditingController pathController;
  final TextEditingController serviceController;
  final bool enabled;
  final bool deploying;
  final _DeployOutcome? outcome;
  final VoidCallback onSaveSettings;
  final VoidCallback onTestConnection;
  final VoidCallback onPushAndStart;
  final VoidCallback onPushConfig;
  final VoidCallback onPreview;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onRestart;
  final VoidCallback onStatus;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        _PanelCard(
          header: const _CardHeading(
            title: '连接设置',
            description: '填写设备地址与认证信息，设置仅保存在本机。',
          ),
          children: [
            const SizedBox(height: 10),
            if (deploying)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '正在执行…',
                  style: TextStyle(fontSize: 11.5, color: mc.accent),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: _DeployField(
                    controller: hostController,
                    label: '主机地址',
                    enabled: enabled,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: _DeployField(
                    controller: portController,
                    label: 'SSH 端口',
                    enabled: enabled,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _DeployField(
              controller: userController,
              label: '用户名',
              enabled: enabled,
            ),
            const SizedBox(height: 12),
            _DeployField(
              controller: passwordController,
              label: '密码',
              enabled: enabled,
              obscureText: true,
              helperText: '仅保存在本机，请勿在公共设备保存',
            ),
            const SizedBox(height: 12),
            _DeployField(
              controller: pathController,
              label: '远端配置路径',
              enabled: enabled,
            ),
            const SizedBox(height: 12),
            _DeployField(
              controller: serviceController,
              label: '服务名',
              enabled: enabled,
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ConsoleButton(
                  label: '保存设置',
                  icon: Icons.save_outlined,
                  onPressed: enabled ? onSaveSettings : null,
                ),
                _ConsoleButton(
                  label: '测试连接',
                  icon: Icons.link_outlined,
                  onPressed: enabled ? onTestConnection : null,
                ),
                _ConsoleButton(
                  label: '推送并启动',
                  icon: Icons.rocket_launch_outlined,
                  filled: true,
                  onPressed: enabled ? onPushAndStart : null,
                ),
                _ConsoleButton(
                  label: '推送配置',
                  icon: Icons.cloud_upload_outlined,
                  onPressed: enabled ? onPushConfig : null,
                ),
                _ConsoleButton(
                  label: '预览配置',
                  icon: Icons.visibility_outlined,
                  onPressed: enabled ? onPreview : null,
                ),
                _ConsoleButton(
                  label: '启动',
                  icon: Icons.play_arrow_outlined,
                  onPressed: enabled ? onStart : null,
                ),
                _ConsoleButton(
                  label: '停止',
                  icon: Icons.stop_circle_outlined,
                  tone: mc.danger,
                  onPressed: enabled ? onStop : null,
                ),
                _ConsoleButton(
                  label: '重启',
                  icon: Icons.restart_alt_outlined,
                  tone: mc.warning,
                  onPressed: enabled ? onRestart : null,
                ),
                _ConsoleButton(
                  label: '查询状态',
                  icon: Icons.monitor_heart_outlined,
                  onPressed: enabled ? onStatus : null,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _PanelCard(
          header: const _CardHeading(title: '执行结果'),
          children: [
            const SizedBox(height: 12),
            if (outcome == null)
              Text(
                '尚无操作记录。',
                style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
              )
            else
              _ResultPanel(outcome: outcome!),
          ],
        ),
      ],
    );
  }
}

class _DeployField extends StatelessWidget {
  const _DeployField({
    required this.controller,
    required this.label,
    required this.enabled,
    this.obscureText = false,
    this.keyboardType,
    this.helperText,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? helperText;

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
            fontWeight: FontWeight.w600,
            color: mc.inkSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: TextStyle(fontSize: 13, color: mc.inkPrimary),
          decoration: InputDecoration(
            hintText: helperText,
            helperText: helperText,
            helperMaxLines: helperText == null ? null : 2,
            filled: true,
            fillColor: mc.surface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            hintStyle: TextStyle(fontSize: 11.5, color: mc.inkMuted),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: mc.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: mc.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: mc.accent, width: 1.3),
            ),
          ),
        ),
      ],
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.outcome});

  final _DeployOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final statusText = outcome.success ? '成功' : '失败';
    final statusColor = outcome.success ? mc.signalUp : mc.danger;
    final statusIcon = outcome.success
        ? Icons.check_circle_outline
        : Icons.error_outline;
    final exitCodeText = outcome.exitCode == null
        ? ''
        : '，退出码 ${outcome.exitCode}';
    final semanticsLabel =
        '最近一次操作，${outcome.label}，$statusText$exitCodeText';
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(statusIcon, size: 16, color: statusColor),
              const SizedBox(width: 6),
              Text(
                '${outcome.label}：$statusText',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
              const Spacer(),
              if (outcome.exitCode != null) ...[
                Text(
                  '退出码',
                  style: TextStyle(fontSize: 11.5, color: mc.inkSecondary),
                ),
                const SizedBox(width: 5),
                Text(
                  outcome.exitCode.toString(),
                  style: MerdianTheme.tabular(
                    size: 12,
                    color: mc.inkSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: mc.surfaceRecessed,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: mc.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LogBlock(
                  title: '标准输出',
                  text: outcome.stdout.isEmpty ? '（空）' : outcome.stdout,
                ),
                const SizedBox(height: 10),
                Divider(height: 1, thickness: 1, color: mc.border),
                const SizedBox(height: 10),
                _LogBlock(
                  title: '错误输出',
                  text: outcome.stderr.isEmpty ? '（空）' : outcome.stderr,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


/// 路由编辑页签：编辑策略组（selector/urltest）与路由规则（route.rules）。
class _RouteTab extends StatefulWidget {
  const _RouteTab({required this.jsonController});

  final TextEditingController jsonController;

  @override
  State<_RouteTab> createState() => _RouteTabState();
}

class _RouteTabState extends State<_RouteTab> {
  Map<String, dynamic>? _config;
  String? _parseError;

  @override
  void initState() {
    super.initState();
    widget.jsonController.addListener(_syncFromController);
    _syncFromController();
  }

  @override
  void dispose() {
    widget.jsonController.removeListener(_syncFromController);
    super.dispose();
  }

  void _syncFromController() {
    final text = widget.jsonController.text.trim();
    Map<String, dynamic>? parsed;
    String? error;
    if (text.isNotEmpty) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) {
          parsed = decoded;
        } else if (decoded is Map) {
          parsed = decoded.cast<String, dynamic>();
        } else {
          error = '配置根节点不是对象';
        }
      } catch (e) {
        error = 'JSON 解析失败';
      }
    }
    if (mounted) {
      setState(() {
        _config = parsed;
        _parseError = error;
      });
    }
  }

  void _apply(
    Map<String, dynamic> Function(Map<String, dynamic> config) mutate, {
    String message = '路由已更新',
  }) {
    final config = _config;
    if (config == null) return;
    try {
      final next = mutate(config);
      widget.jsonController.text = encodeConfig(next);
      setState(() {
        _config = next;
        _parseError = null;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1400),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('操作失败：$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final config = _config;
    if (config == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.alt_route_outlined, size: 40, color: mc.inkMuted),
            const SizedBox(height: 12),
            Text(
              _parseError ?? '请先在模板页生成配置',
              style: TextStyle(fontSize: 13, color: mc.inkSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              _parseError == null
                  ? '生成后可在此编辑策略组与路由规则'
                  : '请回到「模板生成」页签修正 JSON 后重试',
              style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
            ),
          ],
        ),
      );
    }

    final groups = readStrategyGroups(config);
    final rules = readRules(config);

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      children: [
        _PanelCard(
          header: const _CardHeading(
            title: '策略组',
            description: 'selector / urltest 出站组；可编辑 tag、成员与类型。',
          ),
          children: [
            const SizedBox(height: 10),
            if (groups.isEmpty)
              Text(
                '暂无策略组，点击下方按钮新增。',
                style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
              )
            else
              for (var i = 0; i < groups.length; i++)
                _buildGroupCard(context, groups[i], i),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: _ConsoleButton(
                label: '新增策略组',
                icon: Icons.add_circle_outline,
                onPressed: () => _showGroupDialog(context, null),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _PanelCard(
          header: const _CardHeading(
            title: '路由规则',
            description: '按顺序匹配；越靠前越优先，可上移/下移调整顺序。',
          ),
          children: [
            const SizedBox(height: 10),
            if (rules.isEmpty)
              Text(
                '暂无路由规则，点击下方按钮新增。',
                style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
              )
            else
              for (var i = 0; i < rules.length; i++)
                _buildRuleCard(context, rules[i], i, rules.length),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: _ConsoleButton(
                label: '新增规则',
                icon: Icons.add_circle_outline,
                onPressed: () => _showRuleDialog(context, null, -1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGroupCard(
    BuildContext context,
    StrategyGroup group,
    int index,
  ) {
    final mc = context.mc;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: mc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                group.type == 'urltest'
                    ? Icons.speed_outlined
                    : Icons.call_split_outlined,
                size: 15,
                color: mc.accent,
              ),
              const SizedBox(width: 8),
              Text(
                group.tag.isEmpty ? '（无 tag）' : group.tag,
                style: MerdianTheme.mono(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: mc.inkPrimary,
                ),
              ),
              const SizedBox(width: 8),
              _RouteChip(label: group.type, tone: mc.accent),
              const Spacer(),
              _IconActionButton(
                icon: Icons.edit_outlined,
                tooltip: '编辑策略组',
                onPressed: () => _showGroupDialog(context, group),
              ),
              _IconActionButton(
                icon: Icons.delete_outline,
                tooltip: '删除策略组',
                onPressed: () => _apply(
                  (c) => removeStrategyGroup(c, index),
                  message: '已删除策略组',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('成员', style: TextStyle(fontSize: 11.5, color: mc.inkSecondary)),
          const SizedBox(height: 4),
          group.members.isEmpty
              ? Text('（无成员）',
                  style: TextStyle(fontSize: 11.5, color: mc.inkMuted))
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in group.members)
                      _RouteChip(label: m, tone: mc.inkSecondary),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _buildRuleCard(
    BuildContext context,
    Map<String, dynamic> rule,
    int index,
    int total,
  ) {
    final mc = context.mc;
    final conditions = ruleMatchConditions(rule);
    final outbound = ruleOutbound(rule);
    final isAction = rule['action'] != null && outbound == null;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: mc.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Text(
              (index + 1).toString(),
              style: MerdianTheme.tabular(size: 12, color: mc.inkMuted),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (conditions.isEmpty)
                  Text('动作步骤',
                      style: TextStyle(fontSize: 11.5, color: mc.inkMuted))
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final entry in conditions.entries)
                        _RouteChip(
                          label: _formatCondition(entry.key, entry.value),
                          tone: mc.inkSecondary,
                        ),
                    ],
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.arrow_forward, size: 13, color: mc.inkMuted),
                    const SizedBox(width: 6),
                    Text(
                      isAction
                          ? '动作：${rule['action']}'
                          : '目标：${outbound ?? '（未设置）'}',
                      style: MerdianTheme.mono(
                        size: 11.5,
                        color: isAction ? mc.inkMuted : mc.inkPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _IconActionButton(
            icon: Icons.arrow_upward,
            tooltip: '上移',
            onPressed: index == 0
                ? () {}
                : () => _apply((c) => moveRuleUp(c, index)),
          ),
          _IconActionButton(
            icon: Icons.arrow_downward,
            tooltip: '下移',
            onPressed: index >= total - 1
                ? () {}
                : () => _apply((c) => moveRuleDown(c, index)),
          ),
          _IconActionButton(
            icon: Icons.edit_outlined,
            tooltip: '编辑规则',
            onPressed: () => _showRuleDialog(context, rule, index),
          ),
          _IconActionButton(
            icon: Icons.delete_outline,
            tooltip: '删除规则',
            onPressed: () =>
                _apply((c) => removeRule(c, index), message: '已删除规则'),
          ),
        ],
      ),
    );
  }

  String _formatCondition(String key, dynamic value) {
    final text = value is List ? value.join(', ') : value.toString();
    return '$key: $text';
  }

  Future<void> _showGroupDialog(
    BuildContext context,
    StrategyGroup? group,
  ) async {
    final config = _config;
    if (config == null) return;
    final tags = outboundTags(config);
    final result = await showDialog<_GroupDraft>(
      context: context,
      builder: (_) => _GroupDialog(tags: tags, group: group),
    );
    if (result == null) return;
    if (group == null) {
      _apply(
        (c) => addStrategyGroup(
          c,
          tag: result.tag,
          type: result.type,
          members: result.members,
        ),
        message: '已新增策略组',
      );
    } else {
      _apply(
        (c) => updateStrategyGroup(
          c,
          group.index,
          tag: result.tag,
          type: result.type,
          members: result.members,
        ),
        message: '已更新策略组',
      );
    }
  }

  Future<void> _showRuleDialog(
    BuildContext context,
    Map<String, dynamic>? rule,
    int index,
  ) async {
    final config = _config;
    if (config == null) return;
    final tags = outboundTags(config);
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _RuleDialog(tags: tags, rule: rule),
    );
    if (result == null) return;
    if (index < 0) {
      _apply((c) => addRule(c, result), message: '已新增规则');
    } else {
      _apply((c) => updateRule(c, index, result), message: '已更新规则');
    }
  }
}

/// 小标签样式。
class _RouteChip extends StatelessWidget {
  const _RouteChip({required this.label, required this.tone});

  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: mc.border),
      ),
      child: Text(
        label,
        style: MerdianTheme.mono(size: 11, color: tone),
      ),
    );
  }
}

class _GroupDraft {
  const _GroupDraft({
    required this.tag,
    required this.type,
    required this.members,
  });

  final String tag;
  final String type;
  final List<String> members;
}

/// 策略组新增/编辑对话框。
class _GroupDialog extends StatefulWidget {
  const _GroupDialog({required this.tags, this.group});

  final List<String> tags;
  final StrategyGroup? group;

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  late final TextEditingController _tagController =
      TextEditingController(text: widget.group?.tag ?? '');
  late String _type = widget.group?.type ?? 'selector';
  late final Set<String> _selectedMembers =
      (widget.group?.members ?? const <String>[]).toSet();

  @override
  void dispose() {
    _tagController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return AlertDialog(
      title: Text(widget.group == null ? '新增策略组' : '编辑策略组'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DeployField(
              controller: _tagController,
              label: '策略组 tag',
              enabled: true,
              helperText: '例如 proxy / auto',
            ),
            const SizedBox(height: 12),
            Text(
              '类型',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: mc.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'selector', label: Text('selector')),
                ButtonSegment(value: 'urltest', label: Text('urltest')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 14),
            Text(
              '成员（从现有 outbound tag 选择）',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: mc.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in widget.tags)
                      FilterChip(
                        label: Text(tag),
                        selected: _selectedMembers.contains(tag),
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _selectedMembers.add(tag);
                            } else {
                              _selectedMembers.remove(tag);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final tag = _tagController.text.trim();
            if (tag.isEmpty) return;
            Navigator.of(context).pop(
              _GroupDraft(
                tag: tag,
                type: _type,
                members: _selectedMembers.toList(),
              ),
            );
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}

/// 路由规则新增/编辑对话框。
class _RuleDialog extends StatefulWidget {
  const _RuleDialog({required this.tags, this.rule});

  final List<String> tags;
  final Map<String, dynamic>? rule;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  late String _matchKey;
  late final TextEditingController _valueController;
  String? _outbound;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    final conditions =
        rule == null ? <String, dynamic>{} : ruleMatchConditions(rule);
    final existingKey =
        conditions.keys.isNotEmpty ? conditions.keys.first : addableMatchKeys.first;
    _matchKey = addableMatchKeys.contains(existingKey)
        ? existingKey
        : addableMatchKeys.first;
    final existingValue = conditions.isNotEmpty ? conditions[existingKey] : null;
    _valueController = TextEditingController(
      text: existingValue == null
          ? ''
          : (existingValue is List
              ? existingValue.join(', ')
              : existingValue.toString()),
    );
    final ob = rule == null ? null : ruleOutbound(rule);
    _outbound = ob ?? (widget.tags.isNotEmpty ? widget.tags.first : null);
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  List<String> _splitValues() {
    return _valueController.text
        .split(RegExp(r'[,\n]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return AlertDialog(
      title: Text(widget.rule == null ? '新增路由规则' : '编辑路由规则'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '匹配类型',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: mc.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _matchKey,
              items: [
                for (final key in addableMatchKeys)
                  DropdownMenuItem(value: key, child: Text(key)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _matchKey = v);
              },
            ),
            const SizedBox(height: 12),
            _DeployField(
              controller: _valueController,
              label: '匹配值（多个用逗号分隔）',
              enabled: true,
              helperText: '可留空表示仅指定目标',
            ),
            const SizedBox(height: 12),
            Text(
              '目标 outbound',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: mc.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _outbound,
              items: [
                for (final tag in widget.tags)
                  DropdownMenuItem(value: tag, child: Text(tag)),
              ],
              onChanged: (v) => setState(() => _outbound = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final rule = <String, dynamic>{};
            final values = _splitValues();
            if (values.isNotEmpty) {
              const scalarKeys = {
                'port',
                'clash_mode',
                'inbound',
                'protocol',
                'process_name',
              };
              rule[_matchKey] =
                  scalarKeys.contains(_matchKey) ? values.first : values;
            }
            if (_outbound != null) rule['outbound'] = _outbound;
            Navigator.of(context).pop(rule);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
class _LogBlock extends StatelessWidget {
  const _LogBlock({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Semantics(
      container: true,
      label: '$title：$text',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 11.5, color: mc.inkSecondary),
          ),
          const SizedBox(height: 4),
          SelectableText(
            text,
            style: MerdianTheme.mono(size: 11.5, color: mc.inkPrimary),
          ),
        ],
      ),
    );
  }
}

class _PreviewDialog extends StatelessWidget {
  const _PreviewDialog({
    required this.configText,
    required this.target,
    required this.remoteConfigPath,
    required this.serviceName,
    required this.byteLength,
  });

  final String configText;
  final String target;
  final String remoteConfigPath;
  final String serviceName;
  final int byteLength;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final metaStyle = TextStyle(fontSize: 11.5, color: mc.inkSecondary);
    return AlertDialog(
      backgroundColor: mc.surface,
      title: Text(
        '预览待推送配置',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: mc.inkPrimary,
        ),
      ),
      content: SizedBox(
        width: 680,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PreviewMetaRow(label: '目标', value: target, style: metaStyle),
            _PreviewMetaRow(
              label: '远端路径',
              value: remoteConfigPath,
              style: metaStyle,
            ),
            _PreviewMetaRow(
              label: '服务名',
              value: serviceName,
              style: metaStyle,
            ),
            _PreviewMetaRow(
              label: '字节数',
              value: '$byteLength 字节',
              style: metaStyle,
            ),
            const SizedBox(height: 12),
            Container(
              constraints: const BoxConstraints(maxHeight: 380),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: mc.surfaceRecessed,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: mc.border),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  configText,
                  style: MerdianTheme.mono(size: 12, color: mc.inkPrimary),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        _ConsoleButton(
          label: '复制',
          icon: Icons.copy_all_outlined,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: configText));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('配置已复制到剪贴板')),
            );
          },
        ),
        _ConsoleButton(
          label: '关闭',
          icon: Icons.close_outlined,
          filled: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _PreviewMetaRow extends StatelessWidget {
  const _PreviewMetaRow({
    required this.label,
    required this.value,
    required this.style,
  });

  final String label;
  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: mc.inkMuted),
            ),
          ),
          Expanded(child: SelectableText(value, style: style)),
        ],
      ),
    );
  }
}
