import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/merdian_theme.dart';

/// 沉浸式桌面标题栏：隐藏系统标题栏后用自绘标题栏承载窗口按钮。
class AppTitleBar extends StatelessWidget {
  const AppTitleBar({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: mc.surface,
        border: Border(bottom: BorderSide(color: mc.border, width: 1)),
      ),
      child: WindowCaption(
        brightness: Theme.of(context).brightness,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: mc.accent,
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.alt_route_rounded,
                size: 13,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 9),
            Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: mc.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
