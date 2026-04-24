import 'dart:async';
import 'dart:html' as html;

typedef PwaPortalChanged = void Function();

/// Captura `beforeinstallprompt` (Chrome/Edge/Android) e expõe estado para o portal.
class PwaPortalSupport {
  PwaPortalSupport._();
  static final PwaPortalSupport instance = PwaPortalSupport._();

  static const _beforeInstall =
      html.EventStreamProvider<html.BeforeInstallPromptEvent>(
    'beforeinstallprompt',
  );

  PwaPortalChanged? _onChanged;
  StreamSubscription<html.BeforeInstallPromptEvent>? _installSub;
  html.BeforeInstallPromptEvent? _deferredPrompt;

  bool get canOfferInstallUi => likelyMobileBrowser && !isInstalled;
  bool get installPromptReady => _deferredPrompt != null;

  bool get isInstalled {
    if (html.window.matchMedia('(display-mode: standalone)').matches) {
      return true;
    }
    if (html.window.matchMedia('(display-mode: fullscreen)').matches) {
      return true;
    }
    return false;
  }

  bool get likelyMobileBrowser => isIOSWeb || isAndroidWeb;

  bool get isIOSWeb {
    final ua = html.window.navigator.userAgent.toLowerCase();
    if (ua.contains('iphone') || ua.contains('ipod')) return true;
    if (ua.contains('ipad')) return true;
    // iPadOS 13+ às vezes se identifica como Macintosh + touch
    if (ua.contains('macintosh') && html.window.navigator.maxTouchPoints! > 1) {
      return true;
    }
    return false;
  }

  bool get isAndroidWeb {
    final ua = html.window.navigator.userAgent.toLowerCase();
    return ua.contains('android');
  }

  String? get mobileDeviceLabel {
    if (!likelyMobileBrowser) return null;
    if (isIOSWeb) return 'iPhone / iPad';
    if (isAndroidWeb) return 'Android';
    return 'Celular';
  }

  void startListening(PwaPortalChanged? onChanged) {
    dispose();
    _onChanged = onChanged;
    _installSub = _beforeInstall.forTarget(html.window).listen((e) {
      e.preventDefault();
      _deferredPrompt = e;
      _onChanged?.call();
    });
  }

  /// Android/Chrome com evento nativo. iOS não dispara; use instruções na UI.
  Future<bool> triggerInstallPrompt() async {
    final p = _deferredPrompt;
    if (p == null) return false;
    try {
      final accepted = await p.prompt();
      _deferredPrompt = null;
      _onChanged?.call();
      return accepted;
    } catch (_) {
      _deferredPrompt = null;
      _onChanged?.call();
      return false;
    }
  }

  Future<String?> requestNotificationPermission() async {
    if (!html.Notification.supported) return null;
    try {
      final r = await html.Notification.requestPermission();
      _onChanged?.call();
      return r;
    } catch (_) {
      return null;
    }
  }

  String? get notificationPermissionLabel {
    if (!html.Notification.supported) return null;
    return html.Notification.permission;
  }

  void dispose() {
    _installSub?.cancel();
    _installSub = null;
    _onChanged = null;
    _deferredPrompt = null;
  }
}
