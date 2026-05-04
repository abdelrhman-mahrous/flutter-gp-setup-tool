class ProjectConfig {
  String projectPath;
  String appName;
  String bundleId;
  String versionName;
  int versionCode;
  String? iconPath;
  String? keystorePath;
  String? keystorePassword;
  String? keyAlias;
  String? keyPassword;
  bool enableMaterialComponents;
  bool enableMultidex;
  bool enableR8;
  bool enableInternetPermission;

  ProjectConfig({
    this.projectPath = '',
    this.appName = '',
    this.bundleId = '',
    this.versionName = '1.0.0',
    this.versionCode = 1,
    this.iconPath,
    this.keystorePath,
    this.keystorePassword,
    this.keyAlias,
    this.keyPassword,
    this.enableMaterialComponents = true,
    this.enableMultidex = false,
    this.enableR8 = true,
    this.enableInternetPermission = true,
  });

  Map<String, dynamic> toJson() => {
    'projectPath': projectPath,
    'appName': appName,
    'bundleId': bundleId,
    'versionName': versionName,
    'versionCode': versionCode,
    'iconPath': iconPath,
    'keystorePath': keystorePath,
    'enableMaterialComponents': enableMaterialComponents,
    'enableMultidex': enableMultidex,
    'enableR8': enableR8,
    'enableInternetPermission': enableInternetPermission,
  };
}
