import 'package:flutter/foundation.dart' show kIsWeb;

/// Em plataformas sem `dart:html`, nunca consideramos «navegador móvel».
bool get isWebMobileBrowser => false;

bool get isWebMobileUserAgentForLoginProxy => kIsWeb && isWebMobileBrowser;
