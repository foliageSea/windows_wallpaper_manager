import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:window_manager/window_manager.dart';
import 'package:tray_manager/tray_manager.dart';

/// 自定义标题栏组件
class CustomTitleBar extends StatelessWidget {
  const CustomTitleBar({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (details) {
        // 开始拖动时移动窗口
        windowManager.startDragging();
      },
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              CupertinoColors.black.withOpacity(0.8), // 顶部更不透明
              CupertinoColors.black.withOpacity(0.4), // 底部更透明
            ],
          ),
        ),
        child: Row(
          children: [
            // 左侧：MacOS 风格红绿灯按钮
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 关闭按钮（红色）
                  _buildMacOSButton(
                    color: const Color(0xFFFF5F57),
                    icon: CupertinoIcons.xmark,
                    iconSize: 10,
                    onTap: () async {
                      final isPreventClose = await windowManager.isPreventClose();
                      if (!isPreventClose) {
                        await windowManager.close();
                      } else {
                        await windowManager.hide();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  // 最小化按钮（黄色）
                  _buildMacOSButton(
                    color: const Color(0xFFFFBD2E),
                    icon: CupertinoIcons.minus,
                    iconSize: 10,
                    onTap: () => windowManager.minimize(),
                  ),
                  const SizedBox(width: 8),
                  // 最大化按钮（绿色）
                  _buildMacOSButton(
                    color: const Color(0xFF28C940),
                    icon: CupertinoIcons.add,
                    iconSize: 10,
                    onTap: () async {
                      final isMaximized = await windowManager.isMaximized();
                      if (isMaximized) {
                        await windowManager.unmaximize();
                      } else {
                        await windowManager.maximize();
                      }
                    },
                  ),
                ],
              ),
            ),
            // 中间：标题
            Expanded(
              child: Center(
                child: Text(
                  'Wallpaper Manager',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.white,
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // 右侧：托盘图标快捷入口
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  trayManager.popUpContextMenu();
                },
                child: const Icon(
                  CupertinoIcons.sidebar_right,
                  size: 18,
                  color: CupertinoColors.white,
                  shadows: [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建 MacOS 风格红绿灯按钮
  Widget _buildMacOSButton({
    required Color color,
    required IconData icon,
    double iconSize = 10,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(
            color: Colors.black.withOpacity(0.1),
            width: 0.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 1,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            icon,
            size: iconSize,
            color: Colors.black.withOpacity(0.5),
          ),
        ),
      ),
    );
  }
}
