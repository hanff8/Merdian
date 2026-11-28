import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/models/profile_entry.dart';
import '../../core/models/telemetry_snapshot.dart';
import '../../state/app_controller.dart';
import '../theme/meridian_theme.dart';

class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  final Set<String> _refreshingIds = {};

  Future<void> _refreshOne(ProfileEntry entry) async {
    setState(() => _refreshingIds.add(entry.id));
    try {
      await widget.controller.refreshSubscription(entry.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('订阅「${entry.name}」已同步最新节点')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _refreshingIds.remove(entry.id));
      }
    }
  }

  Future<void> _showAddSubscriptionDialog() async {
    final urlCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    var submitting = false;
    String? errText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final mc = ctx.mc;
          return AlertDialog(
            title: const Text('添加远程订阅', style: TextStyle(fontSize: 16)),
            content: SizedBox(
              width: 460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '支持 sing-box 原生 JSON 订阅、Base64 订阅及多协议节点列表 (VLESS / VMess / Trojan / SS / Hysteria2 / TUIC)',
                    style: TextStyle(fontSize: 12, color: mc.inkSecondary),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '备注名称 (可选，留空自动识别)',
                      hintText: '例如：主力亚太专线',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: '订阅 URL',
                      hintText: 'https://example.com/api/v1/client/subscribe?token=...',
                      suffixIcon: IconButton(
                        tooltip: '粘贴剪贴板',
                        icon: const Icon(Icons.content_paste_rounded, size: 17),
                        onPressed: () async {
                          final clip = await Clipboard.getData('text/plain');
                          if (clip?.text != null) {
                            urlCtrl.text = clip!.text!.trim();
                          }
                        },
                      ),
                    ),
                  ),
                  if (errText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errText!,
                      style: TextStyle(fontSize: 12, color: mc.danger),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        final url = urlCtrl.text.trim();
                        if (!url.startsWith('http://') &&
                            !url.startsWith('https://')) {
                          setModalState(() => errText = '请输入以 http:// 或 https:// 开头的订阅地址');
                          return;
                        }
                        setModalState(() {
                          submitting = true;
                          errText = null;
                        });
                        try {
                          await widget.controller.importSubscriptionUrl(
                            url: url,
                            customName: nameCtrl.text,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        } catch (e) {
                          setModalState(() {
                            submitting = false;
                            errText = '$e'.replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: submitting
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('拉取并导入'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showImportContentDialog() async {
    final nameCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    String? errText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final mc = ctx.mc;
          return AlertDialog(
            title: const Text('导入节点链接或 sing-box JSON', style: TextStyle(fontSize: 16)),
            content: SizedBox(
              width: 540,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: '配置名称',
                            hintText: '例如：自建 Reality 节点组',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData('text/plain');
                          if (clip?.text != null) {
                            contentCtrl.text = clip!.text!;
                          }
                        },
                        icon: const Icon(Icons.content_paste_rounded, size: 16),
                        label: const Text('粘贴剪贴板'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: contentCtrl,
                    maxLines: 9,
                    style: MeridianTheme.mono(size: 12, color: mc.inkPrimary),
                    decoration: const InputDecoration(
                      alignLabelWithHint: true,
                      labelText: '每行一条分享链接 (vless://, hy2://, vmess://, ss://, trojan://) 或完整 JSON',
                    ),
                  ),
                  if (errText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errText!,
                      style: TextStyle(fontSize: 12, color: mc.danger),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () async {
                  try {
                    await widget.controller.importLocalContent(
                      name: nameCtrl.text,
                      content: contentCtrl.text,
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  } catch (e) {
                    setModalState(() {
                      errText = '$e'.replaceFirst('FormatException: ', '');
                    });
                  }
                },
                child: const Text('解析并保存'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showConfigInspector({ProfileEntry? editableEntry}) async {
    final initialJson = editableEntry?.hasRawJson == true
        ? editableEntry!.rawSingBoxJson!
        : widget.controller.buildActiveConfigJson();
    final editorCtrl = TextEditingController(text: initialJson);
    String? checkStatus;
    bool checkOk = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final mc = ctx.mc;
          return AlertDialog(
            title: Row(
              children: [
                Text(
                  editableEntry != null
                      ? '配置 JSON 检视与编辑 · ${editableEntry.name}'
                      : '合成运行态 sing-box v1.14 配置',
                  style: const TextStyle(fontSize: 15.5),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '复制完整 JSON',
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: editorCtrl.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('已复制 JSON 到剪贴板')),
                    );
                  },
                ),
              ],
            ),
            content: SizedBox(
              width: 660,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: editorCtrl,
                    maxLines: 16,
                    style: MeridianTheme.mono(size: 11.8, color: mc.inkPrimary),
                  ),
                  if (checkStatus != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      checkStatus!,
                      style: TextStyle(
                        fontSize: 12,
                        color: checkOk ? mc.signalUp : mc.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final msg = await widget.controller.validateConfigJson(
                      editorCtrl.text,
                    );
                    setModalState(() {
                      checkOk = true;
                      checkStatus = msg;
                    });
                  } catch (e) {
                    setModalState(() {
                      checkOk = false;
                      checkStatus = '$e'.replaceFirst('Exception: ', '');
                    });
                  }
                },
                icon: const Icon(Icons.verified_outlined, size: 16),
                label: const Text('核心语法校验'),
              ),
              if (editableEntry != null)
                FilledButton(
                  onPressed: () async {
                    try {
                      await widget.controller.saveCustomRawJson(
                        editableEntry.id,
                        editorCtrl.text,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setModalState(() {
                        checkOk = false;
                        checkStatus = '$e'.replaceFirst('Exception: ', '');
                      });
                    }
                  },
                  child: const Text('保存为原生 JSON'),
                ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ctrl = widget.controller;
    final profiles = ctrl.profiles;
    final dateFmt = DateFormat('yyyy-MM-dd HH:mm');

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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '订阅与配置文件管理',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: mc.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '支持远程机场订阅、多协议分享链接自动合成与 sing-box v1.14 原生 JSON 托管',
                    style: TextStyle(fontSize: 12.5, color: mc.inkSecondary),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showConfigInspector(),
                    icon: const Icon(Icons.code_rounded, size: 16),
                    label: const Text('检视运行配置'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _showImportContentDialog,
                    icon: const Icon(Icons.post_add_rounded, size: 16),
                    label: const Text('导入链接 / JSON'),
                  ),
                  FilledButton.icon(
                    onPressed: _showAddSubscriptionDialog,
                    icon: const Icon(Icons.add_link_rounded, size: 17),
                    label: const Text('添加远程订阅'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView.separated(
              itemCount: profiles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final entry = profiles[index];
                final isActive = entry.id == ctrl.activeProfile?.id;
                final isRefreshing = _refreshingIds.contains(entry.id);
                final quota = entry.quota;

                return Container(
                  decoration: BoxDecoration(
                    color: mc.surface,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: isActive ? mc.accent : mc.border,
                      width: isActive ? 1.4 : 1.0,
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: isActive ? mc.accent : mc.borderStrong,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              entry.name,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: mc.inkPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? mc.accentSoft
                                  : mc.surfaceRecessed,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: mc.border),
                            ),
                            child: Text(
                              isActive ? '当前启用 · ${entry.kind.label}' : entry.kind.label,
                              style: MeridianTheme.mono(
                                size: 11,
                                color: isActive ? mc.accent : mc.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 18,
                        runSpacing: 6,
                        children: [
                          Text(
                            '节点数量: ${entry.nodes.length}',
                            style: MeridianTheme.mono(
                              size: 12,
                              color: mc.inkSecondary,
                            ),
                          ),
                          Text(
                            '更新时间: ${dateFmt.format(entry.updatedAt)}',
                            style: MeridianTheme.mono(
                              size: 12,
                              color: mc.inkMuted,
                            ),
                          ),
                          if (entry.subscriptionUrl.isNotEmpty)
                            Text(
                              entry.subscriptionUrl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MeridianTheme.mono(
                                size: 11.5,
                                color: mc.inkMuted,
                              ),
                            ),
                        ],
                      ),
                      if (quota != null && quota.totalBytes > 0) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: quota.usageRatio,
                            minHeight: 6,
                            backgroundColor: mc.surfaceRecessed,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              quota.usageRatio > 0.85 ? mc.warning : mc.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              '已用 ${formatBytes(quota.usedBytes)} / 总计 ${formatBytes(quota.totalBytes)}',
                              style: MeridianTheme.mono(
                                size: 11.5,
                                color: mc.inkSecondary,
                              ),
                            ),
                            const Spacer(),
                            if (quota.expireDate != null)
                              Text(
                                '到期 ${DateFormat('yyyy-MM-dd').format(quota.expireDate!)}',
                                style: MeridianTheme.mono(
                                  size: 11.5,
                                  color: mc.inkMuted,
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (!isActive)
                            FilledButton.tonal(
                              onPressed: () => ctrl.selectProfile(entry.id),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('设为活动配置'),
                            )
                          else
                            Text(
                              '已绑定到当前隧道',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: mc.signalUp,
                              ),
                            ),
                          const Spacer(),
                          if (entry.kind == ProfileKind.subscription &&
                              entry.subscriptionUrl.isNotEmpty)
                            TextButton.icon(
                              onPressed: isRefreshing
                                  ? null
                                  : () => _refreshOne(entry),
                              icon: isRefreshing
                                  ? const SizedBox(
                                      width: 13,
                                      height: 13,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                      ),
                                    )
                                  : const Icon(Icons.sync_rounded, size: 16),
                              label: const Text('同步订阅'),
                            ),
                          TextButton.icon(
                            onPressed: () =>
                                _showConfigInspector(editableEntry: entry),
                            icon: const Icon(
                              Icons.edit_note_rounded,
                              size: 17,
                            ),
                            label: const Text('JSON 编辑'),
                          ),
                          if (profiles.length > 1)
                            IconButton(
                              tooltip: '删除配置',
                              onPressed: () => ctrl.deleteProfile(entry.id),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: mc.danger,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
