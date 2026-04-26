import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import 'aprovacao_modulos_admin_screen.dart';

/// Hub para escolher qual fila (projetos, jurídica, pessoas, fluxos) analisar.
class AprovacaoModulosHubScreen extends StatelessWidget {
  const AprovacaoModulosHubScreen({
    super.key,
    required this.onBack,
    this.usuarioLogado,
  });

  final VoidCallback onBack;
  final UsuarioModel? usuarioLogado;

  static const _ids = <String>[
    ModuloSistema.projetosSes,
    ModuloSistema.juridicaSes,
    ModuloSistema.pessoasSes,
    ModuloSistema.fluxoIsometrico,
  ];

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(
          onSurface: const Color(0xFF1F2937),
          onSurfaceVariant: PedidoCertoTheme.labelGray,
        ),
        textTheme: base.textTheme.apply(
          bodyColor: const Color(0xFF374151),
          displayColor: PedidoCertoTheme.brandNavy,
        ),
        iconTheme:
            const IconThemeData(color: PedidoCertoTheme.brandNavy, size: 24),
      ),
      child: Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: onBack,
        ),
        title: const Text(
          'Aprovações · módulos do portal',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: PedidoCertoTheme.brandNavy,
          ),
        ),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: DefaultTextStyle(
        style: const TextStyle(color: Color(0xFF374151), fontSize: 14),
        child: ConstrainedContent(
        maxWidth: 720,
        expandFullWidth: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            const Text(
              'Analise pedidos de acesso enviados pelos usuários no portal do sistema. '
              'Cada módulo abaixo possui sua própria fila.',
              style: TextStyle(
                color: Color(0xFF475569),
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            for (final id in _ids)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _FilaModuloCard(
                  moduloId: id,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (ctx) => AprovacaoModulosAdminScreen(
                          moduloId: id,
                          usuarioLogado: usuarioLogado,
                          onConcluido: () {},
                        ),
                      ),
                    );
                  },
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

class _FilaModuloCard extends StatelessWidget {
  const _FilaModuloCard({
    required this.moduloId,
    required this.onTap,
  });

  final String moduloId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final acento = _corModulo(moduloId);
    return Material(
      color: PedidoCertoTheme.white,
      elevation: 0,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: PedidoCertoTheme.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: acento.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: acento.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: acento.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  ModuloSistema.icone(moduloId),
                  color: acento,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ModuloSistema.titulo(moduloId),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fila de pedidos de adesão',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}

Color _corModulo(String id) {
  switch (id) {
    case ModuloSistema.projetosSes:
      return const Color(0xFF0E7490);
    case ModuloSistema.juridicaSes:
      return const Color(0xFF047857);
    case ModuloSistema.pessoasSes:
      return const Color(0xFF6D28D9);
    case ModuloSistema.fluxoIsometrico:
      return const Color(0xFF00695C);
    default:
      return PedidoCertoTheme.brandNavy;
  }
}
