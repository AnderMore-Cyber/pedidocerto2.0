import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import 'ses_dashboard_page.dart';
import 'ses_meu_trabalho_page.dart';
import 'ses_portfolio_page.dart';
import 'ses_projetos_theme.dart';
import 'ses_relatorios_page.dart';
import 'ses_sprints_page.dart';

/// Shell SES: sidebar (drawer no mobile) + área de conteúdo.
class SesProjetosShell extends StatefulWidget {
  const SesProjetosShell({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesProjetosShell> createState() => _SesProjetosShellState();
}

class _SesProjetosShellState extends State<SesProjetosShell> {
  int _index = 0;
  final _searchCtrl = TextEditingController();

  static const _titles = [
    'Dashboard',
    'Projetos',
    'Meu trabalho',
    'Sprints',
    'Relatórios',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 760;

    Widget page() {
      switch (_index) {
        case 0:
          return const SesDashboardPage();
        case 1:
          return SesPortfolioPage(usuarioLogado: widget.usuarioLogado);
        case 2:
          return SesMeuTrabalhoPage(usuarioLogado: widget.usuarioLogado);
        case 3:
          return SesSprintsPage(usuarioLogado: widget.usuarioLogado);
        case 4:
          return const SesRelatoriosPage();
        default:
          return const SizedBox.shrink();
      }
    }

    final drawer = Drawer(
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
              _navItem(Icons.dashboard_outlined, 0, 'Dashboard'),
              _navItem(Icons.work_outline, 1, 'Projetos'),
              _navItem(Icons.task_alt, 2, 'Meu trabalho'),
              _navItem(Icons.bolt, 3, 'Sprints'),
              _navItem(Icons.bar_chart, 4, 'Relatórios'),
              const Spacer(),
              _footerUser(),
            ],
          ),
        ),
      ),
    );

    return Theme(
      data: SesProjetosTheme.sidebarListTileTheme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: SesProjetosTheme.pageBg,
        drawer: narrow ? drawer : null,
        appBar: AppBar(
          backgroundColor: SesProjetosTheme.cardWhite,
          foregroundColor: Colors.black87,
          elevation: 0,
          title: Text(_titles[_index]),
          leading: narrow
              ? Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                )
              : null,
          actions: [
            SizedBox(
              width: narrow ? 120 : 220,
              child: TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Buscar…',
                  isDense: true,
                  border: InputBorder.none,
                ),
              ),
            ),
            IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_outlined)),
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
              SizedBox(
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
                      _navItem(Icons.dashboard_outlined, 0, 'Dashboard'),
                      _navItem(Icons.work_outline, 1, 'Projetos'),
                      _navItem(Icons.task_alt, 2, 'Meu trabalho'),
                      _navItem(Icons.bolt, 3, 'Sprints'),
                      _navItem(Icons.bar_chart, 4, 'Relatórios'),
                      const Spacer(),
                      _footerUser(),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: KeyedSubtree(
                  key: ValueKey<int>(_index),
                  child: page(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, int i, String label) {
    final sel = _index == i;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: sel ? Colors.white12 : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: ListTile(
          leading: Icon(icon, color: Colors.white),
          title: Text(label, style: const TextStyle(color: Colors.white)),
          selected: sel,
          onTap: () {
            setState(() => _index = i);
            if (MediaQuery.sizeOf(context).width < 760) Navigator.of(context).pop();
          },
        ),
      ),
    );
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
