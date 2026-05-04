import 'dart:io';
import 'package:path/path.dart' as path;
import 'file_service.dart';

class ManifestService {
  /// Updates app name in AndroidManifest.xml using @string/app_name
  static Future<bool> updateAppName(String projectPath, String appName) async {
    try {
      final manifestPath = FileService.getManifestPath(projectPath);
      String content = await FileService.readFile(manifestPath);
      if (content.isEmpty) return false;

      // Set label to use string resource (for multilingual support)
      final labelPattern = RegExp(r'android:label="[^"]*"');
      if (labelPattern.hasMatch(content)) {
        content = content.replaceAll(
            labelPattern, 'android:label="@string/app_name"');
      } else {
        final appPattern = RegExp(r'(<application)');
        content = content.replaceFirst(
            appPattern, '<application\n        android:label="@string/app_name"');
      }

      await FileService.writeFile(manifestPath, content);

      // Also update the default strings.xml with the provided name
      await _updateDefaultStringsXml(projectPath, appName);

      return true;
    } catch (e) {
      print('Error updating app name: $e');
      return false;
    }
  }

  /// Sets the app name for a specific locale
  /// [locale] examples: '' (default), 'ar', 'de', 'fr'
  static Future<bool> setLocalizedAppName(
      String projectPath, String locale, String appName) async {
    try {
      final resDirName = locale.isEmpty ? 'values' : 'values-$locale';
      final stringsPath = path.join(
        projectPath,
        'android',
        'app',
        'src',
        'main',
        'res',
        resDirName,
        'strings.xml',
      );

      await _writeOrUpdateStringsXml(stringsPath, appName);
      return true;
    } catch (e) {
      print('Error setting localized app name [$locale]: $e');
      return false;
    }
  }

  /// Sets multiple localized app names at once
  /// [names] is a map of locale code -> app name, e.g. {'': 'My App', 'ar': 'تطبيقي', 'de': 'Meine App'}
  static Future<bool> setAllLocalizedNames(
      String projectPath, Map<String, String> names) async {
    try {
      for (final entry in names.entries) {
        final ok =
            await setLocalizedAppName(projectPath, entry.key, entry.value);
        if (!ok) return false;
      }
      return true;
    } catch (e) {
      print('Error setting all localized names: $e');
      return false;
    }
  }

  static Future<void> _updateDefaultStringsXml(
      String projectPath, String appName) async {
    final stringsPath = path.join(
      projectPath,
      'android',
      'app',
      'src',
      'main',
      'res',
      'values',
      'strings.xml',
    );
    await _writeOrUpdateStringsXml(stringsPath, appName);
  }

  static Future<void> _writeOrUpdateStringsXml(
      String stringsPath, String appName) async {
    String content = await FileService.readFile(stringsPath);

    if (content.isEmpty) {
      // Create new strings.xml
      content = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">$appName</string>
</resources>
''';
    } else if (content.contains('name="app_name"')) {
      // Update existing
      content = content.replaceAll(
        RegExp(r'<string name="app_name">[^<]*</string>'),
        '<string name="app_name">$appName</string>',
      );
    } else {
      // Add inside <resources>
      content = content.replaceFirst(
        RegExp(r'(<resources>)'),
        '<resources>\n    <string name="app_name">$appName</string>',
      );
    }

    await FileService.writeFile(stringsPath, content);
  }


  /// Updates package name in manifest
  static Future<bool> updatePackage(
      String projectPath, String bundleId) async {
    try {
      final manifestPath = FileService.getManifestPath(projectPath);
      String content = await FileService.readFile(manifestPath);
      if (content.isEmpty) return false;

      final packagePattern = RegExp(r'package="[^"]*"');
      if (packagePattern.hasMatch(content)) {
        content =
            content.replaceAll(packagePattern, 'package="$bundleId"');
      }

      await FileService.writeFile(manifestPath, content);
      return true;
    } catch (e) {
      print('Error updating package: $e');
      return false;
    }
  }
}
