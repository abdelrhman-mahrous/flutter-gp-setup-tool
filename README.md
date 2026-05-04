# Flutter Google Play Setup Tool

A powerful Flutter desktop application that automates the entire Android release setup process for Google Play Store publishing. No more manual editing of Gradle files, manifests, or generating keystores from the command line.

![Flutter](https://img.shields.io/badge/Flutter-3.x-blue.svg)
![Dart](https://img.shields.io/badge/Dart-3.x-green.svg)
![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey.svg)
![License](https://img.shields.io/badge/License-MIT-yellow.svg)

---

## ✨ Features

### 1. App Name Configuration
- Set display name with **multi-language support**
- Currently supports: English (default), Arabic, German
- Auto-generates `strings.xml` files for each locale

### 2. Bundle ID (Application ID)
- Update the unique app identifier across all project files
- Automatically updates `build.gradle`, `AndroidManifest.xml`, and moves `MainActivity` to the correct package directory

### 3. Version Management
- Set `versionName` and `versionCode` in one place
- Automatically syncs with `pubspec.yaml`

### 4. Launcher Icon Generator
- Select a single **1024×1024 PNG** image
- Validates dimensions automatically
- Generates all required Android icon densities

### 5. Splash Screen Setup
- Configure native splash screen for **Android & iOS**
- Supports both **legacy Android** (pre-12) and **Android 12+** icon specifications
- Customizable background color

### 6. Material Components
- Automatically adds the latest `com.google.android.material:material` dependency
- **Auto-fetches the latest version** from [Google Maven](https://maven.google.com)
- Updates `styles.xml` for both light and night themes

### 7. App Signing (Keystore)
- **Generate a new keystore** directly from the UI
- Cross-platform terminal fallback (Windows CMD, macOS Terminal, Linux terminals)
- Automatically creates `key.properties` with correct relative paths
- Supports selecting an existing keystore file
- Validates passwords before execution

### 8. Android Manifest
- Review and update `AndroidManifest.xml`
- Toggle **Internet Permission** with one click

### 9. Multidex Support
- Enable multidex for large apps automatically
- Adds dependency and configuration to `build.gradle`

### 10. R8 Code Shrinking
- Enable `minifyEnabled` and `shrinkResources`
- Optimize release APK/AAB size

### 11. Build App Bundle
- One-click `flutter build appbundle --release`
- Shows output path for direct upload to Google Play Console

---

## 🚀 Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.x or later)
- [Dart](https://dart.dev/get-dart) (3.x or later)
- Java JDK (for keystore generation)
- Android SDK

### Installation

```bash
# Clone the repository
git clone https://github.com/abdelrhman-mahrous/flutter-gp-setup-tool.git

# Navigate to project directory
cd flutter-gp-setup-tool

# Install dependencies
flutter pub get

# Run the app
flutter run -d windows  # or macos / linux
```

### Building for Production

```bash
# Windows
flutter build windows

# macOS
flutter build macos

# Linux
flutter build linux
```

---

## 📖 Usage Guide

### Step 1: Select Your Flutter Project
Launch the app and select the root folder of your Flutter project.

### Step 2: Configure Your App
Work through each setup step in order:

1. **App Name** — Enter at least the English name. Arabic and German are optional.
2. **Bundle ID** — Set your unique application ID (e.g., `com.example.myapp`).
3. **Version** — Set version name (e.g., `1.0.0`) and version code (e.g., `1`).
4. **Launcher Icon** — Pick a 1024×1024 PNG file.
5. **Splash Screen** — Select background image and Android 12+ icon image.
6. **Material Components** — Click to enable and auto-fetch the latest version.
7. **App Signing** — Enter passwords, generate keystore, and click "✔ Done, continue".
8. **Android Manifest** — Review and enable internet permission if needed.
9. **Multidex** — Enable for large apps.
10. **R8** — Enable code shrinking for smaller bundles.
11. **Build** — Generate your `.aab` file for Google Play.

### Step 3: Run All (Optional)
Click the **"Run All"** button in the app bar to execute all steps automatically.

### Step 4: Upload to Google Play
Your release app bundle will be located at:
```
build/app/outputs/bundle/release/app-release.aab
```

---

## 🛠️ Architecture

```
lib/
├── models/
│   ├── project_config.dart      # Project configuration state
│   └── setup_step.dart          # Step model with status tracking
├── services/
│   ├── file_service.dart        # File I/O operations
│   ├── gradle_service.dart      # build.gradle modification
│   ├── manifest_service.dart    # AndroidManifest.xml editing
│   ├── signing_service.dart     # Keystore generation & key.properties
│   ├── icon_service.dart        # Launcher icon validation & generation
│   └── splash_service.dart      # Splash screen configuration
├── widgets/
│   ├── step_card.dart           # Expandable step UI component
│   ├── file_picker_button.dart  # File selection button
│   └── custom_text_field.dart   # Styled text input fields
├── screens/
│   ├── steps_screen.dart        # Main setup wizard screen
│   └── result_screen.dart       # Summary & results screen
└── utils/
    └── helpers.dart             # Validation & utility functions
```

---

## 🔑 Keystore & Signing

The tool handles the entire signing setup automatically:

1. **Generates** `upload-keystore.jks` using Java `keytool`
2. **Creates** `android/key.properties` with correct relative paths
3. **Configures** `android/app/build.gradle.kts` with:
   - `signingConfigs` block (release)
   - Keystore properties loading
   - `buildTypes.release` pointing to release signing config

### Cross-Platform Terminal Fallback
If the tool cannot run `keytool` silently, it will:
- Open your OS terminal with the command pre-typed
- Show a copyable manual command if terminal opening fails
- Validate the generated file before continuing

---

## 🌐 Multi-Language Support

The tool supports setting app names for multiple locales:

| Locale | File Path |
|--------|-----------|
| English (default) | `android/app/src/main/res/values/strings.xml` |
| Arabic | `android/app/src/main/res/values-ar/strings.xml` |
| German | `android/app/src/main/res/values-de/strings.xml` |

---

## 📦 Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  path: ^1.9.0
```

---

## ⚠️ Important Notes

- **Never commit** your `key.properties` or `.jks` keystore file to version control
- **Keep your passwords safe** — you cannot update the same app on Play Store without them
- The tool modifies files directly in your project — ensure you have a backup or use Git
- Run `flutter clean` if you encounter build issues after configuration changes

---

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

---

## 🙏 Acknowledgments

- [Flutter Team](https://flutter.dev) for the amazing framework
- [Google Play Console Documentation](https://developer.android.com/studio/publish)
- Material Design Components for Android

---

<div align="center">
  <b>Made with ❤️ for Flutter Developers</b>
  <br>
  <sub>Simplify your Google Play release setup</sub>
</div>
