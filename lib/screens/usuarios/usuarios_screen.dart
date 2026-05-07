import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../modules/permissoes/services/permissao_service.dart';
import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/ultimos_acessos_repository.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../../modules/unidades_lotacao/repositories/gabinete_gestao_hospitalar_repository.dart';
import '../../modules/dfd/repositories/dfd_repository.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/atas/repositories/ordem_fornecimento_repository.dart';
import '../../modules/fornecedores/repositories/fornecedor_repository.dart';
import '../../modules/catmed/repositories/catmed_repository.dart';
import '../../modules/renem/repositories/renem_repository.dart';
import '../../modules/sigtap/repositories/procedimento_repository.dart';
import '../../services/background_preference_service.dart';
import '../../services/web_push_logout_cleanup.dart';
import '../../widgets/aprovar_usuario_cadastro_dialog.dart';
import '../../widgets/admin_sidebar_menu.dart';
import '../../widgets/macro_sigma_overview_background.dart';
import '../../widgets/constrained_content.dart';
import '../../widgets/dashboard_kpis.dart';
import '../../widgets/painel_consolidado_cnes.dart';
import '../configuracoes/configuracoes_screen.dart';
import '../atas/atas_screen.dart';
import '../atas/logistica_of_estoque_hub_screen.dart';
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
import '../admin/admin_modulos_manutencao_screen.dart';
import '../admin/admin_mensagem_global_screen.dart';
import '../admin/aprovacao_modulos_hub_screen.dart';
import '../admin/area_administradores_screen.dart';
import '../admin/cnes_xlsx_screen.dart';
import '../admin/gabinete_unidades_screen.dart';
import '../admin/logs_auditoria_screen.dart';
import '../admin/admin_sessao_diag_rls_screen.dart';
import '../admin/permissoes_screen.dart';
import '../../modules/audit/services/audit_log_service.dart';
import '../../modules/unidade_patrimonio/repositories/unidade_patrimonio_equipamento_repository.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../unidades/patrimonio_consolidado_screen.dart';
import '../unidades/custo_unidade/painel_sgs_consolidado_screen.dart';
import '../unidades/custo_unidade/painel_tatico_consolidado_screen.dart';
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
    required this.totalOrdensFornecimento,
    required this.totalFornecedores,
    required this.totalEquipamentos,
    required this.totalMedicamentos,
    required this.totalProcedimentos,
    this.onlineCount,
    this.onlineTopNomes,
    required this.totalPatrimonio,
    this.totalPatrimonioEmGalpoes = 0,
    this.totalPatrimonioTransferencia = 0,
    required super.child,
  });

  final int totalUnidades;
  final int totalUsuarios;
  final bool carregando;
  final Widget childForUsuarios;
  final int totalDfd;
  final int totalAtas;
  final int totalOrdensFornecimento;
  final int totalFornecedores;
  final int totalEquipamentos;
  final int totalMedicamentos;
  final int totalProcedimentos;
  final int totalPatrimonio;
  final int totalPatrimonioEmGalpoes;
  final int totalPatrimonioTransferencia;
  final int? onlineCount;
  final List<String>? onlineTopNomes;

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
      totalOrdensFornecimento != old.totalOrdensFornecimento ||
      totalFornecedores != old.totalFornecedores ||
      totalEquipamentos != old.totalEquipamentos ||
      totalMedicamentos != old.totalMedicamentos ||
      totalProcedimentos != old.totalProcedimentos ||
      totalPatrimonio != old.totalPatrimonio ||
      totalPatrimonioEmGalpoes != old.totalPatrimonioEmGalpoes ||
      totalPatrimonioTransferencia != old.totalPatrimonioTransferencia ||
      onlineCount != old.onlineCount ||
      onlineTopNomes != old.onlineTopNomes;
}

/// Tela de usuários: menu próprio, filtro por categoria, sem exclusão.
/// Só a própria pessoa ou administrador pode editar.
class UsuariosScreen extends StatefulWidget {
  const UsuariosScreen({
    super.key,
    required this.usuarioLogado,
    required this.onSair,
    this.onPerfilAtualizado,
    this.onVoltarAoPortal,
    this.initialContentMenuId,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback onSair;
  final VoidCallback? onPerfilAtualizado;

  /// Quando definido, o menu exibe atalho para o portal de módulos SES-MT.
  final VoidCallback? onVoltarAoPortal;

  /// Abre direto uma rota interna (ex.: `admin-area` ao vir do portal).
  final String? initialContentMenuId;

  @override
  State<UsuariosScreen> createState() => _UsuariosScreenState();
}

class _UsuariosScreenState extends State<UsuariosScreen> {
  final _repository = UsuarioRepository();
  final _unidadeRepo = UnidadeHospitalarRepository();
  final _gabineteGestaoRepo = GabineteGestaoHospitalarRepository();
  final _acessosRepo = UltimosAcessosRepository();
  final _patrimonioRepo = UnidadePatrimonioEquipamentoRepository();
  List<UsuarioModel> _usuarios = [];
  String? _erro;
  bool _carregando = true;
  bool _primeiraCargaConcluida = false;
  /// Tela inicial: 'dashboard'. Gestão de usuários: hub admin ou KPI (admin).
  String? _selectedMenuId = 'dashboard';
  /// true = função admin (exceto o hub) aberta pelo hub; Voltar retorna ao hub.
  bool _abriuFuncaoPelaAreaAdmin = false;

  static const _rotasAreaAdmin = <String>{
    'usuarios',
    'diag-admin-rls-jwt',
    'mensagem-global',
    'modulos-manutencao',
    'aprova-modulos-ses',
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

  /// Hub e telas filhas são administração geral do sistema — sem menu do módulo Sigma-H.
  bool get _ocultarNavegacaoSigmaH {
    final id = _selectedMenuId;
    if (id == 'admin-area') return true;
    if (_abriuFuncaoPelaAreaAdmin &&
        id != null &&
        _rotasAreaAdmin.contains(id)) {
      return true;
    }
    return false;
  }

  VoidCallback get _onBackDepoisDaAreaAdmin =>
      _abriuFuncaoPelaAreaAdmin ? () => _navigateTo('admin-area') : _voltarParaDashboard;
  int _totalUnidades = 0;
  int _totalDfd = 0;
  int _totalAtas = 0;
  int _totalOrdensFornecimento = 0;
  int _totalFornecedores = 0;
  int _totalEquipamentos = 0;
  int _totalMedicamentos = 0;
  int _totalProcedimentos = 0;
  int? _onlineCount;
  List<String>? _onlineTopNomes;
  int _totalPatrimonio = 0;
  int _totalPatrimonioEmGalpoes = 0;
  int _totalPatrimonioTransferencia = 0;
  Set<String> _usuariosOnlineIds = <String>{};
  Map<String, DateTime> _ultimoAcessoPorUsuarioId = <String, DateTime>{};
  bool _destacarStatusOnline = false;
  /// Menu lateral expandido (true) ou recolhido (false, só ícones).
  bool _sidebarExpanded = true;

  /// Navigator da área de conteúdo: formulários e detalhes abrem aqui (menu continua visível).
  final GlobalKey<NavigatorState> _contentNavKey = GlobalKey<NavigatorState>();

  /// Filtro por categoria (perfil_sistema). null = Todos.
  String? _filtroCategoria;
  String? _filtroUnidadeLotacao;
  String? _filtroSetorLotacao;
  bool _mostrarApenasPendentesAtivacao = false;
  final Set<String> _usuariosLiberandoModulos = <String>{};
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

  /// Admin global ou admin de módulo SES: menu ⋮ em outro usuário (sync Auth, editar cadastro, módulos).
  bool get _podeMenuGestaoUsuarioAlheio {
    final u = widget.usuarioLogado;
    if (u == null) return false;
    if (u.isAdministrador) return true;
    return u.adminModuloProjetos ||
        u.adminModuloJuridica ||
        u.adminModuloPessoas;
  }

  String? _backgroundPath;
  Timer? _timerAcessosDashboard;
  Timer? _timerTotaisDashboard;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialContentMenuId?.trim();
    if (initial != null && initial.isNotEmpty && initial != 'dashboard') {
      _selectedMenuId = initial;
      if (initial != 'admin-area' && _rotasAreaAdmin.contains(initial)) {
        _abriuFuncaoPelaAreaAdmin = true;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final nav = _contentNavKey.currentState;
        if (nav == null) return;
        final path = _routeFor(initial);
        nav.pushReplacementNamed(path);
      });
    }
    _carregar(exibirLoading: true);
    _loadBackground();
    _iniciarAtualizacaoDashboardTempoReal();
  }

  @override
  void dispose() {
    _timerAcessosDashboard?.cancel();
    _timerTotaisDashboard?.cancel();
    _controllerMatricula.dispose();
    _controllerNome.dispose();
    _controllerCargo.dispose();
    super.dispose();
  }

  void _iniciarAtualizacaoDashboardTempoReal() {
    _timerAcessosDashboard?.cancel();
    _timerTotaisDashboard?.cancel();
    // Online e últimos acessos em atualização contínua.
    _timerAcessosDashboard =
        Timer.periodic(const Duration(seconds: 8), (_) => _atualizarAcessosKpi());
    // Totais reais das bases atualizados periodicamente.
    _timerTotaisDashboard =
        Timer.periodic(const Duration(seconds: 45), (_) => _atualizarTotaisKpi());
  }

  Future<void> _atualizarAcessosKpi() async {
    if (!mounted) return;
    try {
      final usuarioLogado = widget.usuarioLogado;
      final online = await _acessosRepo.getOnlineCount();
      final onlineTop = await _acessosRepo.getUsuariosOnlineTop(limit: 10);
      final onlineIds = await _acessosRepo.getUsuariosOnlineIds();
      final ultimoAcessoPorUsuario = await _acessosRepo.getUltimoAcessoPorUsuario();
      final onlineAjustado =
          (usuarioLogado != null && online < 1) ? 1 : online;
      if (usuarioLogado?.id != null) {
        onlineIds.add(usuarioLogado!.id!);
      }
      if (!mounted) return;
      setState(() {
        _onlineCount = onlineAjustado;
        _onlineTopNomes = onlineTop;
        _usuariosOnlineIds = onlineIds;
        _ultimoAcessoPorUsuarioId = ultimoAcessoPorUsuario;
      });
    } catch (_) {
      // Falha silenciosa: evita ruído visual quando tabela de acessos não existir.
    }
  }

  Future<void> _atualizarTotaisKpi() async {
    if (!mounted) return;
    try {
      final futures = <Future>[
        _repository.getUsuarios(),
        _unidadeRepo.getAll(),
        _gabineteGestaoRepo.getUnidadeIds(),
        DfdRepository().getDfds(),
        AtaRepository().getAtas(),
        FornecedorRepository().getAll(),
        CatmedRepository().getCount(),
        RenemRepository().getCount(),
        ProcedimentoRepository().getCount(),
        _patrimonioRepo.getCount(),
        _patrimonioRepo.countComGalpao(),
      ];
      final results = await Future.wait(futures);
      if (!mounted) return;
      final unidades = results[1] as List;
      final unidadeIdsGestao = (results[2] as List<String>).toSet();
      final totalUnidadesGestao = unidades
          .where((u) => unidadeIdsGestao.contains((u.id ?? '').toString()))
          .length;
      final mapSiglaCnes = _mapSiglaParaCnes(unidades);
      final countPatrimonioTransferencia = await _patrimonioRepo
          .countPatrimonioEmTransferenciaUnidade(mapSiglaCnes);
      var totalOrdensFornecimento = 0;
      try {
        totalOrdensFornecimento =
            await OrdemFornecimentoRepository().countOrdensTotal();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _usuarios = results[0] as List<UsuarioModel>;
        _totalUnidades = totalUnidadesGestao;
        _totalDfd = (results[3] as List).length;
        _totalAtas = (results[4] as List).length;
        _totalOrdensFornecimento = totalOrdensFornecimento;
        _totalFornecedores = (results[5] as List).length;
        _totalMedicamentos = results[6] as int;
        _totalEquipamentos = results[7] as int;
        _totalProcedimentos = results[8] as int;
        _totalPatrimonio = results[9] as int;
        _totalPatrimonioEmGalpoes = results[10] as int;
        _totalPatrimonioTransferencia = countPatrimonioTransferencia;
      });
    } catch (_) {
      // Falha silenciosa para não interromper a navegação do usuário.
    }
  }

  Future<void> _loadBackground() async {
    final path = await BackgroundPreferenceService.getBackgroundPath();
    if (mounted) setState(() => _backgroundPath = path);
  }

  /// SIGLA (minúscula) → CNES para cruzar localização com destino no patrimônio.
  Map<String, String> _mapSiglaParaCnes(List<dynamic> unidades) {
    final m = <String, String>{};
    for (final u in unidades) {
      final uh = u as UnidadeHospitalarModel;
      final s = uh.sigla?.trim().toLowerCase();
      final c = uh.cnes?.trim();
      if (s != null && s.isNotEmpty && c != null && c.isNotEmpty) {
        m[s] = c;
      }
    }
    return m;
  }

  Future<void> _carregar({bool exibirLoading = false}) async {
    if (mounted) {
      setState(() {
        if (exibirLoading || !_primeiraCargaConcluida) {
          _carregando = true;
        }
        _erro = null;
      });
    }
    try {
      final futures = <Future>[
        _repository.getUsuarios(),
        _unidadeRepo.getAll(),
        _gabineteGestaoRepo.getUnidadeIds(),
        DfdRepository().getDfds(),
        AtaRepository().getAtas(),
        FornecedorRepository().getAll(),
        CatmedRepository().getCount(),
        RenemRepository().getCount(),
        ProcedimentoRepository().getCount(),
        _patrimonioRepo.getCount(),
        _patrimonioRepo.countComGalpao(),
      ];
      final results = await Future.wait(futures);
      final lista = results[0] as List<UsuarioModel>;
      final unidades = results[1] as List;
      final unidadeIdsGestao = (results[2] as List<String>).toSet();
      final dfds = results[3] as List;
      final atas = results[4] as List;
      final fornecedores = results[5] as List;
      final countCatmed = results[6] as int;
      final countRenem = results[7] as int;
      final countSigtap = results[8] as int;
      final countPatrimonio = results[9] as int;
      final countPatrimonioGalpao = results[10] as int;
      final mapSiglaCnes = _mapSiglaParaCnes(unidades);
      final countPatrimonioTransferencia = await _patrimonioRepo
          .countPatrimonioEmTransferenciaUnidade(mapSiglaCnes);
      final totalUnidadesGestao = unidades
          .where((u) => unidadeIdsGestao.contains((u.id ?? '').toString()))
          .length;
      int? onlineCount;
      List<String>? onlineTopNomes;
      Set<String> onlineIds = <String>{};
      Map<String, DateTime> ultimoAcessoPorUsuario = <String, DateTime>{};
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
        onlineTopNomes = await _acessosRepo.getUsuariosOnlineTop(limit: 10);
        onlineIds = await _acessosRepo.getUsuariosOnlineIds();
        ultimoAcessoPorUsuario = await _acessosRepo.getUltimoAcessoPorUsuario();
        // Quem está vendo o dashboard está online: mostrar pelo menos 1.
        if (usuarioLogado != null && onlineCount < 1) {
          onlineCount = 1;
        }
        if (usuarioLogado?.id != null) {
          onlineIds.add(usuarioLogado!.id!);
        }
      } catch (e) {
        // Tabela ultimos_acessos pode não existir: rode docs/supabase_criar_tabela_ultimos_acessos.sql
        onlineCount = usuarioLogado != null ? 1 : 0;
        onlineTopNomes = usuarioLogado != null ? [usuarioLogado.nome] : [];
        if (usuarioLogado?.id != null) onlineIds.add(usuarioLogado!.id!);
      }
      var totalOrdensFornecimento = 0;
      try {
        totalOrdensFornecimento =
            await OrdemFornecimentoRepository().countOrdensTotal();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _usuarios = lista;
          _totalUnidades = totalUnidadesGestao;
          _totalDfd = dfds.length;
          _totalAtas = atas.length;
          _totalOrdensFornecimento = totalOrdensFornecimento;
          _totalFornecedores = fornecedores.length;
          _totalEquipamentos = countRenem;
          _totalMedicamentos = countCatmed;
          _totalProcedimentos = countSigtap;
          _totalPatrimonio = countPatrimonio;
          _totalPatrimonioEmGalpoes = countPatrimonioGalpao;
          _totalPatrimonioTransferencia = countPatrimonioTransferencia;
          _onlineCount = onlineCount;
          _onlineTopNomes = onlineTopNomes;
          _usuariosOnlineIds = onlineIds;
          _ultimoAcessoPorUsuarioId = ultimoAcessoPorUsuario;
          _carregando = false;
          _primeiraCargaConcluida = true;
        });
      }
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _erro = '$e\n$st';
          _carregando = false;
          _primeiraCargaConcluida = true;
        });
      }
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
  /// Sempre em **ordem de cadastro** (mais antigo primeiro), alinhada à fila de aprovação.
  List<UsuarioModel> get _listaPrincipalUsuarios {
    var lista = _usuariosFiltrados;
    if (_mostrarApenasPendentesAtivacao) {
      lista = _usuarios.where((u) => u.isPendenteAprovacao).toList();
    } else {
      lista = lista.where((u) => u.perfilSistema != 'pendente_aprovacao').toList();
    }
    final out = lista.where(_usuarioPassaFiltros).toList()
      ..sort(_compararOrdemCadastro);
    return out;
  }

  static int _compararOrdemCadastro(UsuarioModel a, UsuarioModel b) {
    final ca = a.criadoEm;
    final cb = b.criadoEm;
    if (ca == null && cb == null) return a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
    if (ca == null) return 1;
    if (cb == null) return -1;
    final c = ca.compareTo(cb);
    if (c != 0) return c;
    return a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
  }

  Future<void> _aprovar(UsuarioModel u) async {
    if (u.id == null || u.id!.isEmpty) return;
    final modulos = await mostrarDialogAprovarUsuarioCadastroModulos(
      context,
      nomeUsuario: u.nome,
      modulosSolicitados: u.modulosSolicitados,
    );
    if (modulos == null || !mounted) return;
    try {
      await _repository.aprovarCadastroPendenteComModulos(
        u,
        modulosIds: modulos,
      );
      if (mounted) {
        if (modulos.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Cadastro aprovado sem módulos do portal. Pode liberar depois em «Liberar acesso a módulo».',
              ),
            ),
          );
        }
        widget.onPerfilAtualizado?.call();
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao aprovar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _confirmarDesativarAcesso(UsuarioModel u) async {
    final id = u.id;
    if (id == null || id.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Desativar acesso'),
        content: Text(
          '«${u.nome}» não poderá mais entrar no sistema até que um administrador reative o acesso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desativar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repository.definirSituacaoAcesso(id: id, ativo: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Acesso desativado: ${u.nome}')),
        );
        widget.onPerfilAtualizado?.call();
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao desativar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _confirmarReativarAcesso(UsuarioModel u) async {
    final id = u.id;
    if (id == null || id.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reativar acesso'),
        content: Text(
          '«${u.nome}» voltará a poder entrar no sistema com a senha atual.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reativar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repository.definirSituacaoAcesso(id: id, ativo: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Acesso reativado: ${u.nome}')),
        );
        widget.onPerfilAtualizado?.call();
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao reativar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _liberarAcessoModuloDireto(UsuarioModel u) async {
    final id = u.id;
    if (id == null || id.isEmpty || !_ehAdmin) return;
    final modulosSemAcesso = ModuloSistema.todosModulosPortal
        .where((moduloId) => !u.temAcessoModulo(moduloId))
        .toList();
    if (modulosSemAcesso.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${u.nome} já tem acesso a todos os módulos.')),
      );
      return;
    }

    final moduloIdSelecionado = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Liberar acesso para ${u.nome}'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Selecione o módulo para liberação imediata (sem solicitação prévia do usuário).',
              ),
              const SizedBox(height: 12),
              ...modulosSemAcesso.map(
                (moduloId) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(ModuloSistema.icone(moduloId)),
                  title: Text(ModuloSistema.titulo(moduloId)),
                  subtitle: Text(
                    u.modulosSolicitados.contains(moduloId)
                        ? 'Solicitação pendente'
                        : 'Sem solicitação pendente',
                  ),
                  onTap: () => Navigator.of(ctx).pop(moduloId),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );

    if (moduloIdSelecionado == null || !mounted) return;
    setState(() => _usuariosLiberandoModulos.add(id));
    try {
      await _repository.aprovarAcessoModulo(
        usuario: u,
        moduloId: moduloIdSelecionado,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Acesso liberado para ${u.nome} em ${ModuloSistema.titulo(moduloIdSelecionado)}.',
            ),
          ),
        );
        widget.onPerfilAtualizado?.call();
        await _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao liberar acesso: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _usuariosLiberandoModulos.remove(id));
      }
    }
  }

  Future<void> _abrirEdicaoCadastroOutroUsuario(UsuarioModel u) async {
    final id = u.id?.trim();
    if (id == null || id.isEmpty) return;
    final nav = _contentNavigator ?? Navigator.of(context);
    await nav.push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => AtualizarDadosScreen(
          podeAcessarPainel: true,
          editingUserId: id,
          onIrParaPainel: () => Navigator.of(ctx).pop(),
          onSair: widget.onSair,
          onPerfilAtualizado: () {
            widget.onPerfilAtualizado?.call();
            Navigator.of(ctx).pop();
          },
        ),
      ),
    );
    if (mounted) await _carregar();
  }

  Future<void> _sincronizarEmailAuthComCadastro(UsuarioModel u) async {
    final id = u.id?.trim();
    final email = (u.email ?? '').trim();
    if (id == null || id.isEmpty) return;
    if (email.isEmpty || !email.contains('@')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'O cadastro não tem e-mail válido. Edite o usuário e informe o e-mail antes.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sincronizar e-mail no login'),
        content: Text(
          'Atualizar Authentication para usar o mesmo e-mail do cadastro?\n\n'
          '$email\n\nO ID da conta (UUID) não será alterado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sincronizar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repository.adminSincronizarEmailLoginAuth(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('E-mail de login atualizado para $email.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao sincronizar Auth: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 12),
          ),
        );
      }
    }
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
          SidebarMenuItem(
            id: 'painel-tatico-consolidado',
            label: 'Painel Tático - ApuraSUS (custos)',
            icon: Icons.stacked_bar_chart,
            onTap: () => _navigateTo('painel-tatico-consolidado'),
          ),
          SidebarMenuItem(
            id: 'painel-sgs-consolidado',
            label: 'Painel Tático - SGS (indicadores)',
            icon: Icons.analytics_outlined,
            onTap: () => _navigateTo('painel-sgs-consolidado'),
          ),
        ],
      ),
    ];
  }

  void _voltarParaDashboard() => _navigateTo('dashboard');

  /// Só ao portal quando o Sigma foi aberto só para o hub (atalho no portal).
  bool get _adminHubVoltaDiretoAoPortal =>
      widget.initialContentMenuId == 'admin-area' &&
      widget.onVoltarAoPortal != null;

  /// Volta do hub de administradores: portal (atalho dedicado) ou visão geral.
  VoidCallback get _voltarDoHubAdministradores => _adminHubVoltaDiretoAoPortal
      ? widget.onVoltarAoPortal!
      : _voltarParaDashboard;

  Route<void> _onGenerateContentRoute(RouteSettings settings) {
    final name = settings.name ?? '/';
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (ctx) {
        if (name == '/') {
          return Builder(
            builder: (context) {
              final scope = _ContentScope.of(context);
              return MacroSigmaOverviewBackground(
                opacity: 0.09,
                logoWidth: 420,
                child: ColoredBox(
                  color: PedidoCertoTheme.scaffoldBackground.withValues(alpha: 0.88),
                  child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DashboardKpis(
                        totalUnidades: scope.totalUnidades,
                        totalUsuarios: scope.totalUsuarios,
                        onlineCount: scope.onlineCount,
                        onlineTopNomes: scope.onlineTopNomes,
                        totalPatrimonio: scope.totalPatrimonio,
                        totalPatrimonioEmGalpoes: scope.totalPatrimonioEmGalpoes,
                        totalPatrimonioTransferencia: scope.totalPatrimonioTransferencia,
                        loading: scope.carregando,
                        totalDfd: scope.totalDfd,
                        totalAtas: scope.totalAtas,
                        totalOrdensFornecimento: scope.totalOrdensFornecimento,
                        totalFornecedores: scope.totalFornecedores,
                        totalEquipamentos: scope.totalEquipamentos,
                        totalMedicamentos: scope.totalMedicamentos,
                        totalProcedimentos: scope.totalProcedimentos,
                        onKpiTap: (routeId) {
                          if (routeId == 'usuarios-online' ||
                              routeId == 'usuarios') {
                            if (!_ehAdmin) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'A gestão de usuários é feita na Área de Administradores (portal do sistema).',
                                  ),
                                ),
                              );
                              return;
                            }
                            if (routeId == 'usuarios-online') {
                              setState(() => _destacarStatusOnline = true);
                            } else {
                              setState(() => _destacarStatusOnline = false);
                            }
                            _navigateToFromAdminHub('usuarios');
                            return;
                          }
                          if (routeId != null) _navigateTo(routeId);
                        },
                      ),
                      const SizedBox(height: 24),
                      const PainelConsolidadoCnes(),
                      const SizedBox(height: 24),
                      Text(
                        'Painéis consolidados (gestão hospitalar)',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _navigateTo('painel-tatico-consolidado'),
                        icon: const Icon(Icons.stacked_bar_chart),
                        label: const Text('Painel Tático - ApuraSUS (custos)'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _navigateTo('painel-sgs-consolidado'),
                        icon: const Icon(Icons.analytics_outlined),
                        label: const Text('Painel Tático - SGS (indicadores)'),
                      ),
                    ],
                  ),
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
          usuarioLogado: widget.usuarioLogado,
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
      case 'logistica-of-estoque':
        return LogisticaOfEstoqueHubScreen(
          onBack: _voltarParaDashboard,
          onAbrirBancoAtas: () => _navigateTo('atas'),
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
      case 'painel-tatico-consolidado':
        return PainelTaticoConsolidadoScreen(onBack: _voltarParaDashboard);
      case 'painel-sgs-consolidado':
      case 'relatorio-custos-hospitalares-xlsx':
        return PainelSgsConsolidadoScreen(onBack: _voltarParaDashboard);
      case 'patrimonio-consolidado':
        return PatrimonioConsolidadoScreen(
          onBack: _voltarParaDashboard,
          onImportConcluido: () {
            if (mounted) _atualizarTotaisKpi();
          },
        );
      case 'patrimonio-transferencias':
        return PatrimonioConsolidadoScreen(
          inicialTransferenciaUnidade: true,
          onBack: _voltarParaDashboard,
          onImportConcluido: () {
            if (mounted) _atualizarTotaisKpi();
          },
        );
      case 'admin-area':
        return AreaAdministradoresScreen(
          onBack: _voltarDoHubAdministradores,
          onAbrirFuncao: _navigateToFromAdminHub,
        );
      case 'modulos-manutencao':
        return AdminModulosManutencaoScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'mensagem-global':
        return AdminMensagemGlobalScreen(
          onBack: _onBackDepoisDaAreaAdmin,
          usuarioLogado: widget.usuarioLogado,
        );
      case 'aprova-modulos-ses':
        return AprovacaoModulosHubScreen(
          onBack: _onBackDepoisDaAreaAdmin,
          usuarioLogado: widget.usuarioLogado,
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
      case 'diag-admin-rls-jwt':
        return AdminSessaoDiagRlsScreen(onBack: _onBackDepoisDaAreaAdmin);
      default:
        return _buildEmbeddedContent();
    }
  }

  /// Conteúdo das telas que abrem na área principal (ao lado do menu).
  Widget _buildEmbeddedContent() {
    switch (_selectedMenuId) {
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
      case 'logistica-of-estoque':
        return LogisticaOfEstoqueHubScreen(
          onBack: _voltarParaDashboard,
          onAbrirBancoAtas: () => _navigateTo('atas'),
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
      case 'painel-tatico-consolidado':
        return PainelTaticoConsolidadoScreen(onBack: _voltarParaDashboard);
      case 'painel-sgs-consolidado':
      case 'relatorio-custos-hospitalares-xlsx':
        return PainelSgsConsolidadoScreen(onBack: _voltarParaDashboard);
      case 'patrimonio-consolidado':
        return PatrimonioConsolidadoScreen(
          onBack: _voltarParaDashboard,
          onImportConcluido: () {
            if (mounted) _atualizarTotaisKpi();
          },
        );
      case 'patrimonio-transferencias':
        return PatrimonioConsolidadoScreen(
          inicialTransferenciaUnidade: true,
          onBack: _voltarParaDashboard,
          onImportConcluido: () {
            if (mounted) _atualizarTotaisKpi();
          },
        );
      case 'blocos':
        return BlocosHospitalaresScreen(onBack: _voltarParaDashboard);
      case 'admin-area':
        return AreaAdministradoresScreen(
          onBack: _voltarDoHubAdministradores,
          onAbrirFuncao: _navigateToFromAdminHub,
        );
      case 'modulos-manutencao':
        return AdminModulosManutencaoScreen(onBack: _onBackDepoisDaAreaAdmin);
      case 'mensagem-global':
        return AdminMensagemGlobalScreen(
          onBack: _onBackDepoisDaAreaAdmin,
          usuarioLogado: widget.usuarioLogado,
        );
      case 'aprova-modulos-ses':
        return AprovacaoModulosHubScreen(
          onBack: _onBackDepoisDaAreaAdmin,
          usuarioLogado: widget.usuarioLogado,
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
      case 'diag-admin-rls-jwt':
        return AdminSessaoDiagRlsScreen(onBack: _onBackDepoisDaAreaAdmin);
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
              if (!_ocultarNavegacaoSigmaH)
                AdminSidebarMenu(
                  selectedId: _menuSelectedIdForSidebar,
                  menuBlocks: _buildMenuBlocks(),
                  userName: widget.usuarioLogado?.nome ?? 'Usuário',
                  userEmail: widget.usuarioLogado?.email ?? '',
                  onConfiguracoesUsuario: _abrirMeusDados,
                  onSair: () async {
                    PermissaoService.limparCache();
                    AuditLogService.clearUserCache();
                    await limparInscricoesPushWebAntesDoLogout();
                    await Supabase.instance.client.auth.signOut();
                    if (context.mounted) widget.onSair();
                  },
                  appTitle: 'Macro Sigma-H',
                  expanded: _sidebarExpanded,
                  onToggleExpand: () =>
                      setState(() => _sidebarExpanded = !_sidebarExpanded),
                  onVoltarAoPortal: widget.onVoltarAoPortal,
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
                        totalOrdensFornecimento: _totalOrdensFornecimento,
                        totalFornecedores: _totalFornecedores,
                        totalEquipamentos: _totalEquipamentos,
                        totalMedicamentos: _totalMedicamentos,
                        totalProcedimentos: _totalProcedimentos,
                        totalPatrimonio: _totalPatrimonio,
                        totalPatrimonioEmGalpoes: _totalPatrimonioEmGalpoes,
                        totalPatrimonioTransferencia: _totalPatrimonioTransferencia,
                        onlineCount: _onlineCount,
                        onlineTopNomes: _onlineTopNomes,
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

  static const _kFiltroInputPad =
      EdgeInsets.symmetric(horizontal: 8, vertical: 6);

  /// Margens e espaçamentos mais apertados em ecrã estreito.
  EdgeInsets _paddingConteudoUsuarios() {
    final w = MediaQuery.sizeOf(context).width;
    final h = w < 520 ? 10.0 : 16.0;
    final v = w < 520 ? 8.0 : 12.0;
    return EdgeInsets.symmetric(horizontal: h, vertical: v);
  }

  Widget _buildUsuariosLayout(Color mainBg, Color sidebarBg, Color cardAccent) {
    return Container(
      color: mainBg,
      child: ConstrainedContent(
        padding: EdgeInsets.zero,
        child: SingleChildScrollView(
          padding: _paddingConteudoUsuarios(),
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
                  if (_destacarStatusOnline)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        'Online/Offline ativo',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: Colors.green.shade800,
                              fontWeight: FontWeight.w700,
                            ),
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
              SizedBox(height: MediaQuery.sizeOf(context).width < 520 ? 6 : 10),
              _buildKpiUsuarios(context),
              SizedBox(height: MediaQuery.sizeOf(context).width < 520 ? 6 : 10),
              _buildFiltrosUsuarios(context),
              SizedBox(height: MediaQuery.sizeOf(context).width < 520 ? 6 : 10),
              _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _buildListaUsuarios(context),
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
            spacing: 5,
            runSpacing: 5,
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Filtros',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                // Até 2 col. em telemóvel, 3 em tablet, larguras fixas em desktop.
                final nCol = w < 400 ? 1 : w < 720 ? 2 : w < 1100 ? 3 : 6;
                const gap = 6.0;
                final fieldWidth = nCol == 1
                    ? w
                    : (w - gap * (nCol - 1)) / nCol;
                final isSingleCol = nCol == 1;
                final textW = isSingleCol ? w : fieldWidth;
                return Wrap(
                  spacing: gap,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                SizedBox(
                  width: w >= 1100 ? 160 : fieldWidth,
                  child: DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _filtroCategoria,
                    decoration: const InputDecoration(
                      labelText: 'Categoria',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: _kFiltroInputPad,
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
                SizedBox(
                  width: w >= 1100 ? 168 : fieldWidth,
                  child: DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _filtroUnidadeLotacao,
                    decoration: const InputDecoration(
                      labelText: 'Unidade lotação',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: _kFiltroInputPad,
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos')),
                      ..._distinctUnidadesLotacao.map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: (v) => setState(() => _filtroUnidadeLotacao = v),
                  ),
                ),
                SizedBox(
                  width: w >= 1100 ? 168 : fieldWidth,
                  child: DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _filtroSetorLotacao,
                    decoration: const InputDecoration(
                      labelText: 'Setor lotação',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: _kFiltroInputPad,
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos')),
                      ..._distinctSetoresLotacao.map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: (v) => setState(() => _filtroSetorLotacao = v),
                  ),
                ),
                SizedBox(
                  width: w >= 1100 ? 100 : textW,
                  child: TextFormField(
                    controller: _controllerMatricula,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Matrícula',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: _kFiltroInputPad,
                    ),
                  ),
                ),
                SizedBox(
                  width: w >= 1100 ? 170 : textW,
                  child: TextFormField(
                    controller: _controllerNome,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Nome',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: _kFiltroInputPad,
                    ),
                  ),
                ),
                SizedBox(
                  width: w >= 1100 ? 120 : textW,
                  child: TextFormField(
                    controller: _controllerCargo,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Cargo',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: _kFiltroInputPad,
                    ),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: _mostrarApenasPendentesAtivacao,
                        onChanged: (v) => setState(() => _mostrarApenasPendentesAtivacao = v ?? false),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: Text(
                            'Apenas pendentes de ativação',
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListaUsuarios(BuildContext context) {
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
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: lista.length,
      separatorBuilder: (_, __) => const SizedBox(height: 4),
      itemBuilder: (context, i) => _buildCardUsuarioLista(context, lista[i]),
    );
  }

  bool _usuarioEstaOnline(UsuarioModel u) {
    final id = u.id;
    if (id == null || id.isEmpty) return false;
    return _usuariosOnlineIds.contains(id);
  }

  String _formatarUltimoAcesso(UsuarioModel u) {
    final id = u.id;
    if (id == null || id.isEmpty) return 'sem registro';
    final dt = _ultimoAcessoPorUsuarioId[id];
    if (dt == null) return 'sem registro';
    final local = dt.toLocal();
    final hoje = DateTime.now();
    final mesmoDia = local.year == hoje.year &&
        local.month == hoje.month &&
        local.day == hoje.day;
    if (mesmoDia) {
      return 'hoje ${DateFormat('HH:mm').format(local)}';
    }
    return DateFormat('dd/MM HH:mm').format(local);
  }

  /// Uma linha: data de cadastro (se houver) + último acesso.
  String _linhaCadastroEUltimoAcesso(UsuarioModel u) {
    var a = _formatarUltimoAcesso(u);
    if (a == 'sem registro') a = '—';
    if (u.criadoEm == null) {
      return 'Últ. acesso: $a';
    }
    return 'Cad. ${DateFormat('dd/MM/yy HH:mm').format(u.criadoEm!.toLocal())} · $a';
  }

  static const _modulosChips = <String>[
    ModuloSistema.sigmaH,
    ModuloSistema.projetosSes,
    ModuloSistema.juridicaSes,
    ModuloSistema.pessoasSes,
    ModuloSistema.fluxoIsometrico,
  ];
  static const _labelsChips = <String, String>{
    ModuloSistema.sigmaH: 'Sigma-H',
    ModuloSistema.projetosSes: 'Projetos',
    ModuloSistema.juridicaSes: 'Jurídica',
    ModuloSistema.pessoasSes: 'Pessoas',
    ModuloSistema.fluxoIsometrico: 'Fluxos',
  };

  /// [wrap] evita overflow em grelha antiga; na lista de utilizadores usamos só [wrap]=true.
  Widget _buildChipsModulosUsuario(
    BuildContext context,
    UsuarioModel u, {
    bool wrap = false,
  }) {
    final chips = _modulosChips.map((moduloId) {
      final liberado = u.temAcessoModulo(moduloId);
      final bgColor = liberado
          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.14)
          : Colors.grey.withValues(alpha: 0.18);
      final textColor =
          liberado ? Theme.of(context).colorScheme.primary : Colors.grey.shade700;
      final borderColor = liberado
          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.4)
          : Colors.grey.withValues(alpha: 0.35);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          _labelsChips[moduloId] ?? ModuloSistema.titulo(moduloId),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w700,
                fontSize: 7.5,
              ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }).toList();

    if (wrap) {
      return Wrap(
        spacing: 2,
        runSpacing: 2,
        children: chips,
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i < chips.length - 1 ? 3 : 0),
              child: chips[i],
            ),
        ],
      ),
    );
  }

  Widget _buildCardUsuarioLista(BuildContext context, UsuarioModel u) {
    final liberandoModulo =
        u.id != null && _usuariosLiberandoModulos.contains(u.id!);
    final online = _usuarioEstaOnline(u);
    final corStatus = online ? Colors.green.shade700 : Colors.red.shade700;
    final fundoStatus = online
        ? Colors.green.withValues(alpha: 0.08)
        : Colors.red.withValues(alpha: 0.07);
    final corBorda = _destacarStatusOnline
        ? (online
            ? Colors.green.withValues(alpha: 0.65)
            : Colors.red.withValues(alpha: 0.65))
        : Theme.of(context).colorScheme.outline.withValues(alpha: 0.25);
    final sw = MediaQuery.sizeOf(context).width;
    final compact = sw < 520;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: fundoStatus,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: corBorda, width: _destacarStatusOnline ? 1.2 : 1),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: compact ? 5 : 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: compact ? 16 : 18,
              backgroundColor: corStatus.withValues(alpha: 0.15),
              child: Text(
                u.nome.isNotEmpty ? u.nome[0].toUpperCase() : '?',
                style: TextStyle(
                  color: corStatus,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 13 : 14,
                ),
              ),
            ),
            SizedBox(width: compact ? 8 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    u.nome,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: compact ? 13 : 14,
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (u.email != null && u.email!.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      u.email!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.black87,
                            fontSize: compact ? 11 : 12,
                            height: 1.2,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (u.isAcessoDesativado) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Acesso desativado',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Colors.deepOrange.shade800,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    _linhaCadastroEUltimoAcesso(u),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.blueGrey.shade700,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 3,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: fundoStatus,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(color: corStatus.withValues(alpha: 0.25)),
                        ),
                        child: Text(
                          online ? 'Online' : 'Offline',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: corStatus,
                                fontWeight: FontWeight.w800,
                                fontSize: 9.5,
                              ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: sw < 400 ? 140 : 200,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            _labelCategoria(u.perfilSistema),
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 9.5,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      Icon(
                        u.isAdministrador
                            ? Icons.admin_panel_settings
                            : Icons.person,
                        size: 14,
                        color: u.isAdministrador
                            ? Colors.blueGrey.shade700
                            : Colors.indigo.shade700,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  _buildChipsModulosUsuario(context, u, wrap: true),
                ],
              ),
            ),
            if (u.isPendenteAprovacao && _ehAdmin) ...[
              const SizedBox(width: 4),
              compact
                  ? Tooltip(
                      message: 'Aprovar cadastro',
                      child: FilledButton(
                        onPressed: () => _aprovar(u),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(40, 40),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Icon(Icons.check, size: 20),
                      ),
                    )
                  : FilledButton.icon(
                      onPressed: () => _aprovar(u),
                      icon: const Icon(Icons.check, size: 15),
                      label: const Text('Aprovar'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(fontSize: 12.5),
                      ),
                    ),
            ] else if (_podeMenuGestaoUsuarioAlheio &&
                u.id != null &&
                u.id!.isNotEmpty &&
                u.id != widget.usuarioLogado?.id) ...[
              const SizedBox(width: 4),
              if (liberandoModulo)
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                PopupMenuButton<String>(
                  tooltip: 'Ações de acesso',
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert,
                    size: 20,
                    color: Colors.blueGrey.shade700,
                  ),
                  onSelected: (v) {
                    if (v == 'desativar') {
                      unawaited(_confirmarDesativarAcesso(u));
                    } else if (v == 'reativar') {
                      unawaited(_confirmarReativarAcesso(u));
                    } else if (v == 'liberar-modulo') {
                      unawaited(_liberarAcessoModuloDireto(u));
                    } else if (v == 'editar-cadastro') {
                      unawaited(_abrirEdicaoCadastroOutroUsuario(u));
                    } else if (v == 'sync-email-auth') {
                      unawaited(_sincronizarEmailAuthComCadastro(u));
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'editar-cadastro',
                      child: Text('Editar cadastro completo'),
                    ),
                    const PopupMenuItem(
                      value: 'sync-email-auth',
                      child: Text('Sincronizar e-mail no login (Auth)'),
                    ),
                    const PopupMenuItem(
                      value: 'liberar-modulo',
                      child: Text('Liberar acesso a módulo'),
                    ),
                    if (!u.isAcessoDesativado)
                      const PopupMenuItem(
                        value: 'desativar',
                        child: Text('Desativar acesso'),
                      ),
                    if (u.isAcessoDesativado)
                      const PopupMenuItem(
                        value: 'reativar',
                        child: Text('Reativar acesso'),
                      ),
                  ],
                ),
            ],
          ],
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: PedidoCertoTheme.primaryBlue),
            const SizedBox(width: 5),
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
                          fontSize: 9.5,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    valor,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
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


