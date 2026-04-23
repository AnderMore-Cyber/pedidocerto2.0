import 'connectivity_bridge_stub.dart'
    if (dart.library.js_interop) 'connectivity_bridge_web.dart' as connectivity_impl;

/// Detecção de rede (navegador: `navigator.onLine` + eventos). Fora da web, assume online.
abstract final class ConnectivityBridge {
  static bool get isOnline => connectivity_impl.implConnectivityIsOnline();

  static void onOnline(void Function() callback) =>
      connectivity_impl.implConnectivityOnOnline(callback);

  static void onOffline(void Function() callback) =>
      connectivity_impl.implConnectivityOnOffline(callback);
}
