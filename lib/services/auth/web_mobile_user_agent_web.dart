import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:web/web.dart' as web;

/// Heurística para Flutter Web em telefone/tablet (não confundir com app nativo).
bool get isWebMobileBrowser {
  if (!kIsWeb) return false;
  final ua = web.window.navigator.userAgent.toLowerCase();
  if (ua.contains('iphone') || ua.contains('ipod')) return true;
  if (ua.contains('ipad')) return true;
  if (ua.contains('android')) return true;
  // iPadOS 13+ pode se identificar como Mac com touch
  if (ua.contains('macintosh') && web.window.navigator.maxTouchPoints > 1) {
    return true;
  }
  return false;
}

bool get isWebMobileUserAgentForLoginProxy => kIsWeb && isWebMobileBrowser;
