import 'package:flutter_web_plugins/flutter_web_plugins.dart';

/// Web: URLs sem `#` no histórico.
void configureUrlStrategy() {
  usePathUrlStrategy();
}
