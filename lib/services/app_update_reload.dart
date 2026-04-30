import 'app_update_reload_stub.dart'
    if (dart.library.html) 'app_update_reload_web.dart' as impl;

Future<void> reloadAppForNewDeployment() => impl.reloadAppForNewDeployment();
