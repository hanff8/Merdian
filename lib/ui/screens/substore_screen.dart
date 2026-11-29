import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_windows/webview_windows.dart';

import '../../core/substore/substore_service.dart';
import '../../state/app_controller.dart';
import '../theme/merdian_theme.dart';

/// Sub-Store 内嵌控制台界面（方案A：Sub-Store 前后端整体内嵌进 Merdian）。
///
/// 本页通过 WebviewController 内嵌本地 Sub-Store 服务的 Web UI
/// （SubStoreService.baseUrl），并在顶部工具栏提供启动/停止/重启、
/// 端口显示、状态徽章与“在浏览器打开”入口，下方是进程日志控制台。
///
/// 本页仅读取 AppController 暴露的 substore 与
/// startSubstore/stopSubstore/restartSubstore，不改动任何核心状态。
class SubStoreScreen extends StatefulWidget {
  const SubStoreScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SubStoreScreen> createState() => _SubStoreScreenState();
}

class _SubStoreScreenState extends State<SubStoreScreen> {
  SubStoreService get _service => widget.controller.substore;

  late SubStoreStatus _status;
  StreamSubscription<SubStoreStatus>? _statusSub;
  StreamSubscription<List<String>>? _logSub;
  List<String> _logs = const <String>[];

  bool _busy = false;

  // WebView 状态：仅在 running 且 baseUrl 可用时创建，避免白屏。
  WebviewController? _webview;
  bool _webviewInitialized = false;
  bool _webviewEnvironmentReady = false;
  String? _webviewError;
  String? _loadedUrl;

  final ScrollController _logScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _status = _service.status;
    _logs = _service.logs;
    _statusSub = _service.statusStream.listen((s) {
      if (!mounted) return;
      setState(() => _status = s);
      _syncWebview();
    });
    _logSub = _service.logStream.listen((lines) {
      if (!mounted) return;
      setState(() => _logs = lines);
      _scrollLogsToEnd();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncWebview());
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _logSub?.cancel();
    _logScroll.dispose();
    final wv = _webview;
    _webview = null;
    if (wv != null) {
      wv.dispose();
    }
    super.dispose();
  }

  void _scrollLogsToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_logScroll.hasClients) {
        _logScroll.jumpTo(_logScroll.position.maxScrollExtent);
      }
    });
  }

  bool get _shouldShowWebview =>
      _status == SubStoreStatus.running && _loadedUrl != null;

  /// 根据当前状态创建或销毁 WebView，避免在未就绪时渲染白屏。
  Future<void> _syncWebview() async {
    if (!mounted) return;
    final url = _service.baseUrl;
    if (_status == SubStoreStatus.running) {
      if (_webview == null) {
        await _createWebview(url);
      } else if (_loadedUrl != url) {
        try {
          await _webview!.loadUrl(url);
          if (!mounted) return;
          setState(() => _loadedUrl = url);
        } catch (e) {
          if (!mounted) return;
          setState(() => _webviewError = '$e');
        }
      }
    } else {
      // 非 running 状态销毁 WebView，回到空状态 / 占位。
      if (_webview != null) {
        final wv = _webview;
        _webview = null;
        setState(() {
          _webviewInitialized = false;
          _loadedUrl = null;
        });
        try {
          await wv!.dispose();
        } catch (_) {}
      }
    }
  }

  Future<void> _createWebview(String url) async {
    setState(() => _webviewError = null);
    try {
      if (!Platform.isWindows) {
        if (!mounted) return;
        setState(() => _webviewError = '当前平台不支持内嵌 WebView（仅 Windows）');
        return;
      }
      if (!_webviewEnvironmentReady) {
        try {
          await WebviewController.initializeEnvironment();
        } on PlatformException catch (_) {
          // 环境已初始化时会抛异常，忽略即可。
        } catch (_) {}
        _webviewEnvironmentReady = true;
      }
      final wv = WebviewController();
      await wv.initialize();
      await wv.setBackgroundColor(Colors.transparent);
      await wv.loadUrl(url);
      if (!mounted) {
        await wv.dispose();
        return;
      }
      setState(() {
        _webview = wv;
        _webviewInitialized = true;
        _loadedUrl = url;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _webviewError = '初始化内嵌浏览器失败：$e');
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() => _run(widget.controller.startSubstore);

  Future<void> _stop() => _run(widget.controller.stopSubstore);

  Future<void> _restart() => _run(widget.controller.restartSubstore);

  Future<void> _openInBrowser() async {
    final url = _service.baseUrl;
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', <String>['/c', 'start', '', url]);
      } else if (Platform.isMacOS) {
        await Process.start('open', <String>[url]);
      } else {
        await Process.start('xdg-open', <String>[url]);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('无法打开浏览器：$e')),
      );
    }
  }

  Future<void> _openSettings() async {
    final s = widget.controller.settings;
    final result = await showDialog<_SubStoreSettingsResult>(
      context: context,
      builder: (_) => _SubStoreSettingsDialog(
        nodeBinary: s.substoreNodeBinary,
        port: s.substorePort,
        dataDir: s.substoreDataDir,
      ),
    );
    if (result == null) return;
    await _run(() => widget.controller.updateSubstoreSettings(
          nodeBinary: result.nodeBinary,
          port: result.port,
          dataDir: result.dataDir,
        ));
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
                  'Sub-Store',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '内嵌 Sub-Store 订阅管理面板，支持本地启动与日志查看',
                  style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: _buildToolbar(mc),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildMainPanel(mc)),
                const SizedBox(height: 12),
                SizedBox(height: 190, child: _buildLogConsole(mc)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar(MerdianColors mc) {
    final running = _status == SubStoreStatus.running;
    final starting = _status == SubStoreStatus.starting;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mc.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _StatusBadge(status: _status),
          const SizedBox(width: 12),
          _InfoPill(label: '端口', value: '${_service.port}', mc: mc),
          const SizedBox(width: 8),
          Flexible(
            child: _InfoPill(
              label: '地址',
              value: _service.baseUrl,
              mc: mc,
              mono: true,
            ),
          ),
          const Spacer(),
          _ToolButton(
            label: '启动',
            icon: Icons.play_arrow_rounded,
            filled: !running && !starting,
            onPressed: (_busy || running || starting) ? null : _start,
          ),
          const SizedBox(width: 8),
          _ToolButton(
            label: '停止',
            icon: Icons.stop_rounded,
            onPressed: (_busy || !running) ? null : _stop,
          ),
          const SizedBox(width: 8),
          _ToolButton(
            label: '重启',
            icon: Icons.refresh_rounded,
            onPressed: (_busy || starting) ? null : _restart,
          ),
          const SizedBox(width: 8),
          _ToolButton(
            label: '在浏览器打开',
            icon: Icons.open_in_new_rounded,
            onPressed: running ? _openInBrowser : null,
          ),
          const SizedBox(width: 8),
          _ToolButton(
            label: '设置',
            icon: Icons.settings_outlined,
            onPressed: _openSettings,
          ),
        ],
      ),
    );
  }

  Widget _buildMainPanel(MerdianColors mc) {
    // 空状态：unavailable / stopped 且未运行。
    if (_status == SubStoreStatus.unavailable ||
        _status == SubStoreStatus.stopped) {
      return _buildEmptyState(mc);
    }
    if (_status == SubStoreStatus.starting) {
      return Container(
        decoration: BoxDecoration(
          color: mc.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: mc.border),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              const SizedBox(height: 14),
              Text(
                '正在启动 Sub-Store 服务…',
                style: TextStyle(fontSize: 13, color: mc.inkSecondary),
              ),
            ],
          ),
        ),
      );
    }
    if (_status == SubStoreStatus.unhealthy) {
      return Container(
        decoration: BoxDecoration(
          color: mc.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: mc.border),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.warning_amber_rounded, size: 40, color: mc.warning),
              const SizedBox(height: 12),
              Text(
                '服务已启动但健康检查失败',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: mc.inkPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '请查看下方日志，或尝试重启服务',
                style: TextStyle(fontSize: 12, color: mc.inkSecondary),
              ),
              const SizedBox(height: 16),
              _ToolButton(
                label: '重启服务',
                icon: Icons.refresh_rounded,
                filled: true,
                onPressed: _busy ? null : _restart,
              ),
            ],
          ),
        ),
      );
    }
    return _buildWebviewPanel(mc);
  }

  Widget _buildWebviewPanel(MerdianColors mc) {
    Widget child;
    if (_webviewError != null) {
      child = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded, size: 34, color: mc.danger),
              const SizedBox(height: 10),
              Text(
                _webviewError!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: mc.inkSecondary),
              ),
              const SizedBox(height: 14),
              _ToolButton(
                label: '重试',
                icon: Icons.refresh_rounded,
                onPressed: () {
                  setState(() {
                    _webview = null;
                    _webviewInitialized = false;
                    _loadedUrl = null;
                  });
                  _syncWebview();
                },
              ),
            ],
          ),
        ),
      );
    } else if (_webview != null &&
        _webviewInitialized &&
        _shouldShowWebview) {
      child = Webview(_webview!);
    } else {
      child = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            const SizedBox(height: 12),
            Text(
              '正在加载 Sub-Store 界面…',
              style: TextStyle(fontSize: 12.5, color: mc.inkSecondary),
            ),
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: mc.surface,
          border: Border.all(color: mc.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      ),
    );
  }

  Widget _buildEmptyState(MerdianColors mc) {
    final unavailable = _status == SubStoreStatus.unavailable;
    return Container(
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mc.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: unavailable ? mc.dangerSoft : mc.accentSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    unavailable
                        ? Icons.report_gmailerrorred_rounded
                        : Icons.dns_outlined,
                    size: 30,
                    color: unavailable ? mc.danger : mc.accent,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  unavailable ? 'Sub-Store 运行时不可用' : 'Sub-Store 尚未运行',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  unavailable
                      ? '未找到 Node 运行时。点击右上角「设置」指定 Node 可执行文件路径，或随包携带 substore/node.exe 与 substore.js。'
                      : '服务当前处于停止状态。点击下方按钮启动内嵌的 Sub-Store 服务，即可在此面板管理订阅。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: mc.inkSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                _ToolButton(
                  label: '启动服务',
                  icon: Icons.play_arrow_rounded,
                  filled: true,
                  onPressed: _busy ? null : _start,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogConsole(MerdianColors mc) {
    return Container(
      decoration: BoxDecoration(
        color: mc.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Row(
              children: [
                Icon(Icons.terminal_rounded, size: 16, color: mc.inkSecondary),
                const SizedBox(width: 8),
                Text(
                  '进程日志',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: mc.inkPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: mc.surfaceRecessed,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${_logs.length}',
                    style: MerdianTheme.mono(
                      size: 10.5,
                      weight: FontWeight.w600,
                      color: mc.inkMuted,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '实时',
                  style: MerdianTheme.mono(size: 10.5, color: mc.inkMuted),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: mc.border),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: mc.surfaceRecessed,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(12),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: _logs.isEmpty
                  ? Center(
                      child: Text(
                        '暂无日志输出',
                        style: MerdianTheme.mono(
                          size: 11.5,
                          color: mc.inkMuted,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _logScroll,
                      itemCount: _logs.length,
                      padding: EdgeInsets.zero,
                      itemBuilder: (context, index) {
                        final line = _logs[index];
                        final isErr = line.startsWith('[err]');
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: Text(
                            line,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: MerdianTheme.mono(
                              size: 11.5,
                              color: isErr ? mc.danger : mc.inkSecondary,
                            ),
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final SubStoreStatus status;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final (Color fg, Color bg, String label) = switch (status) {
      SubStoreStatus.running => (mc.signalUp, mc.signalUpSoft, '运行中'),
      SubStoreStatus.starting => (mc.warning, mc.warningSoft, '启动中'),
      SubStoreStatus.unhealthy => (mc.warning, mc.warningSoft, '异常'),
      SubStoreStatus.stopped => (mc.inkMuted, mc.surfaceRecessed, '已停止'),
      SubStoreStatus.unavailable => (mc.danger, mc.dangerSoft, '不可用'),
    };
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.label,
    required this.value,
    required this.mc,
    this.mono = false,
  });

  final String label;
  final String value;
  final MerdianColors mc;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: mc.surfaceRecessed,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mc.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: mc.inkSecondary),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: mono
                ? MerdianTheme.mono(
                    size: 11.5,
                    weight: FontWeight.w600,
                    color: mc.inkPrimary,
                  )
                : MerdianTheme.tabular(
                    size: 11.5,
                    weight: FontWeight.w600,
                    color: mc.inkPrimary,
                  ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final style = ButtonStyle(
      animationDuration: const Duration(milliseconds: 150),
      mouseCursor: WidgetStateProperty.resolveWith<MouseCursor>((states) {
        if (states.contains(WidgetState.disabled)) {
          return SystemMouseCursors.basic;
        }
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
        if (states.contains(WidgetState.hovered) && !filled) {
          return mc.surfaceHover;
        }
        return filled ? mc.accent : mc.surface;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) return mc.inkMuted;
        if (filled) return onPrimary;
        return mc.inkPrimary;
      }),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.pressed)) {
          return mc.accentSoft;
        }
        return null;
      }),
      textStyle: WidgetStateProperty.all<TextStyle?>(
        const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
        const EdgeInsets.symmetric(horizontal: 13),
      ),
      minimumSize: WidgetStateProperty.all<Size>(const Size(0, 34)),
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
          : (filled ? onPrimary : mc.inkSecondary),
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

/// 设置对话框返回的结果。
class _SubStoreSettingsResult {
  const _SubStoreSettingsResult({
    required this.nodeBinary,
    required this.port,
    required this.dataDir,
  });

  final String nodeBinary;
  final int port;
  final String dataDir;
}

/// Sub-Store 设置对话框：指定 Node 运行时路径、服务端口与数据目录。
class _SubStoreSettingsDialog extends StatefulWidget {
  const _SubStoreSettingsDialog({
    required this.nodeBinary,
    required this.port,
    required this.dataDir,
  });

  final String nodeBinary;
  final int port;
  final String dataDir;

  @override
  State<_SubStoreSettingsDialog> createState() =>
      _SubStoreSettingsDialogState();
}

class _SubStoreSettingsDialogState extends State<_SubStoreSettingsDialog> {
  late final TextEditingController _nodeCtrl =
      TextEditingController(text: widget.nodeBinary);
  late final TextEditingController _portCtrl =
      TextEditingController(text: widget.port.toString());
  late final TextEditingController _dataCtrl =
      TextEditingController(text: widget.dataDir);
  String? _error;

  @override
  void dispose() {
    _nodeCtrl.dispose();
    _portCtrl.dispose();
    _dataCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final portText = _portCtrl.text.trim();
    final port = int.tryParse(portText);
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = '端口必须是 1-65535 之间的整数');
      return;
    }
    Navigator.of(context).pop(_SubStoreSettingsResult(
      nodeBinary: _nodeCtrl.text.trim(),
      port: port,
      dataDir: _dataCtrl.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return AlertDialog(
      backgroundColor: mc.surface,
      title: const Text('Sub-Store 设置'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '若启动时提示「找不到 Node 运行时」，可在此指定本机的 Node 可执行文件路径；留空则自动在包内 substore 目录与系统 PATH 中探测。',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: mc.inkSecondary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nodeCtrl,
                style: MerdianTheme.mono(size: 12.5),
                decoration: const InputDecoration(
                  labelText: 'Node 可执行文件路径',
                  hintText: '例如 C:/Program Files/nodejs/node.exe',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _portCtrl,
                keyboardType: TextInputType.number,
                style: MerdianTheme.mono(size: 12.5),
                decoration: const InputDecoration(
                  labelText: '服务端口',
                  hintText: '3001',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dataCtrl,
                style: MerdianTheme.mono(size: 12.5),
                decoration: const InputDecoration(
                  labelText: '数据目录（留空使用默认）',
                  hintText: '例如 D:/Merdian/substore-data',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 12, color: mc.danger),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        _ToolButton(
          label: '取消',
          icon: Icons.close_outlined,
          onPressed: () => Navigator.of(context).pop(),
        ),
        _ToolButton(
          label: '保存并应用',
          icon: Icons.check_outlined,
          filled: true,
          onPressed: _submit,
        ),
      ],
    );
  }
}
