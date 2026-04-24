typedef PwaPortalChanged = void Function();

/// Suporte a instalação PWA e permissão de notificações (somente web).
class PwaPortalSupport {
  PwaPortalSupport._();
  static final PwaPortalSupport instance = PwaPortalSupport._();

  bool get canOfferInstallUi => false;
  bool get installPromptReady => false;
  bool get isInstalled => false;
  bool get likelyMobileBrowser => false;
  bool get isIOSWeb => false;
  bool get isAndroidWeb => false;

  /// Texto curto para a UI (ex.: «Android», «iPhone / iPad»); fora da web é null.
  String? get mobileDeviceLabel => null;

  void startListening(PwaPortalChanged? onChanged) {}

  Future<bool> triggerInstallPrompt() async => false;

  /// `granted` / `denied` / `default`, ou `null` se indisponível.
  Future<String?> requestNotificationPermission() async => null;

  String? get notificationPermissionLabel => null;

  void dispose() {}
}
