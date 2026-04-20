import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../data/liminares_repository.dart';
import '../data/sis_liminar_operador_setor_prefs.dart';
import '../data/sis_liminar_perfil_operador_efetivo.dart';
import '../data/sis_liminar_perfil_operador_prefs.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import 'pages/sis_liminar_alertas_page.dart';
import 'pages/sis_liminar_configuracoes_page.dart';
import 'pages/sis_liminar_dashboard_page.dart';
import 'pages/sis_liminar_lista_page.dart';
import 'pages/sis_liminar_pacientes_page.dart';
import 'pages/sis_liminar_painel_assessoramento_page.dart';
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
  SisLiminarPerfilOperador? _perfilSisLiminar;
  /// Atualizado após atribuir/remover gerente no Supabase (evita precisar sair do módulo).
  UsuarioModel? _usuarioCache;

  static const _titles = [
    'Dashboard',
    'Liminares',
    'Pacientes',
    'Assessoramento',
    'Alertas',
    'Relatórios',
    'Configurações'
  ];

  @override
  void initState() {
    super.initState();
    _usuarioCache = widget.usuarioLogado;
    _carregarPrefsSetor();
    _carregarPerfilSisLiminar();
  }

  @override
  void didUpdateWidget(covariant SisLiminarShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.usuarioLogado?.id != oldWidget.usuarioLogado?.id) {
      _usuarioCache = widget.usuarioLogado;
    }
  }

  UsuarioModel? get _user => _usuarioCache ?? widget.usuarioLogado;

  Future<void> _carregarPerfilSisLiminar() async {
    final p = await SisLiminarPerfilOperadorEfetivo.paraUsuario(_user);
    if (!mounted) return;
    setState(() => _perfilSisLiminar = p);
  }

  Future<void> _aposAlterarGerenteModuloNoServidor() async {
    final id = _user?.id;
    if (id != null) {
      try {
        final fresh = await UsuarioRepository().getUsuarioById(id);
        if (fresh != null && mounted) {
          setState(() => _usuarioCache = fresh);
        }
      } catch (_) {}
    }
    await _carregarPerfilSisLiminar();
    _refresh();
  }

  Future<void> _carregarPrefsSetor() async {
    final id = await SisLiminarOperadorSetorPrefs.getSetorId();
    if (!mounted) return;
    setState(() {
      _meuSetorCompetenteId = id;
      _prefsCarregadas = true;
      if (!_podeAcessarConfiguracoes && _index == 6) {
        _index = 0;
      }
    });
  }

  /// Administrador global ou administrador do módulo Gestão Jurídica.
  bool get _podeAcessarConfiguracoes =>
      _user?.isAdministrador == true || _user?.adminModuloJuridica == true;

  void _refresh() => setState(() {});

  void _abrirDetalhe(String liminarId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => SisLiminarDetalheScreen(
          liminarId: liminarId,
          repo: widget.repo,
          onChanged: _refresh,
          usuarioLogado: _user,
          meuSetorCompetenteId: _meuSetorCompetenteId,
          perfilSisLiminar: _perfilSisLiminar,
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
            usuarioLogado: _user,
            perfilSisLiminar: _perfilSisLiminar,
            onAbrirLiminar: _abrirDetalhe,
          );
        case 2:
          return SisLiminarPacientesPage(repo: widget.repo);
        case 3:
          return SisLiminarPainelAssessoramentoPage(
            repo: widget.repo,
            usuarioLogado: _user,
            onAbrirLiminar: _abrirDetalhe,
          );
        case 4:
          return SisLiminarAlertasPage(repo: widget.repo, onChanged: _refresh);
        case 5:
          return SisLiminarRelatoriosPage(repo: widget.repo);
        case 6:
          if (!_podeAcessarConfiguracoes) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'As configurações do SisLiminar são restritas a administradores do sistema '
                  'ou administradores do módulo Gestão Jurídica.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            );
          }
          return SisLiminarConfiguracoesPage(
            repo: widget.repo,
            usuarioLogado: _user,
            onGerenteModuloAlterado: _aposAlterarGerenteModuloNoServidor,
          );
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
              if (i == 6 && !_podeAcessarConfiguracoes) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Apenas administradores do sistema podem abrir Configurações.',
                    ),
                  ),
                );
                return;
              }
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
              navItem(Icons.people_outline, 2, 'Pacientes'),
              navItem(Icons.folder_special_outlined, 3, 'Assessoramento'),
              navItem(Icons.notifications_outlined, 4, 'Alertas',
                  badge: naoLidos),
              navItem(Icons.bar_chart, 5, 'Relatórios'),
              if (_podeAcessarConfiguracoes)
                navItem(Icons.settings_outlined, 6, 'Configurações'),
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
        title: Text(_tituloAppBar()),
        actions: [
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
                onPressed: () => setState(() => _index = 4),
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
                    navItem(Icons.people_outline, 2, 'Pacientes'),
                    navItem(Icons.folder_special_outlined, 3, 'Assessoramento'),
                    navItem(Icons.notifications_outlined, 4, 'Alertas',
                        badge: naoLidos),
                    navItem(Icons.bar_chart, 5, 'Relatórios'),
                    if (_podeAcessarConfiguracoes)
                      navItem(Icons.settings_outlined, 6, 'Configurações'),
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
    final n = _user?.nome ?? 'Usuário';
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
                      _user?.sisLiminarGerenteModulo == true
                          ? 'Perfil: Gerente do módulo (atribuído)'
                          : (_perfilSisLiminar == null
                              ? 'Perfil SisLiminar: não definido'
                              : 'Perfil: ${_perfilSisLiminar!.labelPt}'),
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (_user?.sisLiminarGerenteModulo == true)
                Tooltip(
                  message:
                      'Visão integral definida pelo administrador em Configurações; '
                      'não substitui por preferência local.',
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Icon(Icons.workspace_premium_outlined,
                        color: Colors.amber.shade200, size: 22),
                  ),
                )
              else
                PopupMenuButton<SisLiminarPerfilOperador>(
                  tooltip: 'Perfil no SisLiminar (preferência neste dispositivo)',
                  icon: const Icon(Icons.badge_outlined,
                      color: Colors.white70, size: 20),
                  onSelected: (v) async {
                    await SisLiminarPerfilOperadorPrefs.setPerfil(v);
                    if (mounted) await _carregarPerfilSisLiminar();
                  },
                  itemBuilder: (ctx) => [
                    for (final p in SisLiminarPerfilOperador.values)
                      PopupMenuItem(
                        value: p,
                        child: Text(p.labelPt),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _tituloAppBar() {
    if (_index == 6 && !_podeAcessarConfiguracoes) return _titles[0];
    return _titles[_index];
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
