import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as path;
import 'package:yaml_writer/yaml_writer.dart';
import 'file_service.dart';

class IconValidationResult {
  final bool isValid;
  final int width;
  final int height;
  final String? errorMessage;

  IconValidationResult({
    required this.isValid,
    required this.width,
    required this.height,
    this.errorMessage,
  });
}

class IconService {
  static const int recommendedSize = 1024;

  /// Reads PNG dimensions from file header (no external library needed)
  static Future<IconValidationResult> validateIconDimensions(
      String imagePath) async {
    try {
      final file = File(imagePath);
      if (!file.existsSync()) {
        return IconValidationResult(
          isValid: false,
          width: 0,
          height: 0,
          errorMessage: 'File not found: $imagePath',
        );
      }

      final bytes = await file.readAsBytes();

      // PNG signature: 8 bytes, then IHDR chunk
      // Width at bytes 16-19, height at bytes 20-23 (big-endian)
      if (bytes.length < 24) {
        return IconValidationResult(
          isValid: false,
          width: 0,
          height: 0,
          errorMessage: 'File is too small to be a valid PNG',
        );
      }

      // Check PNG magic bytes
      if (bytes[0] != 0x89 ||
          bytes[1] != 0x50 ||
          bytes[2] != 0x4E ||
          bytes[3] != 0x47) {
        return IconValidationResult(
          isValid: false,
          width: 0,
          height: 0,
          errorMessage: 'File is not a PNG image',
        );
      }

      final width = _readInt32BE(bytes, 16);
      final height = _readInt32BE(bytes, 20);

      if (width == recommendedSize && height == recommendedSize) {
        return IconValidationResult(isValid: true, width: width, height: height);
      }

      // Still valid as long as it's square and reasonably large
      if (width == height && width >= 512) {
        return IconValidationResult(
          isValid: true,
          width: width,
          height: height,
          errorMessage:
              'Image is ${width}x${height}px. Recommended: ${recommendedSize}x${recommendedSize}px for best quality.',
        );
      }

      return IconValidationResult(
        isValid: false,
        width: width,
        height: height,
        errorMessage:
            'Image must be square and at least 512x512px. Found: ${width}x${height}px. '
            'Recommended: ${recommendedSize}x${recommendedSize}px.',
      );
    } catch (e) {
      return IconValidationResult(
        isValid: false,
        width: 0,
        height: 0,
        errorMessage: 'Could not read image: $e',
      );
    }
  }

  static int _readInt32BE(Uint8List bytes, int offset) {
    return (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
  }

  /// Creates flutter_launcher_icons.yaml config file
  static Future<bool> createLauncherIconsConfig(
      String projectPath, String iconPath) async {
    try {
      final configPath =
          path.join(projectPath, 'flutter_launcher_icons.yaml');

      final config = {
        'flutter_launcher_icons': {
          'android': true,
          'ios': true,
          'image_path': iconPath,
          'min_sdk_android': 21,
          'remove_alpha_ios': true,
        }
      };

      final yamlWriter = YamlWriter();
      final yamlString = yamlWriter.write(config);

      await FileService.writeFile(configPath, yamlString);
      return true;
    } catch (e) {
      print('Error creating launcher icons config: $e');
      return false;
    }
  }

  /// Adds flutter_launcher_icons to pubspec.yaml dev_dependencies
  static Future<bool> addDependency(String projectPath) async {
    try {
      final pubspecPath = FileService.getPubspecPath(projectPath);
      String content = await FileService.readFile(pubspecPath);

      if (content.contains('flutter_launcher_icons')) {
        return true;
      }

      final devDepsPattern = RegExp(r'(dev_dependencies:\s*)');
      if (devDepsPattern.hasMatch(content)) {
        content = content.replaceFirst(
          devDepsPattern,
          'dev_dependencies:\n  flutter_launcher_icons: ^0.13.1\n  ',
        );
      } else {
        final flutterSection = RegExp(r'(flutter:\s*)');
        content = content.replaceFirst(
          flutterSection,
          'dev_dependencies:\n  flutter_launcher_icons: ^0.13.1\n\nflutter:\n',
        );
      }

      await FileService.writeFile(pubspecPath, content);
      return true;
    } catch (e) {
      print('Error adding flutter_launcher_icons dependency: $e');
      return false;
    }
  }

  static Future<bool> runPubGet(String projectPath) async {
    try {
      final result = await FileService.runCommand(
        FileService.getFlutterPath(),
        ['pub', 'get'],
        workingDirectory: projectPath,
      );
      return result.exitCode == 0;
    } catch (e) {
      print('Error running pub get: $e');
      return false;
    }
  }

  static Future<bool> generateIcons(String projectPath) async {
    try {
      final result = await FileService.runCommand(
        FileService.getFlutterPath(),
        ['pub', 'run', 'flutter_launcher_icons'],
        workingDirectory: projectPath,
      );
      return result.exitCode == 0;
    } catch (e) {
      print('Error generating icons: $e');
      return false;
    }
  }

  /// Complete icon setup workflow
  static Future<bool> setupIcons(
      String projectPath, String iconPath) async {
    try {
      if (!await addDependency(projectPath)) return false;
      if (!await createLauncherIconsConfig(projectPath, iconPath)) return false;
      if (!await runPubGet(projectPath)) return false;
      if (!await generateIcons(projectPath)) return false;
      return true;
    } catch (e) {
      print('Error in icon setup workflow: $e');
      return false;
    }
  }
}