import 'package:flutter/material.dart';

import '../services/offline/connectivity_listenable.dart';

/// Faixa global quando o navegador indica falta de conexão (dados locais / fila de sync).
class OfflineSystemBanner extends StatelessWidget {
  const OfflineSystemBanner({super.key});

  static const _offlineText = Text(
    'Sem conexão: o sistema usa o último cache salvo neste navegador. '
    'No SisLiminar, marcar alertas como lidos e excluir liminares ficam na fila e são enviados quando a internet voltar.',
    style: TextStyle(
      color: Colors.white,
      fontSize: 13,
      height: 1.35,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: pedidoCertoOnline,
      builder: (context, online, _) {
        if (online) return const SizedBox.shrink();
        return const Material(
          color: Color(0xFFC2410C),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.wifi_off, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(child: _offlineText),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
