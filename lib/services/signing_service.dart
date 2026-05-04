import 'dart:io';
import 'package:path/path.dart' as path;
import 'file_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Result model
// ─────────────────────────────────────────────────────────────────────────────

enum KeystoreStatus { success, terminalOpened, failed }

class KeystoreResult {
  final KeystoreStatus status;
  final String keystorePath;
  final String? message;
  final String? manualCommand;

  KeystoreResult._({
    required this.status,
    required this.keystorePath,
    this.message,
    this.manualCommand,
  });

  factory KeystoreResult.success(String p) =>
      KeystoreResult._(status: KeystoreStatus.success, keystorePath: p);

  factory KeystoreResult.terminalOpened({
    required String keystorePath,
    required String manualCommand,
  }) =>
      KeystoreResult._(
        status: KeystoreStatus.terminalOpened,
        keystorePath: keystorePath,
        message: 'A terminal window was opened with the command ready.\n'
            'Just press Enter inside it and wait for it to finish,\n'
            'then come back here and click "✔ Done, continue".',
        manualCommand: manualCommand,
      );

  factory KeystoreResult.failed({
    required String manualCommand,
    String? extraNote,
  }) =>
      KeystoreResult._(
        status: KeystoreStatus.failed,
        keystorePath: '',
        message: extraNote ??
            'Could not open a terminal automatically.\n'
                'Copy the command below and run it yourself.',
        manualCommand: manualCommand,
      );

  bool get isSuccess => status == KeystoreStatus.success;
  bool get needsUserAction => status == KeystoreStatus.terminalOpened;
  bool get isFailed => status == KeystoreStatus.failed;
}

// ─────────────────────────────────────────────────────────────────────────────
// Service
// ─────────────────────────────────────────────────────────────────────────────

class SigningService {
  static Future<KeystoreResult> generateKeystoreWithFallback({
    required String outputPath,
    required String storePassword,
    required String keyAlias,
    required String keyPassword,
  }) async {
    final manualCmd = _buildManualCommandString(
      outputPath: outputPath,
      storePassword: storePassword,
      keyAlias: keyAlias,
      keyPassword: keyPassword,
    );

    if (File(outputPath).existsSync()) {
      try {
        await File(outputPath).delete();
      } catch (e) {
        return KeystoreResult.failed(
          manualCommand: manualCmd,
          extraNote: 'Could not delete existing keystore at:\n$outputPath\n'
              'Please delete it manually and try again.',
        );
      }
    }

    final cmd = _buildKeytoolArgs(
      outputPath: outputPath,
      storePassword: storePassword,
      keyAlias: keyAlias,
      keyPassword: keyPassword,
    );

    // ── Step 1: silent programmatic run ──────────────────────────────────────
    final silent = await _runKeytoolSilently(cmd, outputPath);
    if (silent) return KeystoreResult.success(outputPath);

    // ── Step 2: open terminal with command pre-typed ──────────────────────────
    final opened = await _openTerminalWithCommand(
      outputPath: outputPath,
      storePassword: storePassword,
      keyAlias: keyAlias,
      keyPassword: keyPassword,
    );

    if (opened) {
      return KeystoreResult.terminalOpened(
        keystorePath: outputPath,
        manualCommand: manualCmd,
      );
    }

    // ── Step 3: fallback — show manual command ────────────────────────────────
    return KeystoreResult.failed(manualCommand: manualCmd);
  }

  /// Creates key.properties file so Gradle can read the signing config.
  // ─── Create key.properties ──────────────────────────────────────────────────
  static Future<bool> createKeyProperties(
    String projectPath,
    String keystorePath,
    String storePassword,
    String keyAlias,
    String keyPassword,
  ) async {
    try {
      final keyPropertiesPath = FileService.getKeyPropertiesPath(projectPath);

      // نخلي المسار relative من android/ ونصلح الـ slashes
      String storeFilePath = _makeRelativePath(projectPath, keystorePath);

      final content = 'storePassword=$storePassword\n'
          'keyPassword=$keyPassword\n'
          'keyAlias=$keyAlias\n'
          'storeFile=$storeFilePath\n';

      await FileService.writeFile(keyPropertiesPath, content);
      return true;
    } catch (e) {
      print('Error creating key.properties: $e');
      return false;
    }
  }

  // ─── Helper: convert absolute path to relative from android/ folder ─────────
  static String _makeRelativePath(String projectPath, String keystorePath) {
    // نبني المسار المطلق للـ android folder
    final androidDir = path.join(projectPath, 'android');

    // لو الملف جوه android/، نرجع relative path
    if (keystorePath.startsWith(androidDir)) {
      String relative = keystorePath.substring(androidDir.length);
      // نشيل الـ separator في الأول
      if (relative.startsWith(Platform.pathSeparator) ||
          relative.startsWith('/')) {
        relative = relative.substring(1);
      }
      // نرجع مسار relative من مجلد android (بنطلع مجلد واحد ../)
      return '../$relative'.replaceAll('\\', '/');
    }

    // لو الملف مش جوه android/، نرجع المسار relative من project root
    if (keystorePath.startsWith(projectPath)) {
      String relative = keystorePath.substring(projectPath.length);
      if (relative.startsWith(Platform.pathSeparator) ||
          relative.startsWith('/')) {
        relative = relative.substring(1);
      }
      return relative.replaceAll('\\', '/');
    }

    // fallback: نرجع المسار كما هو بس نصلح الـ slashes
    return keystorePath.replaceAll('\\', '/');
  }

  /// Moves MainActivity.kt/java to the new package directory after a bundle-id change.
  static Future<bool> updateMainActivityPackage(
    String projectPath,
    String oldBundleId,
    String newBundleId,
  ) async {
    try {
      final oldParts = oldBundleId.split('.');
      final newParts = newBundleId.split('.');

      final oldKotlinPath = path.joinAll([
        projectPath,
        'android',
        'app',
        'src',
        'main',
        'kotlin',
        ...oldParts,
        'MainActivity.kt',
      ]);
      final oldJavaPath = path.joinAll([
        projectPath,
        'android',
        'app',
        'src',
        'main',
        'java',
        ...oldParts,
        'MainActivity.java',
      ]);

      String? oldPath;
      bool isKotlin = false;

      if (File(oldKotlinPath).existsSync()) {
        oldPath = oldKotlinPath;
        isKotlin = true;
      } else if (File(oldJavaPath).existsSync()) {
        oldPath = oldJavaPath;
      }

      if (oldPath == null) return true;

      String content = await FileService.readFile(oldPath);
      content = isKotlin
          ? content.replaceAll(
              RegExp(r'package\s+[^\n]+'), 'package $newBundleId')
          : content.replaceAll(
              RegExp(r'package\s+[^\n]+;'), 'package $newBundleId;');

      final newDir = path.joinAll([
        projectPath,
        'android',
        'app',
        'src',
        'main',
        isKotlin ? 'kotlin' : 'java',
        ...newParts,
      ]);

      await Directory(newDir).create(recursive: true);
      final newPath =
          path.join(newDir, isKotlin ? 'MainActivity.kt' : 'MainActivity.java');
      await FileService.writeFile(newPath, content);
      await File(oldPath).delete();
      await _cleanupEmptyDirs(path.dirname(oldPath));

      return true;
    } catch (e) {
      print('Error updating MainActivity package: $e');
      return false;
    }
  }

  // ── Private helpers ──────────────────────────────────────────────────────────

  static Future<bool> _runKeytoolSilently(
      List<String> args, String outputPath) async {
    final candidates = _keytoolCandidates();
    for (final kt in candidates) {
      try {
        final result = await Process.run(kt, args, runInShell: true);
        if (result.exitCode == 0 && File(outputPath).existsSync()) return true;
      } catch (_) {}
    }
    return false;
  }

  static Future<bool> _openTerminalWithCommand({
    required String outputPath,
    required String storePassword,
    required String keyAlias,
    required String keyPassword,
  }) async {
    final cmd = _buildManualCommandString(
      outputPath: outputPath,
      storePassword: storePassword,
      keyAlias: keyAlias,
      keyPassword: keyPassword,
    );

    try {
      if (Platform.isWindows) {
        return await _openWindowsCmd(cmd, outputPath);
      } else if (Platform.isMacOS) {
        return await _openMacTerminal(cmd, outputPath);
      } else {
        return await _openLinuxTerminal(cmd, outputPath);
      }
    } catch (e) {
      print('Error opening terminal: $e');
      return false;
    }
  }

  // ── Windows ──────────────────────────────────────────────────────────────────

  static Future<bool> _openWindowsCmd(
      String keytoolCmd, String outputPath) async {
    final batPath = path.join(Directory.systemTemp.path, 'gen_keystore.bat');

    // نعمل normalize للمسار عشان الـ Windows batch
    final normalized = outputPath.replaceAll('/', '\\');

    await File(batPath).writeAsString(
      '@echo off\r\n'
      'echo ============================================\r\n'
      'echo  Generating Android Keystore...\r\n'
      'echo ============================================\r\n'
      'echo.\r\n'
      'if exist "$normalized" (\r\n'
      '  echo [WARNING] Keystore already exists. Deleting old file...\r\n'
      '  del "$normalized"\r\n'
      ')\r\n'
      'echo.\r\n'
      '$keytoolCmd\r\n'
      'echo.\r\n'
      'if %ERRORLEVEL% EQU 0 (\r\n'
      '  echo [SUCCESS] Keystore created successfully!\r\n'
      ') else (\r\n'
      '  echo [ERROR] Something went wrong. Make sure Java is installed.\r\n'
      '  echo         Download from: https://adoptium.net\r\n'
      ')\r\n'
      'echo.\r\n'
      'echo You can close this window and go back to the app.\r\n'
      'pause\r\n',
    );

    await Process.start(
      'cmd.exe',
      ['/C', 'start', 'cmd.exe', '/K', batPath],
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
    return true;
  }

  // ── macOS ────────────────────────────────────────────────────────────────────

  static Future<bool> _openMacTerminal(
      String keytoolCmd, String outputPath) async {
    final scriptPath = path.join(Directory.systemTemp.path, 'gen_keystore.sh');
    await File(scriptPath).writeAsString(
      '#!/bin/bash\n'
      'clear\n'
      'echo "════════════════════════════════════════"\n'
      'echo "  Generating Android Keystore"\n'
      'echo "════════════════════════════════════════"\n'
      'echo ""\n'
      '$keytoolCmd\n'
      'EXIT_CODE=\$?\n'
      'echo ""\n'
      'if [ \$EXIT_CODE -eq 0 ]; then\n'
      '  echo "✅  Keystore created successfully!"\n'
      '  echo "   File: $outputPath"\n'
      'else\n'
      '  echo "❌  Something went wrong."\n'
      '  echo "   Make sure Java is installed: https://adoptium.net"\n'
      'fi\n'
      'echo ""\n'
      'echo "You can close this window and return to the app."\n'
      'read -p "Press Enter to close..."\n',
    );
    await Process.run('chmod', ['+x', scriptPath]);

    for (final app in ['Terminal', 'iTerm']) {
      try {
        final result = await Process.run(
          'osascript',
          [
            '-e',
            'tell application "$app" to do script "bash \'$scriptPath\'"',
          ],
        );
        if (result.exitCode == 0) return true;
      } catch (_) {}
    }

    try {
      await Process.start('open', ['-a', 'Terminal', scriptPath],
          mode: ProcessStartMode.detached);
      return true;
    } catch (_) {}

    return false;
  }

  // ── Linux ────────────────────────────────────────────────────────────────────

  static Future<bool> _openLinuxTerminal(
      String keytoolCmd, String outputPath) async {
    final scriptPath = path.join(Directory.systemTemp.path, 'gen_keystore.sh');
    await File(scriptPath).writeAsString(
      '#!/bin/bash\n'
      'clear\n'
      'echo "════════════════════════════════════════"\n'
      'echo "  Generating Android Keystore"\n'
      'echo "════════════════════════════════════════"\n'
      'echo ""\n'
      '$keytoolCmd\n'
      'EXIT_CODE=\$?\n'
      'echo ""\n'
      'if [ \$EXIT_CODE -eq 0 ]; then\n'
      '  echo "✅  Keystore created successfully!"\n'
      '  echo "   File: $outputPath"\n'
      'else\n'
      '  echo "❌  Something went wrong."\n'
      '  echo "   Make sure Java is installed: sudo apt install default-jdk"\n'
      'fi\n'
      'echo ""\n'
      'echo "You can close this window and return to the app."\n'
      'read -p "Press Enter to close..."\n',
    );
    await Process.run('chmod', ['+x', scriptPath]);

    final terminals = <List<String>>[
      ['gnome-terminal', '--', 'bash', scriptPath],
      ['konsole', '--hold', '-e', 'bash', scriptPath],
      ['xfce4-terminal', '--hold', '-e', 'bash $scriptPath'],
      ['xterm', '-hold', '-e', 'bash $scriptPath'],
      ['tilix', '-e', 'bash $scriptPath'],
      ['mate-terminal', '--', 'bash', scriptPath],
    ];

    for (final t in terminals) {
      try {
        await Process.start(
          t.first,
          t.skip(1).toList(),
          mode: ProcessStartMode.detached,
        );
        return true;
      } catch (_) {}
    }

    return false;
  }

  // ── Keytool helpers ──────────────────────────────────────────────────────────

  static List<String> _keytoolCandidates() {
    final base = FileService.getKeytoolPath();
    if (Platform.isWindows) {
      return [
        base,
        'keytool',
        r'C:\Program Files\Java\jdk-17\bin\keytool.exe',
        r'C:\Program Files\Eclipse Adoptium\jdk-17\bin\keytool.exe',
        r'C:\Program Files\Microsoft\jdk-17\bin\keytool.exe',
      ];
    } else if (Platform.isMacOS) {
      return [
        base,
        'keytool',
        '/usr/bin/keytool',
        '/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home/bin/keytool',
        '/opt/homebrew/opt/openjdk/bin/keytool',
      ];
    } else {
      return [base, 'keytool', '/usr/bin/keytool', '/usr/local/bin/keytool'];
    }
  }

  static List<String> _buildKeytoolArgs({
    required String outputPath,
    required String storePassword,
    required String keyAlias,
    required String keyPassword,
  }) {
    return [
      '-genkey',
      '-v',
      '-keystore',
      outputPath,
      '-storetype',
      'JKS',
      '-keyalg',
      'RSA',
      '-keysize',
      '2048',
      '-validity',
      '10000',
      '-alias',
      keyAlias,
      '-storepass',
      storePassword,
      '-keypass',
      keyPassword,
      '-dname',
      'CN=Android Developer, OU=Development, O=Company, L=City, ST=State, C=US',
      '-noprompt',
    ];
  }

  static String _buildManualCommandString({
    required String outputPath,
    required String storePassword,
    required String keyAlias,
    required String keyPassword,
  }) {
    final normalized = outputPath.replaceAll('/', Platform.pathSeparator);
    return 'keytool -genkey -v '
        '-keystore "$normalized" '
        '-storetype JKS '
        '-keyalg RSA '
        '-keysize 2048 '
        '-validity 10000 '
        '-alias $keyAlias '
        '-storepass $storePassword '
        '-keypass $keyPassword '
        '-dname "CN=Android Developer, OU=Development, O=Company, L=City, ST=State, C=US"';
  }

  static Future<void> _cleanupEmptyDirs(String dirPath) async {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return;
    final contents = await dir.list().toList();
    if (contents.isEmpty) {
      await dir.delete();
      await _cleanupEmptyDirs(path.dirname(dirPath));
    }
  }
}
