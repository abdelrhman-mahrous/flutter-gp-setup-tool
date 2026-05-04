import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'file_service.dart';

class GradleService {
  // ─── Update Application ID ────────────────────────────────────────────────
  static Future<bool> updateApplicationId(
      String projectPath, String newId) async {
    try {
      final buildGradlePath = FileService.getBuildGradlePath(projectPath);
      String content = await FileService.readFile(buildGradlePath);

      // Kotlin DSL
      content = content.replaceAllMapped(
        RegExp(r'applicationId\s*=\s*"([^"]*)"'),
        (match) => 'applicationId = "$newId"',
      );
      // Groovy DSL
      content = content.replaceAllMapped(
        RegExp(r'applicationId\s+"([^"]*)"'),
        (match) => 'applicationId "$newId"',
      );

      await FileService.writeFile(buildGradlePath, content);
      return true;
    } catch (e) {
      print('Error updating applicationId: $e');
      return false;
    }
  }

  // ─── Update Version ─────────────────────────────────────────────────────────
  static Future<bool> updateVersion(
      String projectPath, String versionName, int versionCode) async {
    try {
      final buildGradlePath = FileService.getBuildGradlePath(projectPath);
      String content = await FileService.readFile(buildGradlePath);

      // Kotlin DSL
      content = content.replaceAllMapped(
        RegExp(r'versionName\s*=\s*"([^"]*)"'),
        (match) => 'versionName = "$versionName"',
      );
      content = content.replaceAllMapped(
        RegExp(r'versionCode\s*=\s*(\d+)'),
        (match) => 'versionCode = $versionCode',
      );
      // Groovy DSL
      content = content.replaceAllMapped(
        RegExp(r'versionName\s+"([^"]*)"'),
        (match) => 'versionName "$versionName"',
      );
      content = content.replaceAllMapped(
        RegExp(r'versionCode\s+(\d+)'),
        (match) => 'versionCode $versionCode',
      );

      await FileService.writeFile(buildGradlePath, content);
      return true;
    } catch (e) {
      print('Error updating version: $e');
      return false;
    }
  }

  // ─── Add Signing Config ─────────────────────────────────────────────────────
  static Future<bool> addSigningConfig(
    String projectPath,
    String keystorePath,
    String storePassword,
    String keyAlias,
    String keyPassword,
  ) async {
    try {
      final buildGradlePath = FileService.getBuildGradlePath(projectPath);
      String content = await FileService.readFile(buildGradlePath);

      // Add keystoreProperties loading before android block
      if (!content.contains('val keystoreProperties = Properties()')) {
        content = _addKeystorePropertiesLoading(content);
      }

      // Add signingConfigs block before buildTypes
      if (!content.contains('signingConfigs {')) {
        content = _addSigningConfigsBlock(content);
      }

      // Update buildTypes.release to use release signing
      content = _updateBuildTypesRelease(content);

      // Add import for java.util.Properties if missing
      if (!content.contains('import java.util.Properties')) {
        content = 'import java.util.Properties\n$content';
      }

      await FileService.writeFile(buildGradlePath, content);
      return true;
    } catch (e) {
      print('Error adding signing config: $e');
      return false;
    }
  }

  static String _addKeystorePropertiesLoading(String content) {
    const keystorePropsCode = '''
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
''';
    return content.replaceFirstMapped(
      RegExp(r'(\s*android\s*\{)'),
      (match) => '\n$keystorePropsCode\n${match.group(1)}',
    );
  }

  static String _addSigningConfigsBlock(String content) {
    const signingConfigsBlock = '''
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
''';
    return content.replaceFirstMapped(
      RegExp(r'(\s*buildTypes\s*\{)'),
      (match) => '$signingConfigsBlock\n${match.group(1)}',
    );
  }

  static String _updateBuildTypesRelease(String content) {
    // Kotlin DSL patterns
    content = content.replaceAllMapped(
      RegExp(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)'),
      (match) => 'signingConfig = signingConfigs.getByName("release")',
    );
    // Groovy DSL patterns
    content = content.replaceAllMapped(
      RegExp(r'signingConfig\s+signingConfigs\.debug'),
      (match) => 'signingConfig signingConfigs.release',
    );
    content = content.replaceAllMapped(
      RegExp(r'signingConfig\s*=\s*signingConfigs\["debug"\]'),
      (match) => 'signingConfig = signingConfigs["release"]',
    );
    return content;
  }

  // ─── Enable Multidex ────────────────────────────────────────────────────────
  static Future<bool> enableMultidex(String projectPath) async {
    try {
      final buildGradlePath = FileService.getBuildGradlePath(projectPath);
      String content = await FileService.readFile(buildGradlePath);

      // Add multidex dependency if missing
      if (!content.contains('androidx.multidex:multidex')) {
        content = content.replaceFirstMapped(
          RegExp(r'(dependencies\s*\{)'),
          (match) =>
              '${match.group(1)}\n    implementation("androidx.multidex:multidex:2.0.1")',
        );
      }

      // Enable multiDexEnabled in defaultConfig
      if (!content.contains('multiDexEnabled')) {
        content = content.replaceFirstMapped(
          RegExp(r'(defaultConfig\s*\{)'),
          (match) => '${match.group(1)}\n        multiDexEnabled = true',
        );
      }

      await FileService.writeFile(buildGradlePath, content);
      return true;
    } catch (e) {
      print('Error enabling multidex: $e');
      return false;
    }
  }

  // ─── Enable R8 / Code Shrinking ─────────────────────────────────────────────
  static Future<bool> enableR8(String projectPath) async {
    try {
      final buildGradlePath = FileService.getBuildGradlePath(projectPath);
      String content = await FileService.readFile(buildGradlePath);

      // Kotlin DSL
      content = content.replaceAllMapped(
        RegExp(r'minifyEnabled\s*=\s*false'),
        (match) => 'minifyEnabled = true',
      );
      content = content.replaceAllMapped(
        RegExp(r'shrinkResources\s*=\s*false'),
        (match) => 'shrinkResources = true',
      );
      // Groovy DSL
      content = content.replaceAllMapped(
        RegExp(r'minifyEnabled\s+false'),
        (match) => 'minifyEnabled true',
      );
      content = content.replaceAllMapped(
        RegExp(r'shrinkResources\s+false'),
        (match) => 'shrinkResources true',
      );

      await FileService.writeFile(buildGradlePath, content);
      return true;
    } catch (e) {
      print('Error enabling R8: $e');
      return false;
    }
  }

  static Future<bool> addMaterialComponents(String projectPath) async {
    try {
      final buildGradlePath = FileService.getBuildGradlePath(projectPath);
      String content = await FileService.readFile(buildGradlePath);

      // Skip if already exists
      if (content.contains('com.google.android.material:material')) {
        return true;
      }

      // Fetch latest version from Google Maven
      final latestVersion = await _fetchLatestMaterialVersion();
      if (latestVersion == null) {
        print('Could not fetch latest Material version, using fallback');
      }

      final version = latestVersion ?? '1.12.0';
      final dependencyLine =
          '    implementation("com.google.android.material:material:$version")';

      // Add inside existing dependencies block
      if (content.contains('dependencies {')) {
        content = content.replaceFirstMapped(
          RegExp(r'(dependencies\s*\{)'),
          (match) => '${match.group(1)}\n$dependencyLine',
        );
      } else {
        // Or create dependencies block before android
        content = content.replaceFirstMapped(
          RegExp(r'(\s*android\s*\{)'),
          (match) => 'dependencies {\n$dependencyLine\n}\n\n${match.group(1)}',
        );
      }

      await FileService.writeFile(buildGradlePath, content);
      return true;
    } catch (e) {
      print('Error adding Material Components: $e');
      return false;
    }
  }

  // ─── Fetch latest Material version from Google Maven ────────────────────────
  static Future<String?> _fetchLatestMaterialVersion() async {
    const url =
        'https://dl.google.com/android/maven2/com/google/android/material/material/maven-metadata.xml';

    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();

      if (response.statusCode != 200) {
        client.close();
        return null;
      }

      final body = await response.transform(utf8.decoder).join();
      client.close();

      // Parse XML manually with RegExp
      final latestMatch = RegExp(r'<latest>([^<]+)</latest>').firstMatch(body);
      if (latestMatch != null) {
        return latestMatch.group(1)?.trim();
      }

      final releaseMatch =
          RegExp(r'<release>([^<]+)</release>').firstMatch(body);
      if (releaseMatch != null) {
        return releaseMatch.group(1)?.trim();
      }

      // Fallback: last version in the list
      final versions = RegExp(r'<version>([^<]+)</version>')
          .allMatches(body)
          .map((m) => m.group(1))
          .whereType<String>()
          .toList();

      if (versions.isNotEmpty) return versions.last;
      return null;
    } catch (e) {
      print('Error fetching Material version: $e');
      return null;
    }
  }
}
