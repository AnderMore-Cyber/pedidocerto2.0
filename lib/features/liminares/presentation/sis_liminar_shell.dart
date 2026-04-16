import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../data/liminares_repository.dart';
import '../data/sis_liminar_operador_setor_prefs.dart';
import 'pages/sis_liminar_alertas_page.dart';
import 'pages/sis_liminar_configuracoes_page.dart';
import 'pages/sis_liminar_dashboard_page.dart';
import 'pages/sis_liminar_lista_page.dart';
import 'pages/sis_liminar_relatorios_page.dart';
import 'sis_liminar_detalhe_screen.dart';
import 'sis_liminar_theme.dart';

/// Shell principal: sidebar + conteúdo (drawer no mobile).
class SisLiminarShell extends StatefulWidget {
  const SisLiminarShell({
    super.key,
    this.usuarioLogado,
    required this.repo,
    required this.onVoltarAoPortal,
    this.onAbrirAdmin,
  });

  final UsuarioModel? usuarioLogado;
  final LiminaresRepository repo;
  final VoidCallback onVoltarAoPortal;
  final VoidCallback? onAbrirAdmin;

  @override
  State<SisLiminarShell> createState() => _SisLiminarShellState();
}

class _SisLiminarShellState extends State<SisLiminarShell> {
  int _index = 0;
  String? _meuSetorCompetenteId;
  bool _prefsCarregadas = false;
  bool _dialogSetorEmCurso = false;

  static const _titles = [
    'Dashboard',
    'Liminares',
    'Alertas',
    'Relatórios',
    'Configurações'
  ];

  @override
  void initState() {
    super.initState();
    _carregarPrefsSetor();
  }

  Future<void> _carregarPrefsSetor() async {
    final id = await SisLiminarOperadorSetorPrefs.getSetorId();
    if (!mounted) return;
    setState(() {
      _meuSetorCompetenteId = id;
      _prefsCarregadas = true;
    });
    if (id == null || id.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _garantirDialogSetorOperador();
      });
    }
  }

  void _refresh() => setState(() {});

  Future<void> _garantirDialogSetorOperador() async {
    if (!_prefsCarregadas || _dialogSetorEmCurso) return;
    final falta =
        _meuSetorCompetenteId == null || _meuSetorCompetenteId!.isEmpty;
    if (!falta) return;
    _dialogSetorEmCurso = true;
    final setores = await widget.repo.listarSetoresLiminar();
    if (!mounted) {
      _dialogSetorEmCurso = false;
      return;
    }
    await showDialog<void>(
      context: context,
      // Permitir que o usuário entre mesmo sem definir setor.
      barrierDismissible: true,
      builder: (ctx) {
        String? local;
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('Seu setor no SisLiminar'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Obrigatório para registrar aberturas e ações do setor competente com data/hora.',
                    style: TextStyle(height: 1.35),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Você pode continuar sem selecionar agora e definir depois no ícone da pasta.',
                    style: TextStyle(height: 1.35, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  if (setores.isEmpty)
                    Text(
                      'Nenhum setor cadastrado. Use Configurações → Setores competentes.',
                      style: TextStyle(color: Colors.orange.shade800),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: local,
                      decoration: const InputDecoration(
                        labelText: 'Setor de lotação / atuação',
                        border: OutlineInputBorder(),
                      ),
                      items: setores
                          .map(
                            (s) => DropdownMenuItem(
                              value: s.id,
                              child: Text('${s.sigla} — ${s.descricao}',
                                  maxLines: 2),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setLocal(() => local = v),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Continuar'),
              ),
              FilledButton(
                // Permite confirmar mesmo sem seleção (apenas fecha o modal).
                onPressed: () async {
                  if (setores.isNotEmpty && local != null && local!.isNotEmpty) {
                    await SisLiminarOperadorSetorPrefs.setSetorId(local);
                    if (context.mounted) {
                      setState(() => _meuSetorCompetenteId = local);
                    }
                  }
                  if (context.mounted) Navigator.pop(ctx);
                },
                child: const Text('Confirmar'),
              ),
            ],
          ),
        );
      },
    );
    _dialogSetorEmCurso = false;
  }

  void _abrirDetalhe(String liminarId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => SisLiminarDetalheScreen(
          liminarId: liminarId,
          repo: widget.repo,
          onChanged: _refresh,
          usuarioLogado: widget.usuarioLogado,
          meuSetorCompetenteId: _meuSetorCompetenteId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_prefsCarregadas) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final narrow = MediaQuery.sizeOf(context).width < 760;
    final naoLidos = widget.repo.alertasNaoLidos;

    Widget page() {
      switch (_index) {
        case 0:
          return SisLiminarDashboardPage(
              repo: widget.repo, onAbrirLiminar: _abrirDetalhe);
        case 1:
          return SisLiminarListaPage(
            repo: widget.repo,
            usuarioLogado: widget.usuarioLogado,
            onAbrirLiminar: _abrirDetalhe,
          );
        case 2:
          return SisLiminarAlertasPage(repo: widget.repo, onChanged: _refresh);
        case 3:
          return SisLiminarRelatoriosPage(repo: widget.repo);
        case 4:
          return SisLiminarConfiguracoesPage(repo: widget.repo);
        default:
          return const SizedBox.shrink();
      }
    }

    Widget navItem(IconData icon, int i, String label, {int? badge}) {
      final sel = _index == i;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Material(
          color: sel
              ? SisLiminarTheme.sidebarActive.withValues(alpha: 0.35)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: ListTile(
            leading: Icon(icon, color: Colors.white),
            title: Text(label, style: const TextStyle(color: Colors.white)),
            trailing: badge != null && badge > 0
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(12)),
                    child: Text('$badge',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12)),
                  )
                : (sel
                    ? const Icon(Icons.chevron_right, color: Colors.white70)
                    : null),
            selected: sel,
            onTap: () {
              setState(() => _index = i);
              if (narrow) Navigator.of(context).pop();
            },
          ),
        ),
      );
    }

    final drawer = Drawer(
      child: Container(
        color: SisLiminarTheme.sidebarBg,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.balance, color: Colors.white, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SisLiminar',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          Text(
                            'Controle judicial',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.home_outlined, color: Colors.white70),
                title: const Text('Voltar ao portal',
                    style: TextStyle(color: Colors.white70)),
                onTap: () {
                  Navigator.of(context).pop();
                  widget.onVoltarAoPortal();
                },
              ),
              navItem(Icons.dashboard_outlined, 0, 'Dashboard'),
              navItem(Icons.list_alt, 1, 'Liminares'),
              navItem(Icons.notifications_outlined, 2, 'Alertas',
                  badge: naoLidos),
              navItem(Icons.bar_chart, 3, 'Relatórios'),
              navItem(Icons.settings_outlined, 4, 'Configurações'),
              const Spacer(),
              _userFooter(),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      drawer: narrow ? drawer : null,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        leading: narrow
            ? Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onVoltarAoPortal,
                tooltip: 'Portal',
              ),
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Definir meu setor (obrigatório para o fluxo)',
            icon: const Icon(Icons.business_outlined),
            onPressed: () async {
              await SisLiminarOperadorSetorPrefs.setSetorId(null);
              if (!mounted) return;
              setState(() => _meuSetorCompetenteId = null);
              await _garantirDialogSetorOperador();
            },
          ),
          if (widget.onAbrirAdmin != null)
            TextButton.icon(
              onPressed: widget.onAbrirAdmin,
              icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
              label: const Text('Administração'),
            ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () => setState(() => _index = 2),
              ),
              if (naoLidos > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                        color: Colors.red, shape: BoxShape.circle),
                    child: Text(
                      '$naoLidos',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!narrow)
            SizedBox(
              width: 260,
              child: Material(
                color: SisLiminarTheme.sidebarBg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.balance,
                              color: Colors.white, size: 28),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SisLiminar',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                Text(
                                  'Controle judicial',
                                  style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.75),
                                      fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    navItem(Icons.dashboard_outlined, 0, 'Dashboard'),
                    navItem(Icons.list_alt, 1, 'Liminares'),
                    navItem(Icons.notifications_outlined, 2, 'Alertas',
                        badge: naoLidos),
                    navItem(Icons.bar_chart, 3, 'Relatórios'),
                    navItem(Icons.settings_outlined, 4, 'Configurações'),
                    const Spacer(),
                    _userFooter(),
                  ],
                ),
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: KeyedSubtree(
                key: ValueKey<int>(_index),
                child: page(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _userFooter() {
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
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                    Text(
                      'Gestor(a)',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11),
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
    final p = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .take(2)
        .toList();
    if (p.isEmpty) return '?';
    return p.map((e) => e[0].toUpperCase()).join();
  }
}
