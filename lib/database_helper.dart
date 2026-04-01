import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'models/wallpaper_history.dart';

/// 数据库帮助类，用于管理壁纸调整参数的存储
class DatabaseHelper {
  // 单例模式实现
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static sqlite.Database? _database;

  /// 获取数据库实例，如果未初始化则先初始化
  Future<sqlite.Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// 初始化数据库
  ///
  /// 初始化 sqlite3 并创建/升级表。
  /// 数据库文件保存在应用支持目录下的 wallpaper_manager.db
  Future<sqlite.Database> _initDatabase() async {
    // 获取应用支持目录
    final appDocDir = await getApplicationSupportDirectory();
    final dbPath = join(appDocDir.path, 'wallpaper_manager.db');

    // sqlite3 是同步 API；这里保留 async 接口以匹配调用方。
    final db = sqlite.sqlite3.open(dbPath);

    // 基础 PRAGMA
    db.execute('PRAGMA foreign_keys = ON;');

    const targetVersion = 3;
    final oldVersion = _getUserVersion(db);

    if (oldVersion == 0) {
      // 新建数据库
      _createSettingsTable(db);
      _createHistoryTable(db);
      _setUserVersion(db, targetVersion);
      return db;
    }

    if (oldVersion < 2) {
      // 版本 2：新增历史表
      _createHistoryTable(db);
    }

    if (oldVersion < 3) {
      // 版本 3：移除 monitor_id 列，只保留 monitor_name
      db.execute('DROP TABLE IF EXISTS wallpaper_history');
      _createHistoryTable(db);
    }

    // 兼容性：确保 settings 表存在（避免历史版本或损坏库缺表）
    _createSettingsTable(db);

    _setUserVersion(db, targetVersion);
    return db;
  }

  int _getUserVersion(sqlite.Database db) {
    final row = db.select('PRAGMA user_version;').first;
    final v = row['user_version'];
    if (v is int) return v;
    if (v is BigInt) return v.toInt();
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  void _setUserVersion(sqlite.Database db, int version) {
    db.execute('PRAGMA user_version = $version;');
  }

  void _createSettingsTable(sqlite.Database db) {
    db.execute('''
      CREATE TABLE IF NOT EXISTS wallpaper_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        image_path TEXT UNIQUE,
        brightness REAL,
        contrast REAL
      )
    ''');
  }

  /// 保存壁纸设置
  ///
  /// 将指定图片的 [imagePath] 及其 [brightness] 和 [contrast] 保存到数据库中。
  /// 如果该图片路径已经存在，则更新参数；否则插入新记录。
  Future<void> saveSettings(
    String imagePath,
    double brightness,
    double contrast,
  ) async {
    final db = await database;
    db.execute(
      '''
      INSERT INTO wallpaper_settings (image_path, brightness, contrast)
      VALUES (?, ?, ?)
      ON CONFLICT(image_path) DO UPDATE SET
        brightness = excluded.brightness,
        contrast = excluded.contrast
      ''',
      [imagePath, brightness, contrast],
    );
  }

  /// 获取指定壁纸的设置
  ///
  /// 根据 [imagePath] 从数据库中查询并返回包含 brightness 和 contrast 的 Map。
  /// 如果找不到，则返回 null。
  Future<Map<String, dynamic>?> getSettings(String imagePath) async {
    final db = await database;
    final rows = db.select(
      'SELECT id, image_path, brightness, contrast FROM wallpaper_settings WHERE image_path = ? LIMIT 1',
      [imagePath],
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    return {
      'id': row['id'],
      'image_path': row['image_path'],
      'brightness': _numToDouble(row['brightness']),
      'contrast': _numToDouble(row['contrast']),
    };
  }

  /// 获取所有壁纸的设置
  ///
  /// 返回数据库中所有壁纸的设置列表。
  Future<List<Map<String, dynamic>>> getAllSettings() async {
    final db = await database;
    final rows = db.select(
      'SELECT id, image_path, brightness, contrast FROM wallpaper_settings',
    );
    return rows
        .map(
          (row) => {
            'id': row['id'],
            'image_path': row['image_path'],
            'brightness': _numToDouble(row['brightness']),
            'contrast': _numToDouble(row['contrast']),
          },
        )
        .toList();
  }

  /// 删除指定壁纸的设置
  ///
  /// 根据 [imagePath] 从数据库中删除记录。
  Future<void> deleteSettings(String imagePath) async {
    final db = await database;
    db.execute('DELETE FROM wallpaper_settings WHERE image_path = ?', [
      imagePath,
    ]);
  }

  /// 创建壁纸应用历史记录表
  void _createHistoryTable(sqlite.Database db) {
    db.execute('''
      CREATE TABLE wallpaper_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        image_path TEXT NOT NULL,
        monitor_name TEXT,
        brightness REAL NOT NULL,
        contrast REAL NOT NULL,
        applied_at TEXT NOT NULL
      )
    ''');
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_wallpaper_history_image_path ON wallpaper_history(image_path)',
    );
  }

  /// 保存壁纸应用历史记录
  Future<void> saveHistory(
    String imagePath,
    String? monitorName,
    double brightness,
    double contrast,
  ) async {
    final db = await database;
    db.execute(
      '''
      INSERT INTO wallpaper_history (image_path, monitor_name, brightness, contrast, applied_at)
      VALUES (?, ?, ?, ?, ?)
      ''',
      [
        imagePath,
        monitorName,
        brightness,
        contrast,
        DateTime.now().toIso8601String(),
      ],
    );
  }

  /// 获取指定壁纸的所有历史记录
  Future<List<WallpaperHistory>> getHistory(String imagePath) async {
    final db = await database;
    final rows = db.select(
      '''
      SELECT id, image_path, monitor_name, brightness, contrast, applied_at
      FROM wallpaper_history
      WHERE image_path = ?
      ORDER BY applied_at DESC
      ''',
      [imagePath],
    );

    return rows
        .map(
          (row) => WallpaperHistory.fromMap({
            'id': row['id'],
            'image_path': row['image_path'],
            'monitor_name': row['monitor_name'],
            'brightness': _numToDouble(row['brightness']),
            'contrast': _numToDouble(row['contrast']),
            'applied_at': row['applied_at'],
          }),
        )
        .toList();
  }

  /// 获取指定壁纸的最新历史记录
  Future<WallpaperHistory?> getLatestHistory(String imagePath) async {
    final db = await database;
    final rows = db.select(
      '''
      SELECT id, image_path, monitor_name, brightness, contrast, applied_at
      FROM wallpaper_history
      WHERE image_path = ?
      ORDER BY applied_at DESC
      LIMIT 1
      ''',
      [imagePath],
    );

    if (rows.isEmpty) return null;
    final row = rows.first;
    return WallpaperHistory.fromMap({
      'id': row['id'],
      'image_path': row['image_path'],
      'monitor_name': row['monitor_name'],
      'brightness': _numToDouble(row['brightness']),
      'contrast': _numToDouble(row['contrast']),
      'applied_at': row['applied_at'],
    });
  }

  double _numToDouble(Object? value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is BigInt) return value.toDouble();
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }
}
