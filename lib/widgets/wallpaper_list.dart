import 'dart:io';
import 'package:flutter/cupertino.dart';
import '../database_helper.dart';

/// 壁纸列表组件
class WallpaperListWidget extends StatefulWidget {
  final List<Map<String, dynamic>> wallpapers;
  final String? selectedImagePath;
  final Function(String) onSelect;
  final Function(String) onDelete;

  const WallpaperListWidget({
    super.key,
    required this.wallpapers,
    required this.selectedImagePath,
    required this.onSelect,
    required this.onDelete,
  });

  @override
  State<WallpaperListWidget> createState() => _WallpaperListWidgetState();
}

class _WallpaperListWidgetState extends State<WallpaperListWidget> {
  /// 缓存每个壁纸的显示器历史记录
  Map<String, List<String>> _monitorHistoryCache = {};

  @override
  void initState() {
    super.initState();
    _loadMonitorHistory();
  }

  @override
  void didUpdateWidget(WallpaperListWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 如果壁纸列表发生变化，重新加载历史
    if (oldWidget.wallpapers.length != widget.wallpapers.length) {
      _loadMonitorHistory();
    }
  }

  /// 加载所有壁纸的显示器历史记录
  Future<void> _loadMonitorHistory() async {
    final dbHelper = DatabaseHelper();
    final newCache = <String, List<String>>{};

    for (final wallpaper in widget.wallpapers) {
      final imagePath = wallpaper['image_path'] as String;
      final history = await dbHelper.getHistory(imagePath);

      // 提取唯一的显示器名称
      final monitors = history
          .map((h) => h.monitorName ?? '所有显示器')
          .toSet()
          .toList();

      if (monitors.isNotEmpty) {
        newCache[imagePath] = monitors;
      }
    }

    if (mounted) {
      setState(() {
        _monitorHistoryCache = newCache;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.wallpapers.isEmpty) {
      return const SizedBox.shrink();
    }

    // 根据可用宽度动态计算列数
    return LayoutBuilder(
      builder: (context, constraints) {
        // 计算合适的列数：每列至少 150px
        int crossAxisCount = (constraints.maxWidth / 150).floor();
        crossAxisCount = crossAxisCount.clamp(2, 6); // 限制在 2-6 列之间

        return Container(
          constraints: const BoxConstraints(maxHeight: 300),
          child: GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 12.0,
              mainAxisSpacing: 12.0,
              childAspectRatio: 16 / 9,
            ),
            itemCount: widget.wallpapers.length,
            itemBuilder: (context, index) {
              final wallpaper = widget.wallpapers[index];
              final imagePath = wallpaper['image_path'] as String;
              final isSelected = imagePath == widget.selectedImagePath;
              final monitors = _monitorHistoryCache[imagePath] ?? [];

              return GestureDetector(
                onTap: () => widget.onSelect(imagePath),
                child: Container(
                  decoration: BoxDecoration(
                    color: CupertinoColors.black.withOpacity(0.3), // 黑色透明背景
                    border: Border.all(
                      color: isSelected
                          ? CupertinoColors.activeBlue
                          : CupertinoColors.white.withOpacity(0.1),
                      width: isSelected ? 3.0 : 1.0,
                    ),
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5.0),
                        child: Image.file(
                          File(imagePath),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const Center(
                              child: Icon(CupertinoIcons.photo, color: CupertinoColors.systemGrey),
                            );
                          },
                        ),
                      ),
                      // 删除按钮
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => widget.onDelete(imagePath),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: CupertinoColors.systemRed,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(4),
                            child: const Icon(
                              CupertinoIcons.xmark,
                              size: 16,
                              color: CupertinoColors.white,
                            ),
                          ),
                        ),
                      ),
                      // 显示器历史标签
                      if (monitors.isNotEmpty)
                        Positioned(
                          bottom: 4,
                          left: 4,
                          right: 4,
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: monitors.map((monitor) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: monitor == '所有显示器'
                                      ? CupertinoColors.activeBlue.withOpacity(0.8)
                                      : CupertinoColors.activeGreen.withOpacity(0.8),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  monitor,
                                  style: const TextStyle(
                                    color: CupertinoColors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
