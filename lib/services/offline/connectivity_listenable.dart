import 'package:flutter/foundation.dart';

import 'connectivity_bridge.dart';

/// Notificador global de conectividade (atualiza com eventos `online` / `offline` do navegador).
final ValueNotifier<bool> pedidoCertoOnline =
    ValueNotifier<bool>(ConnectivityBridge.isOnline);

bool _pedidoCertoConnectivityHooked = false;

void ensurePedidoCertoConnectivityHooked() {
  if (_pedidoCertoConnectivityHooked) return;
  _pedidoCertoConnectivityHooked = true;
  ConnectivityBridge.onOnline(() {
    pedidoCertoOnline.value = true;
  });
  ConnectivityBridge.onOffline(() {
    pedidoCertoOnline.value = false;
  });
}
