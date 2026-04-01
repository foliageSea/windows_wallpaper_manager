import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';

/// 控制面板组件（窄屏和宽屏通用）
class ControlPanelWidget extends StatefulWidget {
  final double brightness;
  final double contrast;
  final String selectedMonitor;
  final Map<String, String?> monitors;
  final bool isLoading;
  final String? selectedImagePath;
  final Function(double) onBrightnessChanged;
  final Function(double) onContrastChanged;
  final Function(String) onMonitorSelected;
  final VoidCallback onImport;
  final VoidCallback onApply;
  final bool useSpacer;

  const ControlPanelWidget({
    super.key,
    required this.brightness,
    required this.contrast,
    required this.selectedMonitor,
    required this.monitors,
    required this.isLoading,
    required this.selectedImagePath,
    required this.onBrightnessChanged,
    required this.onContrastChanged,
    required this.onMonitorSelected,
    required this.onImport,
    required this.onApply,
    this.useSpacer = true,
  });

  @override
  State<ControlPanelWidget> createState() => _ControlPanelWidgetState();
}

class _ControlPanelWidgetState extends State<ControlPanelWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CupertinoColors.black.withOpacity(0.6), // 黑色透明背景
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CupertinoColors.white.withOpacity(0.1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '控制面板',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: CupertinoColors.white,
              ),
            ),
            const SizedBox(height: 16),
            _buildBrightnessSlider(),
            const SizedBox(height: 16),
            _buildContrastSlider(),
            const SizedBox(height: 16),
            _buildMonitorSelector(),
            if (widget.useSpacer) ...[
              const Spacer(),
              const SizedBox(height: 16),
            ] else ...[
              const SizedBox(height: 16),
            ],
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  /// 构建亮度调节滑块
  Widget _buildBrightnessSlider() {
    return Listener(
      onPointerSignal: (pointerSignal) {
        if (pointerSignal is PointerScrollEvent &&
            widget.selectedImagePath != null &&
            !widget.isLoading) {
          setState(() {
            // 每次滚动调整 0.01 的步长，dy 为负表示向上滚动
            double delta = pointerSignal.scrollDelta.dy < 0 ? 0.01 : -0.01;
            widget.onBrightnessChanged(
              (widget.brightness + delta).clamp(-1.0, 1.0),
            );
          });
        }
      },
      child: Row(
        children: [
          const Text('亮度:', style: TextStyle(color: CupertinoColors.white)),
          Expanded(
            child: CupertinoSlider(
              value: widget.brightness,
              min: -1.0,
              max: 1.0,
              onChanged: (widget.selectedImagePath == null || widget.isLoading)
                  ? null
                  : (value) {
                      widget.onBrightnessChanged(value);
                    },
            ),
          ),
          Text(
            widget.brightness.toStringAsFixed(2),
            style: const TextStyle(color: CupertinoColors.white),
          ),
        ],
      ),
    );
  }

  /// 构建对比度调节滑块
  Widget _buildContrastSlider() {
    return Listener(
      onPointerSignal: (pointerSignal) {
        if (pointerSignal is PointerScrollEvent &&
            widget.selectedImagePath != null &&
            !widget.isLoading) {
          setState(() {
            // 每次滚动调整 0.01 的步长，dy 为负表示向上滚动
            double delta = pointerSignal.scrollDelta.dy < 0 ? 0.01 : -0.01;
            widget.onContrastChanged(
              (widget.contrast + delta).clamp(-1.0, 1.0),
            );
          });
        }
      },
      child: Row(
        children: [
          const Text('对比度:', style: TextStyle(color: CupertinoColors.white)),
          Expanded(
            child: CupertinoSlider(
              value: widget.contrast,
              min: -1.0,
              max: 1.0,
              onChanged: (widget.selectedImagePath == null || widget.isLoading)
                  ? null
                  : (value) {
                      widget.onContrastChanged(value);
                    },
            ),
          ),
          Text(
            widget.contrast.toStringAsFixed(2),
            style: const TextStyle(color: CupertinoColors.white),
          ),
        ],
      ),
    );
  }

  /// 构建显示器选择下拉框
  Widget _buildMonitorSelector() {
    return Row(
      children: [
        const Text('显示器:', style: TextStyle(color: CupertinoColors.white)),
        const SizedBox(width: 16),
        Expanded(
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () {
              showCupertinoModalPopup(
                context: context,
                builder: (context) => Container(
                  height: 300,
                  color: const Color(0xFF2C2C2E), // 深色背景
                  child: Column(
                    children: [
                      CupertinoNavigationBar(
                        backgroundColor: const Color(0xFF1C1C1E),
                        middle: const Text('选择显示器'),
                        leading: CupertinoButton(
                          padding: EdgeInsets.zero,
                          child: const Text('取消'),
                          onPressed: () => Navigator.pop(context),
                        ),
                        trailing: CupertinoButton(
                          padding: EdgeInsets.zero,
                          child: const Text('确定'),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          children: widget.monitors.keys.map((monitor) {
                            return CupertinoListTile(
                              title: Text(
                                monitor,
                                style: const TextStyle(
                                  color: CupertinoColors.white,
                                ),
                              ),
                              trailing: widget.selectedMonitor == monitor
                                  ? const Icon(
                                      CupertinoIcons.check_mark,
                                      color: CupertinoColors.activeBlue,
                                    )
                                  : null,
                              onTap: () {
                                widget.onMonitorSelected(monitor);
                                Navigator.pop(context);
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: CupertinoColors.systemGrey6.withOpacity(0.3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.selectedMonitor,
                    style: const TextStyle(color: CupertinoColors.white),
                  ),
                  const Icon(
                    CupertinoIcons.chevron_down,
                    size: 16,
                    color: CupertinoColors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 构建底部操作按钮（导入和应用）
  Widget _buildActionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        SizedBox(
          width: 120,
          height: 36,
          child: CupertinoButton.filled(
            padding: EdgeInsets.zero,
            onPressed: widget.isLoading ? null : widget.onImport,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.square_arrow_up, size: 16),
                SizedBox(width: 6),
                Text('导入图片', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 120,
          height: 36,
          child: CupertinoButton.filled(
            padding: EdgeInsets.zero,
            onPressed: (widget.selectedImagePath == null || widget.isLoading)
                ? null
                : widget.onApply,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.check_mark_circled, size: 16),
                SizedBox(width: 6),
                Text('应用壁纸', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
