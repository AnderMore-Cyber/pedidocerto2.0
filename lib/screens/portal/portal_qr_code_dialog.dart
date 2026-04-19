import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../theme/pedido_certo_theme.dart';

/// URL pública do sistema (Macro Sigma-H) — sempre codificada no QR do portal.
const String kUrlPortalQrCode = 'https://pedidocerto20.vercel.app/';

String urlPortalParaQrCode() => kUrlPortalQrCode;

/// Diálogo com QR grande para acesso rápido ao portal pelo celular.
Future<void> showPortalQrCodeDialog(BuildContext context) async {
  final url = urlPortalParaQrCode();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => _PortalQrDialog(url: url),
  );
}

class _PortalQrDialog extends StatelessWidget {
  const _PortalQrDialog({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.qr_code_2_rounded, color: PedidoCertoTheme.brandNavy, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Acesso ao portal',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Aponte a câmera do celular para abrir o endereço do sistema e acessar o portal.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF475569),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final side = (c.maxWidth >= 320 ? 320.0 : c.maxWidth - 8).clamp(220.0, 340.0);
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: PedidoCertoTheme.borderGray.withValues(alpha: 0.5)),
                        boxShadow: [
                          BoxShadow(
                            color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.07),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: QrImageView(
                          data: url,
                          version: QrVersions.auto,
                          size: side,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Color(0xFF0F172A),
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Color(0xFF0F172A),
                          ),
                          errorCorrectionLevel: QrErrorCorrectLevel.M,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              SelectableText(
                url,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: PedidoCertoTheme.brandNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: url));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Link copiado.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copiar link'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Fechar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
