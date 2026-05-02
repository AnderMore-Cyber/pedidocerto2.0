import 'dart:async';

import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../data/liminares_repository.dart';
import '../data/sis_liminar_suporte_chat_repository.dart';
import '../domain/liminar_alertas_visibilidade.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_models.dart';
import '../domain/sis_liminar_visibilidade.dart';
import '../data/sis_liminar_acesso_efetivo.dart';
import '../data/sis_liminar_alertas_popup_silencio_prefs.dart';
import '../data/sis_liminar_operador_setor_prefs.dart';
import '../data/sis_liminar_perfil_operador_prefs.dart';
import '../data/sis_liminar_simulacao_prefs.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import '../domain/sis_liminar_simulacao_perfil.dart';
import 'pages/sis_liminar_alertas_page.dart';
import 'pages/sis_liminar_configuracoes_page.dart';
import 'pages/sis_liminar_dashboard_page.dart';
import 'pages/sis_liminar_lista_page.dart';
import 'pages/sis_liminar_pacientes_page.dart';
import 'pages/sis_liminar_pasta_equipe_page.dart';
import 'pages/sis_liminar_tjmt_comarcas_varas_page.dart';
import 'pages/sis_liminar_suporte_chat_page.dart';
import 'sis_liminar_detalhe_screen.dart';
import 'sis_liminar_theme.dart';
import 'widgets/alerta_liminar_popup_content.dart';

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

  /// Visão direta de uma pasta (atalhos na sidebar); sobrepõe a página atual.
  PastaAssessoramento? _atalhoPasta;
  SisLiminarPastaEquipeContexto _atalhoPastaContexto =
      SisLiminarPastaEquipeContexto.equipeCompleta;
  bool _acessosAssessorExpandido = false;
  bool _acessosSetorExpandido = false;
  List<LiminarSetor> _setoresMenu = const [];
  /// Evita repetir o mesmo alerta em popups na sessão atual.
  final Set<String> _alertasPopupExibidosNaSessao = {};
  bool _dialogAlertaPopupAberto = false;
  /// `yyyy-MM-dd` dos prefs quando o utilizador pediu «Parar avisos» (silêncio até o fim do dia civil).
  String? _diaPrefsSilencioPopupsAlertas;

  /// Não exibe pop-up para alertas não lidos já visíveis ao usuário (até sair do módulo).
  void _suprimirTodosPopupsAlertasVisiveisNaSessao() {
    final uid = _user?.id;
    final acesso = _acesso;
    if (acesso == null) return;
    final verTodos = acesso.veTodasAsPastas;
    for (final al in widget.repo.alertas) {
      if (al.lido) continue;
      if (!alertaLiminarVisivelParaUsuario(
        al,
        uid,
        verTodosOsAlertas: verTodos,
        setores: _setoresMenu,
        perfilOperador: acesso.perfilOperador,
        pastasPermitidasOverride: _pastasOvParaAlertas(),
        liminarPorId: widget.repo.getById,
      )) {
        continue;
      }
      _alertasPopupExibidosNaSessao.add(al.id);
    }
  }

  bool _popupsAlertasSilenciadosParaHoje() {
    return SisLiminarAlertasPopupSilencioPrefs.diaSalvoEhHoje(
      _diaPrefsSilencioPopupsAlertas,
    );
  }

  Future<void> _carregarSilencioPopupsDosPrefs() async {
    final d = await SisLiminarAlertasPopupSilencioPrefs.getDiaSilenciado(
      _user?.id,
    );
    if (!mounted) return;
    setState(() => _diaPrefsSilencioPopupsAlertas = d);
  }

  /// Atualizado após atribuir/remover gerente no Supabase (evita precisar sair do módulo).
  UsuarioModel? _usuarioCache;

  static const _titles = [
    'Dashboard',
    'Liminares',
    'Pacientes',
    'Comarcas e Varas',
    'Alertas',
    'Configurações'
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
      SisLiminarAlertasPopupSilencioPrefs.getDiaSilenciado(
              widget.usuarioLogado?.id)
          .then((d) {
        if (!mounted) return;
        setState(() => _diaPrefsSilencioPopupsAlertas = d);
      });
    }
    if (identical(oldWidget.repo, widget.repo)) {
      final o =
          oldWidget.repo.alertas.map((e) => '${e.id}:${e.lido}').join('|');
      final n = widget.repo.alertas.map((e) => '${e.id}:${e.lido}').join('|');
      if (o != n) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _mostrarProximoPopupAlertaSeAplicavel();
        });
      }
    }
  }

  UsuarioModel? get _user => _usuarioCache ?? widget.usuarioLogado;

  Set<int>? _pastasOvParaAlertas() {
    final acesso = _acesso;
    if (acesso == null || acesso.veTodasAsPastas) return null;
    final pv = acesso.pastasVinculoUsuario(_user?.id, _setoresMenu);
    return pv.isNotEmpty ? pv : null;
  }

  Future<void> _marcarTodosAlertasComContexto() async {
    return widget.repo.marcarTodosAlertasLidos(
      usuarioId: _user?.id,
      administradorVeTodasPastas: _acesso!.veTodasAsPastas,
      setores: _setoresMenu,
      perfilOperador: _acesso!.perfilOperador,
      pastasPermitidasOverride: _pastasOvParaAlertas(),
    );
  }

  Future<void> _carregarAcessoEfetivo() async {
    final a = await SisLiminarAcessoEfetivo.resolver(_user);
    if (!mounted) return;
    setState(() => _acesso = a);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mostrarProximoPopupAlertaSeAplicavel();
    });
  }

  Future<void> _mostrarProximoPopupAlertaSeAplicavel() async {
    if (!mounted || _acesso == null || _dialogAlertaPopupAberto) return;
    if (_popupsAlertasSilenciadosParaHoje()) return;
    final uid = _user?.id;
    final verTodos = _acesso!.veTodasAsPastas;
    final candidatos = widget.repo.alertas.where((a) {
      if (a.lido) return false;
      if (_alertasPopupExibidosNaSessao.contains(a.id)) return false;
      return alertaLiminarVisivelParaUsuario(
        a,
        uid,
        verTodosOsAlertas: verTodos,
        setores: _setoresMenu,
        perfilOperador: _acesso!.perfilOperador,
        pastasPermitidasOverride: _pastasOvParaAlertas(),
        liminarPorId: widget.repo.getById,
      );
    }).toList()
      ..sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
    if (candidatos.isEmpty) return;
    final a = candidatos.first;
    Liminar? limSnap;
    final lid = a.liminarId?.trim();
    if (lid != null && lid.isNotEmpty) {
      limSnap = widget.repo.getById(lid);
      if (limSnap == null) {
        try {
          await widget.repo.refreshLiminarCache(lid);
        } catch (_) {
          /// Mantém fluxo sem bloquear o aviso; detalhes continuam só na mensagem.
        }
        if (mounted) {
          limSnap = widget.repo.getById(lid);
        }
      }
    }
    _alertasPopupExibidosNaSessao.add(a.id);
    _dialogAlertaPopupAberto = true;
    if (!mounted) {
      _dialogAlertaPopupAberto = false;
      return;
    }
    var setoresPopup = const <LiminarSetor>[];
    try {
      setoresPopup = await widget.repo.listarSetoresLiminar(apenasAtivos: true);
    } catch (_) {}
    if (!mounted) {
      _dialogAlertaPopupAberto = false;
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(a.titulo),
        content: SizedBox(
          width: 440,
          child: AlertaLiminarPopupContent(
            alerta: a,
            liminar: limSnap,
            setores: setoresPopup,
          ),
        ),
        actionsAlignment: MainAxisAlignment.end,
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              await SisLiminarAlertasPopupSilencioPrefs
                  .silenciarRestanteDoDiaLocal(usuarioId: _user?.id);
              _suprimirTodosPopupsAlertasVisiveisNaSessao();
              if (mounted) {
                setState(() {
                  _diaPrefsSilencioPopupsAlertas =
                      SisLiminarAlertasPopupSilencioPrefs.diaLocalHoje();
                });
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    behavior: SnackBarBehavior.floating,
                    content: Text(
                      'Pop-ups de alerta suspensos até amanhã (novo dia civil). '
                      'Os alertas continuam na lista «Alertas».',
                    ),
                  ),
                );
              }
            },
            child: const Text('Parar avisos'),
          ),
          TextButton(
            onPressed: () async {
              try {
                await _marcarTodosAlertasComContexto();
                if (mounted) _refresh();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$e')),
                  );
                }
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Marcar todas lidas'),
          ),
          if (a.liminarId != null && a.liminarId!.trim().isNotEmpty)
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _abrirDetalhe(a.liminarId!.trim());
              },
              child: const Text('Abrir liminar'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
    _dialogAlertaPopupAberto = false;
    if (mounted) {
      await _mostrarProximoPopupAlertaSeAplicavel();
    }
  }

  Future<void> _bootstrapPrefsEAcesso() async {
    final id = await SisLiminarOperadorSetorPrefs.getSetorId();
    if (!mounted) return;
    setState(() {
      _meuSetorCompetenteId = id;
      _prefsCarregadas = true;
      if (!_podeAcessarConfiguracoes && _index == 5) {
        _index = 0;
      }
    });
    await _carregarSilencioPopupsDosPrefs();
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
          _atalhoPasta = null;
          _atalhoPastaContexto = SisLiminarPastaEquipeContexto.equipeCompleta;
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
      return {for (final p in PastaAssessoramento.values) p.numero};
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
      return {for (final p in PastaAssessoramento.values) p.numero};
    }
    if (a.pastasVinculoForcado.isNotEmpty) {
      if (a.simulacaoAtiva == SisLiminarSimulacaoPerfil.responsavelSetor) {
        return a.pastasVinculoForcado;
      }
      return const {};
    }
    return pastasOndeUsuarioEhResponsavelSetor(_user?.id ?? '', _setoresMenu);
  }

  List<PastaAssessoramento> _pastasOrdenadas(Set<int> nums) {
    return [
      for (final p in PastaAssessoramento.values)
        if (nums.contains(p.numero)) p,
    ];
  }

  bool _podeAbrirPastaNestePainel(PastaAssessoramento p, Set<int> numsPainel) {
    final a = _acesso;
    if (a == null) return false;
    if (a.veTodasAsPastas) return true;
    return numsPainel.contains(p.numero);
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

  void _fecharAtalhoPasta() => setState(() {
        _atalhoPasta = null;
        _atalhoPastaContexto = SisLiminarPastaEquipeContexto.equipeCompleta;
      });

  Widget _painelAtalhosPastas({
    required bool fecharDrawerAoEscolher,
    required String storageKey,
    required bool expandido,
    required ValueChanged<bool> onExpandido,
    required IconData icone,
    required String titulo,
    required Set<int> numerosPastas,
    required String mensagemVazio,
    required SisLiminarPastaEquipeContexto contextoAoAbrir,
  }) {
    final pastas = _pastasOrdenadas(numerosPastas);

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: PageStorageKey<String>(storageKey),
        maintainState: true,
        initiallyExpanded: expandido,
        onExpansionChanged: onExpandido,
        tilePadding: const EdgeInsets.symmetric(horizontal: 10),
        childrenPadding: const EdgeInsets.only(bottom: 6),
        leading: Icon(icone, color: Colors.white70, size: 22),
        title: Text(
          titulo,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        iconColor: Colors.white70,
        collapsedIconColor: Colors.white70,
        children: [
          if (pastas.isEmpty)
            ListTile(
              dense: true,
              title: Text(
                mensagemVazio,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            )
          else
            for (final p in pastas)
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: const EdgeInsets.only(
                    left: 24, right: 12, top: 0, bottom: 0),
                title: Text(
                  'Pasta ${p.setorResponsavelEncaminhamento}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${p.tipoBadge} · ${p.tituloAmigavel}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 11.5,
                  ),
                ),
                onTap: () {
                  if (!_podeAbrirPastaNestePainel(p, numerosPastas) ||
                      !usuarioPodeAcessarPastaSisLiminar(
                        usuario: _user,
                        pasta: p,
                        setores: _setoresMenu,
                        veTodasOverride: _acesso?.veTodasAsPastas,
                        vinculoPastasOverride: _acesso
                            ?.pastasVinculoUsuario(_user?.id, _setoresMenu),
                      )) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Sem permissão para abrir esta pasta.',
                        ),
                      ),
                    );
                    return;
                  }
                  setState(() {
                    _atalhoPasta = p;
                    _atalhoPastaContexto = contextoAoAbrir;
                  });
                  if (fecharDrawerAoEscolher) Navigator.of(context).pop();
                },
              ),
        ],
      ),
    );
  }

  Widget _blocoAcessosSideMenu({required bool fecharDrawerAoEscolher}) {
    final numsAss = _numerosPastasAtalhoAssessor();
    final numsSet = _numerosPastasAtalhoSetor();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _painelAtalhosPastas(
          fecharDrawerAoEscolher: fecharDrawerAoEscolher,
          storageKey: 'sisliminar_acessos_assessor',
          expandido: _acessosAssessorExpandido,
          onExpandido: (v) => setState(() => _acessosAssessorExpandido = v),
          icone: Icons.shortcut_outlined,
          titulo: 'Pastas',
          numerosPastas: numsAss,
          mensagemVazio:
              'Nenhuma pasta vinculada ao seu usuário como assessor da pasta. '
              'Gerente ou administrador vê todas; demais precisam de vínculo em Configurações (setores).',
          contextoAoAbrir: SisLiminarPastaEquipeContexto.focoAssessoresPasta,
        ),
        _painelAtalhosPastas(
          fecharDrawerAoEscolher: fecharDrawerAoEscolher,
          storageKey: 'sisliminar_acessos_setor',
          expandido: _acessosSetorExpandido,
          onExpandido: (v) => setState(() => _acessosSetorExpandido = v),
          icone: Icons.apartment_outlined,
          titulo: 'Setores',
          numerosPastas: numsSet,
          mensagemVazio:
              'Nenhuma pasta vinculada como responsável pelo setor. '
              'Após o assessor enviar ao setor, use as pastas listadas aqui para as movimentações do setor — '
              'o vínculo de responsável é feito em Configurações (setores).',
          contextoAoAbrir: SisLiminarPastaEquipeContexto.focoResponsaveisSetor,
        ),
      ],
    );
  }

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
    final naoLidos = widget.repo.alertasNaoLidosParaUsuario(
      usuarioId: _user?.id,
      administradorVeTodasPastas: _acesso!.veTodasAsPastas,
      setores: _setoresMenu,
      perfilOperador: _acesso!.perfilOperador,
      pastasPermitidasOverride: _pastasOvParaAlertas(),
    );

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
          return SisLiminarListaPage(
            repo: widget.repo,
            usuarioLogado: _user,
            perfilSisLiminar: _acesso!.perfilOperador,
            onAbrirLiminar: _abrirDetalhe,
            somenteLeitura: _acesso!.somenteLeitura,
            acessoPastas: _acesso!,
          );
        case 2:
          return SisLiminarPacientesPage(repo: widget.repo);
        case 3:
          return SisLiminarTjmtComarcasVarasPage(repo: widget.repo);
        case 4:
          return SisLiminarAlertasPage(
            repo: widget.repo,
            onChanged: _refresh,
            usuarioLogado: _user,
            administradorVeTodasPastas: _acesso!.veTodasAsPastas,
            setoresMenu: _setoresMenu,
            perfilOperador: _acesso!.perfilOperador,
            pastasPermitidasOverride: _pastasOvParaAlertas(),
          );
        case 5:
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
              if (i == 5 && !_podeAcessarConfiguracoes) {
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
                _atalhoPasta = null;
                _atalhoPastaContexto =
                    SisLiminarPastaEquipeContexto.equipeCompleta;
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
                        navItem(Icons.list_alt, 1, 'Liminares'),
                        navItem(Icons.people_outline, 2, 'Pacientes'),
                        navItem(Icons.account_balance_outlined, 3,
                            'Comarcas e Varas'),
                        navItem(Icons.notifications_outlined, 4, 'Alertas',
                            badge: naoLidos),
                        if (_podeAcessarConfiguracoes)
                          navItem(Icons.settings_outlined, 5, 'Configurações'),
                        _blocoAcessosSideMenu(fecharDrawerAoEscolher: true),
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
                    _atalhoPasta = null;
                    _atalhoPastaContexto =
                        SisLiminarPastaEquipeContexto.equipeCompleta;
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
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                onPressed: _acesso?.menuApenasDashboard == true
                    ? () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Alertas não disponíveis no perfil convidado.',
                            ),
                          ),
                        );
                      }
                    : () => setState(() {
                          _atalhoPasta = null;
                          _atalhoPastaContexto =
                              SisLiminarPastaEquipeContexto.equipeCompleta;
                          _index = 4;
                        }),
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
                              navItem(Icons.list_alt, 1, 'Liminares'),
                              navItem(Icons.people_outline, 2, 'Pacientes'),
                              navItem(Icons.account_balance_outlined, 3,
                                  'Comarcas e Varas'),
                              navItem(
                                  Icons.notifications_outlined, 4, 'Alertas',
                                  badge: naoLidos),
                              if (_podeAcessarConfiguracoes)
                                navItem(Icons.settings_outlined, 5,
                                    'Configurações'),
                              _blocoAcessosSideMenu(
                                  fecharDrawerAoEscolher: false),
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
                    duration: const Duration(milliseconds: 280),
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
      return '${_atalhoPasta!.tipoBadge} · ${_atalhoPasta!.tituloAmigavel}';
    }
    if (_index == 5 && !_podeAcessarConfiguracoes) return _titles[0];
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
