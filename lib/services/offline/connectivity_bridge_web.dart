import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool implConnectivityIsOnline() => web.window.navigator.onLine;

void implConnectivityOnOnline(void Function() callback) {
  web.window.addEventListener(
    'online',
    ((web.Event _) {
      callback();
    }).toJS,
  );
}

void implConnectivityOnOffline(void Function() callback) {
  web.window.addEventListener(
    'offline',
    ((web.Event _) {
      callback();
    }).toJS,
  );
}
