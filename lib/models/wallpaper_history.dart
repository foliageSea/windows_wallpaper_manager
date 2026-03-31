/// 壁纸应用历史记录模型
class WallpaperHistory {
  final int? id;
  final String imagePath;
  /// 显示器名称，null 表示所有显示器
  final String? monitorName;
  final double brightness;
  final double contrast;
  final DateTime appliedAt;

  WallpaperHistory({
    this.id,
    required this.imagePath,
    this.monitorName,
    required this.brightness,
    required this.contrast,
    required this.appliedAt,
  });

  /// 从数据库 Map 转换为对象
  factory WallpaperHistory.fromMap(Map<String, dynamic> map) {
    return WallpaperHistory(
      id: map['id'] as int?,
      imagePath: map['image_path'] as String,
      monitorName: map['monitor_name'] as String?,
      brightness: map['brightness'] as double,
      contrast: map['contrast'] as double,
      appliedAt: DateTime.parse(map['applied_at'] as String),
    );
  }

  /// 转换为数据库 Map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'image_path': imagePath,
      'monitor_name': monitorName,
      'brightness': brightness,
      'contrast': contrast,
      'applied_at': appliedAt.toIso8601String(),
    };
  }
}
