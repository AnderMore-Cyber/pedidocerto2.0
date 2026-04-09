import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import 'projeto_cadastro_screen.dart';
import 'projetos_equipes_screen.dart';
import 'projetos_hierarquia_screen.dart';
import 'projetos_listagem_screen.dart';
import 'ses_layout/ses_projetos_shell.dart';

/// Entrada do módulo SES-MT de projetos (hierarquia + times).
///
/// **Acesso:** perfil em [UsuarioModel] — o usuário precisa de `projetos_ses` em
/// [UsuarioModel.modulosLiberados] (concedido após aprovação em **Administração**)
/// ou ser administrador global. Pedidos ficam em [UsuarioModel.modulosSolicitados]
/// (solicitação em **Meus dados**).
class GestaoProjetosSesScreen extends StatelessWidget {
  const GestaoProjetosSesScreen({
    super.key,
    required this.onVoltarAoPortal,
    this.usuarioLogado,
    this.onAbrirAdmin,
  });

  final VoidCallback onVoltarAoPortal;
  final UsuarioModel? usuarioLogado;
  final VoidCallback? onAbrirAdmin;

  bool get _podeEquipes {
    final u = usuarioLogado;
    if (u == null) return false;
    if (u.isAdministrador) return true;
    return u.ehAdministradorModulo(ModuloSistema.projetosSes);
  }

  bool get _temAcessoAoModulo {
    final u = usuarioLogado;
    if (u == null) return false;
    return u.temAcessoModulo(ModuloSistema.projetosSes);
  }

  @override
  Widget build(BuildContext context) {
    final tituloModulo = ModuloSistema.titulo(ModuloSistema.projetosSes);

    if (!_temAcessoAoModulo) {
      return Scaffold(
        backgroundColor: const Color(0xFFF0F4F8),
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: onVoltarAoPortal,
            tooltip: 'Portal de módulos',
          ),
          title: Text(tituloModulo),
          backgroundColor: PedidoCertoTheme.white,
          foregroundColor: const Color(0xFF1F2937),
        ),
        body: Center(
          child: ConstrainedContent(
            maxWidth: 420,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Você não tem acesso a este módulo. Solicite em Meus dados e aguarde '
                'a aprovação de um administrador do Gerenciamento de Projetos.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.grey.shade800,
                      height: 1.4,
                    ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onVoltarAoPortal,
          tooltip: 'Portal de módulos',
        ),
        title: Text(tituloModulo),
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
      body: ConstrainedContent(
        maxWidth: 560,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Projetos híbridos (TI, obras e aquisições). O cadastro de usuários '
              'continua na tabela de perfis; aqui você monta projetos, áreas, demandas '
              'e tarefas, com datas validadas no app e no Supabase.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey.shade700,
                    height: 1.35,
                  ),
            ),
            const SizedBox(height: 20),
            _HubCard(
              icon: Icons.dashboard_customize_outlined,
              title: 'Painel SES Projetos',
              subtitle: 'Dashboard, portfólio, meu trabalho, sprints e relatórios (layout institucional)',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (ctx) => SesProjetosShell(usuarioLogado: usuarioLogado),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _HubCard(
              icon: Icons.note_add_outlined,
              title: 'Cadastro (Termo de Abertura)',
              subtitle: 'Dados do projeto, equipe RACI, SEI e PNCP',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (ctx) => ProjetoCadastroScreen(
                      createdBy: usuarioLogado?.id,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _HubCard(
              icon: Icons.view_list_outlined,
              title: 'Lista de projetos',
              subtitle: 'Filtros por tipo, status e nome',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (ctx) => const ProjetosListagemScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _HubCard(
              icon: Icons.account_tree_outlined,
              title: 'Árvore de projetos',
              subtitle: 'Projeto → Áreas → Demandas → Tarefas',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (ctx) => ProjetosHierarquiaScreen(
                      usuarioLogado: usuarioLogado,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _HubCard(
              icon: Icons.groups_outlined,
              title: 'Gestão de times',
              subtitle: _podeEquipes
                  ? 'Associar usuários a times responsáveis pelas áreas'
                  : 'Disponível para administradores do módulo',
              enabled: _podeEquipes,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (ctx) => const ProjetosEquipesScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, size: 36, color: PedidoCertoTheme.primaryBlue),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey.shade400),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
