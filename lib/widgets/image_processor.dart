import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:flutter/foundation.dart';

/// 用于在后台线程处理图片的参数类
class ImageProcessArgs {
  final String imagePath;
  final double brightness;
  final double contrast;

  ImageProcessArgs(this.imagePath, this.brightness, this.contrast);
}

/// 后台处理图片的顶级函数
/// [args] 包含图片路径、亮度和对比度的参数
Future<String?> processImageInBackground(ImageProcessArgs args) async {
  try {
    final originalImage = img.decodeImage(
      File(args.imagePath).readAsBytesSync(),
    );
    if (originalImage != null) {
      final double c = args.contrast + 1.0;
      final double contrastOffset = (1.0 - c) * 255.0 / 2.0;
      final double brightnessOffset = args.brightness * 255.0;
      final double offset = contrastOffset + brightnessOffset;

      for (final pixel in originalImage) {
        num r = pixel.r * c + offset;
        num g = pixel.g * c + offset;
        num b = pixel.b * c + offset;

        pixel.r = r.clamp(0, 255);
        pixel.g = g.clamp(0, 255);
        pixel.b = b.clamp(0, 255);
      }

      final tempDir = Directory.systemTemp;
      final tempFile = File('${tempDir.path}\\wallpaper_manager_temp.jpg');
      tempFile.writeAsBytesSync(img.encodeJpg(originalImage, quality: 100));
      return tempFile.path;
    }
  } catch (e) {
    debugPrint('图片处理异常：$e');
  }
  return null;
}
