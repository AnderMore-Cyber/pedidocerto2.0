import 'package:flutter/material.dart';

/// Ponto de entrada a partir da visão geral: OF, recebimento e quarentena ficam no detalhe da ata.
class LogisticaOfEstoqueHubScreen extends StatelessWidget {
  const LogisticaOfEstoqueHubScreen({
    super.key,
    required this.onBack,
    required this.onAbrirBancoAtas,
  });

  final VoidCallback onBack;
  final VoidCallback onAbrirBancoAtas;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onBack,
        ),
        title: const Text('OF e estoque (ARP)'),
      ),
      body: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Emissão de Ordem de Fornecimento, recebimento com NF e lotes em quarentena são feitos a partir de cada ata.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Text(
              '1. Abra o Banco de Atas\n'
              '2. Toque em uma ata\n'
              '3. Em cada fornecedor: Emitir OF e, após emitir a OF, Recebimento / Quarentena (NF e estoque por OF)',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: onAbrirBancoAtas,
              icon: const Icon(Icons.gavel_outlined),
              label: const Text('Ir para Banco de Atas'),
            ),
          ],
        ),
      ),
    );
  }
}
