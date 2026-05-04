import 'dart:io';
import 'package:path/path.dart' as path;

class FileService {
  static bool isValidFlutterProject(String projectPath) {
    final pubspecFile = File(path.join(projectPath, 'pubspec.yaml'));
    final androidDir = Directory(path.join(projectPath, 'android'));
    return pubspecFile.existsSync() && androidDir.existsSync();
  }

  static String getBuildGradlePath(String projectPath) {
    final kotlinPath =
        path.join(projectPath, 'android', 'app', 'build.gradle.kts');
    final groovyPath = path.join(projectPath, 'android', 'app', 'build.gradle');
    if (File(kotlinPath).existsSync()) return kotlinPath;
    if (File(groovyPath).existsSync()) return groovyPath;
    return '';
  }

  static String getManifestPath(String projectPath) => path.join(
      projectPath, 'android', 'app', 'src', 'main', 'AndroidManifest.xml');

  static String getKeyPropertiesPath(String projectPath) =>
      path.join(projectPath, 'android', 'key.properties');

  static String getPubspecPath(String projectPath) =>
      path.join(projectPath, 'pubspec.yaml');

  static String getStylesPath(String projectPath) => path.join(projectPath,
      'android', 'app', 'src', 'main', 'res', 'values', 'styles.xml');

  static String getNightStylesPath(String projectPath) => path.join(projectPath,
      'android', 'app', 'src', 'main', 'res', 'values-night', 'styles.xml');

  static String getMainActivityPath(String projectPath, String bundleId) {
    final parts = bundleId.split('.');
    final kotlinPath = path.joinAll([
      projectPath,
      'android',
      'app',
      'src',
      'main',
      'kotlin',
      ...parts,
      'MainActivity.kt'
    ]);
    final javaPath = path.joinAll([
      projectPath,
      'android',
      'app',
      'src',
      'main',
      'java',
      ...parts,
      'MainActivity.java'
    ]);
    if (File(kotlinPath).existsSync()) return kotlinPath;
    if (File(javaPath).existsSync()) return javaPath;
    return '';
  }

  static Future<String> readFile(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) return '';
    return await file.readAsString();
  }

  static Future<void> writeFile(String filePath, String content) async {
    final file = File(filePath);
    if (!file.existsSync()) {
      await file.create(recursive: true);
    }
    await file.writeAsString(content);
  }

  static bool isKotlinDSL(String filePath) => filePath.endsWith('.kts');

  static Future<ProcessResult> runCommand(
    String command,
    List<String> args, {
    String? workingDirectory,
  }) async {
    return await Process.run(
      command,
      args,
      workingDirectory: workingDirectory,
      runInShell: true, // <-- ensures PATH is resolved like a normal shell
    );
  }

  static String getFlutterPath() {
    if (Platform.isWindows) return 'flutter.bat';
    return 'flutter';
  }

  /// Finds keytool.exe / keytool with multiple fallback strategies.
  ///
  /// Search order:
  ///   1. JAVA_HOME env variable (explicit JDK path)
  ///   2. Common Android Studio bundled JDK locations on Windows/macOS/Linux
  ///   3. Plain "keytool" — resolved via PATH at runtime (runInShell: true)
  static String getKeytoolPath() {
    // 1. JAVA_HOME
    final javaHome = Platform.environment['JAVA_HOME'];
    if (javaHome != null && javaHome.isNotEmpty) {
      final candidate = Platform.isWindows
          ? path.join(javaHome, 'bin', 'keytool.exe')
          : path.join(javaHome, 'bin', 'keytool');
      if (File(candidate).existsSync()) return candidate;
    }

    // 2. Android Studio bundled JDK
    final candidates = _androidStudioJdkCandidates();
    for (final dir in candidates) {
      final exe = Platform.isWindows
          ? path.join(dir, 'bin', 'keytool.exe')
          : path.join(dir, 'bin', 'keytool');
      if (File(exe).existsSync()) return exe;
    }

    // 3. Fallback — rely on PATH (runInShell: true handles this)
    return Platform.isWindows ? 'keytool.exe' : 'keytool';
  }

  static List<String> _androidStudioJdkCandidates() {
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'] ?? '';
      final programFiles =
          Platform.environment['PROGRAMFILES'] ?? 'C:\\Program Files';
      final localAppData = Platform.environment['LOCALAPPDATA'] ?? '';
      final userHome = Platform.environment['USERPROFILE'] ?? 'C:\\Users\\user';

      return [
        // Android Studio bundled JDK (most common on Windows)
        path.join(programFiles, 'Android', 'Android Studio', 'jbr'),
        path.join(programFiles, 'Android', 'Android Studio', 'jre'),
        // User-level Android Studio
        path.join(localAppData, 'Programs', 'Android Studio', 'jbr'),
        path.join(localAppData, 'Programs', 'Android Studio', 'jre'),
        // Flutter SDK bundled Java (some versions)
        ...() {
          final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
          if (flutterRoot.isNotEmpty) {
            return [
              path.join(flutterRoot, 'bin', 'cache', 'artifacts', 'engine',
                  'windows-x64', 'jdk'),
            ];
          }
          return <String>[];
        }(),
        // Common standalone JDK installs
        'C:\\Program Files\\Java\\jdk-21\\',
        'C:\\Program Files\\Java\\jdk-17\\',
        'C:\\Program Files\\Java\\jdk-11\\',
        'C:\\Program Files\\Eclipse Adoptium\\jdk-21.0.0-hotspot',
        'C:\\Program Files\\Microsoft\\jdk-21',
      ];
    } else if (Platform.isMacOS) {
      return [
        '/Applications/Android Studio.app/Contents/jbr/Contents/Home',
        '/Applications/Android Studio.app/Contents/jre/Contents/Home',
        '/Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home',
        '/usr/local/opt/openjdk/libexec/openjdk.jdk/Contents/Home',
      ];
    } else {
      // Linux
      return [
        '/opt/android-studio/jbr',
        '/usr/lib/jvm/java-21-openjdk-amd64',
        '/usr/lib/jvm/java-17-openjdk-amd64',
        '/usr/lib/jvm/default-java',
      ];
    }
  }
}
