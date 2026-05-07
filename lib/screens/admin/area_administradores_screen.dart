import 'package:flutter/material.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';

/// Hub central: todas as funções de administrador (menu lateral só aponta para cá).
class AreaAdministradoresScreen extends StatelessWidget {
  const AreaAdministradoresScreen({
    super.key,
    required this.onBack,
    required this.onAbrirFuncao,
  });

  final VoidCallback onBack;
  final void Function(String routeId) onAbrirFuncao;

  static const _gestao = <_AdminTileData>[
    _AdminTileData(
      id: 'modulos-manutencao',
      titulo: 'Módulos em manutenção',
      subtitulo:
          'Indisponibilizar acesso no portal (exceto administrador global)',
      icon: Icons.toggle_off_outlined,
    ),
    _AdminTileData(
      id: 'mensagem-global',
      titulo: 'Mensagem global',
      subtitulo:
          'Aviso central (deploy, Ctrl+F5): aparece para todos ao abrir ou em uso',
      icon: Icons.campaign_outlined,
    ),
    _AdminTileData(
      id: 'usuarios',
      titulo: 'Usuários do sistema',
      subtitulo: 'Listagem, filtros, aprovação de cadastro e perfis',
      icon: Icons.people_outline,
    ),
    _AdminTileData(
      id: 'diag-admin-rls-jwt',
      titulo: 'Diagnóstico · admin global (JWT/RLS)',
      subtitulo:
          'Como is_administrador_global vê o token; promover por e-mail quando permitido',
      icon: Icons.bug_report_outlined,
    ),
    _AdminTileData(
      id: 'aprova-modulos-ses',
      titulo: 'Aprovações · módulos SES-MT',
      subtitulo: 'Filas de pedidos de acesso (Projetos, Jurídica, Pessoas)',
      icon: Icons.how_to_reg_outlined,
    ),
    _AdminTileData(
      id: 'permissoes',
      titulo: 'Permissões dos usuários',
      subtitulo: 'Módulos e acessos por usuário',
      icon: Icons.security_outlined,
    ),
    _AdminTileData(
      id: 'duplicados',
      titulo: 'Usuários duplicados',
      subtitulo: 'Identificar e tratar cadastros duplicados',
      icon: Icons.group_remove_outlined,
    ),
    _AdminTileData(
      id: 'gabinete-unidades',
      titulo: 'Unidades do Gabinete',
      subtitulo: 'Gestão Hospitalar — unidades vinculadas',
      icon: Icons.business_center_outlined,
    ),
    _AdminTileData(
      id: 'logs',
      titulo: 'Trilha de auditoria',
      subtitulo: 'Registros de alterações no sistema',
      icon: Icons.history,
    ),
    _AdminTileData(
      id: 'cnes-xlsx',
      titulo: 'Atualização dados do CNES em XLSX',
      subtitulo: 'Enviar arquivo .XLSX para sobrescrever tabelas CNES no banco',
      icon: Icons.table_chart_outlined,
    ),
  ];

  static const _apis = <_AdminTileData>[
    _AdminTileData(
      id: 'api-usuarios',
      titulo: 'API de usuários (leitura)',
      subtitulo: 'Documentação e teste do endpoint',
      icon: Icons.api_outlined,
    ),
  ];

  static ThemeData _temaLeituraClara(BuildContext context) {
    const escuro = Color(0xFF1F2937);
    const corpo = Color(0xFF374151);
    return Theme.of(context).copyWith(
      colorScheme: Theme.of(context).colorScheme.copyWith(
            onSurface: escuro,
            onSurfaceVariant: PedidoCertoTheme.labelGray,
          ),
      textTheme: Theme.of(context).textTheme.apply(
            bodyColor: corpo,
            displayColor: PedidoCertoTheme.brandNavy,
          ),
      iconTheme: const IconThemeData(color: PedidoCertoTheme.brandNavy, size: 24),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _temaLeituraClara(context),
      child: Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onBack,
          tooltip: 'Voltar',
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Área de Administradores',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: PedidoCertoTheme.brandNavy,
              ),
            ),
            Text(
              'Macro Sigma-H · gestão e integrações',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: PedidoCertoTheme.labelGray,
              ),
            ),
          ],
        ),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: PedidoCertoTheme.borderGray.withValues(alpha: 0.65),
          ),
        ),
      ),
      body: DefaultTextStyle(
        style: const TextStyle(
          color: Color(0xFF374151),
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        child: ConstrainedContent(
        maxWidth: 960,
        expandFullWidth: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _IntroCard(),
              const SizedBox(height: 24),
              const _SecaoTitulo(texto: 'Gestão e segurança'),
              const SizedBox(height: 12),
              _GradeFuncoes(
                itens: _gestao,
                onAbrir: onAbrirFuncao,
              ),
              const SizedBox(height: 28),
              const _SecaoTitulo(texto: 'APIs e integrações'),
              const SizedBox(height: 12),
              _GradeFuncoes(
                itens: _apis,
                onAbrir: onAbrirFuncao,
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

class _IntroCard extends StatelessWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PedidoCertoTheme.white,
            PedidoCertoTheme.white.withValues(alpha: 0.94),
            const Color(0xFFF0F5FA),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: PedidoCertoTheme.borderGray.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.admin_panel_settings_outlined,
                color: PedidoCertoTheme.brandNavy,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Central de funções administrativas',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      height: 1.25,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Escolha uma opção abaixo. Integrações e documentação de APIs ficam na seção final.',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF475569),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecaoTitulo extends StatelessWidget {
  const _SecaoTitulo({required this.texto});

  final String texto;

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
          texto.toUpperCase(),
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF64748B),
            letterSpacing: 1.0,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

/// Grade responsiva com cartões compactos (sem altura excessiva do GridView).
class _GradeFuncoes extends StatelessWidget {
  const _GradeFuncoes({
    required this.itens,
    required this.onAbrir,
  });

  final List<_AdminTileData> itens;
  final void Function(String routeId) onAbrir;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final duasColunas = w >= 640;
        const gap = 12.0;
        final tileW = duasColunas ? (w - gap) / 2 : w;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in itens)
              SizedBox(
                width: tileW,
                child: _AdminFuncaoCard(
                  data: t,
                  onTap: () => onAbrir(t.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AdminFuncaoCard extends StatelessWidget {
  const _AdminFuncaoCard({
    required this.data,
    required this.onTap,
  });

  final _AdminTileData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PedidoCertoTheme.white,
      elevation: 0,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: PedidoCertoTheme.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: PedidoCertoTheme.borderGray.withValues(alpha: 0.65),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  data.icon,
                  color: PedidoCertoTheme.brandNavy,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      data.titulo,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        height: 1.2,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      data.subtitulo,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.grey.shade400,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminTileData {
  const _AdminTileData({
    required this.id,
    required this.titulo,
    required this.subtitulo,
    required this.icon,
  });

  final String id;
  final String titulo;
  final String subtitulo;
  final IconData icon;
}
