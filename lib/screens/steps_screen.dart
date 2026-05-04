import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/setup_step.dart';
import '../models/project_config.dart';
import '../services/file_service.dart';
import '../services/gradle_service.dart';
import '../services/manifest_service.dart';
import '../services/icon_service.dart';
import '../services/signing_service.dart';
import '../services/splash_service.dart';
import '../widgets/step_card.dart';
import '../widgets/file_picker_button.dart';
import '../widgets/custom_text_field.dart';
import '../utils/helpers.dart';
import 'result_screen.dart';

class StepsScreen extends StatefulWidget {
  final String projectPath;
  const StepsScreen({super.key, required this.projectPath});

  @override
  State<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends State<StepsScreen> {
  late ProjectConfig _config;
  late List<SetupStep> _steps;
  int _expandedIndex = -1;
  bool _isRunningAll = false;

  // App Name controllers
  final _appNameEnController = TextEditingController();
  final _appNameArController = TextEditingController();
  final _appNameDeController = TextEditingController();

  // Other controllers
  final _bundleIdController = TextEditingController();
  final _versionNameController = TextEditingController(text: '1.0.0');
  final _versionCodeController = TextEditingController(text: '1');
  final _keystorePasswordController = TextEditingController();
  final _keyAliasController = TextEditingController(text: 'upload');
  final _keyPasswordController = TextEditingController();

  KeystoreResult? _lastKeystoreResult;

  // Splash screen state
  String? _splashBackgroundImagePath;
  String? _splashAndroid12ImagePath;
  final _splashBgColorController = TextEditingController(text: '#FFFFFF');

  // Icon validation state
  IconValidationResult? _iconValidation;

  // Material components styles state
  bool _materialComponentsDone = false;

  @override
  void initState() {
    super.initState();
    _config = ProjectConfig(projectPath: widget.projectPath);
    _initializeSteps();
    _loadCurrentValues();
  }

  void _initializeSteps() {
    _steps = [
      SetupStep(
        id: 'app_name',
        title: 'App Name',
        description: 'Set the display name with multi-language support',
        icon: Icons.app_shortcut,
      ),
      SetupStep(
        id: 'bundle_id',
        title: 'Bundle ID (Application ID)',
        description: 'Unique identifier for your app on Play Store',
        icon: Icons.fingerprint,
      ),
      SetupStep(
        id: 'version',
        title: 'Version',
        description: 'Set app version name and code',
        icon: Icons.numbers,
      ),
      SetupStep(
        id: 'launcher_icon',
        title: 'Launcher Icon',
        description: 'Generate app launcher icons (1024×1024 recommended)',
        icon: Icons.image,
      ),
      SetupStep(
        id: 'splash_screen',
        title: 'Splash Screen',
        description: 'Configure native splash screen for Android & iOS',
        icon: Icons.phone_android,
      ),
      SetupStep(
        id: 'material_components',
        title: 'Material Components',
        description: 'Enable Material Components theme for Android',
        icon: Icons.palette,
      ),
      SetupStep(
        id: 'signing',
        title: 'App Signing',
        description: 'Generate keystore & configure release signing',
        icon: Icons.verified_user,
      ),
      SetupStep(
        id: 'manifest',
        title: 'Android Manifest',
        description: 'Review and update AndroidManifest.xml',
        icon: Icons.description,
      ),
      SetupStep(
        id: 'multidex',
        title: 'Multidex Support',
        description: 'Enable multidex for large apps',
        icon: Icons.memory,
      ),
      SetupStep(
        id: 'r8',
        title: 'R8 Code Shrinking',
        description: 'Enable code shrinking and obfuscation',
        icon: Icons.compress,
      ),
      SetupStep(
        id: 'build',
        title: 'Build App Bundle',
        description: 'Run flutter build appbundle for release',
        icon: Icons.rocket_launch,
      ),
    ];
  }

  Future<void> _loadCurrentValues() async {
    try {
      final manifestPath = FileService.getManifestPath(widget.projectPath);
      final manifestContent = await FileService.readFile(manifestPath);
      final labelMatch =
          RegExp(r'android:label="([^"]*)"').firstMatch(manifestContent);
      if (labelMatch != null) {
        final label = labelMatch.group(1) ?? '';
        if (!label.startsWith('@string')) {
          _appNameEnController.text = label;
        }
      }

      final buildGradlePath =
          FileService.getBuildGradlePath(widget.projectPath);
      final gradleContent = await FileService.readFile(buildGradlePath);
      final appIdMatch =
          RegExp(r'applicationId\s*=?\s*"([^"]*)"').firstMatch(gradleContent);
      if (appIdMatch != null) {
        _bundleIdController.text = appIdMatch.group(1) ?? '';
      }

      final pubspecPath = FileService.getPubspecPath(widget.projectPath);
      final pubspecContent = await FileService.readFile(pubspecPath);
      final versionMatch =
          RegExp(r'version:\s*([^\n+]+)\+(\d+)').firstMatch(pubspecContent);
      if (versionMatch != null) {
        _versionNameController.text = versionMatch.group(1)?.trim() ?? '1.0.0';
        _versionCodeController.text = versionMatch.group(2) ?? '1';
      }

      setState(() {});
    } catch (e) {
      debugPrint('Error loading current values: $e');
    }
  }

  Future<void> _runStep(int index) async {
    final step = _steps[index];
    setState(() {
      step.status = StepStatus.running;
      step.errorMessage = null;
      step.resultMessage = null;
    });

    bool success = false;
    String? errorMsg;

    try {
      switch (step.id) {
        // ─── App Name (multi-language) ───────────────────────────────
        case 'app_name':
          final names = <String, String>{};

          // English (default) is required
          if (_appNameEnController.text.trim().isEmpty) {
            errorMsg = 'Please enter at least the English app name';
            break;
          }
          names[''] = _appNameEnController.text.trim();

          if (_appNameArController.text.trim().isNotEmpty) {
            names['ar'] = _appNameArController.text.trim();
          }
          if (_appNameDeController.text.trim().isNotEmpty) {
            names['de'] = _appNameDeController.text.trim();
          }

          // Update manifest to use @string/app_name
          success = await ManifestService.updateAppName(
              widget.projectPath, names['']!);

          if (success) {
            success = await ManifestService.setAllLocalizedNames(
                widget.projectPath, names);
            _config.appName = names['']!;
          }
          break;

        // ─── Bundle ID ───────────────────────────────────────────────
        case 'bundle_id':
          final oldBundleId = _config.bundleId ?? _bundleIdController.text;
          success = await GradleService.updateApplicationId(
              widget.projectPath, _bundleIdController.text);
          if (success) {
            await ManifestService.updatePackage(
                widget.projectPath, _bundleIdController.text);
            await SigningService.updateMainActivityPackage(
              widget.projectPath,
              oldBundleId,
              _bundleIdController.text,
            );
            _config.bundleId = _bundleIdController.text;
          }
          break;

        // ─── Version ─────────────────────────────────────────────────
        case 'version':
          success = await GradleService.updateVersion(
            widget.projectPath,
            _versionNameController.text,
            int.tryParse(_versionCodeController.text) ?? 1,
          );
          if (success) {
            _config.versionName = _versionNameController.text;
            _config.versionCode =
                int.tryParse(_versionCodeController.text) ?? 1;
          }
          break;

        // ─── Launcher Icon ───────────────────────────────────────────
        case 'launcher_icon':
          if (_config.iconPath == null) {
            errorMsg = 'Please select an icon image first';
            break;
          }
          // Validate dimensions
          final validation =
              await IconService.validateIconDimensions(_config.iconPath!);
          setState(() => _iconValidation = validation);

          if (!validation.isValid) {
            errorMsg = validation.errorMessage;
            break;
          }
          success = await IconService.setupIcons(
              widget.projectPath, _config.iconPath!);
          break;

        // ─── Splash Screen ───────────────────────────────────────────
        case 'splash_screen':
          if (_splashBackgroundImagePath == null ||
              _splashAndroid12ImagePath == null) {
            errorMsg =
                'Please select both splash images before running this step';
            break;
          }
          success = await SplashService.setupSplash(
            projectPath: widget.projectPath,
            backgroundImagePath: _splashBackgroundImagePath!,
            android12ImagePath: _splashAndroid12ImagePath!,
            backgroundColor: _splashBgColorController.text,
          );
          break;

        // ─── Material Components ─────────────────────────────────────
        case 'material_components':
          success =
              await GradleService.addMaterialComponents(widget.projectPath);
          if (success) {
            success = await _applyMaterialTheme();
            _config.enableMaterialComponents = true;
          }
          break;

        // ─── App Signing ─────────────────────────────────────────────
        case 'signing':
          // ── Validate passwords first — no silent defaults ──────────
          final storePass = _keystorePasswordController.text.trim();
          final keyPass = _keyPasswordController.text.trim();
          final keyAlias = _keyAliasController.text.trim().isEmpty
              ? 'upload'
              : _keyAliasController.text.trim();

          if (storePass.length < 6) {
            errorMsg =
                'Please enter a Keystore Password (min 6 characters) before running this step.';
            break;
          }
          if (keyPass.length < 6) {
            errorMsg =
                'Please enter a Key Password (min 6 characters) before running this step.';
            break;
          }

          // ── Generate keystore if we don't have one yet ─────────────
          if (_config.keystorePath == null) {
            final outputPath =
                '${widget.projectPath}/android/app/upload-keystore.jks';

            final result = await SigningService.generateKeystoreWithFallback(
              outputPath: outputPath,
              storePassword: storePass,
              keyAlias: keyAlias,
              keyPassword: keyPass,
            );

            setState(() => _lastKeystoreResult = result);

            if (result.isSuccess) {
              setState(() => _config.keystorePath = result.keystorePath);
            } else if (result.needsUserAction) {
              // Terminal was opened — pause the step so user can finish
              errorMsg =
                  'A terminal was opened with the keytool command ready.\n'
                  'Press Enter inside it, wait for it to finish,\n'
                  'then tap "✔ Done, continue" and run this step again.';
              break;
            } else {
              // Completely failed — show the manual command
              errorMsg = 'Could not generate keystore automatically.\n'
                  'Copy the command shown below and run it in a terminal,\n'
                  'then select the generated .jks file and run this step again.';
              break;
            }
          }

          // ── Write key.properties ───────────────────────────────────
          success = await SigningService.createKeyProperties(
            widget.projectPath,
            _config.keystorePath!,
            storePass,
            keyAlias,
            keyPass,
          );

          // ── Add signing config to build.gradle ─────────────────────
          if (success) {
            success = await GradleService.addSigningConfig(
              widget.projectPath,
              _config.keystorePath!,
              storePass,
              keyAlias,
              keyPass,
            );
          }
          break;
        // ─── Manifest ────────────────────────────────────────────────
        case 'manifest':
          final appName = _appNameEnController.text.isNotEmpty
              ? _appNameEnController.text
              : 'My App';
          success =
              await ManifestService.updateAppName(widget.projectPath, appName);

          break;

        // ─── Multidex ────────────────────────────────────────────────
        case 'multidex':
          success = await GradleService.enableMultidex(widget.projectPath);
          if (success) _config.enableMultidex = true;
          break;

        // ─── R8 ──────────────────────────────────────────────────────
        case 'r8':
          success = await GradleService.enableR8(widget.projectPath);
          if (success) _config.enableR8 = true;
          break;

        // ─── Build ───────────────────────────────────────────────────
        case 'build':
          final result = await FileService.runCommand(
            FileService.getFlutterPath(),
            ['build', 'appbundle', '--release'],
            workingDirectory: widget.projectPath,
          );
          success = result.exitCode == 0;
          if (!success) {
            errorMsg =
                'Build failed. Check your project configuration.\n${result.stderr}';
          } else {
            step.resultMessage =
                'App bundle created at:\nbuild/app/outputs/bundle/release/app-release.aab';
          }
          break;
      }
    } catch (e) {
      errorMsg = e.toString();
      success = false;
    }

    setState(() {
      if (success) {
        step.status = StepStatus.completed;
        step.resultMessage ??= 'Step completed successfully!';
      } else {
        step.status = StepStatus.error;
        step.errorMessage = errorMsg ?? 'Failed to complete this step';
      }
    });
  }

  /// Applies MaterialComponents theme to styles.xml files
  Future<bool> _applyMaterialTheme() async {
    try {
      await _updateStylesFile(
        FileService.getStylesPath(widget.projectPath),
        'Theme.MaterialComponents.Light.NoActionBar',
      );
      await _updateStylesFile(
        FileService.getNightStylesPath(widget.projectPath),
        'Theme.MaterialComponents.DayNight.NoActionBar',
      );
      setState(() => _materialComponentsDone = true);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _updateStylesFile(String filePath, String newParent) async {
    String content = await FileService.readFile(filePath);
    if (content.isEmpty) return;
    // Replace parent attribute of NormalTheme
    content = content.replaceAll(
      RegExp(r'parent="[^"]*"'),
      'parent="$newParent"',
    );
    await FileService.writeFile(filePath, content);
  }

  void _skipStep(int index) {
    setState(() {
      _steps[index].status = StepStatus.skipped;
      _steps[index].resultMessage = 'Skipped by user';
    });
  }

  Future<void> _runAllSteps() async {
    setState(() => _isRunningAll = true);

    for (int i = 0; i < _steps.length; i++) {
      final step = _steps[i];
      if (step.status == StepStatus.completed ||
          step.status == StepStatus.skipped) continue;

      // Validate before attempting
      final validationError = _validateBeforeRun(step.id);
      if (validationError != null) {
        setState(() {
          _expandedIndex = i; // open the step so user sees what's needed
          step.status = StepStatus.error;
          step.errorMessage = validationError;
        });
        // Stop "Run All" here — user must fix the step manually
        break;
      }

      setState(() => _expandedIndex = i);
      await _runStep(i);

      // If the step errored, stop Run All so user can fix it
      if (_steps[i].status == StepStatus.error) break;

      await Future.delayed(const Duration(milliseconds: 300));
    }

    setState(() => _isRunningAll = false);

    // Navigate to results only if all steps are done/skipped
    final allDone = _steps.every((s) =>
        s.status == StepStatus.completed || s.status == StepStatus.skipped);

    if (allDone && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ResultScreen(steps: _steps, config: _config),
        ),
      );
    }
  }

  String? _validateBeforeRun(String stepId) {
    switch (stepId) {
      case 'signing':
        if (_keystorePasswordController.text.trim().length < 6) {
          return 'Signing: enter a Keystore Password (min 6 chars) first.';
        }
        if (_keyPasswordController.text.trim().length < 6) {
          return 'Signing: enter a Key Password (min 6 chars) first.';
        }
        return null;

      case 'app_name':
        if (_appNameEnController.text.trim().isEmpty) {
          return 'App Name: English name is required.';
        }
        return null;

      case 'launcher_icon':
        if (_config.iconPath == null) {
          return 'Launcher Icon: please select an icon image first.';
        }
        return null;

      case 'splash_screen':
        if (_splashBackgroundImagePath == null ||
            _splashAndroid12ImagePath == null) {
          return 'Splash Screen: both images must be selected first.';
        }
        return null;

      default:
        return null;
    }
  }
  // ─────────────────────────────────────────────────────────────────────
  // Step content builders
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildStepContent(int index) {
    final step = _steps[index];
    switch (step.id) {
      case 'app_name':
        return _buildAppNameStep();
      case 'bundle_id':
        return _buildBundleIdStep();
      case 'version':
        return _buildVersionStep();
      case 'launcher_icon':
        return _buildLauncherIconStep();
      case 'splash_screen':
        return _buildSplashScreenStep();
      case 'material_components':
        return _buildMaterialComponentsStep();
      case 'signing':
        return _buildSigningStep(); // <-- هنا التعديل
      case 'multidex':
        return _buildInfoStep([
          '• Add multidex dependency to build.gradle',
          '• Enable multiDexEnabled in defaultConfig',
        ]);
      case 'r8':
        return _buildInfoStep([
          '• Enable minifyEnabled and shrinkResources',
          '• Add proguard rules configuration',
          '• Optimize release APK/AAB size',
        ]);
      case 'build':
        return _buildBuildStep();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildAppNameStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _infoCard(
          'App names are stored in strings.xml per locale. '
          'If you only fill English, other locales use the same name.',
          icon: Icons.translate,
          color: Colors.blue,
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'English (default) *',
          hint: 'My Awesome App',
          controller: _appNameEnController,
          validator: (v) => Helpers.validateRequired(v, 'English app name'),
          prefixIcon: Icons.language,
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Arabic (ar) — optional',
          hint: 'تطبيقي الرائع',
          controller: _appNameArController,
          prefixIcon: Icons.translate,
          // textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'German (de) — optional',
          hint: 'Meine tolle App',
          controller: _appNameDeController,
          prefixIcon: Icons.translate,
        ),
        const SizedBox(height: 8),
        Text(
          'Add more languages? Edit android/app/src/main/res/values-XX/strings.xml manually.',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildBundleIdStep() {
    return CustomTextField(
      label: 'Bundle ID (Application ID)',
      hint: 'com.example.myapp',
      controller: _bundleIdController,
      validator: Helpers.validateBundleId,
      prefixIcon: Icons.fingerprint,
    );
  }

  Widget _buildVersionStep() {
    return Column(
      children: [
        CustomTextField(
          label: 'Version Name',
          hint: '1.0.0',
          controller: _versionNameController,
          validator: Helpers.validateVersionName,
          prefixIcon: Icons.label,
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Version Code',
          hint: '1',
          controller: _versionCodeController,
          keyboardType: TextInputType.number,
          prefixIcon: Icons.numbers,
        ),
      ],
    );
  }

  Widget _buildLauncherIconStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _infoCard(
          'Recommended: 1024×1024px PNG, square, no transparency on edges.',
          icon: Icons.image,
          color: Colors.orange,
        ),
        const SizedBox(height: 12),
        FilePickerButton(
          label: 'Select App Icon (PNG)',
          selectedPath: _config.iconPath,
          allowedExtensions: const ['png'],
          onSelected: (p) async {
            setState(() {
              _config.iconPath = p;
              _iconValidation = null;
            });
            // Validate immediately
            final v = await IconService.validateIconDimensions(p!);
            setState(() => _iconValidation = v);
          },
        ),
        if (_iconValidation != null) ...[
          const SizedBox(height: 12),
          _iconValidation!.isValid
              ? _statusRow(
                  '${_iconValidation!.width}×${_iconValidation!.height}px — looks good!',
                  isOk: true,
                  note: _iconValidation!.errorMessage,
                )
              : _statusRow(
                  _iconValidation!.errorMessage ?? 'Invalid image',
                  isOk: false,
                ),
        ],
      ],
    );
  }

  Widget _buildSplashScreenStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _infoCard(
          'Two images are required for full Android support.',
          icon: Icons.info_outline,
          color: Colors.blue,
        ),
        const SizedBox(height: 16),

        // ── Background image (pre-Android 12)
        const Text(
          'Background Image (Android < 12)',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        const SizedBox(height: 4),
        Text(
          'This image stretches to fill the entire screen.\n'
          'Any resolution PNG works — it will be scaled.',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        const SizedBox(height: 8),
        FilePickerButton(
          label: 'Select background image (PNG)',
          selectedPath: _splashBackgroundImagePath,
          allowedExtensions: const ['png'],
          onSelected: (p) => setState(() => _splashBackgroundImagePath = p),
        ),

        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 12),

        // ── Android 12+ icon image
        const Text(
          'Splash Icon (Android 12+)',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        const SizedBox(height: 4),
        _infoCard(
          'Android 12+ clips the splash image to a circle in the center of screen.\n\n'
          '• With icon background color: 960×960px, main artwork fits in 640px circle\n'
          '• Without icon background: 1152×1152px, main artwork fits in 768px circle',
          icon: Icons.crop_square,
          color: Colors.purple,
        ),
        const SizedBox(height: 8),
        FilePickerButton(
          label: 'Select Android 12 icon image (PNG)',
          selectedPath: _splashAndroid12ImagePath,
          allowedExtensions: const ['png'],
          onSelected: (p) => setState(() => _splashAndroid12ImagePath = p),
        ),

        const SizedBox(height: 16),
        CustomTextField(
          label: 'Background Color (hex)',
          hint: '#FFFFFF',
          controller: _splashBgColorController,
          prefixIcon: Icons.color_lens,
        ),
      ],
    );
  }

  Widget _buildMaterialComponentsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _infoCard(
          'Required if your app uses Flutter platform views or native Android UI elements.',
          icon: Icons.palette,
          color: Colors.teal,
        ),
        const SizedBox(height: 12),
        _buildInfoStep([
          '• Adds com.google.android.material:material to build.gradle',
          '• Sets styles.xml theme → Theme.MaterialComponents.Light.NoActionBar',
          '• Sets values-night/styles.xml → Theme.MaterialComponents.DayNight.NoActionBar',
        ]),
        if (_materialComponentsDone) ...[
          const SizedBox(height: 12),
          _statusRow('Material theme applied to both light and night styles',
              isOk: true),
        ],
      ],
    );
  }

  Widget _buildSigningStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Info card ────────────────────────────────────────────────────────
        _infoCard(
          'To publish on Play Store, your app must be signed with a keystore.\n'
          'Fill the fields below and tap "Generate New Keystore".\n'
          'The tool will try to create it automatically — '
          'if Java is not found, it will open a terminal for you.',
          icon: Icons.verified_user,
          color: Colors.green,
        ),
        const SizedBox(height: 16),

        // ── Fields ───────────────────────────────────────────────────────────
        CustomTextField(
          label: 'Keystore Password',
          controller: _keystorePasswordController,
          obscureText: true,
          prefixIcon: Icons.lock,
          hint: 'min 6 characters',
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Key Alias',
          controller: _keyAliasController,
          prefixIcon: Icons.key,
          hint: 'upload',
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Key Password',
          controller: _keyPasswordController,
          obscureText: true,
          prefixIcon: Icons.lock_outline,
          hint: 'min 6 characters',
        ),
        const SizedBox(height: 20),

        // ── Generate button ──────────────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _isRunningAll ? null : _handleGenerateKeystore,
            icon: const Icon(Icons.generating_tokens),
            label: const Text('Generate New Keystore'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),

        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'or select an existing keystore',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 12),

        // ── File picker ──────────────────────────────────────────────────────
        FilePickerButton(
          label: 'Select existing Keystore (.jks / .keystore)',
          selectedPath: _config.keystorePath,
          allowedExtensions: const ['jks', 'keystore'],
          onSelected: (p) => setState(() {
            _config.keystorePath = p;
            _lastKeystoreResult = KeystoreResult.success(p!);
          }),
        ),
        if (_config.keystorePath != null &&
            (_lastKeystoreResult?.isSuccess ?? false)) ...[
          const SizedBox(height: 8),
          _statusRow(
            'Keystore ready: ${_config.keystorePath!.split('/').last}',
            isOk: true,
          ),
        ],

        const SizedBox(height: 16),

        // ── Result banner (terminal / manual command) ────────────────────────
        _buildKeystoreResultBanner(_lastKeystoreResult),

        const SizedBox(height: 12),
        _infoCard(
          '⚠️  Keep your keystore file and passwords safe.\n'
          'You cannot re-upload to Play Store without them.\n'
          'Never commit your keystore or key.properties to source control.',
          icon: Icons.warning_amber_rounded,
          color: Colors.orange,
        ),
      ],
    );
  }

  /// Called when the user taps "Generate New Keystore"
  Future<void> _handleGenerateKeystore() async {
    final storePass = _keystorePasswordController.text.trim();
    final keyPass = _keyPasswordController.text.trim();

    if (storePass.length < 6 || keyPass.length < 6) {
      Helpers.showSnackBar(
        context,
        'Passwords must be at least 6 characters',
        isError: true,
      );
      return;
    }

    final outputPath = '${widget.projectPath}/android/app/upload-keystore.jks';

    // Show loading state
    setState(() => _lastKeystoreResult = null);

    final result = await SigningService.generateKeystoreWithFallback(
      outputPath: outputPath,
      storePassword: storePass,
      keyAlias: _keyAliasController.text.trim().isEmpty
          ? 'upload'
          : _keyAliasController.text.trim(),
      keyPassword: keyPass,
    );

    setState(() {
      _lastKeystoreResult = result;
      if (result.isSuccess) _config.keystorePath = result.keystorePath;
    });

    if (result.isSuccess) {
      Helpers.showSnackBar(context, '✅ Keystore generated successfully!');
    } else if (result.needsUserAction) {
      Helpers.showSnackBar(
        context,
        '📟 Terminal opened — press Enter inside it, then tap "Done, continue" here.',
      );
    }
  }

  // ── Keystore result banner ───────────────────────────────────────────────────

  Widget _buildKeystoreResultBanner(KeystoreResult? result) {
    if (result == null) return const SizedBox.shrink();

    // ── Success ──────────────────────────────────────────────────────────────
    if (result.isSuccess) {
      return _statusRow(
        'Keystore ready: ${result.keystorePath.split('/').last}',
        isOk: true,
      );
    }

    // ── Terminal was opened — waiting for user ────────────────────────────────
    if (result.needsUserAction) {
      return Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.amber.shade400, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Icon(Icons.terminal, color: Colors.amber.shade800, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Terminal opened — 3 steps:',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Colors.amber.shade900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Steps
            _terminalInstructionRow(
                '1', 'A terminal window should be open on your screen.'),
            const SizedBox(height: 6),
            _terminalInstructionRow(
                '2', 'Press Enter inside it to run the command.'),
            const SizedBox(height: 6),
            _terminalInstructionRow('3',
                'Wait for "Storing keystore…" message, then close the terminal.'),

            const SizedBox(height: 14),

            // "Done" button
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _verifyKeystoreFileExists(result.keystorePath),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('✔  Done, continue'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),

            // Collapsible manual command (in case terminal didn't open right)
            const SizedBox(height: 12),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                'Terminal didn\'t open? Show command',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.amber.shade800,
                  fontWeight: FontWeight.w500,
                ),
              ),
              iconColor: Colors.amber.shade800,
              collapsedIconColor: Colors.amber.shade800,
              children: [
                _manualCommandBox(result.manualCommand ?? ''),
              ],
            ),
          ],
        ),
      );
    }

    // ── Failed — terminal couldn't open, show copyable command ───────────────
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.red.shade700, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Run this command manually',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Colors.red.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            result.message ?? '',
            style: TextStyle(fontSize: 13, color: Colors.red.shade800),
          ),
          const SizedBox(height: 12),

          // Copyable command box
          _manualCommandBox(result.manualCommand ?? ''),

          const SizedBox(height: 14),

          // After running, pick the file
          Text(
            'After running the command, select the generated .jks file:',
            style: TextStyle(fontSize: 13, color: Colors.red.shade800),
          ),
          const SizedBox(height: 8),
          FilePickerButton(
            label: 'Select generated keystore (.jks)',
            selectedPath: _config.keystorePath,
            allowedExtensions: const ['jks', 'keystore'],
            onSelected: (p) => setState(() {
              _config.keystorePath = p;
              _lastKeystoreResult = KeystoreResult.success(p!);
            }),
          ),
        ],
      ),
    );
  }

  /// Checks the .jks file actually exists after user says "Done"
  void _verifyKeystoreFileExists(String keystorePath) {
    if (File(keystorePath).existsSync()) {
      setState(() {
        _config.keystorePath = keystorePath;
        _lastKeystoreResult = KeystoreResult.success(keystorePath);
      });
      Helpers.showSnackBar(context, '✅ Keystore file found! You can continue.');
    } else {
      Helpers.showSnackBar(
        context,
        'Keystore file not found yet.\n'
        'Make sure the terminal command finished successfully.',
        isError: true,
      );
    }
  }

  // ── Small helper widgets ─────────────────────────────────────────────────────

  Widget _terminalInstructionRow(String number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: Colors.amber.shade700,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: Colors.amber.shade900),
          ),
        ),
      ],
    );
  }

  Widget _manualCommandBox(String command) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SelectableText(
              command,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                color: Color(0xFF89D185), // VS Code green
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Copy command',
            child: IconButton(
              icon: const Icon(Icons.copy, size: 18, color: Colors.white54),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: command));
                Helpers.showSnackBar(context, 'Command copied to clipboard');
              },
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBuildStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _infoCard(
          'This runs: flutter build appbundle --release\n\n'
          'The output file will be at:\n'
          'build/app/outputs/bundle/release/app-release.aab\n\n'
          'Upload this .aab file to Google Play Store.',
          icon: Icons.rocket_launch,
          color: Colors.indigo,
        ),
        const SizedBox(height: 12),
        _buildInfoStep([
          '• All previous steps should be completed first',
          '• Requires Flutter SDK installed',
          '• Build may take 2–5 minutes',
        ]),
      ],
    );
  }

  Widget _buildInfoStep(List<String> bullets) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ListTile(
          leading: Icon(Icons.info_outline, color: Colors.blue),
          title: Text('This will:'),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: bullets.map((b) => Text(b)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _infoCard(String text, {IconData? icon, Color color = Colors.blue}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(String message, {required bool isOk, String? note}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isOk ? Icons.check_circle : Icons.error,
              color: isOk ? Colors.green : Colors.red,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 13,
                  color: isOk ? Colors.green[800] : Colors.red[800],
                ),
              ),
            ),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note, style: TextStyle(fontSize: 12, color: Colors.orange[800])),
        ],
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final completedCount =
        _steps.where((s) => s.status == StepStatus.completed).length;
    final progress = _steps.isEmpty ? 0.0 : completedCount / _steps.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Setup Steps'),
        elevation: 0,
        actions: [
          if (!_isRunningAll)
            TextButton.icon(
              onPressed: _runAllSteps,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Run All'),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
            )
          else
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.white.withOpacity(0.3),
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
          ),
        ),
      ),
      body: ListView.builder(
        itemCount: _steps.length,
        itemBuilder: (context, index) {
          final step = _steps[index];
          return StepCard(
            step: step,
            isExpanded: _expandedIndex == index,
            onTap: () => setState(() {
              _expandedIndex = _expandedIndex == index ? -1 : index;
            }),
            onSkip: () => _skipStep(index),
            onRun: () => _runStep(index),
            child: _buildStepContent(index),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ResultScreen(steps: _steps, config: _config),
          ),
        ),
        icon: const Icon(Icons.checklist),
        label: const Text('View Results'),
      ),
    );
  }

  @override
  void dispose() {
    _appNameEnController.dispose();
    _appNameArController.dispose();
    _appNameDeController.dispose();
    _bundleIdController.dispose();
    _versionNameController.dispose();
    _versionCodeController.dispose();
    _keystorePasswordController.dispose();
    _keyAliasController.dispose();
    _keyPasswordController.dispose();
    _splashBgColorController.dispose();
    super.dispose();
  }
}
