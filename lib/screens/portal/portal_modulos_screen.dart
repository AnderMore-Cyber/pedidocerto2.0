import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/sistema/models/portal_modulo_manutencao_model.dart';
import '../../modules/sistema/repositories/portal_modulo_manutencao_repository.dart';
import '../../modules/sistema/portal_modulo_manutencao_texto.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../modulos_ses/gestao_pessoas_ses_screen.dart';
import '../gestao_projetos/gestao_projetos_ses_screen.dart';
import '../gestao_juridica/gestao_juridica_ses_screen.dart';
import '../fluxos/fluxo_isometrico_inicio_screen.dart';
import '../../modules/audit/services/audit_log_service.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../profile/atualizar_dados_screen.dart';
import '../usuarios/usuarios_screen.dart';
import '../admin/aprovacao_modulos_admin_screen.dart';
import 'portal_institucional_dashboard.dart';
import 'portal_qr_code_dialog.dart';
import '../../services/pwa_portal/pwa_portal_support.dart';
import '../../modules/usuarios/services/perfil_foto_storage_service.dart';
import '../../widgets/aniversariantes_mes_calendar_card.dart';

bool _podeAdministrarModuloSes(UsuarioModel? u, String moduloId) {
  if (u == null) return false;
  if (u.isAdministrador) return true;
  return u.ehAdministradorModulo(moduloId);
}

/// Após login: escolha do bloco principal (Macro Sigma-H ou módulos SES-MT).
class PortalModulosScreen extends StatefulWidget {
  const PortalModulosScreen({
    super.key,
    required this.usuarioLogado,
    required this.onSair,
    this.onPerfilAtualizado,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback onSair;
  final VoidCallback? onPerfilAtualizado;

  @override
  State<PortalModulosScreen> createState() => _PortalModulosScreenState();
}

class _PortalModulosScreenState extends State<PortalModulosScreen> {
  final _repo = UsuarioRepository();
  final _manutencaoRepo = PortalModuloManutencaoRepository();
  Map<String, PortalModuloManutencaoModel> _manutencaoPorModulo = {};
  ({int sigmaH, int projetos, int juridica, int pessoas, int fluxos})?
      _resumoSolicitacoes;
  final GlobalKey<AniversariantesMesCalendarCardState> _anivCalKey =
      GlobalKey<AniversariantesMesCalendarCardState>();
  final GlobalKey<ScaffoldState> _scaffoldPortal = GlobalKey<ScaffoldState>();
  final ScrollController _scrollDashboard = ScrollController();
  final GlobalKey _anchorsModulos = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      PwaPortalSupport.instance.startListening(() {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _carregarResumoNotificacoesAdmin();
      _carregarManutencaoPortal();
    });
  }

  @override
  void dispose() {
    _scrollDashboard.dispose();
    if (kIsWeb) {
      PwaPortalSupport.instance.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PortalModulosScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.usuarioLogado?.id != oldWidget.usuarioLogado?.id) {
      _carregarResumoNotificacoesAdmin();
      _anivCalKey.currentState?.irParaMesCorrente();
    }
  }

  bool get _ehAlgumTipoAdmin {
    final u = widget.usuarioLogado;
    if (u == null) return false;
    return u.isAdministrador ||
        u.adminModuloProjetos ||
        u.adminModuloJuridica ||
        u.adminModuloPessoas;
  }

  int _pendentesRelevantesParaBanner() {
    final u = widget.usuarioLogado;
    final r = _resumoSolicitacoes;
    if (u == null || r == null) return 0;
    if (u.isAdministrador) {
      return r.sigmaH +
          r.projetos +
          r.juridica +
          r.pessoas +
          r.fluxos;
    }
    var n = 0;
    if (u.adminModuloProjetos) n += r.projetos;
    if (u.adminModuloJuridica) n += r.juridica;
    if (u.adminModuloPessoas) n += r.pessoas;
    return n;
  }

  Future<void> _carregarManutencaoPortal() async {
    try {
      final m = await _manutencaoRepo.mapa();
      if (mounted) setState(() => _manutencaoPorModulo = m);
    } catch (_) {
      if (mounted) setState(() => _manutencaoPorModulo = {});
    }
  }

  PortalModuloManutencaoModel? _manutencaoRow(String id) =>
      _manutencaoPorModulo[id];

  bool get _ehAdminGlobal => widget.usuarioLogado?.isAdministrador == true;

  bool _moduloIndisponivel(String id) =>
      _manutencaoRow(id)?.indisponivel == true;

  void _mostrarDialogManutencao(
    BuildContext context,
    PortalModuloManutencaoModel m,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ModuloSistema.titulo(m.moduloId)),
        content: SingleChildScrollView(
          child: Text(PortalModuloManutencaoTexto.detalheCompleto(m)),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _carregarResumoNotificacoesAdmin() async {
    if (!_ehAlgumTipoAdmin) {
      if (mounted) setState(() => _resumoSolicitacoes = null);
      return;
    }
    try {
      final r = await _repo.getResumoSolicitacoesPendentesModulosSes();
      if (mounted) setState(() => _resumoSolicitacoes = r);
    } catch (_) {
      if (mounted) {
        setState(
          () => _resumoSolicitacoes = (
            sigmaH: 0,
            projetos: 0,
            juridica: 0,
            pessoas: 0,
            fluxos: 0,
          ),
        );
      }
    }
  }

  void _abrirEscolhaFilaAprovacoes(BuildContext context) {
    final u = widget.usuarioLogado;
    final r = _resumoSolicitacoes;
    if (u == null || r == null) return;

    void open(String moduloId) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (ctx) => AprovacaoModulosAdminScreen(
            moduloId: moduloId,
            usuarioLogado: u,
            onConcluido: () {
              widget.onPerfilAtualizado?.call();
              _carregarResumoNotificacoesAdmin();
            },
          ),
        ),
      );
    }

    if (u.isAdministrador) {
      final filas = <({String id, String titulo, int n})>[];
      if (r.sigmaH > 0) {
        filas.add((
          id: ModuloSistema.sigmaH,
          titulo: ModuloSistema.titulo(ModuloSistema.sigmaH),
          n: r.sigmaH,
        ));
      }
      if (r.projetos > 0) {
        filas.add((
          id: ModuloSistema.projetosSes,
          titulo: ModuloSistema.titulo(ModuloSistema.projetosSes),
          n: r.projetos,
        ));
      }
      if (r.juridica > 0) {
        filas.add((
          id: ModuloSistema.juridicaSes,
          titulo: ModuloSistema.titulo(ModuloSistema.juridicaSes),
          n: r.juridica,
        ));
      }
      if (r.pessoas > 0) {
        filas.add((
          id: ModuloSistema.pessoasSes,
          titulo: ModuloSistema.titulo(ModuloSistema.pessoasSes),
          n: r.pessoas,
        ));
      }
      if (r.fluxos > 0) {
        filas.add((
          id: ModuloSistema.fluxoIsometrico,
          titulo: ModuloSistema.titulo(ModuloSistema.fluxoIsometrico),
          n: r.fluxos,
        ));
      }
      if (filas.isEmpty) return;
      if (filas.length == 1) {
        open(filas.first.id);
        return;
      }
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Fila de aprovações',
                    style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ),
              for (final f in filas)
                ListTile(
                  leading: const Icon(Icons.pending_actions_outlined),
                  title: Text(f.titulo),
                  subtitle: Text('${f.n} pendente(s)'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    open(f.id);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      return;
    }

    if (u.adminModuloProjetos && r.projetos > 0) {
      open(ModuloSistema.projetosSes);
    } else if (u.adminModuloJuridica && r.juridica > 0) {
      open(ModuloSistema.juridicaSes);
    } else if (u.adminModuloPessoas && r.pessoas > 0) {
      open(ModuloSistema.pessoasSes);
    }
  }

  void _abrirSigma(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => UsuariosScreen(
          usuarioLogado: widget.usuarioLogado,
          onSair: widget.onSair,
          onPerfilAtualizado: widget.onPerfilAtualizado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  void _abrirAreaAdministradores(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => UsuariosScreen(
          usuarioLogado: widget.usuarioLogado,
          onSair: widget.onSair,
          onPerfilAtualizado: widget.onPerfilAtualizado,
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
              usuarioLogado: widget.usuarioLogado,
              onVoltarAoPortal: () => Navigator.of(ctx).pop(),
              onAbrirAdmin: _podeAdministrarModuloSes(
                widget.usuarioLogado,
                ModuloSistema.projetosSes,
              )
                  ? () {
                      Navigator.of(ctx).push(
                        MaterialPageRoute<void>(
                          builder: (ctx2) => AprovacaoModulosAdminScreen(
                            moduloId: ModuloSistema.projetosSes,
                            usuarioLogado: widget.usuarioLogado,
                            onConcluido: () {
                              widget.onPerfilAtualizado?.call();
                              _carregarResumoNotificacoesAdmin();
                            },
                          ),
                        ),
                      );
                    }
                  : null,
            ),
          ),
        )
        .then((_) => widget.onPerfilAtualizado?.call());
  }

  void _abrirJuridica(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => GestaoJuridicaSesScreen(
          usuarioLogado: widget.usuarioLogado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            widget.usuarioLogado,
            ModuloSistema.juridicaSes,
          )
              ? () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (ctx2) => AprovacaoModulosAdminScreen(
                        moduloId: ModuloSistema.juridicaSes,
                        usuarioLogado: widget.usuarioLogado,
                        onConcluido: () {
                          widget.onPerfilAtualizado?.call();
                          _carregarResumoNotificacoesAdmin();
                        },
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
          usuarioLogado: widget.usuarioLogado,
          onLogout: widget.onSair,
          onVoltarAoPortal: () => Navigator.of(context).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            widget.usuarioLogado,
            ModuloSistema.pessoasSes,
          )
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (ctx) => AprovacaoModulosAdminScreen(
                        moduloId: ModuloSistema.pessoasSes,
                        usuarioLogado: widget.usuarioLogado,
                        onConcluido: () {
                          widget.onPerfilAtualizado?.call();
                          _carregarResumoNotificacoesAdmin();
                        },
                      ),
                    ),
                  );
                }
              : null,
        ),
      ),
    );
  }

  Future<void> _onTapModulo(BuildContext context, String id) async {
    final u = widget.usuarioLogado;
    if (u == null || u.id == null) {
      _snack(context, 'Sessão inválida. Entre novamente.');
      return;
    }

    if (!ModuloSistema.modulosSolicitaveisCadastro.contains(id)) return;

    if (!_ehAdminGlobal && _moduloIndisponivel(id)) {
      final m = _manutencaoRow(id);
      if (m != null && context.mounted) {
        _mostrarDialogManutencao(context, m);
      }
      return;
    }

    if (u.temAcessoModulo(id)) {
      if (id == ModuloSistema.sigmaH) {
        _abrirSigma(context);
        return;
      }
      if (id == ModuloSistema.fluxoIsometrico) {
        if (!context.mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (ctx) => FluxoIsometricoInicioScreen(
              usuarioLogado: u,
              onAbrirMeusDados: () {
                Navigator.of(ctx).pop();
                _abrirMeusDados(context);
              },
              onSair: widget.onSair,
            ),
          ),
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
      return;
    }

    if (u.modulosSolicitados.contains(id)) {
      _snack(
        context,
        'Sua solicitação para «${ModuloSistema.titulo(id)}» já está em análise.',
      );
      return;
    }

    final textoSolicitacao = id == ModuloSistema.sigmaH
        ? 'Deseja solicitar acesso ao ${ModuloSistema.titulo(id)}? '
            'Um administrador global verá o pedido na fila de aprovações.'
        : 'Deseja solicitar acesso a ${ModuloSistema.titulo(id)}? '
            'Os administradores do módulo verão o pedido na fila de aprovações.';

    final aceita = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ModuloSistema.titulo(id)),
        content: Text(textoSolicitacao),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Solicitar'),
          ),
        ],
      ),
    );
    if (aceita != true || !context.mounted) return;

    try {
      final antes = await _repo.getUsuarioById(u.id!);
      if (antes == null) throw Exception('Perfil não encontrado.');
      final depois = await _repo.solicitarAcessoModuloSes(
        usuario: antes,
        moduloId: id,
      );
      try {
        await AuditLogService.logUpdate(
          entityName: 'usuarios',
          entityId: u.id,
          oldValue: antes.toJson(),
          newValue: depois.toJson(),
        );
      } catch (_) {}
      widget.onPerfilAtualizado?.call();
      await _carregarResumoNotificacoesAdmin();
      if (!context.mounted) return;
      _snack(
        context,
        'Solicitação registrada. Um administrador pode aprová-la em Permissões ou na fila do módulo.',
      );
    } catch (e) {
      if (context.mounted) {
        _snack(context, 'Não foi possível registrar: $e');
      }
    }
  }

  void _scrollParaModulos() {
    final ctx = _anchorsModulos.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        alignment: 0.12,
      );
    }
  }

  void _topoPortal() {
    if (_scrollDashboard.hasClients) {
      _scrollDashboard.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _onRefreshPortal() async {
    final cal = _anivCalKey.currentState;
    await Future.wait<void>([
      _carregarResumoNotificacoesAdmin(),
      _carregarManutencaoPortal(),
      if (cal != null) cal.recarregar(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.usuarioLogado;
    final nome = u?.nome ?? 'Usuário';
    final hoje = DateTime.now().toLocal();
    final dataHoje =
        DateFormat("EEEE, d 'de' MMMM 'de' y", 'pt_BR').format(hoje);
    final fotoPublicLogado = () {
      final p = u?.fotoPerfilPath?.trim();
      if (p == null || p.isEmpty) return null;
      return PerfilFotoStorageService().getPublicUrl(p);
    }();

    final dataTitulo = dataHoje[0].toUpperCase() + dataHoje.substring(1);
    final pendentesBanner = _pendentesRelevantesParaBanner();

    final perfilCargo = u?.isAdministrador == true
        ? 'Administrador Global'
        : (((u?.adminModuloProjetos == true) ||
                (u?.adminModuloJuridica == true) ||
                (u?.adminModuloPessoas == true))
            ? 'Administrador de módulo'
            : 'Servidor(a) SES-MT');

    final mensHero = u?.isAdministrador == true
        ? 'Seja bem-vindo ao Portal Institucional. Seu perfil de administrador global está ativo e todos os '
            'módulos estão liberados para o seu acesso nesta sessão.'
        : 'Seja bem-vindo ao Portal Institucional. Aqui você pode acessar os sistemas conforme o seu perfil '
            'e solicitar novos módulos quando disponíveis.';

    final anivCard = AniversariantesMesCalendarCard(
      key: _anivCalKey,
      carregarAniversariantes: (ref) =>
          _repo.getAniversariantesDoMes(referencia: ref),
      usuarioLogado: u,
    );

    final wideSidebar = MediaQuery.sizeOf(context).width >= 1000;

    void fecharDrawer() {
      final s = _scaffoldPortal.currentState;
      if (s?.isDrawerOpen == true) s!.closeDrawer();
    }

    void onVerSolicitacoes() {
      if (!_ehAlgumTipoAdmin) {
        fecharDrawer();
        _abrirMeusDados(context);
        return;
      }
      if (pendentesBanner <= 0) {
        _snack(context, 'Não há solicitações pendentes na sua fila no momento.');
        return;
      }
      fecharDrawer();
      _abrirEscolhaFilaAprovacoes(context);
    }

    Widget colunaDestaques() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Destaques & avisos',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: PortalInstitucionalTheme.textPrimary,
                  letterSpacing: -0.25,
                ),
          ),
          const SizedBox(height: 10),
          Material(
            color: Colors.white,
            elevation: 0,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200.withValues(alpha: 0.9)),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: anivCard,
              ),
            ),
          ),
        ],
      );
    }

    List<Widget> secaoGradeModulos({
      required double gridUsableInner,
      required double horizontalPad,
    }) {
      const gap = 16.0;
      final doisCol = gridUsableInner >= 560;
      final tileW =
          doisCol ? (gridUsableInner - gap) / 2 : gridUsableInner;

      final blocos = <Widget>[];

      void pushModulo(String id) {
        final liberado = u?.temAcessoModulo(id) ?? false;
        final ribbon =
            liberado && id == ModuloSistema.juridicaSes ? 'ACESSO FREQUENTE' : null;

        final tituloExibir = id == ModuloSistema.fluxoIsometrico
            ? 'Fluxo Isométrico'
            : portalTituloModuloPainel(id);

        final man = _manutencaoRow(id);
        final indisp = man?.indisponivel == true;
        final modo = !_ehAdminGlobal && indisp
            ? PortalModuloCardManutencao.bloqueadoUsuario
            : (_ehAdminGlobal && indisp
                ? PortalModuloCardManutencao.adminComAviso
                : PortalModuloCardManutencao.nenhum);
        final textoManut = indisp && man != null
            ? PortalModuloManutencaoTexto.linhaResumoCard(man)
            : null;

        blocos.add(
          SizedBox(
            width: tileW,
            child: PortalDashboardModuloCard(
              titulo: tituloExibir,
              descricao: portalCopiaSubtituloModulo(id),
              icon: ModuloSistema.icone(id),
              corAcento: portalCorAcentoModulo(id),
              ribbonLabel: ribbon,
              modoManutencaoPortal: modo,
              textoManutencao: textoManut,
              onTap: () {
                fecharDrawer();
                if (!_ehAdminGlobal && indisp && man != null) {
                  _mostrarDialogManutencao(context, man);
                  return;
                }
                _onTapModulo(context, id);
              },
            ),
          ),
        );
      }

      pushModulo(ModuloSistema.juridicaSes);
      if (u?.isAdministrador ?? false) {
        blocos.add(
          SizedBox(
            width: tileW,
            child: PortalAdministracaoTile(
              onTap: () {
                fecharDrawer();
                _abrirAreaAdministradores(context);
              },
            ),
          ),
        );
      }
      pushModulo(ModuloSistema.sigmaH);
      pushModulo(ModuloSistema.projetosSes);
      pushModulo(ModuloSistema.pessoasSes);
      pushModulo(ModuloSistema.fluxoIsometrico);

      return [
        Padding(
          padding: EdgeInsets.fromLTRB(horizontalPad, 22, horizontalPad, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Módulos disponíveis',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.35,
                      color: PortalInstitucionalTheme.textPrimary,
                      fontSize: 22,
                    ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  fecharDrawer();
                  _scrollParaModulos();
                },
                icon: Icon(
                  Icons.explore_outlined,
                  size: 18,
                  color: PortalInstitucionalTheme.accentBlue.withValues(alpha: 0.95),
                ),
                label: Text(
                  'Explorar todos →',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: PortalInstitucionalTheme.accentBlue.withValues(alpha: 0.95),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          key: _anchorsModulos,
          padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 0),
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            alignment: WrapAlignment.start,
            children: blocos,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(horizontalPad, 32, horizontalPad, 42),
          child: Align(
            alignment: Alignment.center,
            child: Text(
              'Portal Institucional · SES-MT',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade500,
                    letterSpacing: 0.85,
                  ),
            ),
          ),
        ),
      ];
    }

    final areaConteudo = ColoredBox(
      color: PortalInstitucionalTheme.pageBg,
      child: LayoutBuilder(
        builder: (context, bx) {
          final inner = bx.maxWidth;
          final splitDestaque = inner >= 1024;
          const lateralW = 316.0;
          final padOuter = inner >= 600 ? 24.0 : 12.0;
          final gridUsableInner =
              splitDestaque ? (inner - padOuter * 2 - 24 - lateralW) : (inner - padOuter * 2);

          return RefreshIndicator(
            onRefresh: _onRefreshPortal,
            displacement: 40,
            child: SingleChildScrollView(
              controller: _scrollDashboard,
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PortalInstitucionalTopBar(
                    dataTitulo: dataTitulo,
                    layoutEstreito: !wideSidebar,
                    onQr: wideSidebar ? () => showPortalQrCodeDialog(context) : null,
                    onAbrirMenu: wideSidebar
                        ? null
                        : () => _scaffoldPortal.currentState?.openDrawer(),
                  ),
                  PortalHeroBanner(
                    dense: inner < 560,
                    primeiroNome: portalPrimeiroNome(nome),
                    mensagemPerfil: mensHero,
                    totalSolicitacoes: pendentesBanner,
                    onVerSolicitacoes: onVerSolicitacoes,
                  ),
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: padOuter, vertical: 2),
                    child: splitDestaque
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: secaoGradeModulos(
                                    gridUsableInner: gridUsableInner.clamp(
                                        260, double.infinity),
                                    horizontalPad: 0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 24),
                              SizedBox(
                                width: lateralW,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 24),
                                  child: colunaDestaques(),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...secaoGradeModulos(
                                gridUsableInner: gridUsableInner,
                                horizontalPad: 0,
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: colunaDestaques(),
                              ),
                              const SizedBox(height: 28),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    return PortalInstitucionalShell(
      narrow: !wideSidebar,
      scaffoldKey: _scaffoldPortal,
      sidebar: PortalSidebarContent(
        nome: nome,
        subtituloPerfil: perfilCargo,
        onInicio: () {
          fecharDrawer();
          _topoPortal();
        },
        onMeusAcessos: () {
          fecharDrawer();
          _abrirMeusDados(context);
        },
        fotoPublicUrl: fotoPublicLogado,
        onSair: widget.onSair,
      ),
      child: wideSidebar ? areaConteudo : SafeArea(child: areaConteudo),
    );
  }

  Future<void> _abrirMeusDados(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => AtualizarDadosScreen(
          podeAcessarPainel: true,
          onIrParaPainel: () => Navigator.of(ctx).pop(),
          onSair: widget.onSair,
          onPerfilAtualizado: widget.onPerfilAtualizado,
        ),
      ),
    );
    if (kIsWeb && mounted) {
      PwaPortalSupport.instance.startListening(() {
        if (mounted) setState(() {});
      });
    }
    await _carregarResumoNotificacoesAdmin();
  }
}
