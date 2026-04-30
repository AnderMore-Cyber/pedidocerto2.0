import 'dart:html' as html;

/// Recarrega o app na web, tentando desregistrar service workers para não manter bundle antigo.
Future<void> reloadAppForNewDeployment() async {
  try {
    final sw = html.window.navigator.serviceWorker;
    if (sw != null) {
      final regs = await sw.getRegistrations();
      for (final r in regs) {
        await r.unregister();
      }
    }
  } catch (_) {}
  html.window.location.reload();
}
