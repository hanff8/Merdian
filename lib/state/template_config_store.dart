import 'package:flutter/widgets.dart';

import '../ui/widgets/json_code_viewer.dart';

/// 跨页面共享的模板配置草稿。
///
/// 「模板与部署」生成或手动编辑的 sing-box 配置 JSON 与
/// 「路由与 DNS · 路由编辑」共用同一份文本：
/// 在模板页生成、在路由页调整策略组与规则，再回到模板页推送，
/// 中途切换页面不会丢失编辑内容。
class TemplateConfigStore {
  /// 带 JSON 语法高亮的控制器；仍是 [TextEditingController] 子类，
  /// 「路由与 DNS · 路由编辑」等既有消费方无需改动。
  final JsonSyntaxEditingController controller = JsonSyntaxEditingController();

  /// 生成草稿所用的模板；重新进入模板页时据此恢复下拉框选项。
  String? selectedTemplateId;

  /// 最近一次生成的节点数、分组标签与告警，供模板页恢复预览摘要。
  int nodeCount = 0;
  List<String> groupTags = const [];
  List<String> warnings = const [];

  String get text => controller.text;

  bool get hasConfig => controller.text.trim().isNotEmpty;

  /// 清空草稿与随附的生成摘要。
  void reset() {
    controller.clear();
    nodeCount = 0;
    groupTags = const [];
    warnings = const [];
  }

  void dispose() => controller.dispose();
}
