import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:window_manager/window_manager.dart';
import 'screens/main_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化窗口管理器
  await windowManager.ensureInitialized();

  WindowOptions windowOptions = const WindowOptions(
    size: Size(1280, 720),
    center: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden, // 隐藏系统标题栏
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
    // 拦截关闭事件，以便实现最小化到托盘
    await windowManager.setPreventClose(true);
  });

  runApp(const WallpaperManagerApp());
}

/// 应用程序的主入口组件
class WallpaperManagerApp extends StatelessWidget {
  const WallpaperManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Windows 壁纸管理器',
      theme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: CupertinoColors.systemBlue,
        scaffoldBackgroundColor: CupertinoColors.black,
        barBackgroundColor: Color(0xFF1C1C1E),
        textTheme: CupertinoTextThemeData(
          textStyle: TextStyle(
            fontFamily: 'Microsoft YaHei',
            fontSize: 14,
            color: CupertinoColors.white,
          ),
        ),
      ),
      home: const MainScreen(),
    );
  }
}
