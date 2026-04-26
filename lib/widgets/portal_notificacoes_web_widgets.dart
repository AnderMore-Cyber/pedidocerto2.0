import 'package:flutter/material.dart';

import '../modules/sistema/modulo_sistema.dart';
import '../theme/pedido_certo_theme.dart';

/// Painel Web Push + toggles por módulo (solicitações / aprovações).
class PortalPushModulosCard extends StatelessWidget {
  const PortalPushModulosCard({
    super.key,
    required this.notificacoesConcedidas,
    required this.modulosHabilitados,
    required this.onToggle,
  });

  final bool notificacoesConcedidas;
  final Set<String> modulosHabilitados;
  final void Function(String moduloId, bool habilitar) onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.tune_rounded,
                    color: Colors.blue.shade800, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Notificações por módulo',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              notificacoesConcedidas
                  ? 'Defina de quais módulos deseja receber avisos de solicitação '
                      'e aprovação neste aparelho.'
                  : 'Ative os alertas no cartão acima; em seguida você poderá '
                      'escolher os módulos.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF64748B),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            for (final id in ModuloSistema.todosModulosPortal)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: modulosHabilitados.contains(id),
                onChanged: notificacoesConcedidas
                    ? (v) => onToggle(id, v)
                    : null,
                title: Text(ModuloSistema.titulo(id)),
                subtitle: Text(
                  ModuloSistema.subtitulo(id),
                  style: const TextStyle(fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Convite PWA (mobile) e registro Web Push (mobile e desktop).
class PortalPwaCallout extends StatelessWidget {
  const PortalPwaCallout({
    super.key,
    required this.offerInstall,
    required this.installed,
    this.deviceLabel,
    required this.notifPermission,
    required this.title,
    required this.description,
    required this.onInstall,
    required this.onNotifications,
  });

  final bool offerInstall;
  final bool installed;
  final String? deviceLabel;
  final String? notifPermission;
  final String title;
  final String description;
  final VoidCallback onInstall;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifOk = notifPermission == 'granted';
    final notifSupported = notifPermission != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF7DD3FC).withValues(alpha: 0.9),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: PedidoCertoTheme.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.lightBlue.shade200.withValues(alpha: 0.45),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Icon(
                    offerInstall
                        ? Icons.install_mobile_outlined
                        : Icons.notifications_active_outlined,
                    color: Colors.blue.shade800,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0C4A6E),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF0369A1),
                height: 1.35,
              ),
            ),
            if ((deviceLabel ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.smartphone_outlined,
                      size: 16, color: Colors.blue.shade900),
                  const SizedBox(width: 6),
                  Text(
                    'Dispositivo: $deviceLabel',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF0C4A6E),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (offerInstall) ...[
                  if (!installed)
                    OutlinedButton.icon(
                      onPressed: onInstall,
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: const Text('Instalar'),
                    )
                  else
                    Chip(
                      avatar: Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: Colors.green.shade700,
                      ),
                      label: const Text('Na tela inicial'),
                      visualDensity: VisualDensity.compact,
                      side: BorderSide(color: Colors.green.shade200),
                      backgroundColor: const Color(0xFFECFDF5),
                    ),
                ],
                if (!notifSupported)
                  Text(
                    'Notificações indisponíveis neste navegador',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF64748B),
                    ),
                  )
                else if (!notifOk)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0369A1),
                    ),
                    onPressed: onNotifications,
                    icon: const Icon(Icons.notifications_active_outlined, size: 20),
                    label: const Text('Ativar alertas'),
                  )
                else
                  Chip(
                    avatar: Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: Colors.green.shade700,
                    ),
                    label: const Text('Alertas ativos'),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: Colors.green.shade200),
                    backgroundColor: const Color(0xFFECFDF5),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
