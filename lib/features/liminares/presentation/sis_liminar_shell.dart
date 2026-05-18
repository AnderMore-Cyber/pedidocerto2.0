import 'dart:async';

import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../data/liminares_repository.dart';
import '../data/sis_liminar_suporte_chat_repository.dart';
import '../data/sis_liminar_acesso_efetivo.dart';
import '../data/sis_liminar_operador_setor_prefs.dart';
import '../data/sis_liminar_perfil_operador_prefs.dart';
import '../data/sis_liminar_pastas_extras_prefs.dart';
import '../data/sis_liminar_pastas_padrao_prefs.dart';
import '../data/sis_liminar_looker_embed_repository.dart';
import '../data/sis_liminar_simulacao_prefs.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_subpastas.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import '../domain/sis_liminar_simulacao_perfil.dart';
import '../domain/sis_liminar_visibilidade.dart';
import 'pages/sis_liminar_configuracoes_page.dart';
import 'pages/sis_liminar_dashboard_page.dart';
import 'pages/sis_liminar_lista_page.dart';
import 'pages/sis_liminar_looker_embed_page.dart';
import 'pages/sis_liminar_ambiente_trabalho_page.dart';
import 'pages/sis_liminar_pacientes_page.dart';
import 'pages/sis_liminar_pasta_equipe_page.dart';
import 'pages/sis_liminar_tjmt_comarcas_varas_page.dart';
import 'pages/sis_liminar_suporte_chat_page.dart';
import 'sis_liminar_detalhe_screen.dart';
import 'sis_liminar_theme.dart';

/// Shell principal: sidebar + conteúdo (drawer no mobile).
class SisLiminarShell extends StatefulWidget {
  const SisLiminarShell({
    super.key,
    this.usuarioLogado,
    required this.repo,
    required this.suporteChatRepository,
    required this.onVoltarAoPortal,
    this.onAbrirAdmin,
    this.onTentarRecarregarSupabase,
    this.recarregandoSupabase = false,
  });

  final UsuarioModel? usuarioLogado;
  final LiminaresRepository repo;
  final SisLiminarSuporteChatRepository suporteChatRepository;
  final VoidCallback onVoltarAoPortal;
  final VoidCallback? onAbrirAdmin;

  /// Quando em modo demonstração: tenta novamente [LiminaresSupabaseRepository.init].
  final Future<void> Function()? onTentarRecarregarSupabase;
  final bool recarregandoSupabase;

  @override
  State<SisLiminarShell> createState() => _SisLiminarShellState();
}

class _SisLiminarShellState extends State<SisLiminarShell> {
  int _index = 0;
  String? _meuSetorCompetenteId;
  bool _prefsCarregadas = false;
  SisLiminarAcessoEfetivo? _acesso;
  bool _isSyncing = false;
  DateTime? _ultimoSyncManualUtc;

  /// Visão direta de uma pasta; sobrepõe a página atual (ex.: a partir do Ambiente de trabalho).
  PastaAssessoramentoRef? _atalhoPasta;
  SisLiminarPastaEquipeContexto _atalhoPastaContexto =
      SisLiminarPastaEquipeContexto.equipeCompleta;
  String? _atalhoSubpastaFolhaId;
  String? _atalhoSubpastaTituloComposto;
  List<LiminarSetor> _setoresMenu = const [];

  /// Atualizado após atribuir/remover gerente no Supabase (evita precisar sair do módulo).
  UsuarioModel? _usuarioCache;

  static const _titles = [
    'Dashboard',
    'Ambiente de trabalho',
    'Liminares',
    'Pacientes',
    'Comarcas e Varas',
    'Painel Liminares',
    'Configurações',
  ];

  @override
  void initState() {
    super.initState();
    _usuarioCache = widget.usuarioLogado;
    _bootstrapPrefsEAcesso();
    _carregarSetoresMenu();
  }

  @override
  void didUpdateWidget(covariant SisLiminarShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.usuarioLogado?.id != oldWidget.usuarioLogado?.id) {
      _usuarioCache = widget.usuarioLogado;
      _carregarSetoresMenu();
    }
  }

  UsuarioModel? get _user => _usuarioCache ?? widget.usuarioLogado;

  Future<void> _carregarAcessoEfetivo() async {
    final a = await SisLiminarAcessoEfetivo.resolver(_user);
    if (!mounted) return;
    setState(() => _acesso = a);
  }

  Future<void> _bootstrapPrefsEAcesso() async {
    final padrao = await SisLiminarPastasPadraoPrefs.load();
    LiminarPastasCatalog.setPadraoOverrides(padrao);
    final prefsExtras = await SisLiminarPastasExtrasPrefs.load();
    final mergedExtras = mergePastasExtrasComUsoNasLiminares(
      prefsExtras,
      widget.repo.all,
    );
    LiminarPastasCatalog.setExtras(mergedExtras);
    if (!SisLiminarPastasExtrasPrefs.listasEquivalentes(
      prefsExtras,
      mergedExtras,
    )) {
      await SisLiminarPastasExtrasPrefs.save(mergedExtras);
    }
    final id = await SisLiminarOperadorSetorPrefs.getSetorId();
    if (!mounted) return;
    setState(() {
      _meuSetorCompetenteId = id;
      _prefsCarregadas = true;
      if (!_podeAcessarConfiguracoes && _index == 6) {
        _index = 0;
      }
    });
    await _carregarAcessoEfetivo();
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
    await _carregarAcessoEfetivo();
    _refresh();
  }

  /// Administrador global ou administrador do módulo Gestão Jurídica.
  bool get _podeAcessarConfiguracoes =>
      _user?.isAdministrador == true || _user?.adminModuloJuridica == true;

  void _refresh() {
    _carregarSetoresMenu();
    setState(() {});
  }

  Future<void> _sincronizarDados() async {
    if (_isSyncing) return;
    final agora = DateTime.now().toUtc();
    if (_ultimoSyncManualUtc != null &&
        agora.difference(_ultimoSyncManualUtc!) < const Duration(seconds: 20)) {
      return;
    }
    _ultimoSyncManualUtc = agora;
    setState(() => _isSyncing = true);
    try {
      await widget.repo.recarregarDados();
      if (!mounted) return;
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao sincronizar: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _abrirLookerEmNovaAba() async {
    try {
      final uri =
          await SisLiminarLookerEmbedRepository.instance.resolveEmbedUri();
      if (!mounted) return;
      if (uri == null) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('URL do painel não configurada ou indisponível.'),
          ),
        );
        return;
      }
      final ok = await launchUrl(
        uri,
        webOnlyWindowName: '_blank',
      );
      if (!ok && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Não foi possível abrir o painel no navegador.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Erro ao abrir: $e')),
      );
    }
  }

  void _limparEstadoAtalhoPasta() {
    _atalhoPasta = null;
    _atalhoSubpastaFolhaId = null;
    _atalhoSubpastaTituloComposto = null;
    _atalhoPastaContexto = SisLiminarPastaEquipeContexto.equipeCompleta;
  }

  Future<void> _carregarSetoresMenu() async {
    try {
      final s = await widget.repo.listarSetoresLiminar(apenasAtivos: true);
      if (!mounted) return;
      setState(() {
        _setoresMenu = s;
        if (_atalhoPasta != null &&
            _acesso != null &&
            !usuarioPodeAcessarPastaSisLiminar(
              usuario: _user,
              pasta: _atalhoPasta!,
              setores: s,
              veTodasOverride: _acesso!.veTodasAsPastas,
              vinculoPastasOverride:
                  _acesso!.pastasVinculoUsuario(_user?.id, s),
            )) {
          _limparEstadoAtalhoPasta();
        }
      });
    } catch (_) {
      if (mounted) setState(() => _setoresMenu = const []);
    }
  }

  Set<int> _numerosPastasAtalhoAssessor() {
    final a = _acesso;
    if (a == null) return const {};
    if (a.veTodasAsPastas) {
      return {for (final p in LiminarPastasCatalog.todasOrdenadas()) p.numero};
    }
    if (a.pastasVinculoForcado.isNotEmpty) {
      if (a.simulacaoAtiva == SisLiminarSimulacaoPerfil.assessor) {
        return a.pastasVinculoForcado;
      }
      return const {};
    }
    return pastasOndeUsuarioEhAssessor(_user?.id ?? '', _setoresMenu);
  }

  Set<int> _numerosPastasAtalhoSetor() {
    final a = _acesso;
    if (a == null) return const {};
    if (a.veTodasAsPastas) {
      return {for (final p in LiminarPastasCatalog.todasOrdenadas()) p.numero};
    }
    if (a.pastasVinculoForcado.isNotEmpty) {
      if (a.simulacaoAtiva == SisLiminarSimulacaoPerfil.responsavelSetor) {
        return a.pastasVinculoForcado;
      }
      return const {};
    }
    return pastasOndeUsuarioEhResponsavelSetor(_user?.id ?? '', _setoresMenu);
  }

  List<PastaAssessoramentoRef> _pastasOrdenadas(Set<int> nums) {
    return [
      for (final p in LiminarPastasCatalog.todasOrdenadas())
        if (nums.contains(p.numero)) p,
    ];
  }

  bool _podeAbrirPastaNestePainel(PastaAssessoramentoRef p, Set<int> numsPainel) {
    final a = _acesso;
    if (a == null) return false;
    if (a.veTodasAsPastas) return true;
    return numsPainel.contains(p.numero);
  }

  void _abrirPastaAtalho(
    PastaAssessoramentoRef pasta,
    Set<int> numerosPainel,
    SisLiminarPastaEquipeContexto contexto, {
    bool fecharDrawer = false,
    String? subpastaFolhaId,
    String? subpastaTituloComposto,
  }) {
    if (!_podeAbrirPastaNestePainel(pasta, numerosPainel) ||
        !usuarioPodeAcessarPastaSisLiminar(
          usuario: _user,
          pasta: pasta,
          setores: _setoresMenu,
          veTodasOverride: _acesso?.veTodasAsPastas,
          vinculoPastasOverride:
              _acesso?.pastasVinculoUsuario(_user?.id, _setoresMenu),
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sem permissão para abrir esta pasta.'),
        ),
      );
      return;
    }
    final fid = subpastaFolhaId?.trim();
    if (fid != null &&
        fid.isNotEmpty &&
        !_podeAbrirSubpastaNoAtalho(
          pasta: pasta,
          contexto: contexto,
          folhaId: fid,
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sem permissão para abrir esta subpasta.'),
        ),
      );
      return;
    }
    setState(() {
      _atalhoPasta = pasta;
      _atalhoPastaContexto = contexto;
      _atalhoSubpastaFolhaId =
          (fid == null || fid.isEmpty) ? null : fid;
      final tc = subpastaTituloComposto?.trim();
      _atalhoSubpastaTituloComposto =
          (tc == null || tc.isEmpty) ? null : tc;
    });
    if (fecharDrawer) Navigator.of(context).pop();
  }

  bool _podeAbrirSubpastaNoAtalho({
    required PastaAssessoramentoRef pasta,
    required SisLiminarPastaEquipeContexto contexto,
    required String folhaId,
  }) {
    if (_acesso?.veTodasAsPastas == true) return true;
    final uid = _user?.id?.trim();
    if (uid == null || uid.isEmpty) return false;
    LiminarSetor? setorRef;
    for (final s in _setoresMenu) {
      if (s.ativo && s.assessoramentoPasta == pasta.numero) {
        setorRef = s;
        break;
      }
    }
    if (setorRef == null) return false;
    if (contexto == SisLiminarPastaEquipeContexto.focoAssessoresPasta) {
      final f = setorRef.folhaAssessoramentoPorId(folhaId);
      if (f == null) return false;
      return usuarioNoEscopoAssessorSubpasta(
        folha: f,
        assessoresPastaSetor: setorRef.assessoresPastaUsuarioIds,
        usuarioId: uid,
      );
    }
    final f = setorRef.folhaSetorPorId(folhaId);
    if (f == null) return false;
    return usuarioNoEscopoResponsavelSubpasta(
      folha: f,
      responsaveisSetor: setorRef.responsaveisSetorUsuarioIds,
      usuarioId: uid,
    );
  }

  void _abrirSuporteChat() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => SisLiminarSuporteChatPage(
          repo: widget.suporteChatRepository,
          usuarioLogado: _user,
        ),
      ),
    );
  }

  void _fecharAtalhoPasta() => setState(_limparEstadoAtalhoPasta);

  void _abrirDetalhe(String liminarId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => SisLiminarDetalheScreen(
          liminarId: liminarId,
          repo: widget.repo,
          onChanged: _refresh,
          usuarioLogado: _user,
          meuSetorCompetenteId: _meuSetorCompetenteId,
          perfilSisLiminar: _acesso?.perfilOperador,
          somenteLeitura: _acesso?.somenteLeitura ?? false,
          pastasPermitidasOverride:
              (_acesso?.pastasVinculoForcado.isNotEmpty ?? false)
                  ? _acesso!.pastasVinculoForcado
                  : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_prefsCarregadas || _acesso == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final narrow = MediaQuery.sizeOf(context).width < 760;

    Widget pageAtual() {
      switch (_index) {
        case 0:
          return SisLiminarDashboardPage(
            repo: widget.repo,
            onAbrirLiminar: _abrirDetalhe,
            usuarioLogado: _user,
            acesso: _acesso!,
            setoresMenu: _setoresMenu,
          );
        case 1:
          return SisLiminarAmbienteTrabalhoPage(
            pastasAssessor:
                _pastasOrdenadas(_numerosPastasAtalhoAssessor()),
            pastasSetor: _pastasOrdenadas(_numerosPastasAtalhoSetor()),
            setoresMenu: _setoresMenu,
            usuarioLogado: _user,
            usuarioVeTodasPastas: _acesso?.veTodasAsPastas ?? false,
            onAbrirComoAssessor: (p, {subpastaFolhaId, subpastaTituloComposto}) =>
                _abrirPastaAtalho(
                  p,
                  _numerosPastasAtalhoAssessor(),
                  SisLiminarPastaEquipeContexto.focoAssessoresPasta,
                  subpastaFolhaId: subpastaFolhaId,
                  subpastaTituloComposto: subpastaTituloComposto,
                ),
            onAbrirComoSetor: (p, {subpastaFolhaId, subpastaTituloComposto}) =>
                _abrirPastaAtalho(
                  p,
                  _numerosPastasAtalhoSetor(),
                  SisLiminarPastaEquipeContexto.focoResponsaveisSetor,
                  subpastaFolhaId: subpastaFolhaId,
                  subpastaTituloComposto: subpastaTituloComposto,
                ),
            mensagemVazioAssessor:
                'Nenhuma pasta vinculada ao seu usuário como assessor da pasta. '
                'Gerente ou administrador vê todas; demais precisam de vínculo em Configurações (setores).',
            mensagemVazioSetor:
                'Nenhuma pasta vinculada como responsável pelo setor. '
                'Após o assessor enviar ao setor, use as pastas listadas aqui para as movimentações do setor — '
                'o vínculo de responsável é feito em Configurações (setores).',
          );
        case 2:
          return SisLiminarListaPage(
            repo: widget.repo,
            usuarioLogado: _user,
            perfilSisLiminar: _acesso!.perfilOperador,
            onAbrirLiminar: _abrirDetalhe,
            somenteLeitura: _acesso!.somenteLeitura,
            acessoPastas: _acesso!,
          );
        case 3:
          return SisLiminarPacientesPage(repo: widget.repo);
        case 4:
          return SisLiminarTjmtComarcasVarasPage(
            repo: widget.repo,
            usuarioLogado: _user,
          );
        case 5:
          return const SisLiminarLookerEmbedPage();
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

    Widget conteudoPrincipal() {
      if (_atalhoPasta != null) {
        return SisLiminarPastaEquipePage(
          repo: widget.repo,
          pasta: _atalhoPasta!,
          onAbrirLiminar: _abrirDetalhe,
          incorporadaNoShell: true,
          usuarioLogado: _user,
          acessoPastas: _acesso!,
          contextoAbertura: _atalhoPastaContexto,
          setoresTitulosPastas: _setoresMenu,
          subpastaFolhaIdFiltro: _atalhoSubpastaFolhaId,
          bannerSubpastaTitulo: _atalhoSubpastaTituloComposto,
        );
      }
      return pageAtual();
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
              if (_acesso?.menuApenasDashboard == true && i != 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Perfil convidado: somente o dashboard está liberado (visualização).',
                    ),
                  ),
                );
                return;
              }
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
              setState(() {
                _limparEstadoAtalhoPasta();
                _index = i;
              });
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
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.home_outlined,
                            color: Colors.white70),
                        title: const Text('Voltar ao portal',
                            style: TextStyle(color: Colors.white70)),
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onVoltarAoPortal();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.support_agent_outlined,
                            color: Colors.white70),
                        title: const Text('Suporte',
                            style: TextStyle(color: Colors.white70)),
                        onTap: () {
                          Navigator.of(context).pop();
                          _abrirSuporteChat();
                        },
                      ),
                      navItem(Icons.dashboard_outlined, 0, 'Dashboard'),
                      if (_acesso?.menuApenasDashboard != true) ...[
                        navItem(
                            Icons.workspaces_outlined, 1, 'Ambiente de trabalho'),
                        navItem(Icons.list_alt, 2, 'Liminares'),
                        navItem(Icons.people_outline, 3, 'Pacientes'),
                        navItem(Icons.account_balance_outlined, 4,
                            'Comarcas e Varas'),
                        navItem(Icons.analytics_outlined, 5,
                            'Painel Liminares'),
                        if (_podeAcessarConfiguracoes)
                          navItem(Icons.settings_outlined, 6, 'Configurações'),
                      ],
                    ],
                  ),
                ),
              ),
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
            ? (_atalhoPasta != null
                ? IconButton(
                    icon: const Icon(Icons.arrow_back),
                    tooltip: 'Fechar pasta',
                    onPressed: _fecharAtalhoPasta,
                  )
                : Builder(
                    builder: (ctx) => IconButton(
                      icon: const Icon(Icons.menu),
                      onPressed: () => Scaffold.of(ctx).openDrawer(),
                    ),
                  ))
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: _atalhoPasta != null
                    ? _fecharAtalhoPasta
                    : widget.onVoltarAoPortal,
                tooltip:
                    _atalhoPasta != null ? 'Fechar visão da pasta' : 'Portal',
              ),
        title: Text(_tituloAppBar()),
        actions: [
          if (_index == 5 && _atalhoPasta == null)
            IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: 'Abrir em nova aba',
              onPressed: _abrirLookerEmNovaAba,
            ),
          Tooltip(
            message: 'Sincronizar dados agora',
            child: _isSyncing
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.sync),
                    onPressed: _sincronizarDados,
                  ),
          ),
          if (widget.onAbrirAdmin != null)
            TextButton.icon(
              onPressed: widget.onAbrirAdmin,
              icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
              label: const Text('Administração'),
            ),
          if (_user?.isAdministrador == true)
            PopupMenuButton<SisLiminarSimulacaoPerfil>(
              tooltip: 'Simular perfil (somente administrador)',
              icon: const Icon(Icons.science_outlined),
              onSelected: (v) async {
                await SisLiminarSimulacaoPrefs.setModo(v);
                if (!mounted) return;
                await _carregarAcessoEfetivo();
                if (!mounted) return;
                setState(() {
                  if (_acesso?.menuApenasDashboard == true) {
                    _limparEstadoAtalhoPasta();
                    _index = 0;
                  }
                });
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: SisLiminarSimulacaoPerfil.nenhum,
                  child: Text(
                    _acesso?.simulacaoAtiva == SisLiminarSimulacaoPerfil.nenhum
                        ? '✓ Perfil real (sem simulação)'
                        : 'Perfil real (sem simulação)',
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: SisLiminarSimulacaoPerfil.convidado,
                  child: Text(SisLiminarSimulacaoPerfil.convidado.labelPt),
                ),
                PopupMenuItem(
                  value: SisLiminarSimulacaoPerfil.altaGestao,
                  child: Text(SisLiminarSimulacaoPerfil.altaGestao.labelPt),
                ),
                PopupMenuItem(
                  value: SisLiminarSimulacaoPerfil.gerente,
                  child: Text(SisLiminarSimulacaoPerfil.gerente.labelPt),
                ),
                PopupMenuItem(
                  value: SisLiminarSimulacaoPerfil.administrativo,
                  child: Text(SisLiminarSimulacaoPerfil.administrativo.labelPt),
                ),
                PopupMenuItem(
                  value: SisLiminarSimulacaoPerfil.assessor,
                  child: Text(SisLiminarSimulacaoPerfil.assessor.labelPt),
                ),
                PopupMenuItem(
                  value: SisLiminarSimulacaoPerfil.responsavelSetor,
                  child:
                      Text(SisLiminarSimulacaoPerfil.responsavelSetor.labelPt),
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
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.support_agent_outlined,
                                  color: Colors.white70),
                              title: const Text(
                                'Suporte',
                                style: TextStyle(color: Colors.white70),
                              ),
                              onTap: _abrirSuporteChat,
                            ),
                            navItem(Icons.dashboard_outlined, 0, 'Dashboard'),
                            if (_acesso?.menuApenasDashboard != true) ...[
                              navItem(Icons.workspaces_outlined, 1,
                                  'Ambiente de trabalho'),
                              navItem(Icons.list_alt, 2, 'Liminares'),
                              navItem(Icons.people_outline, 3, 'Pacientes'),
                              navItem(Icons.account_balance_outlined, 4,
                                  'Comarcas e Varas'),
                              navItem(Icons.analytics_outlined, 5,
                                  'Painel Liminares'),
                              if (_podeAcessarConfiguracoes)
                                navItem(Icons.settings_outlined, 6,
                                    'Configurações'),
                            ],
                          ],
                        ),
                      ),
                    ),
                    _userFooter(),
                  ],
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.repo.usaDadosDemonstracaoLocal)
                  Material(
                    color: Colors.deepOrange.shade100,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: Colors.deepOrange.shade900, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Modo demonstração: o app não conseguiu ler `liminares` no Supabase '
                              '(sessão ausente, projeto/url diferente ou erro de rede/RLS). '
                              'Por isso aparecem ~18 registros fictícios — não os ~594 da base. '
                              'Confira login no sistema e se o projeto em `lib/config/supabase_public.dart` '
                              'é o mesmo do Table Editor; depois use «Recarregar do Supabase».',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: Colors.deepOrange.shade900,
                              ),
                            ),
                          ),
                          if (widget.onTentarRecarregarSupabase != null) ...[
                            const SizedBox(width: 10),
                            widget.recarregandoSupabase
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.deepOrange.shade900,
                                      ),
                                    ),
                                  )
                                : TextButton(
                                    onPressed: widget.recarregandoSupabase
                                        ? null
                                        : () {
                                            final f =
                                                widget.onTentarRecarregarSupabase;
                                            if (f != null) unawaited(f());
                                          },
                                    child: const Text('Recarregar do Supabase'),
                                  ),
                          ],
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: AnimatedSwitcher(
                    // Transição instantânea: fade longo deixava o conteúdo invisível na Web
                    // em algumas combinações de tema / CanvasKit.
                    duration: Duration.zero,
                    child: KeyedSubtree(
                      key: ValueKey<Object>(_atalhoPasta ?? _index),
                      child: conteudoPrincipal(),
                    ),
                  ),
                ),
              ],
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
                      _acesso?.simulacaoAtiva !=
                              SisLiminarSimulacaoPerfil.nenhum
                          ? 'Simulação: ${_acesso!.simulacaoAtiva.labelPt}'
                          : _user?.sisLiminarGerenteModulo == true
                              ? 'Perfil: Gerente do módulo (atribuído)'
                              : _user?.sisLiminarAltaGestaoModulo == true
                                  ? 'Perfil: Alta gestão (visão integral)'
                                  : _user?.sisLiminarAdministrativoModulo ==
                                          true
                                      ? 'Perfil: Administrativo do módulo (atribuído)'
                                      : _user?.sisLiminarConvidadoModulo == true
                                          ? 'Perfil: Convidado (somente leitura)'
                                          : (_acesso?.perfilOperador == null
                                              ? 'Perfil SisLiminar: não definido'
                                              : 'Perfil: ${_acesso!.perfilOperador!.labelPt}'),
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (_acesso?.simulacaoAtiva != SisLiminarSimulacaoPerfil.nenhum)
                Tooltip(
                  message:
                      'Modo teste: use o ícone de ciência na barra superior para encerrar a simulação.',
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Icon(Icons.science_outlined,
                        color: Colors.orange.shade200, size: 22),
                  ),
                )
              else if (_user?.sisLiminarGerenteModulo == true)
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
              else if (_user?.sisLiminarAltaGestaoModulo == true)
                Tooltip(
                  message:
                      'Alta gestão: visão integral no módulo (atribuído em usuários).',
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Icon(Icons.corporate_fare_outlined,
                        color: Colors.lightBlue.shade100, size: 22),
                  ),
                )
              else if (_user?.sisLiminarAdministrativoModulo == true)
                Tooltip(
                  message:
                      'Administrativo do módulo: visão integral, sem exclusão de liminares. '
                      'Definido pelo administrador em Configurações.',
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Icon(Icons.admin_panel_settings_outlined,
                        color: Colors.indigo.shade100, size: 22),
                  ),
                )
              else if (_user?.sisLiminarConvidadoModulo == true)
                const Tooltip(
                  message: 'Convidado: apenas dashboard em modo leitura.',
                  child: Padding(
                    padding: EdgeInsets.only(left: 2),
                    child: Icon(Icons.visibility_outlined,
                        color: Colors.white70, size: 22),
                  ),
                )
              else
                PopupMenuButton<SisLiminarPerfilOperador>(
                  tooltip:
                      'Perfil no SisLiminar (preferência neste dispositivo)',
                  icon: const Icon(Icons.badge_outlined,
                      color: Colors.white70, size: 20),
                  onSelected: (v) async {
                    await SisLiminarPerfilOperadorPrefs.setPerfil(v);
                    if (mounted) await _carregarAcessoEfetivo();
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
    if (_atalhoPasta != null) {
      var t =
          '${_atalhoPasta!.tipoBadge} · ${_atalhoPasta!.tituloParaExibicao(_setoresMenu)}';
      final sub = _atalhoSubpastaTituloComposto?.trim();
      if (sub != null && sub.isNotEmpty) {
        t += ' · $sub';
      }
      return t;
    }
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
