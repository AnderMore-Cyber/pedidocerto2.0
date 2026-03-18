import 'package:flutter/material.dart';

import '../theme/pedido_certo_theme.dart';

/// Lista "Últimos usuários que acessaram" para a Área de Administradores.
class UltimosUsuariosWidget extends StatelessWidget {
  const UltimosUsuariosWidget({
    super.key,
    this.ultimosAcessos,
    this.loading = false,
  });

  final List<String>? ultimosAcessos;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 16),
              Text('Carregando...', style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      );
    }
    final lista = ultimosAcessos ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Últimos usuários que acessaram',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF111827),
              ),
        ),
        const SizedBox(height: 12),
        Card(
          child: lista.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Nenhum acesso recente',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: PedidoCertoTheme.labelGray,
                          ),
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: lista.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final nome = lista[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.12),
                        child: Text(
                          nome.isNotEmpty ? nome[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: PedidoCertoTheme.primaryBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      title: Text(nome),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
