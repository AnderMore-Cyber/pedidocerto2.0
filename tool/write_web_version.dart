// Escreve web/version.json e indica o --dart-define para o build alinhar o bundle.
//
// Uso:
//   dart run tool/write_web_version.dart
//   dart run tool/write_web_version.dart abc123commit
//   flutter build web --release --dart-define=APP_BUILD_ID=<valor impresso>
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  final raw = args.isNotEmpty
      ? args.first
      : DateTime.now().toUtc().toIso8601String();
  final buildId = raw.replaceAll('"', '').replaceAll('\n', '').trim();
  if (buildId.isEmpty) {
    stderr.writeln('buildId vazio.');
    exitCode = 1;
    return;
  }
  final file = File('web/version.json');
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({'buildId': buildId})}\n',
  );
  stdout.writeln('Gravado ${file.path} com buildId=$buildId');
  stdout.writeln(
    'Compile com: flutter build web --release --dart-define=APP_BUILD_ID=$buildId',
  );
}
