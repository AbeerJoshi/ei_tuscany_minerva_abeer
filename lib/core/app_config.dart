/// Compile-time configuration. Values arrive via --dart-define-from-file.
/// No secrets are ever committed; see .gitignore.
class AppConfig {
  const AppConfig._();

  static const String stadiaKey =
      String.fromEnvironment('STADIA_KEY', defaultValue: '');
  static const String aishubKey =
      String.fromEnvironment('AISHUB_KEY', defaultValue: '');
  static const String firmsKey =
      String.fromEnvironment('FIRMS_KEY', defaultValue: '');
  static const String openskyUser =
      String.fromEnvironment('OPENSKY_USER', defaultValue: '');
  static const String openskyPass =
      String.fromEnvironment('OPENSKY_PASS', defaultValue: '');

  static bool get hasStadia => stadiaKey.isNotEmpty;
  static bool get hasAishub => aishubKey.isNotEmpty;
  static bool get hasFirms => firmsKey.isNotEmpty;
  static bool get hasOpenskyAuth =>
      openskyUser.isNotEmpty && openskyPass.isNotEmpty;
}