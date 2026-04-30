import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../config/app_build_id.dart';
import '../services/app_update_reload.dart';
import '../services/app_version_remote.dart';

/// Botão flutuante global (somente web): nova versão no servidor em relação ao bundle atual.
///
/// Aparece em qualquer tela — portal, jurídico, etc. O utilizador toca e recarrega sem Ctrl+F5.
class AppUpdateFloatingPrompt extends StatefulWidget {
  const AppUpdateFloatingPrompt({super.key});

  @override
  State<AppUpdateFloatingPrompt> createState() =>
      _AppUpdateFloatingPromptState();
}

class _AppUpdateFloatingPromptState extends State<AppUpdateFloatingPrompt>
    with WidgetsBindingObserver {
  Timer? _periodico;
  bool _novaVersao = false;
  bool _aVerificar = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _verificar());
    _periodico = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _verificar(),
    );
  }

  @override
  void dispose() {
    if (kIsWeb) {
      WidgetsBinding.instance.removeObserver(this);
      _periodico?.cancel();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _verificar();
    }
  }

  Future<void> _verificar() async {
    if (!kIsWeb || _aVerificar) return;
    setState(() => _aVerificar = true);
    try {
      final remoto = await fetchRemoteAppBuildId();
      if (!mounted) return;
      if (remoto != null &&
          remoto.isNotEmpty &&
          remoto != kAppBuildId) {
        setState(() {
          _novaVersao = true;
          _aVerificar = false;
        });
        return;
      }
      setState(() {
        _novaVersao = false;
        _aVerificar = false;
      });
    } catch (_) {
      if (mounted) setState(() => _aVerificar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb || !_novaVersao) {
      return const SizedBox.shrink();
    }
    return Positioned(
      right: 16,
      bottom: 20,
      child: Material(
        elevation: 10,
        shadowColor: Colors.black45,
        borderRadius: BorderRadius.circular(28),
        color: const Color(0xFF0F766E),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: () async {
            await reloadAppForNewDeployment();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.system_update_alt_rounded,
                    color: Colors.white, size: 22),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: const Text(
                    'Nova versão disponível — toque para atualizar',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
