import 'dart:io';
import 'package:path/path.dart' as path;
import 'file_service.dart';

class SplashService {
  /// Creates flutter_native_splash.yaml config
  static Future<bool> createSplashConfig({
    required String projectPath,
    required String backgroundImagePath,
    required String android12ImagePath,
    String backgroundColor = '#FFFFFF',
  }) async {
    try {
      final configPath = path.join(projectPath, 'flutter_native_splash.yaml');

      final config = '''flutter_native_splash:
  # Background image for pre-Android 12 (stretches to fill screen)
  # Recommended: any resolution PNG, will be stretched
  background_image: "$backgroundImagePath"

  # Android 12+ uses a dedicated icon-style splash image
  android_12:
    # For icon WITH background: 960x960px, fits within 640px diameter circle
    # For icon WITHOUT background: 1152x1152px, fits within 768px diameter circle
    image: "$android12ImagePath"
    color: "$backgroundColor"

  # To regenerate: dart run flutter_native_splash:create
  # To remove:     dart run flutter_native_splash:remove
''';

      await FileService.writeFile(configPath, config);
      return true;
    } catch (e) {
      print('Error creating splash config: $e');
      return false;
    }
  }

  /// Adds flutter_native_splash to pubspec.yaml dev_dependencies
  static Future<bool> addDependency(String projectPath) async {
    try {
      final pubspecPath = FileService.getPubspecPath(projectPath);
      String content = await FileService.readFile(pubspecPath);

      if (content.contains('flutter_native_splash')) {
        return true;
      }

      final devDepsPattern = RegExp(r'(dev_dependencies:)');
      if (devDepsPattern.hasMatch(content)) {
        content = content.replaceFirst(
          devDepsPattern,
          'dev_dependencies:\n  flutter_native_splash: ^2.4.0',
        );
      } else {
        final flutterSection = RegExp(r'(^flutter:)', multiLine: true);
        content = content.replaceFirst(
          flutterSection,
          'dev_dependencies:\n  flutter_native_splash: ^2.4.0\n\nflutter:',
        );
      }

      await FileService.writeFile(pubspecPath, content);
      return true;
    } catch (e) {
      print('Error adding splash dependency: $e');
      return false;
    }
  }

  /// Runs flutter pub get
  static Future<ProcessResult> runPubGet(String projectPath) async {
    return FileService.runCommand(
      FileService.getFlutterPath(),
      ['pub', 'get'],
      workingDirectory: projectPath,
    );
  }

  /// Runs flutter_native_splash:create
  static Future<ProcessResult> generateSplash(String projectPath) async {
    return FileService.runCommand(
      FileService.getFlutterPath(),
      ['pub', 'run', 'flutter_native_splash:create'],
      workingDirectory: projectPath,
    );
  }

  /// Full splash setup workflow
  static Future<bool> setupSplash({
    required String projectPath,
    required String backgroundImagePath,
    required String android12ImagePath,
    String backgroundColor = '#FFFFFF',
  }) async {
    try {
      if (!await addDependency(projectPath)) return false;
      if (!await createSplashConfig(
        projectPath: projectPath,
        backgroundImagePath: backgroundImagePath,
        android12ImagePath: android12ImagePath,
        backgroundColor: backgroundColor,
      )) return false;

      final pubGet = await runPubGet(projectPath);
      if (pubGet.exitCode != 0) return false;

      final generate = await generateSplash(projectPath);
      return generate.exitCode == 0;
    } catch (e) {
      print('Error in splash setup: $e');
      return false;
    }
  }
}
