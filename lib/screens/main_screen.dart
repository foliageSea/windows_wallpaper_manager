import 'dart:io';
import 'dart:ffi' hide Size;
import 'package:ffi/ffi.dart';
import 'package:flutter/cupertino.dart';
import 'package:window_manager/window_manager.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:win32/win32.dart';
import '../database_helper.dart';
import '../models/wallpaper_history.dart';
import '../widgets/custom_title_bar.dart';
import '../widgets/wallpaper_list.dart';
import '../widgets/control_panel.dart';
import '../widgets/image_processor.dart';
import '../widgets/monitor_history_panel.dart';

/// 主窗口组件，包含预览区、滑块、下拉框和按钮
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>
    with WindowListener, TrayListener {
  // 选中的图片路径
  String? _selectedImagePath;
  // 亮度值
  double _brightness = 0.0;
  // 对比度值
  double _contrast = 0.0;
  // 选中的显示器
  String _selectedMonitor = '所有显示器';
  // 显示器名称到设备路径的映射
  Map<String, String?> _monitors = {'所有显示器': null};
  // 是否正在加载中
  bool _isLoading = false;
  // 已导入的壁纸列表
  List<Map<String, dynamic>> _wallpapers = [];
  // 用于强制刷新壁纸列表的 Key
  int _wallpaperListRefreshKey = 0;

  Future<void> _showErrorDialog(String message) async {
    if (!mounted) return;
    await showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('错误'),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            child: const Text('确定'),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Future<void> _showInfoDialog({
    required String title,
    required String message,
  }) async {
    if (!mounted) return;
    await showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            child: const Text('确定'),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Future<bool> _applyWallpaperInternal({
    required String imagePath,
    required double brightness,
    required double contrast,
    required String selectedMonitor,
    bool showSuccessDialog = true,
  }) async {
    // Basic sanity check; prevents confusing COM errors.
    final sourceFile = File(imagePath);
    if (!await sourceFile.exists()) {
      await _showErrorDialog('文件不存在：$imagePath');
      return false;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final dbHelper = DatabaseHelper();
      await dbHelper.saveSettings(imagePath, brightness, contrast);

      var finalImagePath = imagePath;
      if (brightness != 0.0 || contrast != 0.0) {
        final processedPath = await compute(
          processImageInBackground,
          ImageProcessArgs(imagePath, brightness, contrast),
        );
        if (processedPath == null) {
          throw Exception('图片处理失败');
        }
        finalImagePath = processedPath;
      }

      // Convert paths for Win32.
      final pathPtr = finalImagePath.toNativeUtf16();

      final int hrInit = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
      final bool isInitializedHere = hrInit == S_OK || hrInit == S_FALSE;

      try {
        final desktopWallpaper = DesktopWallpaper.createInstance();

        // Resolve monitor device path.
        var resolvedMonitor = selectedMonitor;
        if (!_monitors.containsKey(resolvedMonitor)) {
          resolvedMonitor = '所有显示器';
        }

        final monitorPath = _monitors[resolvedMonitor];
        Pointer<Utf16> monitorPtr = nullptr;
        if (monitorPath != null) {
          monitorPtr = monitorPath.toNativeUtf16();
        }

        final hr = desktopWallpaper.setWallpaper(monitorPtr, pathPtr);

        if (monitorPtr != nullptr) {
          free(monitorPtr);
        }

        if (SUCCEEDED(hr)) {
          await dbHelper.saveHistory(
            imagePath,
            resolvedMonitor == '所有显示器' ? null : resolvedMonitor,
            brightness,
            contrast,
          );

          if (mounted) {
            setState(() {
              _wallpaperListRefreshKey++;
            });
          }

          if (showSuccessDialog) {
            await _showInfoDialog(title: '成功', message: '壁纸应用成功！');
          }
          return true;
        }

        await _showInfoDialog(title: '失败', message: '壁纸应用失败，请重试。');
        return false;
      } finally {
        free(pathPtr);
        if (isInitializedHere) {
          CoUninitialize();
        }
      }
    } catch (e) {
      await _showErrorDialog('发生错误：$e');
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<bool> _quickApplyFromHistory(WallpaperHistory record) async {
    final monitor = record.monitorName ?? '所有显示器';
    return _applyWallpaperInternal(
      imagePath: record.imagePath,
      brightness: record.brightness,
      contrast: record.contrast,
      selectedMonitor: monitor,
      showSuccessDialog: true,
    );
  }

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    trayManager.addListener(this);
    _initTray();
    _loadMonitors();
    _loadWallpapers();
  }

  /// 从数据库加载所有导入的壁纸
  Future<void> _loadWallpapers() async {
    final dbHelper = DatabaseHelper();
    final wallpapers = await dbHelper.getAllSettings();
    setState(() {
      _wallpapers = wallpapers;
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    trayManager.removeListener(this);
    super.dispose();
  }

  /// 初始化系统托盘图标和菜单
  Future<void> _initTray() async {
    // 设置托盘图标
    await trayManager.setIcon('assets/app_icon.ico');

    // 配置托盘菜单
    Menu menu = Menu(
      items: [
        MenuItem(key: 'show_window', label: '显示主界面'),
        MenuItem.separator(),
        MenuItem(key: 'exit_app', label: '退出'),
      ],
    );
    await trayManager.setContextMenu(menu);
  }

  /// 窗口关闭事件拦截：隐藏窗口而不是退出
  @override
  void onWindowClose() async {
    bool isPreventClose = await windowManager.isPreventClose();
    if (isPreventClose) {
      windowManager.hide();
    }
  }

  /// 窗口最小化事件拦截：隐藏窗口
  @override
  void onWindowMinimize() async {
    windowManager.hide();
  }

  /// 托盘图标被右键点击时：弹出菜单
  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  /// 托盘图标被点击时：恢复并聚焦窗口
  @override
  void onTrayIconMouseDown() {
    windowManager.show();
    windowManager.focus();
  }

  /// 托盘右键菜单项被点击时
  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    if (menuItem.key == 'show_window') {
      windowManager.show();
      windowManager.focus();
    } else if (menuItem.key == 'exit_app') {
      // 退出应用前先移除拦截关闭事件
      await windowManager.setPreventClose(false);
      await windowManager.close();
      exit(0);
    }
  }

  /// 使用 win32 IDesktopWallpaper 获取所有显示器列表
  void _loadMonitors() {
    // 尝试初始化 COM，如果已由 Flutter 初始化则复用
    final int hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    // S_OK 或 S_FALSE 表示当前线程由我们成功初始化
    final bool isInitializedHere = hr == S_OK || hr == S_FALSE;

    try {
      // 创建 IDesktopWallpaper COM 实例
      final desktopWallpaper = DesktopWallpaper.createInstance();
      final countPtr = calloc<Uint32>();

      // 获取显示器数量
      final countHr = desktopWallpaper.getMonitorDevicePathCount(countPtr);
      if (FAILED(countHr)) {
        free(countPtr);
        return;
      }

      final monitorCount = countPtr.value;
      final newMonitors = <String, String?>{'所有显示器': null};

      // 遍历所有显示器并获取其设备路径
      for (int i = 0; i < monitorCount; i++) {
        final pathPtr = calloc<Pointer<Utf16>>();
        final pathHr = desktopWallpaper.getMonitorDevicePathAt(i, pathPtr);

        if (SUCCEEDED(pathHr) && pathPtr.value != nullptr) {
          final devicePath = pathPtr.value.toDartString();
          newMonitors['显示器 ${i + 1}'] = devicePath;
          // 释放路径字符串内存
          CoTaskMemFree(pathPtr.value);
        }

        free(pathPtr);
      }

      free(countPtr);
      // 在 win32 ^5.0.0 版本后，COM 对象会由 Dart 垃圾回收器通过 Finalizer 自动释放
      // 手动调用 release() 会导致 Double Free，从而引发应用崩溃
      // desktopWallpaper.release();

      setState(() {
        _monitors = newMonitors;
        _selectedMonitor = '所有显示器';
      });
    } catch (e) {
      debugPrint('加载显示器失败：$e');
    } finally {
      // 仅在我们成功初始化的情况下释放 COM
      if (isInitializedHere) {
        CoUninitialize();
      }
    }
  }

  /// 获取结合了亮度和对比度的颜色矩阵
  /// 使用 ColorFilter.matrix 所需的 4x5 矩阵格式
  ///
  /// 使得 UI 滑块能实时更新图片预览效果
  List<double> get _imageColorMatrix {
    // 将对比度 -1.0 ~ 1.0 映射到 0.0 ~ 2.0 比例因子
    final double c = _contrast + 1.0;
    // 对比度偏移量，使 128 (中性灰) 保持不变
    final double contrastOffset = (1.0 - c) * 255.0 / 2.0;
    // 将亮度 -1.0 ~ 1.0 映射到 -255 ~ 255 的像素偏移
    final double brightnessOffset = _brightness * 255.0;

    // 总的通道偏移量
    final double offset = contrastOffset + brightnessOffset;

    return [
      c, 0, 0, 0, offset, // 红色通道
      0, c, 0, 0, offset, // 绿色通道
      0, 0, c, 0, offset, // 蓝色通道
      0, 0, 0, 1, 0, // Alpha 通道保持不变
    ];
  }

  /// 导入图片处理函数
  /// 打开文件选择器，允许用户选择图片文件（jpg, png 等）
  /// 选中后将图片复制到应用目录并从数据库恢复其亮度与对比度参数
  Future<void> _importImage() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
    );

    if (result != null && result.files.single.path != null) {
      String originalPath = result.files.single.path!;

      try {
        // 获取应用支持目录
        Directory appDocDir = await getApplicationSupportDirectory();
        Directory wallpapersDir = Directory(
          p.join(appDocDir.path, 'wallpapers'),
        );

        // 如果目录不存在则创建
        if (!await wallpapersDir.exists()) {
          await wallpapersDir.create(recursive: true);
        }

        // 获取文件名并在应用目录下构建新的文件路径
        String fileName = p.basename(originalPath);
        String newPath = p.join(wallpapersDir.path, fileName);

        // 复制文件到应用目录
        File originalFile = File(originalPath);
        await originalFile.copy(newPath);

        // 尝试从数据库获取该图片的调整参数
        final dbHelper = DatabaseHelper();
        var settings = await dbHelper.getSettings(newPath);

        // 如果数据库没有记录，保存默认设置
        if (settings == null) {
          await dbHelper.saveSettings(newPath, 0.0, 0.0);
          settings = await dbHelper.getSettings(newPath);
        }

        setState(() {
          _selectedImagePath = newPath;
          if (settings != null) {
            _brightness = settings['brightness'] as double;
            _contrast = settings['contrast'] as double;
          } else {
            _brightness = 0.0;
            _contrast = 0.0;
          }
        });

        // 重新加载壁纸列表
        await _loadWallpapers();
      } catch (e) {
        if (mounted) {
          showCupertinoDialog(
            context: context,
            builder: (context) => CupertinoAlertDialog(
              title: const Text('提示'),
              content: Text('导入图片失败：$e'),
              actions: [
                CupertinoDialogAction(
                  child: const Text('确定'),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          );
        }
      }
    }
  }

  /// 应用壁纸处理函数
  /// 1. 如果需要，使用后台线程（compute）处理亮度和对比度
  /// 2. 保存调整参数到数据库
  /// 3. 保存到临时文件
  /// 4. 使用 win32 IDesktopWallpaper 将图片设置为系统桌面壁纸
  Future<void> _applyWallpaper() async {
    if (_selectedImagePath == null) {
      await _showInfoDialog(title: '提示', message: '请先导入一张图片！');
      return;
    }

    await _applyWallpaperInternal(
      imagePath: _selectedImagePath!,
      brightness: _brightness,
      contrast: _contrast,
      selectedMonitor: _selectedMonitor,
      showSuccessDialog: true,
    );
  }

  /// 删除指定的壁纸
  /// 从数据库中删除记录，并从应用目录中删除文件
  Future<void> _deleteWallpaper(String imagePath) async {
    try {
      final dbHelper = DatabaseHelper();
      await dbHelper.deleteSettings(imagePath);

      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }

      if (_selectedImagePath == imagePath) {
        setState(() {
          _selectedImagePath = null;
          _brightness = 0.0;
          _contrast = 0.0;
        });
      }

      await _loadWallpapers();
    } catch (e) {
      if (mounted) {
        showCupertinoDialog(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('提示'),
            content: Text('删除壁纸失败：$e'),
            actions: [
              CupertinoDialogAction(
                child: const Text('确定'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      }
    }
  }

  /// 选择列表中的壁纸
  Future<void> _selectWallpaper(String imagePath) async {
    if (_selectedImagePath == imagePath) return;

    final dbHelper = DatabaseHelper();

    // 如果当前有选中的壁纸，切换前自动保存其调整参数
    if (_selectedImagePath != null) {
      await dbHelper.saveSettings(_selectedImagePath!, _brightness, _contrast);
    }

    final settings = await dbHelper.getSettings(imagePath);
    // 获取最新历史记录，用于回显显示器选择
    final latestHistory = await dbHelper.getLatestHistory(imagePath);

    setState(() {
      _selectedImagePath = imagePath;
      if (settings != null) {
        _brightness = settings['brightness'] as double;
        _contrast = settings['contrast'] as double;
      } else {
        _brightness = 0.0;
        _contrast = 0.0;
      }
      // 回显显示器选择：使用历史记录中的显示器名称，或默认为"所有显示器"
      _selectedMonitor = latestHistory?.monitorName ?? '所有显示器';
    });
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      child: Stack(
        children: [
          // 全屏壁纸预览背景
          Positioned.fill(
            child: _selectedImagePath != null
                ? ColorFiltered(
                    colorFilter: ColorFilter.matrix(_imageColorMatrix),
                    child: Image.file(
                      File(_selectedImagePath!),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const SizedBox.shrink();
                      },
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          const Color(0xFF1C1C1E),
                          const Color(0xFF2C2C2E),
                          CupertinoColors.black,
                        ],
                      ),
                    ),
                  ),
          ),
          Column(
            children: [
              // 自定义标题栏
              const CustomTitleBar(),
              // 主内容区
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // 根据窗口宽度判断是否使用响应式布局
                    // 当窗口宽度小于 800px 时，切换为垂直布局
                    if (constraints.maxWidth < 800) {
                      return _buildNarrowLayout();
                    } else {
                      return _buildWideLayout();
                    }
                  },
                ),
              ),
            ],
          ),
          if (_isLoading)
            Container(
              color: CupertinoColors.black.withOpacity(0.54),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CupertinoActivityIndicator(radius: 20),
                    SizedBox(height: 16),
                    Text(
                      '正在处理并应用壁纸...',
                      style: TextStyle(
                        color: CupertinoColors.white,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建窄屏布局（垂直布局）
  Widget _buildNarrowLayout() {
    // 窄窗口高度不足时，Column 会溢出导致底部面板“看不见”。
    // 改为可滚动布局，确保控制面板与应用历史始终可达。
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // 壁纸列表 - 黑色透明风格
          WallpaperListWidget(
            key: ValueKey(_wallpaperListRefreshKey),
            wallpapers: _wallpapers,
            selectedImagePath: _selectedImagePath,
            onSelect: _selectWallpaper,
            onDelete: _deleteWallpaper,
          ),
          const SizedBox(height: 16),
          // 控制面板 - 半透明黑色
          ControlPanelWidget(
            brightness: _brightness,
            contrast: _contrast,
            selectedMonitor: _selectedMonitor,
            monitors: _monitors,
            isLoading: _isLoading,
            selectedImagePath: _selectedImagePath,
            useSpacer: false,
            onBrightnessChanged: (value) {
              setState(() {
                _brightness = value;
              });
            },
            onContrastChanged: (value) {
              setState(() {
                _contrast = value;
              });
            },
            onMonitorSelected: (value) {
              setState(() {
                _selectedMonitor = value;
              });
            },
            onImport: _importImage,
            onApply: _applyWallpaper,
          ),
          const SizedBox(height: 16),
          // 历史记录面板
          SizedBox(
            height: 150,
            child: MonitorHistoryPanel(
              imagePath: _selectedImagePath,
              onQuickApply: _quickApplyFromHistory,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建宽屏布局（左右分栏）
  Widget _buildWideLayout() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 左侧：壁纸列表 - 黑色透明风格
          Expanded(
            flex: 1,
            child: Container(
              decoration: BoxDecoration(
                color: CupertinoColors.black.withOpacity(0.6), // 黑色透明背景
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: CupertinoColors.white.withOpacity(0.1),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '壁纸列表',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: WallpaperListWidget(
                        key: ValueKey(_wallpaperListRefreshKey),
                        wallpapers: _wallpapers,
                        selectedImagePath: _selectedImagePath,
                        onSelect: _selectWallpaper,
                        onDelete: _deleteWallpaper,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 右侧：控制面板和历史记录
          const SizedBox(width: 24),
          Expanded(
            flex: 1,
            child: Column(
              children: [
                // 控制面板
                Expanded(
                  flex: 2,
                  child: ControlPanelWidget(
                    brightness: _brightness,
                    contrast: _contrast,
                    selectedMonitor: _selectedMonitor,
                    monitors: _monitors,
                    isLoading: _isLoading,
                    selectedImagePath: _selectedImagePath,
                    useSpacer: true,
                    onBrightnessChanged: (value) {
                      setState(() {
                        _brightness = value;
                      });
                    },
                    onContrastChanged: (value) {
                      setState(() {
                        _contrast = value;
                      });
                    },
                    onMonitorSelected: (value) {
                      setState(() {
                        _selectedMonitor = value;
                      });
                    },
                    onImport: _importImage,
                    onApply: _applyWallpaper,
                  ),
                ),
                const SizedBox(height: 8),
                // 历史记录面板
                Expanded(
                  flex: 1,
                  child: MonitorHistoryPanel(
                    imagePath: _selectedImagePath,
                    onQuickApply: _quickApplyFromHistory,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
