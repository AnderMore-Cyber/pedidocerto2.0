import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../theme/pedido_certo_theme.dart';

/// Conteúdo inicial dos módulos SES-MT em evolução (Projetos, Jurídica).
class ModuloSesPlaceholderScreen extends StatelessWidget {
  const ModuloSesPlaceholderScreen({
    super.key,
    required this.moduloId,
    required this.onVoltarAoPortal,
    this.onAbrirAdmin,
  });

  final String moduloId;
  final VoidCallback onVoltarAoPortal;
  final VoidCallback? onAbrirAdmin;

  @override
  Widget build(BuildContext context) {
    final titulo = ModuloSistema.titulo(moduloId);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onVoltarAoPortal,
          tooltip: 'Portal de módulos',
        ),
        title: Text(titulo),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        actions: [
          if (onAbrirAdmin != null)
            TextButton.icon(
              onPressed: onAbrirAdmin,
              icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
              label: const Text('Administração'),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.construction_outlined,
                    size: 64, color: Colors.grey.shade500),
                const SizedBox(height: 20),
                Text(
                  titulo,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Este módulo está em implantação. A área de administradores '
                  'permite aprovar solicitações de adesão ao módulo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700, height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
