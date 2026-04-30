/// Identificador deste build no JavaScript compilado (web).
///
/// Em deploy: gere o mesmo valor em [web/version.json] e passe em compile-time, ex.:
/// `dart run tool/write_web_version.dart` e depois
/// `flutter build web --release --dart-define=APP_BUILD_ID=<mesmo_valor>`
const String kAppBuildId = String.fromEnvironment(
  'APP_BUILD_ID',
  defaultValue: 'dev',
);
