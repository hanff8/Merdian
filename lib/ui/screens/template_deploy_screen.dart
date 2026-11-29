import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/subscribe_template.dart';
import '../../core/config/subscribe_template_synthesizer.dart';
import '../../core/deploy/openwrt_deployer.dart';
import '../../core/models/deploy_settings.dart';
import '../../core/models/profile_entry.dart';
import '../../core/models/proxy_node.dart';
import '../../core/storage/storage_service.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';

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
  final StorageService _storage = StorageService();

  final TextEditingController _jsonController = TextEditingController();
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
  _DeployOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _jsonController.dispose();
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
      _selectedTemplateId = templates.isNotEmpty ? templates.first.id : null;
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
  ///
  /// 兼容 subscription_prefix / group_prefix / prefix / 节点前缀 元数据，
  /// 以及用竖线分隔的 分组|节点名 形式 tag。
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

  Future<void> _generateConfig() async {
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
      if (!mounted) return;
      setState(() {
        _nodeCount = result.nodeCount;
        _groupTags = List<String>.from(result.groupTags);
        _warnings = List<String>.from(result.warnings);
      });
      _showInfo('配置已生成');
    } catch (e) {
      _showError('生成配置失败：$e');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _copyJson() async {
    final text = _jsonController.text;
    if (text.trim().isEmpty) {
      _showError('当前没有可复制的配置 JSON');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _showInfo('配置 JSON 已复制');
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
    final mc = context.mc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '模板与部署',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '选模板生成配置，再推送到 OpenWrt 设备',
                  style: TextStyle(fontSize: 12.5, color: mc.inkSecondary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: _TabStrip(
            labels: const <String>['模板生成', 'OpenWrt 部署'],
            selectedIndex: _selectedTab,
            onSelect: (index) => setState(() => _selectedTab = index),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: IndexedStack(
            index: _selectedTab,
            children: [
              _TemplateTab(
                loading: _loadingTemplates,
                generating: _generating,
                templates: _templates,
                selectedTemplateId: _selectedTemplateId,
                selectedTemplate: _selectedTemplate(),
                nodeCount: _nodeCount,
                groupTags: _groupTags,
                warnings: _warnings,
                jsonController: _jsonController,
                onSelectTemplate: (value) {
                  setState(() => _selectedTemplateId = value);
                },
                onGenerate: _generateConfig,
                onImport: _importTemplate,
                onCopyJson: _copyJson,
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
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: mc.surfaceRecessed,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: mc.border),
        ),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              Expanded(
                child: _FocusableTab(
                  label: labels[i],
                  selected: selectedIndex == i,
                  onTap: () => onSelect(i),
                ),
              ),
              if (i != labels.length - 1) const SizedBox(width: 4),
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
            ? mc.borderStrong
            : mc.border.withValues(alpha: 0);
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
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.selected ? mc.surface : mc.surfaceRecessed,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: borderColor,
                width: _focused ? 1.6 : 1,
              ),
            ),
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500,
                color: widget.selected ? mc.inkPrimary : mc.inkSecondary,
              ),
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
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: mc.accent, width: 1.6);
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
        if (states.contains(WidgetState.hovered)) return mc.surfaceHover;
        return null;
      }),
      textStyle: WidgetStateProperty.all<TextStyle?>(
        const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
        const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      ),
      minimumSize: WidgetStateProperty.all<Size>(const Size(0, 36)),
      shape: WidgetStateProperty.all<OutlinedBorder>(
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      elevation: WidgetStateProperty.all<double>(0),
    );
    final iconWidget = Icon(
      icon,
      size: 16,
      color: onPressed == null ? mc.inkMuted : tone,
    );
    final labelWidget = Text(label);
    return filled
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: iconWidget,
            label: labelWidget,
            style: style,
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: iconWidget,
            label: labelWidget,
            style: style,
          );
  }
}

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({
    required this.title,
    required this.children,
    this.description,
    this.topDivider = false,
  });

  final String title;
  final String? description;
  final List<Widget> children;
  final bool topDivider;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (topDivider) ...[
            Divider(height: 1, thickness: 1, color: mc.border),
            const SizedBox(height: 16),
          ],
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: mc.inkPrimary,
              ),
            ),
          ),
          if (description != null) ...[
            const SizedBox(height: 4),
            Text(
              description!,
              style: TextStyle(fontSize: 12.5, color: mc.inkSecondary),
            ),
          ],
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _TemplateTab extends StatelessWidget {
  const _TemplateTab({
    required this.loading,
    required this.generating,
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
    required this.onCopyJson,
  });

  final bool loading;
  final bool generating;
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
  final VoidCallback onCopyJson;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final groupLabel = groupTags.isEmpty ? '无' : groupTags.join('、');
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        _SectionBlock(
          title: '选择模板',
          description: '选好模板后生成配置，再在下方预览。',
          children: [
            if (loading)
              Text(
                '正在读取本机模板…',
                style: TextStyle(fontSize: 12.5, color: mc.inkMuted),
              )
            else if (templates.isEmpty)
              Text(
                '暂无可用模板，请先导入模板 JSON。',
                style: TextStyle(fontSize: 12.5, color: mc.inkMuted),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: selectedTemplateId ?? templates.first.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '模板'),
                items: templates
                    .map(
                      (template) => DropdownMenuItem<String>(
                        value: template.id,
                        child: Text(
                          (template.isBuiltIn ? '内置模板 ' : '自定义模板 ') +
                              template.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) onSelectTemplate(value);
                },
              ),
            const SizedBox(height: 10),
            Text(
              selectedTemplate?.description ?? '导入模板后将在此显示说明。',
              style: TextStyle(
                fontSize: 12.5,
                color: selectedTemplate == null
                    ? mc.inkMuted
                    : mc.inkSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _ConsoleButton(
                  label: generating ? '生成中…' : '生成配置',
                  icon: Icons.auto_awesome_outlined,
                  filled: true,
                  onPressed: generating || loading ? null : onGenerate,
                ),
                _ConsoleButton(
                  label: '导入模板',
                  icon: Icons.file_upload_outlined,
                  onPressed: generating ? null : onImport,
                ),
              ],
            ),
          ],
        ),
        _SectionBlock(
          topDivider: true,
          title: '配置预览',
          description: '生成后可在此编辑，推送时使用这里的文本。',
          children: [
            Wrap(
              spacing: 18,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  label: '节点数 $nodeCount',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '节点数',
                        style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        nodeCount.toString(),
                        style: MerdianTheme.tabular(
                          size: 12.5,
                          color: mc.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Semantics(
                    label: '策略组 $groupLabel',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '策略组',
                          style:
                              TextStyle(fontSize: 12, color: mc.inkSecondary),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            groupLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: mc.inkPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (warnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              Semantics(
                container: true,
                label: '生成提示，共 ${warnings.length} 条',
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: mc.warningSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '生成提示',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: mc.warning,
                        ),
                      ),
                      for (final warning in warnings)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            warning,
                            style: TextStyle(
                              fontSize: 12,
                              color: mc.inkPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: jsonController,
              minLines: 14,
              maxLines: 14,
              style: MerdianTheme.mono(size: 12),
              decoration: const InputDecoration(
                labelText: '配置 JSON',
                hintText: '生成后可在此直接编辑',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: _ConsoleButton(
                label: '复制 JSON',
                icon: Icons.copy_all_outlined,
                onPressed: onCopyJson,
              ),
            ),
          ],
        ),
      ],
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
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onRestart;
  final VoidCallback onStatus;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        _SectionBlock(
          title: '连接设置',
          description: '填写设备地址与认证信息，设置仅保存在本机。',
          children: [
            if (deploying)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '正在执行…',
                  style: TextStyle(fontSize: 12.5, color: mc.accent),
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
                const SizedBox(width: 10),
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
            const SizedBox(height: 10),
            _DeployField(
              controller: userController,
              label: '用户名',
              enabled: enabled,
            ),
            const SizedBox(height: 10),
            _DeployField(
              controller: passwordController,
              label: '密码',
              enabled: enabled,
              obscureText: true,
              helperText: '仅保存在本机，请勿在公共设备保存',
            ),
            const SizedBox(height: 10),
            _DeployField(
              controller: pathController,
              label: '远端配置路径',
              enabled: enabled,
            ),
            const SizedBox(height: 10),
            _DeployField(
              controller: serviceController,
              label: '服务名',
              enabled: enabled,
            ),
            const SizedBox(height: 14),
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
        _SectionBlock(
          topDivider: true,
          title: '执行结果',
          children: [
            if (outcome == null)
              Text(
                '尚无操作记录。',
                style: TextStyle(fontSize: 12.5, color: mc.inkMuted),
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
    return TextField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        helperMaxLines: helperText == null ? null : 2,
      ),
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
                  fontWeight: FontWeight.w700,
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
            padding: const EdgeInsets.all(10),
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

