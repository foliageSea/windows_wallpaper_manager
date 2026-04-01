import 'package:flutter/cupertino.dart';
import '../models/wallpaper_history.dart';
import '../database_helper.dart';
import 'package:intl/intl.dart';

/// 显示器历史记录面板组件
/// 显示当前选中壁纸在哪些显示器上应用过的历史
class MonitorHistoryPanel extends StatefulWidget {
  final String? imagePath;
  final Future<bool> Function(WallpaperHistory record)? onQuickApply;

  const MonitorHistoryPanel({
    super.key,
    required this.imagePath,
    this.onQuickApply,
  });

  @override
  State<MonitorHistoryPanel> createState() => _MonitorHistoryPanelState();
}

class _MonitorHistoryPanelState extends State<MonitorHistoryPanel> {
  List<WallpaperHistory> _history = [];
  bool _isLoading = false;
  bool _isApplying = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void didUpdateWidget(MonitorHistoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    if (widget.imagePath == null) {
      if (mounted) {
        setState(() {
          _history = [];
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final dbHelper = DatabaseHelper();
      final history = await dbHelper.getHistory(widget.imagePath!);
      if (mounted) {
        setState(() {
          _history = history;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _confirmAndApply(WallpaperHistory record) async {
    if (widget.onQuickApply == null) return;
    if (_isApplying) return;

    final shouldApply = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('确认应用'),
        content: const Text('将按该条记录的显示器与参数快速应用壁纸。'),
        actions: [
          CupertinoDialogAction(
            child: const Text('取消'),
            onPressed: () => Navigator.pop(context, false),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('应用'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (shouldApply != true) return;

    if (mounted) {
      setState(() {
        _isApplying = true;
      });
    }

    try {
      final ok = await widget.onQuickApply!.call(record);
      if (ok) {
        await _loadHistory();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isApplying = false;
        });
      }
    }
  }

  String _formatDateTime(DateTime dt) {
    return DateFormat('MM-dd HH:mm').format(dt);
  }

  String _getMonitorDisplayName(WallpaperHistory record) {
    return record.monitorName ?? '所有显示器';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imagePath == null) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: CupertinoColors.black.withOpacity(0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CupertinoColors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.time,
                  color: CupertinoColors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Text(
                  '应用历史',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.white,
                  ),
                ),
                const Spacer(),
                if (_isApplying) ...[
                  const CupertinoActivityIndicator(radius: 8),
                  const SizedBox(width: 8),
                ],
                if (_history.isNotEmpty)
                  Text(
                    '${_history.length} 条记录',
                    style: TextStyle(
                      fontSize: 12,
                      color: CupertinoColors.white.withOpacity(0.5),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CupertinoActivityIndicator())
                : _history.isEmpty
                ? Center(
                    child: Text(
                      '暂无应用记录',
                      style: TextStyle(
                        color: CupertinoColors.white.withOpacity(0.5),
                        fontSize: 14,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _history.length,
                    itemBuilder: (context, index) {
                      final record = _history[index];
                      return _buildHistoryItem(record);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryItem(WallpaperHistory record) {
    final monitorName = _getMonitorDisplayName(record);
    final hasAdjustments = record.brightness != 0.0 || record.contrast != 0.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: (widget.onQuickApply == null || _isApplying)
          ? null
          : () => _confirmAndApply(record),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: record.monitorName == null
                    ? CupertinoColors.activeBlue
                    : CupertinoColors.activeGreen,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    monitorName,
                    style: const TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (hasAdjustments)
                    Text(
                      '亮度: ${(record.brightness * 100).toStringAsFixed(0)}%  对比度: ${(record.contrast * 100).toStringAsFixed(0)}%',
                      style: TextStyle(
                        color: CupertinoColors.white.withOpacity(0.5),
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              _formatDateTime(record.appliedAt),
              style: TextStyle(
                color: CupertinoColors.white.withOpacity(0.5),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
