import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../modules/permissoes/services/permissao_service.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/ultimos_acessos_repository.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../../modules/dfd/repositories/dfd_repository.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/fornecedores/repositories/fornecedor_repository.dart';
import '../../modules/catmed/repositories/catmed_repository.dart';
import '../../modules/renem/repositories/renem_repository.dart';
import '../../modules/sigtap/repositories/procedimento_repository.dart';
import '../../services/background_preference_service.dart';
import '../../widgets/admin_sidebar_menu.dart';
import '../../widgets/constrained_content.dart';
import '../../widgets/dashboard_kpis.dart';
import '../../widgets/painel_consolidado_cnes.dart';
import '../configuracoes/configuracoes_screen.dart';
import '../atas/atas_screen.dart';
import '../fornecedores/fornecedores_screen.dart';
import '../dfd/dfd_list_screen.dart';
import '../organograma/organograma_screen.dart';
import '../profile/atualizar_dados_screen.dart';
import '../sigtap/procedimentos_screen.dart';
import '../catmed/catmed_screen.dart';
import '../renem/renem_screen.dart';
import '../unidades/unidades_hospitalares_screen.dart';
import '../blocos_hospitalares/blocos_hospitalares_screen.dart';
import '../admin/api_usuarios_screen.dart';
import '../admin/area_administradores_screen.dart';
import '../admin/cnes_xlsx_screen.dart';
import '../admin/gabinete_unidades_screen.dart';
import '../admin/logs_auditoria_screen.dart';
import '../admin/permissoes_screen.dart';
import '../../modules/audit/services/audit_log_service.dart';
import 'duplicados_screen.dart';

/// Dados do painel expostos para as rotas do Navigator de conteúdo (dashboard/usuários atualizam).
class _ContentScope extends InheritedWidget {
  const _ContentScope({
    required this.totalUnidades,
    required this.totalUsuarios,
    required this.carregando,
    required this.childForUsuarios,
    required this.totalDfd,
    required this.totalAtas,
    required this.totalFornecedores,
    required this.totalEquipamentos,
    required this.totalMedicamentos,
    required this.totalProcedimentos,
    this.onlineCount,
    this.ultimosAcessos,
    required super.child,
  });

  final int totalUnidades;
  final int totalUsuarios;
  final bool carregando;
  final Widget childForUsuarios;
  final int totalDfd;
  final int totalAtas;
  final int totalFornecedores;
  final int totalEquipamentos;
  final int totalMedicamentos;
  final int totalProcedimentos;
  final int? onlineCount;
  final List<String>? ultimosAcessos;

  static _ContentScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ContentScope>();
    assert(scope != null, 'ContentScope not found');
    return scope!;
  }

  @override
  bool updateShouldNotify(_ContentScope old) =>
      totalUnidades != old.totalUnidades ||
      totalUsuarios != old.totalUsuarios ||
      carregando != old.carregando ||
      childForUsuarios != old.childForUsuarios ||
      totalDfd != old.totalDfd ||
      totalAtas != old.totalAtas ||
      totalFornecedores != old.totalFornecedores ||
      totalEquipamentos != old.totalEquipamentos ||
      totalMedicamentos != old.totalMedicamentos ||
      totalProcedimentos != old.totalProcedimentos ||
      onlineCount != old.onlineCount ||
      ultimosAcessos != old.ultimosAcessos;
}

/// Tela de usuários: menu próprio, filtro por categoria, sem exclusão.
/// Só a própria pessoa ou administrador pode editar.
class UsuariosScreen extends StatefulWidget {
  const UsuariosScreen({
    super.key,
    required this.usuarioLogado,
    required this.onSair,
    this.onPerfilAtualizado,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback onSair;
  final VoidCallback? onPerfilAtualizado;

  @override
  State<UsuariosScreen> createState() => _UsuariosScreenState();
}

class _UsuariosScreenState extends State<UsuariosScreen> {
  final _repository = UsuarioRepository();
  final _unidadeRepo = UnidadeHospitalarRepository();
  final _acessosRepo = UltimosAcessosRepository();
  List<UsuarioModel> _usuarios = [];
  String? _erro;
  bool _carregando = true;
  /// Tela inicial: 'dashboard'. Rotas de admin abertas pela Área de Administradores.
  String? _selectedMenuId = 'dashboard';
  /// true = usuários/duplicados/API etc. foram abertos pelo hub; Voltar retorna ao hub e o menu destaca "Área de Administradores".
  bool _abriuFuncaoPelaAreaAdmin = false;

  static const _rotasAreaAdmin = <String>{
    'usuarios',
    'duplicados',
    'gabinete-unidades',
    'permissoes',
    'logs',
    'api-usuarios',
    'cnes-xlsx',
  };

  String? get _menuSelectedIdForSidebar {
    if (_abriuFuncaoPelaAreaAdmin &&
        _selectedMenuId != null &&
        _rotasAreaAdmin.contains(_selectedMenuId)) {
      return 'admin-area';
    }
    return _selectedMenuId;
  }

  VoidCallback get _onBackDepoisDaAreaAdmin =>
      _abriuFuncaoPelaAreaAdmin ? () => _navigateTo('admin-area') : _voltarParaDashboard;
  int _totalUnidades = 0;
  int _totalDfd = 0;
  int _totalAtas = 0;
  int _totalFornecedores = 0;
  int _totalEquipamentos = 0;
  int _totalMedicamentos = 0;
  int _totalProcedimentos = 0;
  int? _onlineCount;
  List<String>? _ultimosAcessos;
  /// Menu lateral expandido (true) ou recolhido (false, só ícones).
  bool _sidebarExpanded = true;

  /// Navigator da área de conteúdo: formulários e detalhes abrem aqui (menu continua visível).
  final GlobalKey<NavigatorState> _contentNavKey = GlobalKey<NavigatorState>();

  /// Filtro por categoria (perfil_sistema). null = Todos.
  String? _filtroCategoria;
  String? _filtroUnidadeLotacao;
  String? _filtroSetorLotacao;
  bool _mostrarApenasPendentesAtivacao = false;
  final _controllerMatricula = TextEditingController();
  final _controllerNome = TextEditingController();
  final _controllerCargo = TextEditingController();

  static const _opcoesCategoria = [
    ('', 'Todos'),
    ('pendente_aprovacao', 'Pendente de aprovação'),
    ('usuario', 'Usuário'),
    ('administrador', 'Administrador'),
  ];

  bool get _ehAdmin => widget.usuarioLogado?.isAdministrador ?? false;
  String? get _meuId => widget.usuarioLogado?.id;

  String? _backgroundPath;

  @override
  void initState() {
    super.initState();
    _carregar();
    _loadBackground();
  }

  @override
  void dispose() {
    _controllerMatricula.dispose();
    _controllerNome.dispose();
    _controllerCargo.dispose();
    super.dispose();
  }

  Future<void> _loadBackground() async {
    final path = await BackgroundPreferenceService.getBackgroundPath();
    if (mounted) setState(() => _backgroundPath = path);
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final futures = <Future>[
        _repository.getUsuarios(),
        _unidadeRepo.getAll(),
        DfdRepository().getDfds(),
        AtaRepository().getAtas(),
        FornecedorRepository().getAll(),
        CatmedRepository().getCount(),
        RenemRepository().getCount(),
        ProcedimentoRepository().getCount(),
      ];
      final results = await Future.wait(futures);
      final lista = results[0] as List<UsuarioModel>;
      final unidades = results[1] as List;
      final dfds = results[2] as List;
      final atas = results[3] as List;
      final fornecedores = results[4] as List;
      final countCatmed = results[5] as int;
      final countRenem = results[6] as int;
      final countSigtap = results[7] as int;
      int? onlineCount;
      List<String>? ultimosAcessos;
      final usuarioLogado = widget.usuarioLogado;
      try {
        if (usuarioLogado?.id != null) {
          await _acessosRepo.registrarAcesso(
            usuarioId: usuarioLogado!.id!,
            nome: usuarioLogado.nome,
            email: usuarioLogado.email,
          );
        }
        onlineCount = await _acessosRepo.getOnlineCount();
        ultimosAcessos = await _acessosRepo.getUltimosAcessos(limit: 10);
        // Quem está vendo o dashboard está online: mostrar pelo menos 1.
        if (usuarioLogado != null && onlineCount < 1) {
          onlineCount = 1;
        }
      } catch (e) {
        // Tabela ultimos_acessos pode não existir: rode docs/supabase_criar_tabela_ultimos_acessos.sql
        onlineCount = usuarioLogado != null ? 1 : 0;
        ultimosAcessos = usuarioLogado != null ? [usuarioLogado.nome] : [];
      }
      if (mounted) {
        setState(() {
          _usuarios = lista;
          _totalUnidades = unidades.length;
          _totalDfd = dfds.length;
          _totalAtas = atas.length;
          _totalFornecedores = fornecedores.length;
          _totalEquipamentos = countRenem;
          _totalMedicamentos = countCatmed;
          _totalProcedimentos = countSigtap;
          _onlineCount = onlineCount;
          _ultimosAcessos = ultimosAcessos;
          _carregando = false;
        });
      }
    } catch (e, st) {
      setState(() {
        _erro = '$e\n$st';
        _carregando = false;
      });
    }
  }

  List<UsuarioModel> get _usuariosFiltrados {
    if (_filtroCategoria == null || _filtroCategoria!.isEmpty) return _usuarios;
    return _usuarios.where((u) => u.perfilSistema == _filtroCategoria).toList();
  }

  /// Valores distintos para dropdowns (unidade lotação, setor, cargo).
  List<String> get _distinctUnidadesLotacao {
    final set = <String>{};
    for (final u in _usuarios) {
      final v = u.unidadeLotacao?.trim();
      if (v != null && v.isNotEmpty) set.add(v);
    }
    final list = set.toList()..sort();
    return list;
  }

  List<String> get _distinctSetoresLotacao {
    final set = <String>{};
    for (final u in _usuarios) {
      final v = u.setorLotacao?.trim();
      if (v != null && v.isNotEmpty) set.add(v);
    }
    final list = set.toList()..sort();
    return list;
  }

  bool _usuarioPassaFiltros(UsuarioModel u) {
    if (_filtroUnidadeLotacao != null && _filtroUnidadeLotacao!.isNotEmpty) {
      if ((u.unidadeLotacao ?? '').trim() != _filtroUnidadeLotacao) return false;
    }
    if (_filtroSetorLotacao != null && _filtroSetorLotacao!.isNotEmpty) {
      if ((u.setorLotacao ?? '').trim() != _filtroSetorLotacao) return false;
    }
    final mat = _controllerMatricula.text.trim().toLowerCase();
    if (mat.isNotEmpty) {
      if (!(u.matricula ?? '').toLowerCase().contains(mat)) return false;
    }
    final nome = _controllerNome.text.trim().toLowerCase();
    if (nome.isNotEmpty) {
      if (!(u.nome).toLowerCase().contains(nome)) return false;
    }
    final cargo = _controllerCargo.text.trim().toLowerCase();
    if (cargo.isNotEmpty) {
      if (!(u.cargo ?? '').toLowerCase().contains(cargo)) return false;
    }
    return true;
  }

  /// Lista com todos os filtros (categoria, unidade, setor, matrícula, nome, cargo, pendentes).
  List<UsuarioModel> get _listaPrincipalUsuarios {
    var lista = _usuariosFiltrados;
    if (_mostrarApenasPendentesAtivacao) {
      lista = _usuarios.where((u) => u.isPendenteAprovacao).toList();
    } else {
      lista = lista.where((u) => u.perfilSistema != 'pendente_aprovacao').toList();
    }
    return lista.where(_usuarioPassaFiltros).toList();
  }

  Future<void> _aprovar(UsuarioModel u) async {
    try {
      await _repository.updateUsuario(u.copyWith(perfilSistema: 'usuario'));
      if (mounted) {
        widget.onPerfilAtualizado?.call();
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro ao aprovar: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  bool _podeEditar(UsuarioModel u) {
    if (_meuId != null && u.id == _meuId) return true;
    return _ehAdmin;
  }

  /// Navegador da área de conteúdo (mantém o menu visível). Se null, usa o root.
  NavigatorState? get _contentNavigator => _contentNavKey.currentState;

  void _abrirMeusDados() {
    final nav = _contentNavigator ?? Navigator.of(context);
    nav.push(
      MaterialPageRoute(
        builder: (context) => AtualizarDadosScreen(
          podeAcessarPainel: true,
          onIrParaPainel: () => nav.pop(),
          onSair: widget.onSair,
          onPerfilAtualizado: () {
            widget.onPerfilAtualizado?.call();
            nav.pop();
          },
        ),
      ),
    ).then((_) => setState(() {}));
  }

  void _abrirEditarOutro(UsuarioModel u) {
    if (u.id == null) return;
    final nav = _contentNavigator ?? Navigator.of(context);
    nav.push(
      MaterialPageRoute(
        builder: (context) => AtualizarDadosScreen(
          editingUserId: u.id,
          podeAcessarPainel: true,
          onIrParaPainel: () => nav.pop(),
          onSair: widget.onSair,
          onPerfilAtualizado: () {
            widget.onPerfilAtualizado?.call();
            _carregar();
          },
        ),
      ),
    ).then((_) => setState(() {}));
  }

  String _labelCategoria(String? p) {
    if (p == null || p.isEmpty) return '—';
    switch (p) {
      case 'pendente_aprovacao':
        return 'Pendente de aprovação';
      case 'usuario':
        return 'Usuário';
      case 'administrador':
        return 'Administrador';
      default:
        return p;
    }
  }

  String _routeFor(String? id) =>
      id == null || id == 'dashboard' ? '/' : '/$id';

  void _navigateTo(String id) {
    setState(() {
      _abriuFuncaoPelaAreaAdmin = false;
      _selectedMenuId = id;
      if (id == 'duplicados') _carregar();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _contentNavKey.currentState?.pushReplacementNamed(_routeFor(id));
    });
  }

  void _navigateToFromAdminHub(String id) {
    setState(() {
      _abriuFuncaoPelaAreaAdmin = true;
      _selectedMenuId = id;
      if (id == 'duplicados') _carregar();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _contentNavKey.currentState?.pushReplacementNamed(_routeFor(id));
    });
  }

  List<SidebarMenuBlock> _buildMenuBlocks() {
    return [
      SidebarMenuBlock(
        title: 'Início',
        items: [
          SidebarMenuItem(
            id: 'dashboard',
            label: 'Visão geral',
            icon: Icons.dashboard_outlined,
            onTap: () => _navigateTo('dashboard'),
          ),
        ],
      ),
      SidebarMenuBlock(
        title: 'Gestão de Pessoas',
        items: [
          SidebarMenuItem(
            id: 'organograma',
            label: 'Organograma',
            icon: Icons.account_tree,
            onTap: () => _navigateTo('organograma'),
          ),
        ],
      ),
      SidebarMenuBlock(
        title: 'Unidades e Blocos',
        items: [
          SidebarMenuItem(
            id: 'unidades',
            label: 'Unidades Hospitalares',
            icon: Icons.business,
            onTap: () => _navigateTo('unidades'),
          ),
          SidebarMenuItem(
            id: 'blocos',
            label: 'Blocos Hospitalares',
            icon: Icons.domain,
            onTap: () => _navigateTo('blocos'),
          ),
        ],
      ),
      if (_ehAdmin)
        SidebarMenuBlock(
          title: '',
          items: [
            SidebarMenuItem(
              id: 'admin-area',
              label: 'Área de Administradores',
              icon: Icons.admin_panel_settings_outlined,
              onTap: () => _navigateTo('admin-area'),
            ),
          ],
        ),
    ];
  }

  static const double kContentPadding = 24;

  void _voltarParaDashboard() => _navigateTo('dashboard');

  Route<void> _onGenerateContentRoute(RouteSettings settings) {
    final name = settings.name ?? '/';
    const mainBg = Color(0xFFF5F5F5);
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (ctx) {
        if (name == '/') {
          return Builder(
            builder: (context) {
              final scope = _ContentScope.of(context);
              return Container(
                color: mainBg,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DashboardKpis(
                        totalUnidades: scope.totalUnidades,
                        totalUsuarios: scope.totalUsuarios,
                        onlineCount: scope.onlineCount,
                        ultimosAcessos: scope.ultimosAcessos,
                        loading: scope.carregando,
                        totalDfd: scope.totalDfd,
                        totalAtas: scope.totalAtas,
                        totalFornecedores: scope.totalFornecedores,
                        totalEquipamentos: scope.totalEquipamentos,
                        totalMedicamentos: scope.totalMedicamentos,
                        totalProcedimentos: scope.totalProcedimentos,
                        onKpiTap: (routeId) {
                          if (routeId != null) _navigateTo(routeId);
                        },
                      ),
                      const SizedBox(height: 32),
                      const PainelConsolidadoCnes(),
                    ],
                  ),
                ),
              );
            },
          );
        }
        if (name == '/usuarios') return _ContentScope.of(ctx).childForUsuarios;
        final id = name.startsWith('/') ? name.substring(1) : name;
        return _buildEmbeddedContentForRoute(id);
      },
    );
  }

  Widget _buildEmbeddedContentForRoute(String id) {
    switch (id) {
      case 'organograma':
        return OrganogramaScreen(
          onAbrirMeusDados: _abrirMeusDados,
          onSair: widget.onSair,
          onBack: _voltarParaDashboard,
        );
      case 'dfd':
        return DfdListScreen(
          usuarioLogado: widget.usuarioLogado,
          onBack: _voltarParaDashboard,
        );
      case 'sigtap':
        return ProcedimentosScreen(onBack: _voltarParaDashboard);
      case 'catmed':
        return CatmedScreen(onBack: _voltarParaDashboard);
      case 'renem':
        return RenemScreen(onBack: _voltarParaDashboard);
      case 'atas':
        return AtasScreen(
          usuarioLogado: widget.usuarioLogado,
          onBack: _voltarParaDashboard,
        );
      case 'fornecedores':
        return FornecedoresScreen(onBack: _voltarParaDashboard);
      case 'unidades':
        return UnidadesHospitalaresScreen(
          usuarioLogado: widget.usuarioLogado,
          onAbrirMeusDados: _abrirMeusDados,
          onSair: widget.onSair,
          onBack: _voltarParaDashboard,
        );
      case 'admin-area':
        return AreaAdministradoresScreen(
          onBack: _voltarParaDashboard,
          onAbrirFuncao: _navigateToFromAdminHub,
        );
      case 'duplicados':
        return DuplicadosScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'gabinete-unidades':
        return GabineteUnidadesScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'permissoes':
        return PermissoesScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'logs':
        return LogsAuditoriaScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'api-usuarios':
        return ApiUsuariosScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'cnes-xlsx':
        return CnesXlsxScreen(onBack: _onBackDepoisDaAreaAdmin);
      default:
        return _buildEmbeddedContent();
    }
  }

  /// Conteúdo das telas que abrem na área principal (ao lado do menu).
  Widget _buildEmbeddedContent() {
    switch (_selectedMenuId) {
      case 'organograma':
        return OrganogramaScreen(
          onAbrirMeusDados: _abrirMeusDados,
          onSair: widget.onSair,
          onBack: _voltarParaDashboard,
        );
      case 'dfd':
        return DfdListScreen(
          usuarioLogado: widget.usuarioLogado,
          onBack: _voltarParaDashboard,
        );
      case 'sigtap':
        return ProcedimentosScreen(onBack: _voltarParaDashboard);
      case 'catmed':
        return CatmedScreen(onBack: _voltarParaDashboard);
      case 'renem':
        return RenemScreen(onBack: _voltarParaDashboard);
      case 'atas':
        return AtasScreen(
          usuarioLogado: widget.usuarioLogado,
          onBack: _voltarParaDashboard,
        );
      case 'fornecedores':
        return FornecedoresScreen(onBack: _voltarParaDashboard);
      case 'unidades':
        return UnidadesHospitalaresScreen(
          usuarioLogado: widget.usuarioLogado,
          onAbrirMeusDados: _abrirMeusDados,
          onSair: widget.onSair,
          onBack: _voltarParaDashboard,
        );
      case 'blocos':
        return BlocosHospitalaresScreen(onBack: _voltarParaDashboard);
      case 'admin-area':
        return AreaAdministradoresScreen(
          onBack: _voltarParaDashboard,
          onAbrirFuncao: _navigateToFromAdminHub,
        );
      case 'duplicados':
        return DuplicadosScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'gabinete-unidades':
        return GabineteUnidadesScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'permissoes':
        return PermissoesScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'logs':
        return LogsAuditoriaScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'api-usuarios':
        return ApiUsuariosScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'cnes-xlsx':
        return CnesXlsxScreen(onBack: _onBackDepoisDaAreaAdmin);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    const mainBg = Color(0xFFF5F5F5);
    const sidebarBg = Color(0xFFE8E8E8);
    const cardAccent = PedidoCertoTheme.primaryBlue;

    return Scaffold(
      body: Stack(
        children: [
          if (_backgroundPath != null && _backgroundPath!.isNotEmpty) ...[
            Positioned.fill(
              child: _backgroundPath!.startsWith('http')
                  ? Image.network(
                      _backgroundPath!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    )
                  : Image.asset(
                      _backgroundPath!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
            ),
            Positioned.fill(
              child: Container(
                color: Theme.of(context)
                    .colorScheme
                    .surface
                    .withValues(alpha: 0.92),
              ),
            ),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminSidebarMenu(
                selectedId: _menuSelectedIdForSidebar,
                menuBlocks: _buildMenuBlocks(),
                userName: widget.usuarioLogado?.nome ?? 'Usuário',
                userEmail: widget.usuarioLogado?.email ?? '',
                onConfiguracoesUsuario: _abrirMeusDados,
                onSair: () async {
                  PermissaoService.limparCache();
                  AuditLogService.clearUserCache();
                  await Supabase.instance.client.auth.signOut();
                  if (context.mounted) widget.onSair();
                },
                appTitle: 'Pedido Certo',
                expanded: _sidebarExpanded,
                onToggleExpand: () => setState(() => _sidebarExpanded = !_sidebarExpanded),
              ),
              Expanded(
                child: _erro != null
                    ? ConstrainedContent(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error_outline,
                                  size: 48, color: Colors.red),
                              const SizedBox(height: 16),
                              Text('Erro ao conectar',
                                  style: Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 8),
                              Expanded(
                                child: SingleChildScrollView(
                                  child: SelectableText(_erro!,
                                      style: const TextStyle(fontSize: 12)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _ContentScope(
                        totalUnidades: _totalUnidades,
                        totalUsuarios: _usuarios.length,
                        carregando: _carregando,
                        childForUsuarios: _buildUsuariosLayout(mainBg, sidebarBg, cardAccent),
                        totalDfd: _totalDfd,
                        totalAtas: _totalAtas,
                        totalFornecedores: _totalFornecedores,
                        totalEquipamentos: _totalEquipamentos,
                        totalMedicamentos: _totalMedicamentos,
                        totalProcedimentos: _totalProcedimentos,
                        onlineCount: _onlineCount,
                        ultimosAcessos: _ultimosAcessos,
                        child: Navigator(
                          key: _contentNavKey,
                          initialRoute: '/',
                          onGenerateRoute: _onGenerateContentRoute,
                        ),
                      ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildUsuariosLayout(Color mainBg, Color sidebarBg, Color cardAccent) {
    return Container(
      color: mainBg,
      child: ConstrainedContent(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kContentPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (_abriuFuncaoPelaAreaAdmin)
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      tooltip: 'Área de Administradores',
                      onPressed: () => _navigateTo('admin-area'),
                    ),
                  Expanded(
                    child: Text(
                      'Usuários do sistema',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings),
                    tooltip: 'Configurações',
                    onPressed: () async {
                      final nav = _contentNavigator ?? Navigator.of(context);
                      await nav.push(
                        MaterialPageRoute(
                          builder: (context) =>
                              ConfiguracoesScreen(
                            isAdmin: _ehAdmin,
                            onBackgroundChanged: _loadBackground,
                          ),
                        ),
                      );
                      _loadBackground();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Atualizar',
                    onPressed: _carregando ? null : _carregar,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildKpiUsuarios(context),
              const SizedBox(height: 16),
              _buildFiltrosUsuarios(context),
              const SizedBox(height: 14),
              _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _buildGridUsuarios(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpiUsuarios(BuildContext context) {
    final total = _usuarios.length;
    final admins = _usuarios.where((u) => u.isAdministrador).length;
    final usuarios = _usuarios.where((u) => u.perfilSistema == 'usuario').length;
    final pendentes = _usuarios.where((u) => u.isPendenteAprovacao).length;
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth;
        if (width < 500) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _KpiChipUsuarios(label: 'Total', valor: '$total', icon: Icons.people_outline),
              _KpiChipUsuarios(label: 'Admins', valor: '$admins', icon: Icons.admin_panel_settings_outlined),
              _KpiChipUsuarios(label: 'Usuários', valor: '$usuarios', icon: Icons.person_outline),
              _KpiChipUsuarios(label: 'Pendentes', valor: '$pendentes', icon: Icons.pending_actions),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: _KpiChipUsuarios(label: 'Total', valor: '$total', icon: Icons.people_outline)),
            const SizedBox(width: 8),
            Expanded(child: _KpiChipUsuarios(label: 'Administradores', valor: '$admins', icon: Icons.admin_panel_settings_outlined)),
            const SizedBox(width: 8),
            Expanded(child: _KpiChipUsuarios(label: 'Usuários', valor: '$usuarios', icon: Icons.person_outline)),
            const SizedBox(width: 8),
            Expanded(child: _KpiChipUsuarios(label: 'Pendentes ativação', valor: '$pendentes', icon: Icons.pending_actions)),
          ],
        );
      },
    );
  }

  Widget _buildFiltrosUsuarios(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Filtros',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                return SizedBox(
                  width: c.maxWidth,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: IntrinsicHeight(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                SizedBox(
                  width: 140,
                  child: DropdownButtonFormField<String?>(
                    value: _filtroCategoria,
                    decoration: const InputDecoration(
                      labelText: 'Categoria',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: _opcoesCategoria
                        .map((e) => DropdownMenuItem(
                              value: e.$1.isEmpty ? null : e.$1,
                              child: Text(e.$2, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _filtroCategoria = v),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String?>(
                    value: _filtroUnidadeLotacao,
                    decoration: const InputDecoration(
                      labelText: 'Unidade lotação',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos')),
                      ..._distinctUnidadesLotacao.map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: (v) => setState(() => _filtroUnidadeLotacao = v),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String?>(
                    value: _filtroSetorLotacao,
                    decoration: const InputDecoration(
                      labelText: 'Setor lotação',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos')),
                      ..._distinctSetoresLotacao.map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: (v) => setState(() => _filtroSetorLotacao = v),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 110,
                  child: TextFormField(
                    controller: _controllerMatricula,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Matrícula',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 140,
                  child: TextFormField(
                    controller: _controllerNome,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Nome',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  child: TextFormField(
                    controller: _controllerCargo,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Cargo',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 200,
                  child: CheckboxListTile(
                    value: _mostrarApenasPendentesAtivacao,
                    onChanged: (v) => setState(() => _mostrarApenasPendentesAtivacao = v ?? false),
                    title: Text(
                      'Apenas pendentes de ativação',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridUsuarios(BuildContext context) {
    final lista = _listaPrincipalUsuarios;
    if (lista.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text(
              _mostrarApenasPendentesAtivacao
                  ? 'Nenhum pendente de ativação'
                  : 'Nenhum usuário encontrado com os filtros aplicados.',
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width > 900 ? 5 : width > 640 ? 4 : width > 400 ? 3 : 2;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.45,
          padding: EdgeInsets.zero,
          children: lista.map((u) => _buildCardUsuarioGrid(context, u)).toList(),
        );
      },
    );
  }

  Widget _buildCardUsuarioGrid(BuildContext context, UsuarioModel u) {
    final podeEditar = _podeEditar(u);
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.25)),
      ),
      child: InkWell(
        onTap: podeEditar
            ? () {
                if (u.id == _meuId) {
                  _abrirMeusDados();
                } else {
                  _abrirEditarOutro(u);
                }
              }
            : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.2),
                    child: Text(
                      u.nome.isNotEmpty ? u.nome[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: PedidoCertoTheme.primaryBlue,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 0),
                      child: Text(
                        u.nome,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              if (u.email != null && u.email!.isNotEmpty)
                Text(
                  u.email!,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                        fontSize: 9,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        _labelCategoria(u.perfilSistema),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 9,
                            ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ),
                  if (u.isPendenteAprovacao && _ehAdmin) ...[
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: () => _aprovar(u),
                      icon: const Icon(Icons.check, size: 14),
                      label: const Text('Aprovar'),
                      style: FilledButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ] else if (podeEditar) ...[
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        if (u.id == _meuId) _abrirMeusDados();
                        else _abrirEditarOutro(u);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 14),
                      label: const Text('Editar'),
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiChipUsuarios extends StatelessWidget {
  const _KpiChipUsuarios({
    required this.label,
    required this.valor,
    required this.icon,
  });

  final String label;
  final String valor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: PedidoCertoTheme.primaryBlue),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: PedidoCertoTheme.labelGray,
                          fontSize: 10,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    valor,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
