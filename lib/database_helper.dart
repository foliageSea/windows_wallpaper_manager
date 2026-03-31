import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'models/wallpaper_history.dart';

/// 数据库帮助类，用于管理壁纸调整参数的存储
class DatabaseHelper {
  // 单例模式实现
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  /// 获取数据库实例，如果未初始化则先初始化
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// 初始化数据库
  ///
  /// 初始化 sqflite_common_ffi 并创建 wallpaper_settings 表。
  /// 数据库文件保存在应用文档目录下的 wallpaper_manager.db
  Future<Database> _initDatabase() async {
    // 确保 ffi 数据库工厂已初始化（Windows 必须）
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    // 获取应用支持目录
    Directory appDocDir = await getApplicationSupportDirectory();
    String dbPath = join(appDocDir.path, 'wallpaper_manager.db');

    // 打开或创建数据库
    return await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, version) async {
          // 创建壁纸设置表
          await db.execute('''
            CREATE TABLE wallpaper_settings (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              image_path TEXT UNIQUE,
              brightness REAL,
              contrast REAL
            )
          ''');
          await _createHistoryTable(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createHistoryTable(db);
          }
          if (oldVersion < 3) {
            // 版本 3：移除 monitor_id 列，只保留 monitor_name
            await db.execute('DROP TABLE IF EXISTS wallpaper_history');
            await _createHistoryTable(db);
          }
        },
      ),
    );
  }

  /// 保存壁纸设置
  ///
  /// 将指定图片的 [imagePath] 及其 [brightness] 和 [contrast] 保存到数据库中。
  /// 如果该图片路径已经存在，则更新参数；否则插入新记录。
  Future<void> saveSettings(String imagePath, double brightness, double contrast) async {
    final db = await database;
    await db.insert(
      'wallpaper_settings',
      {
        'image_path': imagePath,
        'brightness': brightness,
        'contrast': contrast,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 获取指定壁纸的设置
  ///
  /// 根据 [imagePath] 从数据库中查询并返回包含 brightness 和 contrast 的 Map。
  /// 如果找不到，则返回 null。
  Future<Map<String, dynamic>?> getSettings(String imagePath) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'wallpaper_settings',
      where: 'image_path = ?',
      whereArgs: [imagePath],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  /// 获取所有壁纸的设置
  ///
  /// 返回数据库中所有壁纸的设置列表。
  Future<List<Map<String, dynamic>>> getAllSettings() async {
    final db = await database;
    return await db.query('wallpaper_settings');
  }

  /// 删除指定壁纸的设置
  ///
  /// 根据 [imagePath] 从数据库中删除记录。
  Future<void> deleteSettings(String imagePath) async {
    final db = await database;
    await db.delete(
      'wallpaper_settings',
      where: 'image_path = ?',
      whereArgs: [imagePath],
    );
  }

  /// 创建壁纸应用历史记录表
  Future<void> _createHistoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE wallpaper_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        image_path TEXT NOT NULL,
        monitor_name TEXT,
        brightness REAL NOT NULL,
        contrast REAL NOT NULL,
        applied_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX idx_wallpaper_history_image_path
      ON wallpaper_history(image_path)
    ''');
  }

  /// 保存壁纸应用历史记录
  Future<void> saveHistory(
    String imagePath,
    String? monitorName,
    double brightness,
    double contrast,
  ) async {
    final db = await database;
    await db.insert(
      'wallpaper_history',
      {
        'image_path': imagePath,
        'monitor_name': monitorName,
        'brightness': brightness,
        'contrast': contrast,
        'applied_at': DateTime.now().toIso8601String(),
      },
    );
  }

  /// 获取指定壁纸的所有历史记录
  Future<List<WallpaperHistory>> getHistory(String imagePath) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'wallpaper_history',
      where: 'image_path = ?',
      whereArgs: [imagePath],
      orderBy: 'applied_at DESC',
    );
    return maps.map((map) => WallpaperHistory.fromMap(map)).toList();
  }

  /// 获取指定壁纸的最新历史记录
  Future<WallpaperHistory?> getLatestHistory(String imagePath) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'wallpaper_history',
      where: 'image_path = ?',
      whereArgs: [imagePath],
      orderBy: 'applied_at DESC',
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return WallpaperHistory.fromMap(maps.first);
    }
    return null;
  }
}
