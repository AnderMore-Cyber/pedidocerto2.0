import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import '../modulos_ses/gestao_pessoas_ses_screen.dart';
import '../gestao_projetos/gestao_projetos_ses_screen.dart';
import '../gestao_juridica/gestao_juridica_ses_screen.dart';
import '../profile/atualizar_dados_screen.dart';
import '../usuarios/usuarios_screen.dart';
import '../admin/aprovacao_modulos_admin_screen.dart';

bool _podeAdministrarModuloSes(UsuarioModel? u, String moduloId) {
  if (u == null) return false;
  if (u.isAdministrador) return true;
  return u.ehAdministradorModulo(moduloId);
}

/// Após login: escolha do bloco principal (Macro Sigma-H ou módulos SES-MT).
class PortalModulosScreen extends StatelessWidget {
  const PortalModulosScreen({
    super.key,
    required this.usuarioLogado,
    required this.onSair,
    this.onPerfilAtualizado,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback onSair;
  final VoidCallback? onPerfilAtualizado;

  void _abrirSigma(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => UsuariosScreen(
          usuarioLogado: usuarioLogado,
          onSair: onSair,
          onPerfilAtualizado: onPerfilAtualizado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  void _abrirAreaAdministradores(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => UsuariosScreen(
          usuarioLogado: usuarioLogado,
          onSair: onSair,
          onPerfilAtualizado: onPerfilAtualizado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
          initialContentMenuId: 'admin-area',
        ),
      ),
    );
  }

  void _abrirProjetos(BuildContext context) {
    Navigator.of(context)
        .push(
      MaterialPageRoute<void>(
        builder: (ctx) => GestaoProjetosSesScreen(
          usuarioLogado: usuarioLogado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            usuarioLogado,
            ModuloSistema.projetosSes,
          )
              ? () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (ctx2) => AprovacaoModulosAdminScreen(
                        moduloId: ModuloSistema.projetosSes,
                        usuarioLogado: usuarioLogado,
                        onConcluido: () => onPerfilAtualizado?.call(),
                      ),
                    ),
                  );
                }
              : null,
        ),
      ),
    )
        .then((_) => onPerfilAtualizado?.call());
  }

  void _abrirJuridica(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => GestaoJuridicaSesScreen(
          usuarioLogado: usuarioLogado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            usuarioLogado,
            ModuloSistema.juridicaSes,
          )
              ? () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (ctx2) => AprovacaoModulosAdminScreen(
                        moduloId: ModuloSistema.juridicaSes,
                        usuarioLogado: usuarioLogado,
                        onConcluido: () => onPerfilAtualizado?.call(),
                      ),
                    ),
                  );
                }
              : null,
        ),
      ),
    );
  }

  void _abrirPessoas(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => GestaoPessoasSesScreen(
          usuarioLogado: usuarioLogado,
          onLogout: onSair,
          onVoltarAoPortal: () => Navigator.of(context).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            usuarioLogado,
            ModuloSistema.pessoasSes,
          )
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (ctx) => AprovacaoModulosAdminScreen(
                        moduloId: ModuloSistema.pessoasSes,
                        usuarioLogado: usuarioLogado,
                        onConcluido: () => onPerfilAtualizado?.call(),
                      ),
                    ),
                  );
                }
              : null,
        ),
      ),
    );
  }

  void _onTapModulo(BuildContext context, String id) {
    final u = usuarioLogado;
    if (u == null) return;

    if (id == ModuloSistema.sigmaH) {
      if (!u.temAcessoModulo(ModuloSistema.sigmaH)) {
        _snack(context,
            'Seu acesso ao Macro Sigma-H ainda está pendente de aprovação.');
        return;
      }
      _abrirSigma(context);
      return;
    }

    if (!u.temAcessoModulo(id)) {
      _snack(
        context,
        'Você ainda não tem acesso a este módulo. Solicite a adesão em Meus dados ou aguarde a aprovação de um administrador.',
      );
      return;
    }

    switch (id) {
      case ModuloSistema.projetosSes:
        _abrirProjetos(context);
        break;
      case ModuloSistema.juridicaSes:
        _abrirJuridica(context);
        break;
      case ModuloSistema.pessoasSes:
        _abrirPessoas(context);
        break;
      default:
        break;
    }
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final u = usuarioLogado;
    final nome = u?.nome ?? 'Usuário';
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Portal do sistema',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: PedidoCertoTheme.brandNavy,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Secretaria de Estado de Saúde · MT',
              style: theme.textTheme.labelSmall?.copyWith(
                color: PedidoCertoTheme.labelGray,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x14000000),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: PedidoCertoTheme.brandNavy,
            ),
            onPressed: () async {
              await _abrirMeusDados(context);
            },
            icon: const Icon(Icons.person_outline, size: 20),
            label: const Text('Meus dados'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton(
              tooltip: 'Sair',
              icon: const Icon(Icons.logout_outlined),
              onPressed: onSair,
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: PedidoCertoTheme.borderGray.withValues(alpha: 0.65),
          ),
        ),
      ),
      body: ConstrainedContent(
        maxWidth: 1000,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      PedidoCertoTheme.white,
                      PedidoCertoTheme.white.withValues(alpha: 0.92),
                      const Color(0xFFF0F5FA),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.06),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  border: Border.all(
                    color: PedidoCertoTheme.borderGray.withValues(alpha: 0.5),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Olá, $nome',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                          letterSpacing: -0.6,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Escolha um módulo para continuar. Os blocos SES-MT exigem '
                        'aprovação de acesso, exceto para administradores globais.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF475569),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (u?.isAdministrador == true) ...[
                const SizedBox(height: 16),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: PedidoCertoTheme.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: PedidoCertoTheme.brandNavy
                                    .withValues(alpha: 0.12),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.verified_user_outlined,
                            size: 22,
                            color: PedidoCertoTheme.brandNavy,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Perfil administrador: todos os módulos abaixo estão liberados.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: const Color(0xFF1E3A5F),
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 28),
              if (u?.isAdministrador == true) ...[
                _SectionLabel(text: 'Administração'),
                const SizedBox(height: 12),
                _AdminDestaqueCard(
                  onTap: () => _abrirAreaAdministradores(context),
                ),
                const SizedBox(height: 28),
              ],
              _SectionLabel(text: 'Módulos'),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  final twoCols = w >= 680;
                  const gap = 14.0;
                  final tileW = twoCols ? (w - gap) / 2 : w;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final id in ModuloSistema.todosModulosPortal)
                        SizedBox(
                          width: tileW,
                          child: _PortalModuloTile(
                            moduloId: id,
                            liberado: u?.temAcessoModulo(id) ?? false,
                            aguardandoAnalise:
                                (u?.modulosSolicitados.contains(id) ?? false) &&
                                    !(u?.temAcessoModulo(id) ?? false),
                            onTap: () => _onTapModulo(context, id),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 36),
              Center(
                child: Text(
                  'Macro Sigma-H · SES-MT',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.grey.shade500,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _abrirMeusDados(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => AtualizarDadosScreen(
          podeAcessarPainel: true,
          onIrParaPainel: () => Navigator.of(ctx).pop(),
          onSair: onSair,
          onPerfilAtualizado: onPerfilAtualizado,
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: PedidoCertoTheme.brandNavy,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          text.toUpperCase(),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF64748B),
                letterSpacing: 1.2,
                fontSize: 11,
              ),
        ),
      ],
    );
  }
}

class _AdminDestaqueCard extends StatelessWidget {
  const _AdminDestaqueCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PedidoCertoTheme.white,
      elevation: 0,
      shadowColor: const Color(0x1A000000),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: PedidoCertoTheme.successGreen.withValues(alpha: 0.05),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: PedidoCertoTheme.successGreen.withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: PedidoCertoTheme.successGreen.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        PedidoCertoTheme.successGreen.withValues(alpha: 0.18),
                        PedidoCertoTheme.successGreen.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 26,
                    color: Color(0xFF047857),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Área de Administradores',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Usuários, permissões, auditoria e integrações',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF64748B),
                              height: 1.35,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color _corAcentoModulo(String moduloId) {
  switch (moduloId) {
    case ModuloSistema.sigmaH:
      return PedidoCertoTheme.brandNavy;
    case ModuloSistema.projetosSes:
      return const Color(0xFF0E7490);
    case ModuloSistema.juridicaSes:
      return const Color(0xFF047857);
    case ModuloSistema.pessoasSes:
      return const Color(0xFF6D28D9);
    default:
      return PedidoCertoTheme.brandNavy;
  }
}

/// Cartão de módulo com altura confortável e identidade visual por bloco.
class _PortalModuloTile extends StatelessWidget {
  const _PortalModuloTile({
    required this.moduloId,
    required this.liberado,
    required this.aguardandoAnalise,
    required this.onTap,
  });

  final String moduloId;
  final bool liberado;
  final bool aguardandoAnalise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final titulo = ModuloSistema.titulo(moduloId);
    final subtitulo = ModuloSistema.subtitulo(moduloId);
    final icone = ModuloSistema.icone(moduloId);
    final acento = _corAcentoModulo(moduloId);

    final borderColor = liberado
        ? acento.withValues(alpha: 0.22)
        : Colors.grey.shade300;

    return Material(
      color: PedidoCertoTheme.white,
      elevation: 0,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: acento.withValues(alpha: 0.04),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: acento.withValues(alpha: liberado ? 0.12 : 0.04),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 118),
            child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        acento.withValues(alpha: 0.2),
                        acento.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icone,
                    size: 26,
                    color: acento,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: Color(0xFF0F172A),
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitulo,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _StatusModuloChip(
                        liberado: liberado,
                        aguardandoAnalise: aguardandoAnalise,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: Colors.grey.shade400,
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }
}

class _StatusModuloChip extends StatelessWidget {
  const _StatusModuloChip({
    required this.liberado,
    required this.aguardandoAnalise,
  });

  final bool liberado;
  final bool aguardandoAnalise;

  @override
  Widget build(BuildContext context) {
    if (liberado) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(6),
          border:
              Border.all(color: const Color(0xFF6EE7B7).withValues(alpha: 0.6)),
        ),
        child: Text(
          'Disponível',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.green.shade800,
          ),
        ),
      );
    }
    if (aguardandoAnalise) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Text(
          'Em análise',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.orange.shade900,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        'Sem acesso',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }
}
