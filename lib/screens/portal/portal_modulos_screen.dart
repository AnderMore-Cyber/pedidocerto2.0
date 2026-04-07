import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import '../modulos_ses/gestao_pessoas_ses_screen.dart';
import '../gestao_projetos/gestao_projetos_ses_screen.dart';
import '../modulos_ses/modulo_ses_placeholder_screen.dart';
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
        builder: (context) => ModuloSesPlaceholderScreen(
          moduloId: ModuloSistema.juridicaSes,
          onVoltarAoPortal: () => Navigator.of(context).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            usuarioLogado,
            ModuloSistema.juridicaSes,
          )
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (ctx) => AprovacaoModulosAdminScreen(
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

    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      appBar: AppBar(
        title: const Text('Portal do sistema'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await _abrirMeusDados(context);
            },
            icon: const Icon(Icons.person_outline, size: 20),
            label: const Text('Meus dados'),
          ),
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: onSair,
          ),
        ],
      ),
      body: ConstrainedContent(
        maxWidth: 920,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Olá, $nome',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF111827),
                                    letterSpacing: -0.2,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Acesse o módulo desejado. O acesso aos blocos SES-MT depende de aprovação, exceto para perfil administrador global.',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.grey.shade700,
                                    height: 1.35,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (u?.isAdministrador == true) ...[
                const SizedBox(height: 14),
                Material(
                  color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.verified_user_outlined,
                            size: 20, color: PedidoCertoTheme.primaryBlue),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Perfil administrador: acesso liberado a todos os módulos abaixo.',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: const Color(0xFF1E3A5F),
                                      fontWeight: FontWeight.w500,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (u?.isAdministrador == true) ...[
                Text(
                  'Administração',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade600,
                        letterSpacing: 0.5,
                      ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: PedidoCertoTheme.successGreen.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _abrirAreaAdministradores(context),
                    hoverColor:
                        PedidoCertoTheme.successGreen.withValues(alpha: 0.06),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: PedidoCertoTheme.successGreen
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 22,
                              color: PedidoCertoTheme.successGreen,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Área de Administradores',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14.5,
                                    color: Color(0xFF111827),
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Usuários do sistema, permissões, auditoria e integrações',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.25,
                                    color: Colors.grey.shade600,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right,
                              size: 20, color: Colors.grey.shade400),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Text(
                'Módulos',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.5,
                    ),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  final twoCols = w >= 640;
                  const gap = 10.0;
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

/// Cartão compacto em linha (sem [Expanded] para não esticar em grids).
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

    final borderColor = liberado
        ? PedidoCertoTheme.primaryBlue.withValues(alpha: 0.28)
        : Colors.grey.shade300;

    return Material(
      color: Colors.white,
      elevation: 0,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: borderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icone,
                  size: 22,
                  color: PedidoCertoTheme.primaryBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: Color(0xFF111827),
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitulo,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusModuloChip(
                liberado: liberado,
                aguardandoAnalise: aguardandoAnalise,
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: Colors.grey.shade400,
              ),
            ],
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
