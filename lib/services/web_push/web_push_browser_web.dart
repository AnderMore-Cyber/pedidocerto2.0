import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

/// Registra o SW de push e cria inscrição PushManager (VAPID).
class WebPushBrowser {
  WebPushBrowser._();
  static final WebPushBrowser instance = WebPushBrowser._();

  Uint8List _vapidKeyToBytes(String input) {
    var s = input.trim().replaceAll('-', '+').replaceAll('_', '/');
    final pad = s.length % 4;
    if (pad > 0) {
      s += '=' * (4 - pad);
    }
    return Uint8List.fromList(base64Decode(s));
  }

  String _bytesToB64Url(Uint8List bytes) {
    final b64 = base64Encode(bytes);
    return b64.replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
  }

  Future<Map<String, String>?> subscribe(String vapidPublicKeyB64Url) async {
    if (vapidPublicKeyB64Url.trim().isEmpty) return null;
    final sw = html.window.navigator.serviceWorker;
    if (sw == null) return null;
    try {
      await sw.register('pedido_certo_push_sw.js');
      final reg = await sw.ready;
      final pm = reg.pushManager;
      if (pm == null) return null;
      final keyBytes = _vapidKeyToBytes(vapidPublicKeyB64Url);
      final sub = await pm.subscribe({
        'userVisibleOnly': true,
        'applicationServerKey': keyBytes,
      });
      final endpoint = sub.endpoint;
      if (endpoint == null || endpoint.isEmpty) return null;
      final p256 = sub.getKey('p256dh');
      final auth = sub.getKey('auth');
      if (p256 == null || auth == null) return null;
      return {
        'endpoint': endpoint,
        'p256dh': _bytesToB64Url(Uint8List.view(p256)),
        'auth': _bytesToB64Url(Uint8List.view(auth)),
      };
    } catch (_) {
      return null;
    }
  }
}
