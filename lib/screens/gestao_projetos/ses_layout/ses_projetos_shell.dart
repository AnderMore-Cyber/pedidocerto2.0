import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../projeto_cadastro_screen.dart';
import '../projetos_equipes_screen.dart';
import 'ses_aprovacao_tap_page.dart';
import 'ses_arquivados_page.dart';
import 'ses_dashboard_page.dart';
import 'ses_meu_trabalho_page.dart';
import 'ses_rascunhos_page.dart';
import 'ses_projetos_theme.dart';

/// Shell SES: sidebar + conteúdo (Painel com KPI + lista, TAP, times, …).
class SesProjetosShell extends StatefulWidget {
  const SesProjetosShell({
    super.key,
    this.usuarioLogado,
    this.onVoltarPortal,
    this.onAbrirAdmin,
    this.podeGerirEquipes = false,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback? onVoltarPortal;
  final VoidCallback? onAbrirAdmin;
  final bool podeGerirEquipes;

  @override
  State<SesProjetosShell> createState() => _SesProjetosShellState();
}

class _SesProjetosShellState extends State<SesProjetosShell> {
  int _index = 0;
  final _searchCtrl = TextEditingController();
  bool _membroAltaGestao = false;

  @override
  void initState() {
    super.initState();
    _carregarAltaGestao();
  }

  Future<void> _carregarAltaGestao() async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) {
      if (mounted) setState(() => _membroAltaGestao = false);
      return;
    }
    try {
      final ok = await GestaoProjetosRepository().usuarioMembroAltaGestao(uid);
      if (!mounted) return;
      setState(() {
        final tinha = _membroAltaGestao;
        _membroAltaGestao = ok;
        if (ok && !tinha && _index >= 3) {
          _index += 2;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _membroAltaGestao = false);
    }
  }

  List<String> get _titles {
    final t = <String>[
      'Painel',
      'TAP (Termo de Abertura de Projeto)',
      'Rascunhos',
    ];
    if (_membroAltaGestao) {
      t.add('Projetos arquivados');
      t.add('Aprovação de TAP — Alta Gestão');
    }
    t.addAll(const [
      'Gestão de times',
      'Meu trabalho',
    ]);
    return t;
  }

  int get _indiceMaximo => _membroAltaGestao ? 6 : 4;

  Widget _timesPage() {
    if (!widget.podeGerirEquipes) {
      return const _AcessoNegadoTimes();
    }
    return const ProjetosEquipesScreen(embedded: true);
  }

  Widget _page() {
    if (!_membroAltaGestao) {
      switch (_index) {
        case 0:
          return SesDashboardPage(usuarioLogado: widget.usuarioLogado);
        case 1:
          return ProjetoCadastroScreen(
            usuarioLogado: widget.usuarioLogado,
            createdBy: widget.usuarioLogado?.id,
            embedded: true,
          );
        case 2:
          return SesRascunhosPage(usuarioLogado: widget.usuarioLogado);
        case 3:
          return _timesPage();
        case 4:
          return SesMeuTrabalhoPage(usuarioLogado: widget.usuarioLogado);
        default:
          return const SizedBox.shrink();
      }
    }
    switch (_index) {
      case 0:
        return SesDashboardPage(usuarioLogado: widget.usuarioLogado);
      case 1:
        return ProjetoCadastroScreen(
          usuarioLogado: widget.usuarioLogado,
          createdBy: widget.usuarioLogado?.id,
          embedded: true,
        );
      case 2:
        return SesRascunhosPage(usuarioLogado: widget.usuarioLogado);
      case 3:
        return SesArquivadosPage(usuarioLogado: widget.usuarioLogado);
      case 4:
        return SesAprovacaoTapPage(usuarioLogado: widget.usuarioLogado);
      case 5:
        return _timesPage();
      case 6:
        return SesMeuTrabalhoPage(usuarioLogado: widget.usuarioLogado);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_index > _indiceMaximo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _index = _indiceMaximo);
      });
    }

    final narrow = MediaQuery.sizeOf(context).width < 760;

    final sidebarTheme = SesProjetosTheme.sidebarListTileTheme(Theme.of(context));

    final drawer = Drawer(
      child: Theme(
        data: sidebarTheme,
        child: Container(
          color: SesProjetosTheme.sidebarBg,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SES Projetos',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        'Governo de Mato Grosso',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _navItem(Icons.dashboard_outlined, 0, 'Painel'),
                _navItem(
                  Icons.description_outlined,
                  1,
                  'TAP',
                  tooltip: 'Termo de Abertura de Projeto',
                ),
                _navItem(Icons.drafts_outlined, 2, 'Rascunhos'),
                if (_membroAltaGestao) ...[
                  _navItem(
                    Icons.inventory_2_outlined,
                    3,
                    'Arquivados',
                    tooltip: 'Projetos arquivados pela Alta Gestão',
                  ),
                  _navItem(
                    Icons.fact_check_outlined,
                    4,
                    'Aprovação TAP',
                    tooltip: 'Projetos em análise — Alta Gestão',
                  ),
                ],
                _navItem(Icons.groups_outlined, _membroAltaGestao ? 5 : 3, 'Times'),
                const Divider(color: Colors.white24, height: 20),
                _navItem(Icons.task_alt, _membroAltaGestao ? 6 : 4, 'Meu trabalho'),
                const Spacer(),
                _footerUser(),
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
        backgroundColor: SesProjetosTheme.pageBg,
        drawer: narrow ? drawer : null,
        appBar: AppBar(
          backgroundColor: SesProjetosTheme.cardWhite,
          foregroundColor: Colors.black87,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          title: Text(_titles[_index.clamp(0, _indiceMaximo)]),
          leading: narrow
              ? Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                    tooltip: 'Menu',
                  ),
                )
              : (widget.onVoltarPortal != null
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back),
                      tooltip: 'Portal de módulos',
                      onPressed: widget.onVoltarPortal,
                    )
                  : null),
          actions: [
            if (widget.onVoltarPortal != null && narrow)
              IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Portal de módulos',
                onPressed: widget.onVoltarPortal,
              ),
            if (widget.onAbrirAdmin != null)
              narrow ? IconButton(
                      tooltip: 'Administração',
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      onPressed: widget.onAbrirAdmin,
                    )
                  : TextButton.icon(
                      onPressed: widget.onAbrirAdmin,
                      icon: const Icon(
                          Icons.admin_panel_settings_outlined, size: 20),
                      label: const Text('Administração'),
                    ),
            SizedBox(
              width: narrow ? 132 : 200,
              child: TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Buscar…',
                  isDense: true,
                  border: InputBorder.none,
                ),
              ),
            ),
            Padding(
              padding:
                  kDebugMode ? const EdgeInsets.only(right: 4) : EdgeInsets.zero,
              child: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.notifications_outlined),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: CircleAvatar(
                backgroundColor: SesProjetosTheme.sidebarBg.withValues(alpha: 0.2),
                child: Text(
                  _iniciais(widget.usuarioLogado?.nome ?? 'U'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!narrow)
              Theme(
                data: sidebarTheme,
                child: SizedBox(
                  width: 240,
                  child: Material(
                    color: SesProjetosTheme.sidebarBg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SES Projetos',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              Text(
                                'Governo de Mato Grosso',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        _navItem(Icons.dashboard_outlined, 0, 'Painel'),
                        _navItem(
                          Icons.description_outlined,
                          1,
                          'TAP',
                          tooltip: 'Termo de Abertura de Projeto',
                        ),
                        _navItem(Icons.drafts_outlined, 2, 'Rascunhos'),
                        if (_membroAltaGestao) ...[
                          _navItem(
                            Icons.inventory_2_outlined,
                            3,
                            'Arquivados',
                            tooltip: 'Projetos arquivados pela Alta Gestão',
                          ),
                          _navItem(
                            Icons.fact_check_outlined,
                            4,
                            'Aprovação TAP',
                            tooltip: 'Projetos em análise — Alta Gestão',
                          ),
                        ],
                        _navItem(Icons.groups_outlined, _membroAltaGestao ? 5 : 3, 'Times'),
                        const Divider(color: Colors.white24, height: 20),
                        _navItem(Icons.task_alt, _membroAltaGestao ? 6 : 4, 'Meu trabalho'),
                        const Spacer(),
                        _footerUser(),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                // Padrão do AnimatedSwitcher é Stack com Alignment.center — empurra o
                // conteúdo para o meio da tela e deixa faixa vazia em cima.
                layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
                  return Stack(
                    alignment: Alignment.topCenter,
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<int>(_index),
                  child: _page(),
                ),
              ),
            ),
          ],
        ),
    );
  }

  Widget _navItem(IconData icon, int i, String label, {String? tooltip}) {
    final sel = _index == i;
    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: sel ? Colors.white12 : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: ListTile(
          leading: Icon(icon, color: Colors.white),
          title: Text(
            label,
            style: const TextStyle(color: Colors.white),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          selected: sel,
          onTap: () {
            setState(() => _index = i);
            if (MediaQuery.sizeOf(context).width < 760) Navigator.of(context).pop();
          },
        ),
      ),
    );
    if (tooltip != null && tooltip.isNotEmpty) {
      return Tooltip(
        message: tooltip,
        child: tile,
      );
    }
    return tile;
  }

  Widget _footerUser() {
    final n = widget.usuarioLogado?.nome ?? 'Usuário';
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Material(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.white24,
                child: Text(
                  _iniciais(n),
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                    Text(
                      'Gerente de projetos',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _iniciais(String nome) {
    final p = nome.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).toList();
    if (p.isEmpty) return '?';
    return p.map((e) => e[0].toUpperCase()).join();
  }
}

class _AcessoNegadoTimes extends StatelessWidget {
  const _AcessoNegadoTimes();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Sem permissão para gestão de times. Um administrador do módulo '
          'Gerenciamento de Projetos pode liberar essa função no seu perfil.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade800, height: 1.45),
        ),
      ),
    );
  }
}
