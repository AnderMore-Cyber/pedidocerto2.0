import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../utils/input_formatters.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_acolhimento_catalog.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_models.dart';
import '../domain/paciente_classificacao_etaria_vinculo_liminar.dart';
import '../domain/liminar_nome_formatacao.dart';
import '../domain/liminar_prioridade_inferencia.dart';
import '../domain/liminar_rules.dart';
import '../domain/liminar_cadastro_dto_factory.dart';
import 'cadastro_paciente_liminar_dialog.dart';
import 'sis_liminar_theme.dart';
import 'widgets/liminar_busca_leito_dialog.dart';
import 'widgets/liminar_acolhimento_picker_dialog.dart';
import 'widgets/liminar_atendimento_itens_editor.dart';
import 'widgets/liminar_insumo_manual_dialog.dart';
import 'widgets/liminar_home_care_form_dialog.dart';
import 'widgets/liminar_inclusao_itens_aux.dart';
import 'widgets/liminar_medicamento_busca_unificada_dialog.dart';
import 'widgets/liminar_patrono_picker_dialog.dart';
import 'widgets/liminar_sigtap_busca_dialog.dart';
import 'widgets/liminar_vara_tjmt_picker_dialog.dart';
import 'widgets/sis_liminar_direcionar_assessores_pastas_dialog.dart';

/// Formulário modal para cadastrar liminar em `public.liminares`.
Future<void> showNovaLiminarDialog(
  BuildContext context, {
  required LiminaresRepository repo,
  UsuarioModel? usuarioLogado,
  required VoidCallback onCadastrado,
  void Function(String liminarId)? onAbrirLiminarExistente,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _NovaLiminarDialog(
      repo: repo,
      usuarioLogado: usuarioLogado,
      onCadastrado: onCadastrado,
      onAbrirLiminarExistente: onAbrirLiminarExistente,
    ),
  );
}

/// Edição de liminar já cadastrada (histórico recebe data/hora e editor ao salvar).
Future<void> showEditarLiminarDialog(
  BuildContext context, {
  required LiminaresRepository repo,
  required Liminar liminar,
  UsuarioModel? usuarioLogado,
  required VoidCallback onEditado,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _NovaLiminarDialog(
      repo: repo,
      usuarioLogado: usuarioLogado,
      onCadastrado: onEditado,
      liminarParaEdicao: liminar,
    ),
  );
}

class _NovaLiminarDialog extends StatefulWidget {
  const _NovaLiminarDialog({
    required this.repo,
    this.usuarioLogado,
    required this.onCadastrado,
    this.onAbrirLiminarExistente,
    this.liminarParaEdicao,
  });

  final LiminaresRepository repo;
  final UsuarioModel? usuarioLogado;
  final VoidCallback onCadastrado;
  final void Function(String liminarId)? onAbrirLiminarExistente;

  /// Quando preenchido, o diálogo funciona em modo edição (sem duplicar checagem contra o próprio id).
  final Liminar? liminarParaEdicao;

  @override
  State<_NovaLiminarDialog> createState() => _NovaLiminarDialogState();
}

class _NovaLiminarDialogState extends State<_NovaLiminarDialog> {
  final _formKey = GlobalKey<FormState>();
  final _buscaPac = TextEditingController();
  final _procJud = TextEditingController();
  final _numeroOficio = TextEditingController();
  final _vara = TextEditingController();
  final _apenso = TextEditingController();
  final _procInicial = TextEditingController();
  final _valor = TextEditingController();
  final _rep = TextEditingController();
  final _filtroComarcaTj = TextEditingController();

  /// Rótulo institucional (ver [kPatronoOpcoesLiminar]); `null` = não informado.
  String? _patrono;
  List<LiminarSetor> _setores = [];

  PrioridadeLiminar _prio = PrioridadeLiminar.eletivo;
  PrioridadeDpEstadual _prioridadeDp = PrioridadeDpEstadual.p3;

  /// Com [PrioridadeDpEstadual.p0]: faixa estadual em horas (2 / 6 / 12 / 24).
  int _prioridadeDpP0Horas = 24;

  /// Quando true, não sobrescreve [_prio] ao mudar os itens solicitados.
  bool _prioridadeManual = false;
  PrioridadeInferidaResult _inferenciaPrioridade =
      inferirPrioridadePorItens(const []);

  /// Ordem dos pacientes (primeiro = espelho da liminar).
  final List<String> _pacientesOrdemIds = [];
  final Map<String, LiminarPaciente> _pacientesCache = {};
  final Map<String, PacienteClassificacaoEtariaVinculoLiminar>
      _pacienteClassEtaria = {};

  LiminarPaciente? get _pacientePrincipalParaFaixa {
    if (_pacientesOrdemIds.isEmpty) return null;
    return _pacientesCache[_pacientesOrdemIds.first];
  }

  bool _cadastroPreliminarNovo = false;
  bool _promoverPreliminarEdicao = false;

  bool get _gravarComoPreliminar =>
      (widget.liminarParaEdicao == null && _cadastroPreliminarNovo) ||
      (widget.liminarParaEdicao?.isPreliminar == true &&
          !_promoverPreliminarEdicao);

  List<String> _idsPacientesParaGravar() =>
      List<String>.from(_pacientesOrdemIds);

  void _removerPacienteDaLista(String id) {
    final t = id.trim();
    if (t.isEmpty) return;
    setState(() {
      _pacientesOrdemIds.remove(t);
      _pacientesCache.remove(t);
      _pacienteClassEtaria.remove(t);
      _sincronizarFaixaEtaria();
    });
  }

  void _definirClassEtariaPaciente(
    String id,
    PacienteClassificacaoEtariaVinculoLiminar v,
  ) {
    final t = id.trim();
    if (t.isEmpty) return;
    setState(() => _pacienteClassEtaria[t] = v);
  }

  /// Faixa efetiva desta liminar (persistida em `liminares.faixa_etaria`).
  FaixaEtariaLiminar? _faixaEtariaLiminar;

  /// `true` quando derivada apenas da data de nascimento do paciente.
  bool _faixaPorDataNascimento = false;
  List<LiminarPaciente> _resultadosPaciente = [];
  bool _buscandoPaciente = false;
  String _meio = 'SigaDoc';

  /// Nova liminar: inicia vazia (obrigatório escolher no calendário). Edição: preenchida em [_inicializarEdicao].
  DateTime? _dataReceb;
  Timer? _relogioRegistro;
  bool _salvando = false;
  bool _ligadaSecretarioSaudeMt = false;

  /// Nova liminar: vincula a uma liminar anterior (descumprimento).
  bool _liminarDescumprimento = false;
  final _procJudOutra = TextEditingController();
  Liminar? _liminarOutraLookup;
  bool _buscandoLiminarOutra = false;
  String? _ultimoIdEspelhoDescumprimento;
  Timer? _debounceOutraLiminar;
  final List<LiminarAtendimentoItem> _atendimentoItens = [];
  NaturezaLiminar _natureza = NaturezaLiminar.judicial;
  final Set<String> _componentes = <String>{};

  /// Área → subitens marcados (persistidos junto ao campo `componente`).
  final Map<String, Set<String>> _acolhimentoPorCategoria = {};
  static const _componenteProcedimento = 'Procedimento';
  static const _componenteMedicamento = 'Medicamento';
  static const _componenteInsumos = 'Insumos';
  static const _componenteAcolhimento = 'Acolhimento';
  static const _componenteEspecialidadeMedica = 'Especialidade Médica';
  static const _componenteHomeCare = 'Home Care';
  static const _componenteBuscaLeito = LiminarComponenteChipLabels.buscaLeito;
  static const _componenteTransferenciaHospitalar =
      LiminarComponenteChipLabels.transferenciaHospitalar;
  static const _componentesOpcoes = <String>[
    _componenteMedicamento,
    _componenteInsumos,
    _componenteProcedimento,
    _componenteBuscaLeito,
    _componenteTransferenciaHospitalar,
    _componenteHomeCare,
    _componenteAcolhimento,
    _componenteEspecialidadeMedica,
  ];

  List<LiminarComarcaTjmt> _comarcasTj = [];

  /// Indica se a comarca tem varas no banco ou no seed local (para rótulo OK / X).
  Map<String, bool> _comarcaTemVaras = {};
  List<LiminarVaraTjmt> _varasTj = [];
  String? _comarcaTjId;
  String? _varaTjId;
  bool _carregandoComarcasTj = true;
  bool _carregandoVarasTj = false;
  List<LiminarRepresentante> _representantesOpcoes = [];
  bool _carregandoRepresentantes = false;

  static const _meiosRecebimento = [
    'SigaDoc',
    'SEI',
    'E-mail',
    'Ofício Físico',
    'Agenda',
    'Malote',
    'Oficial',
    'PGNet',
    'WhatsApp',
  ];

  String get _registranteNomeImutavel =>
      widget.usuarioLogado?.nome.trim() ?? '';

  String get _registranteMatriculaImutavel =>
      widget.usuarioLogado?.matricula?.trim() ?? '';

  bool get _comarcaVaraObrigatorias => _natureza == NaturezaLiminar.judicial;

  FaixaEtariaConsulta? get _faixaConsultaTravadaLiminar {
    final dr = _dataReceb;
    if (dr == null) return null;
    return faixaConsultaTravadaParaPaciente(
      referencia: DateTime(dr.year, dr.month, dr.day),
      pacienteDataNascimento: _pacientePrincipalParaFaixa?.dataNascimento,
      faixaCadastroOuLiminarSemDn:
          _pacientePrincipalParaFaixa?.dataNascimento == null
              ? (_faixaEtariaLiminar ??
                  _pacientePrincipalParaFaixa?.faixaEtariaCadastroSemDn)
              : null,
    );
  }

  Future<void> _abrirHomeCareFormulario() async {
    final form = await showLiminarHomeCareFormDialog(context);
    if (!mounted) return;
    if (form == null) {
      setState(() {
        if (!_atendimentoItens
            .any((i) => i.tipo == LiminarAtendimentoTipo.homeCare)) {
          _componentes.remove(_componenteHomeCare);
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }
    setState(() {
      _atendimentoItens.add(LiminarAtendimentoItem.homeCareForm(form));
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  Future<void> _incluirConsultaFluxoChip() async {
    final item = await showLiminarConsultaItemInclusaoDialog(
      context,
      faixaConsultaTravada: _faixaConsultaTravadaLiminar,
    );
    if (!mounted) return;
    if (item == null) {
      setState(() {
        if (!_atendimentoItens
            .any((i) => i.tipo == LiminarAtendimentoTipo.consulta)) {
          _componentes.remove(_componenteEspecialidadeMedica);
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }
    setState(() {
      _atendimentoItens.add(item);
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  @override
  void initState() {
    super.initState();
    _valor.text = '0,00';
    _relogioRegistro = Timer.periodic(const Duration(seconds: 1), (_) {
      if (widget.liminarParaEdicao != null) return;
      if (mounted) setState(() {});
    });
    _atualizarInferenciaPrioridade();
    _rep.addListener(_onRepresentanteChanged);
    _procJudOutra.addListener(_onProcJudOutraChanged);
    _carregarComarcasTj();
    _carregarRepresentantes();
    _carregarSetores();
    if (widget.liminarParaEdicao != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _inicializarEdicao();
      });
    }
  }

  Future<void> _inicializarEdicao() async {
    final l = widget.liminarParaEdicao;
    if (l == null || !mounted) return;
    while (_carregandoComarcasTj && mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    if (!mounted) return;

    final idsTodos = l.pacientesIdsEfetivos;
    if (!mounted) return;

    setState(() {
      _pacientesOrdemIds
        ..clear()
        ..addAll(idsTodos);
      _pacientesCache.clear();
      _pacienteClassEtaria.clear();
      for (final pid in idsTodos) {
        final c = l.pacientesClassEtariaPorPacienteId[pid];
        if (c != null) _pacienteClassEtaria[pid] = c;
      }
      _prioridadeManual = true;
      _procJud.text = l.processoJudicial;
      _numeroOficio.text = l.numeroOficio?.trim() ?? '';
      _apenso.text = l.processoApenso?.trim().isNotEmpty == true
          ? l.processoApenso!.trim()
          : '';
      _procInicial.text = l.processoInicial?.trim().isNotEmpty == true
          ? l.processoInicial!.trim()
          : '';
      if (l.valorCausa != null) {
        _valor.text = NumberFormat.decimalPattern('pt_BR').format(l.valorCausa);
      }
      _rep.text = l.representante?.trim() ?? '';
      _prio = l.prioridade;
      _prioridadeDp = l.prioridadeDpEstadual;
      _natureza = NaturezaLiminar.fromDb(l.natureza);
      final pat = l.patrono?.trim();
      _patrono = pat == null || pat.isEmpty
          ? null
          : normalizarPatronoLiminarArmazenado(pat);
      _meio = l.meioRecebimento.trim();
      _ligadaSecretarioSaudeMt = l.ligadaSecretarioSaudeMt;
      _dataReceb = l.dataRecebimento;
      _prioridadeDpP0Horas = l.prioridadeDpP0Horas ?? 24;
      _atendimentoItens
        ..clear()
        ..addAll(l.atendimentoItens);
      _rebuildAcolhimentoMapFromItens();
      _componentes.clear();
      final comp = l.componente?.trim();
      if (comp != null && comp.isNotEmpty) {
        for (final p in comp.split('·')) {
          final t = p.trim();
          if (t.isNotEmpty) _componentes.add(t);
        }
      }
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
      final fe = FaixaEtariaLiminar.fromDb(l.faixaEtaria);
      if (fe != null) _faixaEtariaLiminar = fe;
    });

    for (final id in idsTodos) {
      final px = await widget.repo.pacienteLiminarPorId(id);
      if (!mounted) return;
      setState(() {
        if (px != null) _pacientesCache[id] = px;
        _pacienteClassEtaria[id] = l.pacientesClassEtariaPorPacienteId[id] ??
            PacienteClassificacaoEtariaVinculoLiminar.inferir(
              dataNascimento: px?.dataNascimento,
              dataReferencia: _dataReceb,
            );
        _faixaPorDataNascimento =
            _pacientePrincipalParaFaixa?.dataNascimento != null;
        _sincronizarFaixaEtaria();
      });
    }

    final comAlvo = l.comarca.trim().toLowerCase();
    LiminarComarcaTjmt? comMatch;
    for (final c in _comarcasTj) {
      if (c.rotulo.trim().toLowerCase() == comAlvo) {
        comMatch = c;
        break;
      }
    }
    if (comMatch != null) {
      await _onComarcaTjChanged(comMatch.id);
      while (_carregandoVarasTj && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!mounted) return;
      setState(() {
        final varaNome = l.vara.trim();
        if (_varasTj.isNotEmpty) {
          LiminarVaraTjmt? vMatch;
          for (final v in _varasTj) {
            if (v.nome.trim() == varaNome) {
              vMatch = v;
              break;
            }
          }
          if (vMatch != null) {
            _varaTjId = vMatch.id;
          } else {
            _vara.text = varaNome;
          }
        } else {
          _vara.text = varaNome;
        }
      });
    } else {
      setState(() {
        _vara.text = l.vara.trim();
      });
    }
  }

  Future<void> _carregarSetores() async {
    try {
      final list = await widget.repo.listarSetoresLiminar();
      if (!mounted) return;
      setState(() => _setores = list);
    } catch (_) {
      if (mounted) setState(() => _setores = []);
    }
  }

  void _onRepresentanteChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _carregarRepresentantes() async {
    setState(() => _carregandoRepresentantes = true);
    try {
      final list = await widget.repo.listarRepresentantesLiminar();
      if (!mounted) return;
      setState(() {
        _representantesOpcoes = list;
        _carregandoRepresentantes = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _representantesOpcoes = [];
          _carregandoRepresentantes = false;
        });
      }
    }
  }

  List<LiminarRepresentante> _sugestoesRepresentante() {
    final q = _rep.text.trim().toLowerCase();
    if (q.length < 2) return [];
    return _representantesOpcoes
        .where((r) => r.nome.toLowerCase().contains(q))
        .take(10)
        .toList();
  }

  Future<void> _carregarComarcasTj() async {
    setState(() => _carregandoComarcasTj = true);
    try {
      final list = await widget.repo.listarComarcasTjMt();
      final mapa =
          await widget.repo.mapaComarcasTjmtTemVarasCadastradas(comarcas: list);
      if (!mounted) return;
      setState(() {
        _comarcasTj = list;
        _comarcaTemVaras = mapa;
        _carregandoComarcasTj = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _comarcasTj = [];
          _comarcaTemVaras = {};
          _carregandoComarcasTj = false;
        });
      }
    }
  }

  List<LiminarComarcaTjmt> _comarcasTjFiltradasParaDropdown() {
    final q = _filtroComarcaTj.text.trim().toLowerCase();
    Iterable<LiminarComarcaTjmt> iter = _comarcasTj;
    if (q.isNotEmpty) {
      iter = _comarcasTj.where((c) {
        final rot = c.rotulo.toLowerCase();
        final nom = c.nome.toLowerCase();
        final cod = c.codigo.toString();
        return rot.contains(q) || nom.contains(q) || cod.contains(q);
      });
    }
    final list = iter.toList();
    final selId = _comarcaTjId;
    if (selId != null && selId.isNotEmpty && !list.any((c) => c.id == selId)) {
      for (final c in _comarcasTj) {
        if (c.id == selId) {
          return [c, ...list];
        }
      }
    }
    return list;
  }

  Future<void> _onComarcaTjChanged(String? id) async {
    LiminarComarcaTjmt? com;
    if (id != null) {
      for (final c in _comarcasTj) {
        if (c.id == id) {
          com = c;
          break;
        }
      }
    }
    setState(() {
      _comarcaTjId = id;
      _varaTjId = null;
      _vara.clear();
      _varasTj = [];
    });
    if (id == null || id.isEmpty) return;
    setState(() => _carregandoVarasTj = true);
    try {
      final list = await widget.repo.listarVarasTjMtPorComarca(
        id,
        codigoTjmt: com?.codigo,
      );
      if (!mounted) return;
      setState(() {
        _varasTj = list;
        _carregandoVarasTj = false;
      });
    } catch (e) {
      if (mounted) setState(() => _carregandoVarasTj = false);
    }
  }

  void _atualizarInferenciaPrioridade() {
    _inferenciaPrioridade = inferirPrioridadePorItens(
      _atendimentoItens,
    );
    if (!_prioridadeManual) {
      _prio = _inferenciaPrioridade.prioridade;
    }
  }

  /// Categorias deduzidas dos itens nas pastas de assessoramento (quando nenhum chip está marcado, estas prevalecem na gravação).
  Set<String> _componentesInferidosDosItens() {
    final out = <String>{};
    for (final i in _atendimentoItens) {
      switch (i.tipo) {
        case LiminarAtendimentoTipo.medicamentoCatmed:
        case LiminarAtendimentoTipo.medicamentoSigtap:
        case LiminarAtendimentoTipo.medicamentoManualRevisao:
          out.add(_componenteMedicamento);
          break;
        case LiminarAtendimentoTipo.procedimentoSigtap:
        case LiminarAtendimentoTipo.procedimentoCustom:
        case LiminarAtendimentoTipo.cirurgia:
          out.add(_componenteProcedimento);
          break;
        case LiminarAtendimentoTipo.consulta:
          out.add(_componenteEspecialidadeMedica);
          break;
        case LiminarAtendimentoTipo.acolhimento:
          out.add(_componenteAcolhimento);
          break;
        case LiminarAtendimentoTipo.homeCare:
          out.add(_componenteHomeCare);
          break;
        case LiminarAtendimentoTipo.insumoCatmat:
          out.add(_componenteInsumos);
          break;
        case LiminarAtendimentoTipo.buscaLeito:
          out.add(_componenteBuscaLeito);
          break;
        case LiminarAtendimentoTipo.transferenciaHospitalar:
          out.add(_componenteTransferenciaHospitalar);
          break;
      }
    }
    return out;
  }

  /// Chips explícitos ∪ inferidos pelos itens (várias categorias e várias linhas na lista).
  Set<String> get _componentesEfetivos =>
      {..._componentes, ..._componentesInferidosDosItens()};

  /// Garante chips marcados para toda categoria que já tenha linha em [Itens solicitados]
  /// (evita sumir «Medicamento» ao reabrir fluxos de inclusão).
  void _sincronizarChipsComInferenciaDosItens() {
    for (final l in _componentesInferidosDosItens()) {
      _componentes.add(l);
    }
  }

  /// Desmarca chips cujo tipo não possui mais itens em [_atendimentoItens] (ex.: removeu o último pela lixeira).
  void _removerChipsDeCategoriasSemItens() {
    final comItens = _componentesInferidosDosItens();
    for (final op in _componentesOpcoes) {
      if (_componentes.contains(op) && !comItens.contains(op)) {
        _componentes.remove(op);
      }
    }
  }

  int _quantidadeItensAcolhimentoNaLista() => _atendimentoItens
      .where((i) => i.tipo == LiminarAtendimentoTipo.acolhimento)
      .length;

  String? _montarComponenteParaGravar() {
    final efetivos = _componentesEfetivos;
    if (efetivos.isEmpty) return null;
    final parts = <String>[];
    for (final label in _componentesOpcoes) {
      if (!efetivos.contains(label)) continue;
      parts.add(label);
    }
    return parts.join(' · ');
  }

  /// Detalhe de Acolhimento fica em [LiminarAtendimentoTipo.acolhimento] na lista de itens.
  void _syncAcolhimentoItensNaListaPorMap() {
    _atendimentoItens
        .removeWhere((i) => i.tipo == LiminarAtendimentoTipo.acolhimento);
    for (final e in _acolhimentoPorCategoria.entries) {
      for (final sub in e.value) {
        _atendimentoItens.add(
          LiminarAtendimentoItem.acolhimento(
            areaTitulo: e.key,
            subitem: sub,
          ),
        );
      }
    }
  }

  void _rebuildAcolhimentoMapFromItens() {
    final map = <String, Set<String>>{};
    for (final i in _atendimentoItens) {
      if (i.tipo != LiminarAtendimentoTipo.acolhimento) continue;
      final a = i.acolhimentoAreaTitulo?.trim() ?? '';
      final s = i.acolhimentoSubitem?.trim() ?? '';
      if (a.isEmpty || s.isEmpty) continue;
      map.putIfAbsent(a, () => <String>{});
      map[a]!.add(s);
    }
    _acolhimentoPorCategoria
      ..clear()
      ..addAll(map);
  }

  Future<void> _editarAcolhimento() async {
    if (_salvando) return;
    final r = await showLiminarAcolhimentoPickerDialog(
      context,
      initialSelecoes: {
        for (final e in _acolhimentoPorCategoria.entries)
          e.key: Set<String>.from(e.value),
      },
    );
    if (!mounted || r == null) return;
    final total = contarItensAcolhimento(r);
    setState(() {
      if (total == 0) {
        _componentes.remove(_componenteAcolhimento);
        _acolhimentoPorCategoria.clear();
        _atendimentoItens.removeWhere(
          (i) => i.tipo == LiminarAtendimentoTipo.acolhimento,
        );
      } else {
        _acolhimentoPorCategoria
          ..clear()
          ..addAll(r);
        _syncAcolhimentoItensNaListaPorMap();
      }
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  Future<void> _onChipComponente(String c, bool selected) async {
    if (c.trim().isEmpty || _salvando) return;

    if (c == _componenteMedicamento) {
      if (!selected) {
        final temMedicamento = _atendimentoItens.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoCatmed ||
              i.tipo == LiminarAtendimentoTipo.medicamentoSigtap ||
              i.tipo == LiminarAtendimentoTipo.medicamentoManualRevisao,
        );
        if (temMedicamento) {
          await _abrirFluxoMedicamentoPosSelecionarChip();
          if (mounted) setState(() {});
          return;
        }
        setState(() {
          _componentes.remove(_componenteMedicamento);
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteMedicamento);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _abrirFluxoMedicamentoPosSelecionarChip();
      });
      return;
    }

    if (c == _componenteInsumos) {
      if (!selected) {
        final tem = _atendimentoItens
            .any((i) => i.tipo == LiminarAtendimentoTipo.insumoCatmat);
        if (tem) {
          await _abrirFluxoInsumosManual();
          if (mounted) setState(() {});
          return;
        }
        setState(() {
          _componentes.remove(_componenteInsumos);
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteInsumos);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _abrirFluxoInsumosManual();
      });
      return;
    }

    if (c == _componenteProcedimento) {
      if (!selected) {
        final temProc = _atendimentoItens.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.procedimentoSigtap ||
              i.tipo == LiminarAtendimentoTipo.procedimentoCustom ||
              i.tipo == LiminarAtendimentoTipo.cirurgia,
        );
        if (temProc) {
          await _abrirSigtapParaIncluirProcedimento();
          if (mounted) setState(() {});
          return;
        }
        setState(() {
          _componentes.remove(_componenteProcedimento);
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteProcedimento);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _abrirSigtapParaIncluirProcedimento();
      });
      return;
    }

    if (c == _componenteBuscaLeito) {
      if (!selected) {
        final tem = _atendimentoItens
            .any((i) => i.tipo == LiminarAtendimentoTipo.buscaLeito);
        if (tem) {
          await _abrirBuscaLeitoFluxo();
          if (mounted) setState(() {});
          return;
        }
        setState(() {
          _componentes.remove(_componenteBuscaLeito);
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteBuscaLeito);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _abrirBuscaLeitoFluxo();
      });
      return;
    }

    if (c == _componenteTransferenciaHospitalar) {
      if (!selected) {
        final tem = _atendimentoItens.any(
          (i) => i.tipo == LiminarAtendimentoTipo.transferenciaHospitalar,
        );
        if (tem) {
          await _abrirTransferenciaHospitalarFluxo();
          if (mounted) setState(() {});
          return;
        }
        setState(() {
          _componentes.remove(_componenteTransferenciaHospitalar);
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteTransferenciaHospitalar);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _abrirTransferenciaHospitalarFluxo();
      });
      return;
    }

    if (c == _componenteEspecialidadeMedica) {
      if (!selected) {
        final temConsulta = _atendimentoItens.any(
          (i) => i.tipo == LiminarAtendimentoTipo.consulta,
        );
        if (temConsulta) {
          await _incluirConsultaFluxoChip();
          if (mounted) setState(() {});
          return;
        }
        setState(() {
          _componentes.remove(_componenteEspecialidadeMedica);
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteEspecialidadeMedica);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _incluirConsultaFluxoChip();
      });
      return;
    }

    if (c == _componenteHomeCare) {
      if (!selected) {
        final tem = _atendimentoItens
            .any((i) => i.tipo == LiminarAtendimentoTipo.homeCare);
        if (tem) {
          await _abrirHomeCareFormulario();
          if (mounted) setState(() {});
          return;
        }
        setState(() {
          _componentes.remove(_componenteHomeCare);
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteHomeCare);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _abrirHomeCareFormulario();
      });
      return;
    }

    if (c == _componenteAcolhimento) {
      if (!selected) {
        final temAcolhimento = _atendimentoItens.any(
          (i) => i.tipo == LiminarAtendimentoTipo.acolhimento,
        );
        if (temAcolhimento) {
          final r = await showLiminarAcolhimentoPickerDialog(
            context,
            initialSelecoes: {
              for (final e in _acolhimentoPorCategoria.entries)
                e.key: Set<String>.from(e.value),
            },
          );
          if (!mounted) return;
          if (r != null) {
            setState(() {
              _acolhimentoPorCategoria
                ..clear()
                ..addAll(r);
              _syncAcolhimentoItensNaListaPorMap();
              _sincronizarChipsComInferenciaDosItens();
              _atualizarInferenciaPrioridade();
            });
          } else {
            setState(() {});
          }
          return;
        }
        setState(() {
          _componentes.remove(_componenteAcolhimento);
          _acolhimentoPorCategoria.clear();
          _atendimentoItens.removeWhere(
            (i) => i.tipo == LiminarAtendimentoTipo.acolhimento,
          );
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      final r = await showLiminarAcolhimentoPickerDialog(
        context,
        initialSelecoes: {
          for (final e in _acolhimentoPorCategoria.entries)
            e.key: Set<String>.from(e.value),
        },
      );
      if (!mounted) return;
      if (r == null) {
        setState(() {
          if (!_atendimentoItens
              .any((i) => i.tipo == LiminarAtendimentoTipo.acolhimento)) {
            _componentes.remove(_componenteAcolhimento);
          }
          _sincronizarChipsComInferenciaDosItens();
          _atualizarInferenciaPrioridade();
        });
        return;
      }
      setState(() {
        _componentes.add(_componenteAcolhimento);
        _acolhimentoPorCategoria
          ..clear()
          ..addAll(r);
        _syncAcolhimentoItensNaListaPorMap();
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }
  }

  Future<void> _abrirFluxoInsumosManual() async {
    if (!mounted || _salvando) return;
    final extras = _atendimentoItens
        .where((i) => i.tipo == LiminarAtendimentoTipo.insumoCatmat)
        .map((i) => i.catmatDescricaoItem ?? '')
        .where((s) => s.trim().isNotEmpty)
        .toList();
    final item = await showLiminarInsumoManualDialog(
      context,
      descricoesNestaLiminar: extras,
      repoParaPadronizacao: widget.repo,
    );
    if (!mounted) return;
    if (item == null) {
      setState(() {
        if (!_atendimentoItens
            .any((i) => i.tipo == LiminarAtendimentoTipo.insumoCatmat)) {
          _componentes.remove(_componenteInsumos);
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }
    setState(() {
      final dup =
          _atendimentoItens.any((i) => liminarItensInsumoMesmaChave(i, item));
      if (!dup) _atendimentoItens.add(item);
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  /// Busca unificada CATMED + SIGTAP grupo 06 — após marcar o chip [Medicamento].
  Future<void> _abrirFluxoMedicamentoPosSelecionarChip() async {
    if (!mounted || _salvando) return;
    final pick = await showLiminarMedicamentoBuscaUnificadaDialog(context);
    if (!mounted) return;
    if (pick == null) {
      setState(() {
        if (!_atendimentoItens.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoCatmed ||
              i.tipo == LiminarAtendimentoTipo.medicamentoSigtap ||
              i.tipo == LiminarAtendimentoTipo.medicamentoManualRevisao,
        )) {
          _componentes.remove(_componenteMedicamento);
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }

    final m = pick.catmed;
    if (m != null) {
      setState(() {
        final dup = _atendimentoItens.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoCatmed &&
              (i.catmedCodigoSiag ?? '') == m.codigoSiag,
        );
        if (!dup) {
          final desc = (m.descritivoTecnico ?? '').trim();
          _atendimentoItens.add(
            LiminarAtendimentoItem.medicamentoCatmed(
              codigoSiag: m.codigoSiag,
              descricao: desc.isEmpty ? m.codigoSiag : desc,
            ),
          );
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }

    final p = pick.sigtap;
    if (p != null) {
      setState(() {
        final dup = _atendimentoItens.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoSigtap &&
              (i.coProcedimento ?? '') == p.coProcedimento,
        );
        if (!dup) {
          _atendimentoItens.add(
            LiminarAtendimentoItem.medicamentoSigtap(
              coProcedimento: p.coProcedimento,
              noProcedimento: p.noProcedimento,
            ),
          );
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }

    final manual = pick.nomeCadastroManualNaoPadronizado;
    if (manual != null && manual.isNotEmpty) {
      setState(() {
        final desc = manual.trim();
        final dup = _atendimentoItens.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoManualRevisao &&
              (i.catmedDescritivo ?? '').trim().toLowerCase() ==
                  desc.toLowerCase(),
        );
        if (!dup) {
          _atendimentoItens.add(
            LiminarAtendimentoItem.medicamentoManualNaoPadronizado(
                descricao: desc),
          );
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }

    setState(() {
      if (!_atendimentoItens.any(
        (i) =>
            i.tipo == LiminarAtendimentoTipo.medicamentoCatmed ||
            i.tipo == LiminarAtendimentoTipo.medicamentoSigtap ||
            i.tipo == LiminarAtendimentoTipo.medicamentoManualRevisao,
      )) {
        _componentes.remove(_componenteMedicamento);
      }
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  /// Abre a busca SIGTAP (mesma base do cadastro) e inclui o procedimento em [_atendimentoItens].
  Future<void> _abrirSigtapParaIncluirProcedimento() async {
    if (!mounted || _salvando) return;
    final p = await showLiminarSigtapBuscaDialog(context);
    if (!mounted) return;
    if (p == null) {
      setState(() {
        if (!_atendimentoItens.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.procedimentoSigtap ||
              i.tipo == LiminarAtendimentoTipo.procedimentoCustom ||
              i.tipo == LiminarAtendimentoTipo.cirurgia,
        )) {
          _componentes.remove(_componenteProcedimento);
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }
    setState(() {
      final dup = _atendimentoItens.any(
        (i) =>
            i.tipo == LiminarAtendimentoTipo.procedimentoSigtap &&
            (i.coProcedimento ?? '') == p.coProcedimento,
      );
      if (!dup) {
        _atendimentoItens.add(
          LiminarAtendimentoItem.procedimentoSigtap(
            coProcedimento: p.coProcedimento,
            noProcedimento: p.noProcedimento,
          ),
        );
      }
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  /// Busca por leito (CNES) — pasta 2 · ATCRUE.
  Future<void> _abrirBuscaLeitoFluxo() async {
    if (!mounted || _salvando) return;
    final sel = await showLiminarBuscaLeitoDialog(context);
    if (!mounted) return;
    if (sel == null) {
      setState(() {
        if (!_atendimentoItens
            .any((i) => i.tipo == LiminarAtendimentoTipo.buscaLeito)) {
          _componentes.remove(_componenteBuscaLeito);
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }
    setState(() {
      _atendimentoItens.add(LiminarAtendimentoItem.buscaLeito(sel));
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  /// Pasta 2 · ATCRUE — item livre com detalhe opcional.
  Future<void> _abrirTransferenciaHospitalarFluxo() async {
    if (!mounted || _salvando) return;
    final ctrl = TextEditingController();
    final r = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Transferência hospitalar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Competência: Pasta Procedimento (ATCRUE). Informe origem/destino ou motivo, se desejar.',
                style: TextStyle(
                    fontSize: 12, color: Colors.grey.shade700, height: 1.35),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Detalhe (opcional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                autofocus: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Incluir'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted) return;
    if (r == null) {
      setState(() {
        if (!_atendimentoItens.any(
          (i) => i.tipo == LiminarAtendimentoTipo.transferenciaHospitalar,
        )) {
          _componentes.remove(_componenteTransferenciaHospitalar);
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
      return;
    }
    setState(() {
      _atendimentoItens.add(
        LiminarAtendimentoItem.transferenciaHospitalar(
          descricao: r.isEmpty ? null : r,
        ),
      );
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  @override
  void dispose() {
    _debounceOutraLiminar?.cancel();
    _procJudOutra.removeListener(_onProcJudOutraChanged);
    _procJudOutra.dispose();
    _buscaPac.dispose();
    _procJud.dispose();
    _numeroOficio.dispose();
    _vara.dispose();
    _apenso.dispose();
    _procInicial.dispose();
    _valor.dispose();
    _rep.removeListener(_onRepresentanteChanged);
    _rep.dispose();
    _filtroComarcaTj.dispose();
    _relogioRegistro?.cancel();
    super.dispose();
  }

  double? _parseValor() => moedaBrParaDoubleOpcional(_valor.text.trim());

  Future<void> _buscarPacientes() async {
    final q = _buscaPac.text.trim();
    final dig = cpfApenasDigitos(q);
    if (q.replaceAll(RegExp(r'\d'), '').trim().length < 2 && dig.length < 4) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Digite ao menos 2 letras do nome ou 4 dígitos do CPF/CNS.'),
        ),
      );
      return;
    }
    setState(() => _buscandoPaciente = true);
    try {
      final r = await widget.repo.buscarPacientesLiminar(q);
      if (!mounted) return;
      setState(() {
        _resultadosPaciente = r;
        _buscandoPaciente = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _buscandoPaciente = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro na busca: $e')),
      );
    }
  }

  /// Busca na lista: exclui pacientes já vinculados.
  List<LiminarPaciente> _resultadosPacienteSemJaVinculados() {
    return _resultadosPaciente.where((x) {
      final id = x.id.trim();
      if (id.isEmpty) return false;
      return !_pacientesOrdemIds.contains(id);
    }).toList();
  }

  Future<void> _abrirCadastroPaciente() async {
    final p =
        await showCadastroPacienteLiminarDialog(context, repo: widget.repo);
    if (!mounted) return;
    if (p != null) await _definirPaciente(p);
  }

  void _sincronizarFaixaEtaria() {
    final p = _pacientePrincipalParaFaixa;
    if (p == null) {
      _faixaEtariaLiminar = null;
      _faixaPorDataNascimento = false;
      return;
    }
    final dr = _dataReceb;
    if (dr == null) {
      if (p.faixaEtariaCadastroSemDn != null) {
        _faixaEtariaLiminar = p.faixaEtariaCadastroSemDn;
        _faixaPorDataNascimento = false;
      } else {
        _faixaEtariaLiminar = null;
        _faixaPorDataNascimento = false;
      }
      return;
    }
    final ref = DateTime(dr.year, dr.month, dr.day);
    if (p.dataNascimento != null) {
      _faixaEtariaLiminar =
          FaixaEtariaLiminar.inferirPorDataNascimento(p.dataNascimento!, ref);
      _faixaPorDataNascimento = true;
    } else if (p.faixaEtariaCadastroSemDn != null) {
      _faixaEtariaLiminar = p.faixaEtariaCadastroSemDn;
      _faixaPorDataNascimento = false;
    } else {
      _faixaEtariaLiminar = null;
      _faixaPorDataNascimento = false;
    }
  }

  Future<void> _adicionarPacienteNaLista(LiminarPaciente resumo) async {
    final full = await widget.repo.pacienteLiminarPorId(resumo.id) ?? resumo;
    if (!mounted) return;
    final id = full.id.trim();
    if (id.isEmpty) return;
    setState(() {
      if (_pacientesOrdemIds.contains(id)) return;
      _pacientesOrdemIds.add(id);
      _pacientesCache[id] = full;
      _pacienteClassEtaria[id] =
          PacienteClassificacaoEtariaVinculoLiminar.inferir(
        dataNascimento: full.dataNascimento,
        dataReferencia: _dataReceb,
      );
      _resultadosPaciente = [];
      _buscaPac.clear();
      _sincronizarFaixaEtaria();
    });
  }

  Future<void> _definirPaciente(LiminarPaciente? resumo) async {
    if (resumo == null) return;
    await _adicionarPacienteNaLista(resumo);
  }

  Future<void> _informarDataNascimentoPaciente() async {
    final p0 = _pacientePrincipalParaFaixa;
    if (p0 == null) return;
    final hoje = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate:
          p0.dataNascimento ?? DateTime(hoje.year - 30, hoje.month, hoje.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(hoje.year, hoje.month, hoje.day),
      helpText: 'Data de nascimento do paciente',
    );
    if (d == null || !mounted) return;
    try {
      final atualizado = await widget.repo.atualizarDemografiaPacienteLiminar(
        pacienteId: p0.id,
        dataNascimento: d,
      );
      if (!mounted) return;
      setState(() {
        _pacientesCache[p0.id] = atualizado;
        _sincronizarFaixaEtaria();
      });
      final lista = await widget.repo.liminaresPorPaciente(atualizado.id);
      if (!mounted) return;
      final problemas = lista
          .where(
            (l) =>
                atualizado.dataNascimento != null &&
                liminarFaixaDesalinhadaComDataNascimento(
                  dataNascimentoPaciente: atualizado.dataNascimento!,
                  faixaEtariaPersistidaNaLiminar: l.faixaEtaria,
                  dataRecebimentoLiminar: l.dataRecebimento,
                ),
          )
          .toList();
      if (problemas.isEmpty || !mounted) return;
      final df = DateFormat('dd/MM/yyyy', 'pt_BR');
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Revisar faixa etária em liminares antigas'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'A data de nascimento foi registrada. ${problemas.length} liminar(es) '
                  'já cadastrada(s) têm faixa etária que pode não bater com a idade '
                  'na data de recebimento. Revise e ajuste manualmente se necessário.',
                  style: const TextStyle(height: 1.35),
                ),
                const SizedBox(height: 12),
                for (final l in problemas.take(12))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '• ${l.processoSigadoc} — receb. ${df.format(l.dataRecebimento)} — '
                      'faixa: ${FaixaEtariaLiminar.labelParaExibicao(l.faixaEtaria) ?? l.faixaEtaria ?? '—'}',
                      style:
                          TextStyle(fontSize: 13, color: Colors.grey.shade800),
                    ),
                  ),
                if (problemas.length > 12)
                  Text('… e mais ${problemas.length - 12}',
                      style: TextStyle(color: Colors.grey.shade600)),
              ],
            ),
          ),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Entendi')),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<bool> _oferecerAbrirLiminarExistente(
      String procNorm, Liminar existente) async {
    if (!mounted) return false;
    final abrir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Processo já cadastrado'),
        content: Text(
          'Não é possível cadastrar o mesmo número de processo duas vezes.\n\n'
          'Processo: $procNorm\n'
          'Paciente: ${existente.nomePaciente}\n'
          'Comarca: ${existente.comarca}\n'
          'Status: ${existente.status.labelPt}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Fechar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Abrir liminar existente'),
          ),
        ],
      ),
    );
    if (abrir == true && mounted) {
      Navigator.of(context).pop();
      widget.onAbrirLiminarExistente?.call(existente.id);
      return true;
    }
    return false;
  }

  Future<bool> _oferecerAbrirLiminarExistentePorJudicial(
      Liminar existente) async {
    if (!mounted) return false;
    final abrir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Processo judicial já cadastrado'),
        content: Text(
          'Este número (Numeração Única CNJ, 20 dígitos) já está vinculado a uma liminar. '
          'Não é possível cadastrar de novo.\n\n'
          'Processo judicial: ${existente.processoJudicial}\n'
          'SIGADOC: ${existente.processoSigadoc}\n'
          'Paciente: ${existente.nomePaciente}\n'
          'Comarca: ${existente.comarca}\n'
          'Status: ${existente.status.labelPt}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Fechar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Abrir liminar existente'),
          ),
        ],
      ),
    );
    if (abrir == true && mounted) {
      Navigator.of(context).pop();
      widget.onAbrirLiminarExistente?.call(existente.id);
      return true;
    }
    return false;
  }

  void _onProcJudOutraChanged() {
    _debounceOutraLiminar?.cancel();
    final d = digitosNumeroProcessoJudicial(_procJudOutra.text);
    if (d.length != 20) {
      setState(() {
        _liminarOutraLookup = null;
        _buscandoLiminarOutra = false;
      });
      return;
    }
    _debounceOutraLiminar = Timer(const Duration(milliseconds: 450), () {
      if (mounted) _buscarOutraLiminarDescumprimento();
    });
  }

  Future<void> _buscarOutraLiminarDescumprimento() async {
    if (widget.liminarParaEdicao != null) return;
    if (!_liminarDescumprimento) return;
    final d = digitosNumeroProcessoJudicial(_procJudOutra.text);
    if (d.length != 20) return;
    setState(() => _buscandoLiminarOutra = true);
    try {
      final ex = await widget.repo.liminarPorProcessoJudicialNormalizado(d);
      if (!mounted) return;
      setState(() {
        _liminarOutraLookup = ex;
        _buscandoLiminarOutra = false;
      });
      if (ex != null && _ultimoIdEspelhoDescumprimento != ex.id) {
        await _aplicarEspelhoLiminarOrigem(ex);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _liminarOutraLookup = null;
          _buscandoLiminarOutra = false;
        });
      }
    }
  }

  Future<void> _aplicarEspelhoLiminarOrigem(Liminar l) async {
    if (widget.liminarParaEdicao != null) return;
    _ultimoIdEspelhoDescumprimento = l.id;
    while (_carregandoComarcasTj && mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    if (!mounted) return;

    final idsOrig = l.pacientesIdsEfetivos;
    if (!mounted) return;

    setState(() {
      _pacientesOrdemIds
        ..clear()
        ..addAll(idsOrig);
      _pacientesCache.clear();
      _pacienteClassEtaria.clear();
      for (final pid in idsOrig) {
        final c = l.pacientesClassEtariaPorPacienteId[pid];
        if (c != null) _pacienteClassEtaria[pid] = c;
      }
      _procJud.clear();
      _numeroOficio.text = l.numeroOficio?.trim() ?? '';
      _apenso.text = l.processoApenso?.trim().isNotEmpty == true
          ? l.processoApenso!.trim()
          : '';
      _procInicial.text = l.processoInicial?.trim().isNotEmpty == true
          ? l.processoInicial!.trim()
          : '';
      if (l.valorCausa != null) {
        _valor.text = NumberFormat.decimalPattern('pt_BR').format(l.valorCausa);
      } else {
        _valor.text = '0,00';
      }
      _rep.text = l.representante?.trim() ?? '';
      _prio = l.prioridade;
      _prioridadeDp = l.prioridadeDpEstadual;
      _natureza = NaturezaLiminar.fromDb(l.natureza);
      final pat = l.patrono?.trim();
      _patrono = pat == null || pat.isEmpty
          ? null
          : normalizarPatronoLiminarArmazenado(pat);
      _meio = l.meioRecebimento.trim();
      _ligadaSecretarioSaudeMt = true;
      _dataReceb = null;
      _prioridadeManual = true;
      _atendimentoItens
        ..clear()
        ..addAll(l.atendimentoItens);
      _rebuildAcolhimentoMapFromItens();
      _componentes.clear();
      final comp = l.componente?.trim();
      if (comp != null && comp.isNotEmpty) {
        for (final p in comp.split('·')) {
          final t = p.trim();
          if (t.isNotEmpty) _componentes.add(t);
        }
      }
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
      final fe = FaixaEtariaLiminar.fromDb(l.faixaEtaria);
      if (fe != null) _faixaEtariaLiminar = fe;
    });

    for (final id in idsOrig) {
      final px = await widget.repo.pacienteLiminarPorId(id);
      if (!mounted) return;
      setState(() {
        if (px != null) _pacientesCache[id] = px;
        _pacienteClassEtaria[id] = l.pacientesClassEtariaPorPacienteId[id] ??
            PacienteClassificacaoEtariaVinculoLiminar.inferir(
              dataNascimento: px?.dataNascimento,
              dataReferencia: _dataReceb,
            );
        _faixaPorDataNascimento =
            _pacientePrincipalParaFaixa?.dataNascimento != null;
        _sincronizarFaixaEtaria();
      });
    }

    final comAlvo = l.comarca.trim().toLowerCase();
    LiminarComarcaTjmt? comMatch;
    for (final c in _comarcasTj) {
      if (c.rotulo.trim().toLowerCase() == comAlvo) {
        comMatch = c;
        break;
      }
    }
    if (comMatch != null) {
      await _onComarcaTjChanged(comMatch.id);
      while (_carregandoVarasTj && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!mounted) return;
      setState(() {
        final varaNome = l.vara.trim();
        if (_varasTj.isNotEmpty) {
          LiminarVaraTjmt? vMatch;
          for (final v in _varasTj) {
            if (v.nome.trim() == varaNome) {
              vMatch = v;
              break;
            }
          }
          if (vMatch != null) {
            _varaTjId = vMatch.id;
          } else {
            _vara.text = varaNome;
          }
        } else {
          _vara.text = varaNome;
        }
      });
    } else {
      setState(() {
        _vara.text = l.vara.trim();
      });
    }
  }

  Future<void> _executarDescumprimentoMesmoCnj(Liminar origem) async {
    final nomeReg = _registranteNomeImutavel;
    final matReg = _registranteMatriculaImutavel;
    if (nomeReg.isEmpty || matReg.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não é possível aplicar: seu usuário precisa ter nome e matrícula cadastrados no sistema.',
          ),
        ),
      );
      return;
    }
    setState(() => _salvando = true);
    try {
      final dto = liminarCadastroDtoFromLiminar(
        origem,
        ligadaSecretarioSaudeMt: true,
        processoSigadoc: destacarProcessoSigadocComHash(origem.processoSigadoc),
      );
      await widget.repo.atualizarLiminarCadastro(
        origem.id,
        dto,
        editorNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
            ? widget.usuarioLogado!.nome.trim()
            : 'Usuário',
        editorMatricula: widget.usuarioLogado?.matricula?.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onCadastrado();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao atualizar liminar: $e')),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _salvar() async {
    if (widget.liminarParaEdicao == null && _liminarDescumprimento) {
      final jo = digitosNumeroProcessoJudicial(_procJudOutra.text);
      if (jo.length != 20) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Informe o número CNJ (20 dígitos) da liminar original em descumprimento.',
            ),
          ),
        );
        return;
      }
      Liminar? origem = _liminarOutraLookup;
      origem ??= await widget.repo.liminarPorProcessoJudicialNormalizado(jo);
      if (!mounted) return;
      if (origem == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não há liminar cadastrada com esse CNJ. Cadastre a liminar original antes '
              'e depois conclua o descumprimento.',
            ),
          ),
        );
        return;
      }
      final jp = digitosNumeroProcessoJudicial(_procJud.text);
      if (_natureza == NaturezaLiminar.judicial &&
          jp.length == 20 &&
          jp == jo) {
        await _executarDescumprimentoMesmoCnj(origem);
        return;
      }
    }

    if (_pacientesOrdemIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Selecione um paciente (busca) ou cadastre um novo antes de salvar a liminar.'),
        ),
      );
      return;
    }
    if (_dataReceb == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe a data de recebimento (campo obrigatório).'),
        ),
      );
      return;
    }
    if (_componentesEfetivos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Indique o pedido: marque ao menos uma categoria acima ou inclua itens nas pastas de assessoramento abaixo '
            '(Medicamento/Insumos, Procedimento, Home Care, Acolhimento e/ou Especialidade Médica).',
          ),
        ),
      );
      return;
    }
    if (_componentesEfetivos.contains(_componenteAcolhimento) &&
        _quantidadeItensAcolhimentoNaLista() == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Para Acolhimento, marque ao menos um subitem nas áreas (use o chip Acolhimento ou Editar itens).',
          ),
        ),
      );
      return;
    }
    if (_faixaEtariaLiminar == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Defina a faixa etária (automática com data de nascimento ou seleção manual).'),
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final nomeReg = _registranteNomeImutavel;
    final matReg = _registranteMatriculaImutavel;
    if (nomeReg.isEmpty || matReg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não é possível cadastrar: seu usuário precisa ter nome e matrícula cadastrados no sistema. '
            'São dados fixos de auditoria e não podem ser informados manualmente aqui.',
          ),
        ),
      );
      return;
    }
    final limEdPre = widget.liminarParaEdicao;
    final processoSigadocDto =
        limEdPre == null ? '' : limEdPre.processoSigadoc.trim();
    if (processoSigadocDto.isNotEmpty) {
      final key =
          normalizarProcessoSesPro(processoSigadocDto) ?? processoSigadocDto;
      final jaExisteSig = await widget.repo.liminarPorProcessoSigadoc(key);
      if (jaExisteSig != null && jaExisteSig.id != limEdPre?.id) {
        await _oferecerAbrirLiminarExistente(key, jaExisteSig);
        return;
      }
    }

    final idEdicao = limEdPre?.id;

    if (_natureza == NaturezaLiminar.judicial) {
      final judNorm = digitosNumeroProcessoJudicial(_procJud.text);
      if (judNorm.length == 20) {
        final jaJud =
            await widget.repo.liminarPorProcessoJudicialNormalizado(judNorm);
        if (jaJud != null && jaJud.id != idEdicao) {
          await _oferecerAbrirLiminarExistentePorJudicial(jaJud);
          return;
        }
      }
    }

    if (!mounted) return;

    late final String comarcaFinal;
    late final String varaFinal;

    if (_comarcaVaraObrigatorias) {
      if (_comarcaTjId == null || _comarcaTjId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecione a comarca (TJMT).')),
        );
        return;
      }
      LiminarComarcaTjmt? comSel;
      for (final c in _comarcasTj) {
        if (c.id == _comarcaTjId) {
          comSel = c;
          break;
        }
      }
      if (comSel == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Comarca inválida. Feche e abra o cadastro novamente.')),
        );
        return;
      }
      comarcaFinal = comSel.rotulo;
      if (_varasTj.isNotEmpty) {
        if (_varaTjId == null || _varaTjId!.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Selecione a vara.')),
          );
          return;
        }
        LiminarVaraTjmt? vSel;
        for (final v in _varasTj) {
          if (v.id == _varaTjId) {
            vSel = v;
            break;
          }
        }
        if (vSel == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Vara inválida. Selecione novamente.')),
          );
          return;
        }
        varaFinal = vSel.nome;
      } else {
        final tv = _vara.text.trim();
        if (tv.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Informe a vara em texto (ou aguarde cadastro das varas desta comarca no sistema).',
              ),
            ),
          );
          return;
        }
        varaFinal = tv;
      }
    } else {
      // Extrajudicial: comarca e vara opcionais (gravamos "—" se vazio).
      var comarcaOut = '—';
      var varaOut = '—';
      if (_comarcaTjId != null && _comarcaTjId!.isNotEmpty) {
        LiminarComarcaTjmt? comSel;
        for (final c in _comarcasTj) {
          if (c.id == _comarcaTjId) {
            comSel = c;
            break;
          }
        }
        if (comSel != null) {
          comarcaOut = comSel.rotulo;
          if (_varasTj.isNotEmpty) {
            if (_varaTjId != null && _varaTjId!.isNotEmpty) {
              LiminarVaraTjmt? vSel;
              for (final v in _varasTj) {
                if (v.id == _varaTjId) {
                  vSel = v;
                  break;
                }
              }
              if (vSel != null) {
                varaOut = vSel.nome;
              }
            }
          } else {
            final tv = _vara.text.trim();
            if (tv.isNotEmpty) {
              varaOut = tv;
            }
          }
        }
      }
      comarcaFinal = comarcaOut;
      varaFinal = varaOut;
    }

    var assMap = <int, String>{};
    var defDepois = <int>{};
    final pastasCadastro = pastasAssessoramentoParaItensEComponente(
      _atendimentoItens,
      _montarComponenteParaGravar(),
    );
    if (pastasCadastro.isNotEmpty) {
      Map<int, String>? assIni;
      Set<int>? defIni;
      final limEdDir = widget.liminarParaEdicao;
      if (limEdDir != null) {
        final m = <int, String>{};
        final d = <int>{};
        for (final t in limEdDir.fluxoPastas) {
          if (t.definirAssessorPastaDepois) {
            d.add(t.pasta.numero);
          } else {
            final id = t.assessorDirecionadoUsuarioId?.trim();
            if (id != null && id.isNotEmpty) {
              m[t.pasta.numero] = id;
            }
          }
        }
        if (m.isNotEmpty) assIni = m;
        if (d.isNotEmpty) defIni = d;
      }
      final escolha = await showDirecionarAssessoresPastasDialog(
        context,
        pastas: pastasCadastro,
        setores: _setores,
        assessorInicialPorPasta: assIni,
        definirDepoisInicial: defIni,
      );
      if (!mounted) return;
      if (escolha == null) return;
      assMap = escolha.assessorPorPasta;
      defDepois = escolha.definirDepois;
    }

    setState(() => _salvando = true);
    try {
      if (!_faixaPorDataNascimento &&
          _pacientePrincipalParaFaixa?.dataNascimento == null) {
        final pid = _pacientePrincipalParaFaixa?.id;
        if (pid != null) {
          await widget.repo.atualizarDemografiaPacienteLiminar(
            pacienteId: pid,
            faixaSemDataNascimento: _faixaEtariaLiminar,
          );
          final rec = await widget.repo.pacienteLiminarPorId(pid);
          if (rec != null && mounted) {
            setState(() => _pacientesCache[pid] = rec);
          }
        }
      }
      String? repGravar;
      final repDig = _rep.text.trim();
      if (repDig.isNotEmpty) {
        try {
          repGravar =
              await widget.repo.obterOuCadastrarRepresentanteLiminar(_rep.text);
          if (mounted) {
            _rep.value = TextEditingValue(
              text: repGravar,
              selection: TextSelection.collapsed(offset: repGravar.length),
            );
          }
        } catch (e) {
          if (mounted) {
            setState(() => _salvando = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Não foi possível registrar o representante: $e',
                ),
              ),
            );
          }
          return;
        }
      }

      String? processoApensoGravar;
      if (_apenso.text.trim().isNotEmpty) {
        processoApensoGravar = normalizarProcessoSesPro(_apenso.text);
        if (processoApensoGravar == null) {
          if (mounted) {
            setState(() => _salvando = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Processo apenso: use o mesmo padrão do SES-PRO (ano com 4 dígitos e inscrição após a barra; digite só números).',
                ),
              ),
            );
          }
          return;
        }
      }

      String? processoInicialGravar;
      if (_procInicial.text.trim().isNotEmpty) {
        if (!processoJudicialCnjVinteDigitos(_procInicial.text)) {
          if (mounted) {
            setState(() => _salvando = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Processo inicial: informe os 20 dígitos do CNJ ou deixe o campo vazio.',
                ),
              ),
            );
          }
          return;
        }
        processoInicialGravar = _procInicial.text.trim();
      }

      final limEd = widget.liminarParaEdicao;
      final registradoEm = limEd == null
          ? DateTime.now()
          : (limEd.registradoEm ?? limEd.dataRecebimento);
      final registranteNomeDto =
          limEd == null ? nomeReg : (limEd.registranteNome?.trim() ?? '');
      final registranteMatriculaDto =
          limEd == null ? matReg : (limEd.registranteMatricula?.trim() ?? '');
      final dto = LiminarCadastroDto(
        processoSigadoc: processoSigadocDto,
        pacientesTodosIdsOrdenados: _idsPacientesParaGravar(),
        categoriaRegistro: _gravarComoPreliminar
            ? CategoriaRegistroLiminar.preliminar
            : CategoriaRegistroLiminar.liminar,
        representante: repGravar,
        componente: _montarComponenteParaGravar(),
        atendimentoItens: List<LiminarAtendimentoItem>.from(_atendimentoItens),
        prioridade: _prio,
        prioridadeDpEstadual: _prioridadeDp,
        faixaEtaria: _faixaEtariaLiminar!.dbValue,
        processoJudicial:
            _natureza == NaturezaLiminar.judicial ? _procJud.text.trim() : '',
        numeroOficio: _numeroOficio.text.trim(),
        natureza: _natureza,
        patrono: _patrono == null || _patrono!.trim().isEmpty
            ? null
            : formatarNomeTituloPreposicoesMinuscular(_patrono!.trim()),
        vara: varaFinal,
        comarca: comarcaFinal,
        assessorJuridicoId: limEd == null
            ? null
            : (limEd.assessorJuridicoId.trim().isEmpty
                ? null
                : limEd.assessorJuridicoId),
        assessorJuridicoNome: limEd == null
            ? '—'
            : (limEd.assessorJuridicoNome.trim().isEmpty
                ? '—'
                : limEd.assessorJuridicoNome.trim()),
        dataRecebimento: _dataReceb!,
        prioridadeDpP0Horas: _prioridadeDp == PrioridadeDpEstadual.p0
            ? _prioridadeDpP0Horas
            : null,
        meioRecebimento: _meio,
        situacaoGeral: SituacaoGeralLiminar.naoCumprido,
        registradoEm: registradoEm,
        registranteNome: registranteNomeDto,
        registranteMatricula: registranteMatriculaDto,
        processoApenso: processoApensoGravar,
        processoInicial: processoInicialGravar,
        valorCausa: _parseValor(),
        setorCompetente: limEd?.setorCompetente,
        setorCompetenteId: limEd?.setorCompetenteId,
        classificacaoSituacao: limEd?.classificacaoSituacao,
        classificacaoSituacaoComplemento:
            limEd?.classificacaoSituacaoComplemento,
        urgencia: limEd?.urgencia ?? false,
        ligadaSecretarioSaudeMt: _ligadaSecretarioSaudeMt,
        notificarAssessorParaInicioFluxo:
            limEd == null && !_gravarComoPreliminar,
        assessorPastaDirecionadoUsuarioId: assMap,
        pastasDefinirAssessorDepois: defDepois,
        pacientesClassEtariaPorPacienteId:
            Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
                _pacienteClassEtaria),
      );
      if (limEd != null) {
        await widget.repo.atualizarLiminarCadastro(
          limEd.id,
          dto,
          editorNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
              ? widget.usuarioLogado!.nome.trim()
              : 'Usuário',
          editorMatricula: widget.usuarioLogado?.matricula?.trim(),
        );
      } else {
        await widget.repo.criarLiminar(
          dto,
          operadorNome: widget.usuarioLogado?.nome ?? 'Usuário',
          operadorId: widget.usuarioLogado?.id,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onCadastrado();
    } on PostgrestException catch (e) {
      if (!mounted) return;
      final dup =
          e.message.toLowerCase().contains('duplicate') || e.code == '23505';
      if (dup) {
        final jud = digitosNumeroProcessoJudicial(_procJud.text);
        if (jud.length == 20) {
          final exJ =
              await widget.repo.liminarPorProcessoJudicialNormalizado(jud);
          if (exJ != null) {
            await _oferecerAbrirLiminarExistentePorJudicial(exJ);
            return;
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Já existe liminar com este processo judicial (CNJ) ou conflito de unicidade no cadastro.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao salvar: ${e.message}')));
      }
    } on StateError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar: $e')),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _pickData() async {
    final hoje = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dataReceb ?? hoje,
      firstDate: DateTime(2018),
      lastDate: hoje.add(const Duration(days: 365)),
    );
    if (d != null) {
      final ex = _dataReceb;
      final tod = ex != null
          ? TimeOfDay.fromDateTime(ex)
          : const TimeOfDay(hour: 9, minute: 0);
      setState(() {
        _dataReceb = DateTime(d.year, d.month, d.day, tod.hour, tod.minute);
        _sincronizarFaixaEtaria();
      });
    }
  }

  Future<void> _pickHoraRecebimento() async {
    if (_dataReceb == null) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dataReceb!),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (!mounted || picked == null) return;
    final dr = _dataReceb!;
    setState(() {
      _dataReceb =
          DateTime(dr.year, dr.month, dr.day, picked.hour, picked.minute);
    });
  }

  Widget _buildComarcaTjDropdown(BuildContext context) {
    final labComarca =
        _comarcaVaraObrigatorias ? 'Comarca *' : 'Comarca (opcional)';
    if (_carregandoComarcasTj) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: labComarca,
          border: const OutlineInputBorder(),
        ),
        child: const SizedBox(
          height: 24,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }
    if (_comarcasTj.isEmpty) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: labComarca,
          border: const OutlineInputBorder(),
          errorText:
              'Não foi possível carregar as comarcas. Verifique a conexão e se a migração TJMT foi aplicada.',
        ),
        child: const SizedBox(height: 8),
      );
    }
    final opts = _comarcasTjFiltradasParaDropdown();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _filtroComarcaTj,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Buscar comarca',
            prefixIcon: Icon(Icons.search, size: 22),
            border: OutlineInputBorder(),
            isDense: true,
            helperText:
                'Filtra por código, nome ou rótulo TJMT. A seleção atual permanece visível.',
          ),
        ),
        if (opts.isEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Nenhuma comarca coincide com a busca.',
            style: TextStyle(color: Colors.red.shade800, fontSize: 13),
          ),
        ] else ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            // ignore: deprecated_member_use — valor controlado ao trocar comarca; initialValue não atualiza.
            value: _comarcaTjId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: labComarca,
              border: const OutlineInputBorder(),
              helperText:
                  'TJMT — ordem 01 a 85. OK = há varas no cadastro; X = use o campo ao lado para descrever a vara.',
              isDense: true,
            ),
            selectedItemBuilder: (context) => [
              for (final c in opts)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _linhaComarcaComIndicador(context, c, umaLinha: true),
                ),
            ],
            items: [
              for (final c in opts)
                DropdownMenuItem<String?>(
                  value: c.id,
                  child: _linhaComarcaComIndicador(context, c),
                ),
            ],
            onChanged: _salvando ? null : (v) => _onComarcaTjChanged(v),
            validator: (v) {
              if (!_comarcaVaraObrigatorias) return null;
              return (v == null || v.isEmpty)
                  ? 'Obrigatório para natureza judicial'
                  : null;
            },
          ),
        ],
      ],
    );
  }

  /// [umaLinha] no item selecionado do dropdown (altura fixa do campo).
  Widget _linhaComarcaComIndicador(
    BuildContext context,
    LiminarComarcaTjmt c, {
    bool umaLinha = false,
  }) {
    final tem = _comarcaTemVaras[c.id] == true;
    const corOk = Color(0xFF2E7D32);
    const corX = Color(0xFFC62828);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 34,
          child: Text(
            tem ? 'OK' : 'X',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: tem ? corOk : corX,
            ),
          ),
        ),
        Expanded(
          child: Text(
            c.rotulo,
            maxLines: umaLinha ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildVaraTjField(BuildContext context) {
    final labVara = _comarcaVaraObrigatorias ? 'Vara *' : 'Vara (opcional)';
    if (_carregandoVarasTj) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: labVara,
          border: const OutlineInputBorder(),
        ),
        child: const SizedBox(
          height: 24,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }
    if (_comarcaTjId == null) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: labVara,
          border: const OutlineInputBorder(),
          helperText: _comarcaVaraObrigatorias
              ? 'Escolha primeiro a comarca.'
              : 'Opcional. Selecione a comarca à esquerda para listar ou descrever a vara.',
        ),
        child: const SizedBox(height: 8),
      );
    }
    if (_varasTj.isEmpty) {
      return TextFormField(
        key: ValueKey<String>('vara-livre-$_comarcaTjId'),
        controller: _vara,
        decoration: InputDecoration(
          labelText: labVara,
          border: const OutlineInputBorder(),
          helperText:
              'Sem lista para esta comarca no sistema — descreva a unidade (ex.: vara ou juizado).',
        ),
        validator: (v) {
          if (!_comarcaVaraObrigatorias) return null;
          return (v == null || v.trim().isEmpty)
              ? 'Obrigatório para natureza judicial'
              : null;
        },
      );
    }
    return FormField<String?>(
      key: ValueKey<String>('vara-form-$_comarcaTjId'),
      initialValue: _varaTjId,
      validator: (v) {
        if (!_comarcaVaraObrigatorias) return null;
        return (v == null || v.isEmpty)
            ? 'Obrigatório para natureza judicial'
            : null;
      },
      builder: (fieldState) {
        String rotuloSelecao() {
          if (_varaTjId == null || _varaTjId!.isEmpty) return 'Escolha…';
          for (final v in _varasTj) {
            if (v.id == _varaTjId) return v.nome;
          }
          return 'Seleção desatualizada — abra a lista e escolha de novo';
        }

        Future<void> abrirLista() async {
          if (_salvando) return;
          final picked = await showLiminarVaraTjmtPickerDialog(
            context,
            varas: _varasTj,
            selectedId: _varaTjId,
          );
          if (!mounted || picked == null) return;
          setState(() => _varaTjId = picked.id);
          fieldState.didChange(picked.id);
        }

        return InputDecorator(
          decoration: InputDecoration(
            labelText: labVara,
            border: const OutlineInputBorder(),
            errorText: fieldState.errorText,
            helperText:
                'Toque no campo ou em pesquisa para abrir a lista (com busca e linhas alternadas).',
            suffixIcon: IconButton(
              icon: const Icon(Icons.manage_search),
              tooltip: 'Abrir pesquisa de varas',
              onPressed: _salvando ? null : abrirLista,
            ),
          ),
          child: InkWell(
            onTap: _salvando ? null : abrirLista,
            borderRadius: BorderRadius.circular(4),
            child: Semantics(
              button: true,
              label: 'Abrir lista de varas com pesquisa',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        rotuloSelecao(),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: _varaTjId == null || _varaTjId!.isEmpty
                                  ? Theme.of(context).hintColor
                                  : null,
                              height: 1.3,
                            ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_drop_down,
                      color: Theme.of(context).hintColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCampoRepresentante(BuildContext context) {
    final chips = _sugestoesRepresentante();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _rep,
          inputFormatters: [NomeTitleCaseInputFormatter()],
          decoration: const InputDecoration(
            labelText: 'Representante',
            border: OutlineInputBorder(),
            helperText:
                'Nome próprio: mesma regra dos pacientes (maiúsculas e preposições em minúsculo). '
                'Ao salvar, o nome entra no cadastro de representantes sem duplicar.',
          ),
        ),
        if (_carregandoRepresentantes)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 3),
          )
        else if (chips.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Sugestões cadastradas (toque para usar)',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in chips)
                ActionChip(
                  label: Text(r.nome),
                  onPressed: _salvando
                      ? null
                      : () {
                          setState(() {
                            _rep.value = TextEditingValue(
                              text: r.nome,
                              selection: TextSelection.collapsed(
                                  offset: r.nome.length),
                            );
                          });
                        },
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPatronoSelector(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vazio = _patrono == null || _patrono!.trim().isEmpty;

    Color faixaBase(int index) =>
        index.isEven ? scheme.surface : scheme.surfaceContainerLow;

    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Patrono',
        border: OutlineInputBorder(),
        helperText:
            'Opcional. Toque no botão da opção desejada (lista fixa, cor sim / cor não). Não abre outra tela.',
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!vazio)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Selecionado: ${_patrono!.trim()}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                ),
              ),
            for (var i = 0; i < kPatronoOpcoesLiminar.length; i++)
              _patronoOpcaoBotao(
                context,
                label: kPatronoOpcoesLiminar[i],
                faixaBase: faixaBase(i),
              ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: vazio || _salvando
                    ? null
                    : () => setState(() => _patrono = null),
                child: const Text('Limpar seleção'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Uma opção = botão em faixa zebrada; selecionado ganha borda e ícone.
  Widget _patronoOpcaoBotao(
    BuildContext context, {
    required String label,
    required Color faixaBase,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final norm = formatoTituloPatronoOpcaoLista(label);
    final selected = _patrono == norm;
    final bg = selected
        ? Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.18),
            faixaBase,
          )
        : faixaBase;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          selected: selected,
          label: norm,
          child: InkWell(
            onTap: _salvando ? null : () => setState(() => _patrono = norm),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      norm,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? scheme.primary : scheme.outline,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const String _hintRegistroSistemaNovaLiminar =
      'Dados travados pela sessão e pelo instante do envio — não fazem parte do '
      'formulário editável abaixo. Ao salvar, é gerado o protocolo de registro.';
  static const String _hintTipoCadastroPreliminar =
      'Sobrestado (Pré) mantém o processo até haver decisão com prazo e prioridades '
      'cadastrais completas.';
  static const String _hintLiminarDescumprimento =
      'Se sim, informe o CNJ da liminar que está sendo descumprida. Se ela ainda não '
      'estiver no sistema, cadastre-a antes. '
      'Com CNJ novo, os dados da liminar original são copiados e a marcação de ligação '
      'ao Secretário de Saúde é aplicada. '
      'Se o CNJ for o mesmo da liminar original, nenhuma nova liminar é criada: o processo '
      'administrativo ganha destaque (# laranja) e a marcação é aplicada.';

  Widget _rotuloValorLeitura(
    BuildContext context, {
    required String label,
    required String texto,
    bool alerta = false,
    bool valorMultilinha = false,
  }) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: Colors.blueGrey.shade700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          texto,
          maxLines: valorMultilinha ? 6 : 3,
          overflow: TextOverflow.ellipsis,
          softWrap: true,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            height: 1.25,
            color: alerta
                ? Colors.orange.shade900
                : tema.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _campoAuditoriaSomenteLeitura(
    BuildContext context, {
    required String label,
    required String valor,
    required String vazio,
    bool mostrarAjudaNoCampo = true,
  }) {
    final ok = valor.isNotEmpty;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: '$label *',
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.grey.shade100,
        helperText: !mostrarAjudaNoCampo
            ? null
            : (ok
                ? 'Fixado pelo usuário logado — não editável após gravar a liminar.'
                : vazio),
        helperMaxLines: 3,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          ok ? valor : '—',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
            color: ok
                ? Theme.of(context).colorScheme.onSurface
                : Colors.orange.shade900,
          ),
        ),
      ),
    );
  }

  /// Bloco isolado no topo: auditoria (não faz parte do formulário editável).
  Widget _blocoMetadadosRegistro(BuildContext context) {
    final edit = widget.liminarParaEdicao;
    final dfData = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dfHms = DateFormat('HH:mm:ss', 'pt_BR');
    final dtf = DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
    final agora = DateTime.now();
    final border = Colors.blueGrey.shade200;

    if (edit != null) {
      final reg = edit.registradoEm;
      return Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: Colors.blueGrey.shade50,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.history_edu_outlined,
                      size: 22, color: Colors.blueGrey.shade800),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Registro original (inalterável)',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.blueGrey.shade900,
                                  ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Protocolo, data/hora e responsável pelo cadastro inicial permanecem os mesmos. '
                          'Ao salvar, a edição é registrada no histórico com data, hora e o usuário logado.',
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: Colors.blueGrey.shade800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (edit.protocoloRegistro != null &&
                  edit.protocoloRegistro!.trim().isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      Icon(Icons.tag_outlined, color: Colors.blueGrey.shade700),
                  title: const Text('Protocolo de registro'),
                  subtitle: Text(
                    edit.protocoloRegistro!.trim(),
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
              if (reg != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      Icon(Icons.schedule, color: Colors.blueGrey.shade700),
                  title: const Text('Data e hora do cadastro inicial'),
                  subtitle: Text(
                    dtf.format(reg.toLocal()),
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
              _campoAuditoriaSomenteLeitura(
                context,
                label: 'Nome de quem cadastrou',
                valor: edit.registranteNome?.trim() ?? '',
                vazio: 'Não informado no registro.',
                mostrarAjudaNoCampo: false,
              ),
              const SizedBox(height: 12),
              _campoAuditoriaSomenteLeitura(
                context,
                label: 'Matrícula (cadastro inicial)',
                valor: edit.registranteMatricula?.trim() ?? '',
                vazio: 'Não informado no registro.',
                mostrarAjudaNoCampo: false,
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: Colors.blueGrey.shade200),
              const SizedBox(height: 12),
              Text(
                'Edição nesta sessão',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Colors.blueGrey.shade900,
                    ),
              ),
              const SizedBox(height: 8),
              if (_registranteNomeImutavel.isEmpty ||
                  _registranteMatriculaImutavel.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        'Para gravar a edição no histórico, o usuário logado precisa ter nome e matrícula.',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ),
                  ),
                ),
              _campoAuditoriaSomenteLeitura(
                context,
                label: 'Usuário que grava a edição (histórico)',
                valor: _registranteNomeImutavel,
                vazio:
                    'Sem nome no cadastro do usuário — ajuste no cadastro de usuários.',
                mostrarAjudaNoCampo: false,
              ),
              const SizedBox(height: 12),
              _campoAuditoriaSomenteLeitura(
                context,
                label: 'Matrícula',
                valor: _registranteMatriculaImutavel,
                vazio:
                    'Sem matrícula no cadastro do usuário — ajuste no cadastro de usuários.',
                mostrarAjudaNoCampo: false,
              ),
            ],
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade50.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border.withValues(alpha: 0.75)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: LayoutBuilder(
          builder: (context, c) {
            final wideSummary = c.maxWidth >= 640;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.verified_user_outlined,
                        size: 20, color: Colors.blueGrey.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Registro no sistema',
                        style:
                            Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.blueGrey.shade900,
                                ),
                      ),
                    ),
                    Tooltip(
                      message:
                          '$_hintRegistroSistemaNovaLiminar\n\n'
                          'Pré-visualização do relógio: ao salvar, grava-se o instante exato.',
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      waitDuration: const Duration(milliseconds: 350),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Icon(Icons.info_outline_rounded,
                            size: 20, color: Colors.blueGrey.shade600),
                      ),
                    ),
                  ],
                ),
                if (_registranteNomeImutavel.isEmpty ||
                    _registranteMatriculaImutavel.isEmpty) ...[
                  const SizedBox(height: 10),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cadastro incompleto no usuário logado:',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: Colors.orange.shade900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (_registranteNomeImutavel.isEmpty)
                            Text(
                              '• Falta nome — ajuste no cadastro de usuários.',
                              style: TextStyle(
                                  fontSize: 11,
                                  height: 1.35,
                                  color: Colors.orange.shade900),
                            ),
                          if (_registranteMatriculaImutavel.isEmpty)
                            Text(
                              '• Falta matrícula — ajuste no cadastro de usuários.',
                              style: TextStyle(
                                  fontSize: 11,
                                  height: 1.35,
                                  color: Colors.orange.shade900),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (wideSummary)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: _rotuloValorLeitura(
                          context,
                          label: 'Data e hora do registro',
                          texto:
                              '${dfData.format(agora)} ${dfHms.format(agora)}',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 5,
                        child: _rotuloValorLeitura(
                          context,
                          label: 'Nome de quem está cadastrando',
                          texto: _registranteNomeImutavel.isNotEmpty
                              ? _registranteNomeImutavel
                              : '—',
                          alerta: _registranteNomeImutavel.isEmpty,
                          valorMultilinha: true,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: _rotuloValorLeitura(
                          context,
                          label: 'Matrícula',
                          texto: _registranteMatriculaImutavel.isNotEmpty
                              ? _registranteMatriculaImutavel
                              : '—',
                          alerta: _registranteMatriculaImutavel.isEmpty,
                        ),
                      ),
                    ],
                  )
                else ...[
                  Row(
                    children: [
                      Icon(Icons.schedule,
                          color: Colors.blueGrey.shade700, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _rotuloValorLeitura(
                          context,
                          label: 'Data e hora do registro',
                          texto:
                              '${dfData.format(agora)} ${dfHms.format(agora)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _campoAuditoriaSomenteLeitura(
                    context,
                    label: 'Nome de quem está cadastrando',
                    valor: _registranteNomeImutavel,
                    vazio:
                        'Sem nome no cadastro do usuário — ajuste no cadastro de usuários.',
                    mostrarAjudaNoCampo: false,
                  ),
                  const SizedBox(height: 12),
                  _campoAuditoriaSomenteLeitura(
                    context,
                    label: 'Matrícula',
                    valor: _registranteMatriculaImutavel,
                    vazio:
                        'Sem matrícula no cadastro do usuário — ajuste no cadastro de usuários.',
                    mostrarAjudaNoCampo: false,
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Fixado pelo usuário logado — não editável após gravar a liminar.',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.35,
                    color: Colors.blueGrey.shade700,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _wrapBotoesTexto({
    required List<String> opcoes,
    required String selecionado,
    required void Function(String) onSelect,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: opcoes.map((m) {
        final sel = selecionado == m;
        return sel
            ? FilledButton(
                onPressed: _salvando ? null : () => onSelect(m),
                style: FilledButton.styleFrom(
                  backgroundColor: SisLiminarTheme.sidebarBg,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                child: Text(m),
              )
            : OutlinedButton(
                onPressed: _salvando ? null : () => onSelect(m),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                child: Text(m),
              );
      }).toList(),
    );
  }

  Widget _blocoInicioFormularioLiminar(BuildContext context) {
    final dfDataHora = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Preenchimento da liminar',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Tooltip(
              message:
                  'Forma de recebimento e processo aparecem a seguir. O cumprimento '
                  '(Cumprido / Não cumprido / Em cumprimento) é informado depois pelos '
                  'setores nas pastas da liminar.',
              margin: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.info_outline_rounded,
                  size: 18, color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Recebimento, processos e vínculos. Cumprimento: preenchimento posterior nos setores.',
          style:
              TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 14),
        Divider(height: 1, color: Colors.grey.shade200),
        const SizedBox(height: 14),
        if (widget.liminarParaEdicao == null) ...[
          LayoutBuilder(
            builder: (context, bx) {
              final wideSplit =
                  bx.maxWidth >= 680 && !_cadastroPreliminarNovo;

              final tipoBloc = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          'Tipo de cadastro *',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Tooltip(
                        message: _hintTipoCadastroPreliminar,
                        margin:
                            const EdgeInsets.symmetric(horizontal: 12),
                        waitDuration:
                            const Duration(milliseconds: 350),
                        child: Icon(Icons.help_outline_rounded,
                            size: 18, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('Liminar'),
                        icon: Icon(Icons.gavel_outlined, size: 18),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text('Sobrestado (Pré)'),
                        icon: Icon(Icons.hourglass_empty_outlined, size: 18),
                      ),
                    ],
                    selected: {_cadastroPreliminarNovo},
                    onSelectionChanged: _salvando
                        ? null
                        : (Set<bool> s) {
                            if (s.isEmpty) return;
                            final v = s.first;
                            setState(() {
                              _cadastroPreliminarNovo = v;
                              if (v) {
                                _liminarDescumprimento = false;
                                _procJudOutra.clear();
                                _liminarOutraLookup = null;
                                _buscandoLiminarOutra = false;
                                _ultimoIdEspelhoDescumprimento = null;
                                _ligadaSecretarioSaudeMt = false;
                              }
                            });
                          },
                    multiSelectionEnabled: false,
                    emptySelectionAllowed: false,
                    style: SegmentedButton.styleFrom(
                      minimumSize:
                          const Size.fromHeight(40),
                      selectedBackgroundColor: SisLiminarTheme.sidebarActive
                          .withValues(alpha: 0.2),
                      selectedForegroundColor: SisLiminarTheme.sidebarBg,
                      side:
                          BorderSide(color: Colors.grey.shade400),
                    ),
                  ),
                ],
              );

              Widget descBloc() => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              'É liminar de descumprimento? *',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                      fontWeight: FontWeight.w700),
                            ),
                          ),
                          Tooltip(
                            message: _hintLiminarDescumprimento,
                            margin: const EdgeInsets.symmetric(
                                horizontal: 12),
                            waitDuration:
                                const Duration(milliseconds: 350),
                            child: Padding(
                              padding:
                                  const EdgeInsets.only(top: 2),
                              child: Icon(
                                  Icons.help_outline_rounded,
                                  size: 18,
                                  color: Colors.grey.shade600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('Não'),
                            icon: Icon(Icons.remove_done_outlined,
                                size: 18),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('Sim'),
                            icon: Icon(Icons.warning_amber_outlined,
                                size: 18),
                          ),
                        ],
                        selected: {_liminarDescumprimento},
                        onSelectionChanged: _salvando
                            ? null
                            : (Set<bool> s) {
                                if (s.isEmpty) return;
                                final v = s.first;
                                setState(() {
                                  _liminarDescumprimento = v;
                                  if (!v) {
                                    _procJudOutra.clear();
                                    _liminarOutraLookup = null;
                                    _ultimoIdEspelhoDescumprimento =
                                        null;
                                  }
                                });
                              },
                        multiSelectionEnabled: false,
                        emptySelectionAllowed: false,
                        style: SegmentedButton.styleFrom(
                          minimumSize:
                              const Size.fromHeight(40),
                          selectedBackgroundColor:
                              SisLiminarTheme.sidebarActive
                                  .withValues(alpha: 0.2),
                          selectedForegroundColor:
                              SisLiminarTheme.sidebarBg,
                          side: BorderSide(
                              color: Colors.grey.shade400),
                        ),
                      ),
                      if (_liminarDescumprimento) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _procJudOutra,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            ProcessoJudicialCnjInputFormatter()
                          ],
                          decoration: InputDecoration(
                            labelText: 'CNJ da liminar original *',
                            border: const OutlineInputBorder(),
                            hintText:
                                'Ex.: 0001234-56.2025.8.11.0123',
                            helperText: _buscandoLiminarOutra
                                ? 'Buscando liminar cadastrada...'
                                : (_liminarOutraLookup ==
                                            null &&
                                        processoJudicialCnjVinteDigitos(
                                            _procJudOutra.text)
                                    ? 'Nenhuma liminar com este CNJ. Cadastre a liminar antes de continuar.'
                                    : (_liminarOutraLookup != null
                                        ? 'Encontrada liminar de ${_liminarOutraLookup!.nomePaciente}. '
                                            'Espelho aplicado: complete os dados desta nova liminar (incluindo CNJ, se judicial).'
                                        : 'Use o mesmo padrão da Numeração Única (20 dígitos).')),
                            suffixIcon: _buscandoLiminarOutra
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  )
                                : null,
                          ),
                          validator: (x) {
                            if (!_liminarDescumprimento) {
                              return null;
                            }
                            final t = x?.trim() ?? '';
                            if (t.isEmpty) {
                              return 'Informe o CNJ da liminar '
                                  'original';
                            }
                            if (!processoJudicialCnjVinteDigitos(t)) {
                              return 'Informe os 20 dígitos do '
                                  'CNJ (Res. CNJ 65/2008).';
                            }
                            return null;
                          },
                        ),
                      ],
                    ],
                  );

              final descumo = !_cadastroPreliminarNovo ? descBloc() : null;

              if (wideSplit) {
                return Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: tipoBloc),
                    const SizedBox(width: 28),
                    Expanded(flex: 5, child: descumo ?? const SizedBox.shrink()),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tipoBloc,
                  if (!_cadastroPreliminarNovo) ...[
                    const SizedBox(height: 18),
                    descBloc(),
                  ],
                ],
              );
            },
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Forma de recebimento *',
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _wrapBotoesTexto(
          opcoes: _meiosRecebimento,
          selecionado: _meio,
          onSelect: (m) => setState(() => _meio = m),
        ),
        const SizedBox(height: 12),
        if (!_gravarComoPreliminar) ...[
          Material(
            color: SisLiminarTheme.primaryBlue.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            child: CheckboxListTile(
              value: _ligadaSecretarioSaudeMt,
              onChanged: _salvando
                  ? null
                  : (v) =>
                      setState(() => _ligadaSecretarioSaudeMt = v ?? false),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              controlAffinity: ListTileControlAffinity.leading,
              secondary: Icon(
                Icons.workspace_premium_outlined,
                color: Colors.amber.shade900,
                size: 26,
              ),
              title: const Text(
                  'Liminar diretamente ligada ao Secretário de Saúde de MT'),
              subtitle: Text(
                'Prioridade máxima no acompanhamento; o dashboard destaca quantas seguem em aberto com essa marcação.',
                style: TextStyle(
                    fontSize: 12, height: 1.35, color: Colors.grey.shade800),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Builder(
            builder: (context) {
              final diasClin = _prio.diasUteisPadrao;
              final diasDp = _prioridadeDp.diasUteisPadraoOperacional;
              final diasEf =
                  diasCorridosPrazoFinalEfetivos(_prio, _prioridadeDp);
              final dr0 = _dataReceb;
              if (dr0 == null) {
                return Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: Colors.grey.shade400, width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.schedule,
                            color: Colors.grey.shade700, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Prazo final (após data e hora de recebimento)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Informe data e horário de recebimento abaixo (o horário conta no prazo quando a DP for P0). ',
                                style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: Colors.grey.shade800),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final drReceb = dr0;
              final hp = _prioridadeDp == PrioridadeDpEstadual.p0
                  ? _prioridadeDpP0Horas
                  : null;
              final prazoCalc = calcularPrazoFinalPorClassificacao(
                drReceb,
                _prio,
                _prioridadeDp,
                prioridadeDpP0Horas: hp,
              );
              return Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(
                      color: SisLiminarTheme.sidebarBg, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.schedule,
                          color: SisLiminarTheme.sidebarBg, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Prazo final (obrigatório — calculado automaticamente)',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _prioridadeDp == PrioridadeDpEstadual.p0
                                  ? 'Com P0, a DP estadual usa $_prioridadeDpP0Horas h corridas desde o recebimento; '
                                      'isso é comparado com a prioridade clínica (${_prio.labelPt}: $diasClin dia(s) corridos). '
                                      'O sistema mantém o instante mais restritivo.'
                                  : 'O prazo final considera ${_prio.labelPt} ($diasClin dia(s) corrido(s)) '
                                      'e DP estadual (${_prioridadeDp.dbValue}: $diasDp dia(s)); '
                                      'aproximação em dias corridos: $diasEf (vide data de referência vs. resultado abaixo).',
                              style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: Colors.grey.shade800),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Limite (data/hora): ${dfDataHora.format(prazoCalc)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: SisLiminarTheme.sidebarBg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ] else ...[
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: Colors.blueGrey.shade300, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.hourglass_empty,
                      color: Colors.blueGrey.shade700, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cadastro Sobrestado (Pré)',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sem prazo final calculado e sem prioridade de Secretário / DP estadual '
                          'até você complementar o registro como liminar.',
                          style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: Colors.grey.shade800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Data e hora de recebimento *'),
          subtitle: Text(
            _dataReceb == null
                ? 'Obrigatório — use o calendário e o relógio para informar'
                : dfDataHora.format(_dataReceb!),
            style: TextStyle(
              color: _dataReceb == null ? Colors.orange.shade900 : null,
              fontWeight: _dataReceb == null ? FontWeight.w600 : null,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Data',
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: _salvando ? null : _pickData,
              ),
              IconButton(
                tooltip: 'Horário',
                icon: const Icon(Icons.access_time_outlined),
                onPressed: (_salvando || _dataReceb == null)
                    ? null
                    : _pickHoraRecebimento,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Divider(height: 1, color: Colors.grey.shade300),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final w = size.width;
    final h = size.height;
    final insetH = w >= 900 ? 36.0 : w >= 600 ? 20.0 : 12.0;
    final maxW = (w - insetH * 2).clamp(320.0, 1280.0);

    final viewBottom = MediaQuery.viewInsetsOf(context).bottom;
    final maxVH = (h - pad.vertical - viewBottom).clamp(400.0, h);
    final maxH = maxVH * 0.92;
    final maxHeight = maxH.clamp(560.0, 1040.0);

    return Dialog(
      insetPadding:
          EdgeInsets.symmetric(horizontal: insetH, vertical: 24),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
                padding:
                    const EdgeInsets.fromLTRB(22, 16, 8, 8),
              child: Row(
                children: [
                  Icon(
                    widget.liminarParaEdicao == null
                        ? Icons.add_circle_outline
                        : Icons.edit_outlined,
                    color: SisLiminarTheme.primaryBlue,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.liminarParaEdicao == null
                              ? (_cadastroPreliminarNovo
                                  ? 'Novo Sobrestado (Pré)'
                                  : 'Nova liminar')
                              : (widget.liminarParaEdicao!.isPreliminar
                                  ? 'Editar Sobrestado (Pré)'
                                  : 'Editar liminar'),
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        if (_promoverPreliminarEdicao &&
                            widget.liminarParaEdicao?.isPreliminar == true)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              'Complementando como liminar (prioridades obrigatórias).',
                              style: TextStyle(
                                fontSize: 12,
                                color: SisLiminarTheme.sidebarBg,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.liminarParaEdicao?.isPreliminar == true)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: TextButton(
                        onPressed: _salvando
                            ? null
                            : () {
                                setState(() {
                                  _promoverPreliminarEdicao =
                                      !_promoverPreliminarEdicao;
                                });
                                if (_promoverPreliminarEdicao) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Preencha prioridade no cadastro, DP estadual e vínculo ao Secretário, se aplicável.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        child: Text(
                          _promoverPreliminarEdicao
                              ? 'Só pré'
                              : 'Virar liminar',
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: _salvando ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _blocoMetadadosRegistro(context),
                      const SizedBox(height: 20),
                      _blocoInicioFormularioLiminar(context),
                      Text(
                        'Paciente *',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Inclua uma ou mais pessoas na ordem desejada (o primeiro é o paciente principal na liminar). '
                        'Indique ao lado de cada nome se é adulto ou criança neste processo. '
                        'Use a busca ou cadastre um novo paciente — «Cadastrar novo paciente» fica sempre visível.',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade700),
                      ),
                      const SizedBox(height: 12),
                      for (final id in _pacientesOrdemIds) ...[
                        Builder(
                          builder: (context) {
                            final pac = _pacientesCache[id];
                            final cls = _pacienteClassEtaria[id] ??
                                PacienteClassificacaoEtariaVinculoLiminar
                                    .adulto;
                            return Card(
                              margin: EdgeInsets.zero,
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 10, 4, 10),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                pac?.nomeCompleto ??
                                                    'Carregando paciente…',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                pac == null
                                                    ? '—'
                                                    : '${pac.sexo == 'M' ? 'Masculino' : 'Feminino'} · '
                                                        '${pac.cpfCns?.isNotEmpty == true ? pac.cpfCns : 'sem documento'}',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.grey.shade800,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Remover da lista',
                                          icon: const Icon(Icons.close),
                                          onPressed: _salvando
                                              ? null
                                              : () =>
                                                  _removerPacienteDaLista(id),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Classificação nesta liminar',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        ChoiceChip(
                                          label: Text(
                                            PacienteClassificacaoEtariaVinculoLiminar
                                                .adulto.labelPt,
                                          ),
                                          selected: cls ==
                                              PacienteClassificacaoEtariaVinculoLiminar
                                                  .adulto,
                                          onSelected: _salvando
                                              ? null
                                              : (v) {
                                                  if (v) {
                                                    _definirClassEtariaPaciente(
                                                      id,
                                                      PacienteClassificacaoEtariaVinculoLiminar
                                                          .adulto,
                                                    );
                                                  }
                                                },
                                        ),
                                        ChoiceChip(
                                          label: Text(
                                            PacienteClassificacaoEtariaVinculoLiminar
                                                .crianca.labelPt,
                                          ),
                                          selected: cls ==
                                              PacienteClassificacaoEtariaVinculoLiminar
                                                  .crianca,
                                          onSelected: _salvando
                                              ? null
                                              : (v) {
                                                  if (v) {
                                                    _definirClassEtariaPaciente(
                                                      id,
                                                      PacienteClassificacaoEtariaVinculoLiminar
                                                          .crianca,
                                                    );
                                                  }
                                                },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _salvando ? null : _abrirCadastroPaciente,
                          icon: const Icon(Icons.person_add_outlined),
                          label: const Text('Cadastrar novo paciente'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _buscaPac,
                        decoration: InputDecoration(
                          labelText:
                              'Buscar paciente por nome ou CPF/CNS para vincular à lista',
                          hintText: 'Mínimo 2 letras ou 4 dígitos para buscar',
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.search),
                            tooltip: 'Buscar',
                            onPressed: _salvando || _buscandoPaciente
                                ? null
                                : _buscarPacientes,
                          ),
                        ),
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _buscarPacientes(),
                      ),
                      if (_buscandoPaciente)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(minHeight: 2),
                        ),
                      Builder(
                        builder: (context) {
                          final lista = _resultadosPacienteSemJaVinculados();
                          if (lista.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),
                              Text(
                                'Resultados (${lista.length})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxHeight: 220),
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  itemCount: lista.length,
                                  itemBuilder: (context, i) {
                                    final p = lista[i];
                                    return ListTile(
                                      dense: true,
                                      title: Text(p.nomeCompleto),
                                      subtitle: Text(p.cpfCns ?? '—'),
                                      trailing: const Icon(
                                          Icons.touch_app_outlined,
                                          size: 20),
                                      onTap: _salvando
                                          ? null
                                          : () => _definirPaciente(p),
                                    );
                                  },
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (_pacientesOrdemIds.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _salvando
                                ? null
                                : _informarDataNascimentoPaciente,
                            icon: const Icon(Icons.cake_outlined, size: 20),
                            label: Text(
                              _pacientePrincipalParaFaixa?.dataNascimento !=
                                      null
                                  ? 'Alterar data de nascimento (paciente principal)'
                                  : 'Informar data de nascimento (paciente principal)',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.purple.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.purple.shade100),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.groups_outlined,
                                      size: 20, color: Colors.purple.shade800),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Faixa etária da liminar *',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: Colors.purple.shade900,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if (_faixaPorDataNascimento &&
                                  _pacientePrincipalParaFaixa?.dataNascimento !=
                                      null) ...[
                                Text(
                                  'Calculada automaticamente pela data de nascimento '
                                  '(${DateFormat('dd/MM/yyyy', 'pt_BR').format(_pacientePrincipalParaFaixa!.dataNascimento!)}) '
                                  'e pela data de recebimento desta liminar.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: Colors.grey.shade800),
                                ),
                                const SizedBox(height: 8),
                                Chip(
                                  label: Text(
                                    _faixaEtariaLiminar?.labelPt ?? '—',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                  backgroundColor: Colors.purple.shade100,
                                ),
                              ] else ...[
                                Text(
                                  _pacientePrincipalParaFaixa
                                              ?.faixaEtariaCadastroSemDn !=
                                          null
                                      ? 'Sem data de nascimento no cadastro: o valor salvo no paciente será atualizado se você alterar abaixo. '
                                          'Referência: criança até 11 anos, adolescente 12–17, adulto 18–59, idoso 60+ (ECA / uso SES).'
                                      : 'Sem data de nascimento: escolha a faixa; ela será gravada no cadastro do paciente para as próximas liminares.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: Colors.grey.shade800),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final fx in FaixaEtariaLiminar.values)
                                      FilterChip(
                                        label: Text(fx.labelPt),
                                        selected: _faixaEtariaLiminar == fx,
                                        onSelected: _salvando
                                            ? null
                                            : (v) {
                                                if (v) {
                                                  setState(() {
                                                    _faixaEtariaLiminar = fx;
                                                    _faixaPorDataNascimento =
                                                        false;
                                                  });
                                                }
                                              },
                                        selectedColor: Colors.purple.shade200,
                                        checkmarkColor: Colors.purple.shade900,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      Text(
                        'O que se pede na liminar *',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Você pode marcar várias categorias ao mesmo tempo. Se não marcar nenhuma, '
                        'a classificação gravada seguirá os itens que você adicionar abaixo. '
                        'Com o chip já selecionado e itens compatíveis na tabela, toque de novo no mesmo chip '
                        'para incluir outro — sem precisar desmarcar (em Procedimento, apenas busca SIGTAP). '
                        'Insumos: cadastro manual com sugestões dos textos já usados neste aparelho. '
                        'Busca por leito: classificação CNES (internação, críticos ou hospital-dia) e encaminhamento à pasta Procedimento (ATCRUE). '
                        'Transferência hospitalar: mesmo encaminhamento (ATCRUE); inclua detalhe opcional no diálogo. '
                        'Home Care abre o formulário dedicado. '
                        'Para incluir outro item do mesmo tipo, toque de novo no mesmo chip.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      if (_componentes.isEmpty &&
                          _componentesInferidosDosItens().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Nenhum chip marcado: ao salvar, vale a classificação sugerida pelos itens já incluídos.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: Colors.teal.shade900,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _componentesOpcoes.map((c) {
                          final sel = _componentes.contains(c);
                          return FilterChip(
                            label: Text(c),
                            selected: sel,
                            showCheckmark: true,
                            onSelected: _salvando
                                ? null
                                : (v) {
                                    _onChipComponente(c, v);
                                  },
                            selectedColor: SisLiminarTheme.sidebarActive
                                .withValues(alpha: 0.16),
                            checkmarkColor: SisLiminarTheme.sidebarBg,
                          );
                        }).toList(),
                      ),
                      if (_componentes.contains(_componenteAcolhimento)) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _salvando ? null : _editarAcolhimento,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: Text(
                              'Editar itens de Acolhimento '
                              '(${contarItensAcolhimento(_acolhimentoPorCategoria)} selecionado(s))',
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      LiminarAtendimentoItensEditor(
                        itens: _atendimentoItens,
                        setores: _setores,
                        onChanged: (v) => setState(() {
                          _atendimentoItens
                            ..clear()
                            ..addAll(v);
                          _rebuildAcolhimentoMapFromItens();
                          _removerChipsDeCategoriasSemItens();
                          _sincronizarChipsComInferenciaDosItens();
                          _atualizarInferenciaPrioridade();
                        }),
                      ),
                      if (!_gravarComoPreliminar) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.shade100),
                          ),
                          child: Theme(
                            data: Theme.of(context).copyWith(
                              dividerColor: Colors.transparent,
                              splashColor: Colors.blue.withValues(alpha: 0.2),
                            ),
                            child: ExpansionTile(
                              initiallyExpanded: false,
                              tilePadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              childrenPadding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              iconColor: Colors.blue.shade800,
                              collapsedIconColor: Colors.blue.shade800,
                              leading: Icon(
                                Icons.auto_awesome,
                                size: 20,
                                color: Colors.blue.shade800,
                              ),
                              title: Text(
                                'Sugestão automática: ${_inferenciaPrioridade.prioridade.labelPt}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.blue.shade900,
                                  fontSize: 13,
                                ),
                              ),
                              children: [
                                SelectableText(
                                  _inferenciaPrioridade.textoExplicativo,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: Colors.grey.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Prioridade no cadastro *',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                  ),
                                ),
                                if (_prioridadeManual)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Manual',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (_prioridadeManual) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: _salvando
                                      ? null
                                      : () => setState(() {
                                            _prioridadeManual = false;
                                            _atualizarInferenciaPrioridade();
                                          }),
                                  icon: const Icon(Icons.refresh,
                                      size: 18,
                                      color: SisLiminarTheme.sidebarActive),
                                  label: Text(
                                    'Voltar à sugestão automática (${_inferenciaPrioridade.prioridade.labelPt})',
                                    style: const TextStyle(
                                        color: SisLiminarTheme.sidebarActive),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            SegmentedButton<PrioridadeLiminar>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment<PrioridadeLiminar>(
                                  value: PrioridadeLiminar.emergencia,
                                  label: Text(
                                      PrioridadeLiminar.emergencia.labelPt),
                                  icon: const Icon(Icons.emergency_outlined,
                                      size: 18),
                                ),
                                ButtonSegment<PrioridadeLiminar>(
                                  value: PrioridadeLiminar.urgencia,
                                  label:
                                      Text(PrioridadeLiminar.urgencia.labelPt),
                                  icon:
                                      const Icon(Icons.priority_high, size: 18),
                                ),
                                ButtonSegment<PrioridadeLiminar>(
                                  value: PrioridadeLiminar.eletivo,
                                  label:
                                      Text(PrioridadeLiminar.eletivo.labelPt),
                                  icon: const Icon(Icons.event_note_outlined,
                                      size: 18),
                                ),
                              ],
                              selected: {_prio},
                              onSelectionChanged: _salvando
                                  ? null
                                  : (Set<PrioridadeLiminar> s) {
                                      if (s.isEmpty) return;
                                      setState(() {
                                        _prio = s.first;
                                        _prioridadeManual = true;
                                      });
                                    },
                              multiSelectionEnabled: false,
                              emptySelectionAllowed: false,
                              style: SegmentedButton.styleFrom(
                                selectedBackgroundColor: SisLiminarTheme
                                    .sidebarActive
                                    .withValues(alpha: 0.2),
                                selectedForegroundColor:
                                    SisLiminarTheme.sidebarBg,
                                side: BorderSide(color: Colors.grey.shade400),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.teal.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.teal.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.flag_outlined,
                                      size: 22, color: Colors.teal.shade800),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Prioridade DP estadual',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: Colors.teal.shade900,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Escala estadual de tramitação e prazo (ex.: DP / protocolo), independente da prioridade clínica SUS acima.',
                                          style: TextStyle(
                                            fontSize: 12,
                                            height: 1.35,
                                            color: Colors.grey.shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final p in PrioridadeDpEstadual.values)
                                    FilterChip(
                                      label: Text(p.dbValue),
                                      selected: _prioridadeDp == p,
                                      showCheckmark: true,
                                      checkmarkColor: Colors.teal.shade900,
                                      selectedColor: Colors.teal.shade200,
                                      side: BorderSide(
                                        color: _prioridadeDp == p
                                            ? Colors.teal.shade600
                                            : Colors.teal.shade200,
                                      ),
                                      labelStyle: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: _prioridadeDp == p
                                            ? Colors.teal.shade900
                                            : Colors.grey.shade800,
                                      ),
                                      onSelected: _salvando
                                          ? null
                                          : (v) {
                                              if (v) {
                                                setState(() {
                                                  _prioridadeDp = p;
                                                  if (p ==
                                                      PrioridadeDpEstadual.p0) {
                                                    _prioridadeDpP0Horas = 24;
                                                  }
                                                });
                                              }
                                            },
                                    ),
                                ],
                              ),
                              if (_prioridadeDp == PrioridadeDpEstadual.p0) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Prazo DP P0 (horas corridas desde recebimento)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: Colors.teal.shade900,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final nh in const [2, 6, 12, 24])
                                      FilterChip(
                                        label: Text('$nh h'),
                                        selected: _prioridadeDpP0Horas == nh,
                                        showCheckmark: true,
                                        checkmarkColor: Colors.teal.shade900,
                                        selectedColor: Colors.teal.shade200,
                                        side: BorderSide(
                                          color: _prioridadeDpP0Horas == nh
                                              ? Colors.teal.shade600
                                              : Colors.teal.shade200,
                                        ),
                                        onSelected: _salvando
                                            ? null
                                            : (sel) {
                                                if (sel) {
                                                  setState(() =>
                                                      _prioridadeDpP0Horas =
                                                          nh);
                                                }
                                              },
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: _corDpEstadual(_prioridadeDp)
                                          .withValues(alpha: 0.45)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _prioridadeDp.tituloLinha,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: _corDpEstadual(_prioridadeDp),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _prioridadeDp.descricaoDetalhada,
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.4,
                                        color: Colors.grey.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Natureza *',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Judicial: CNJ, comarca e vara obrigatórios. '
                            'Extrajudicial: CNJ, comarca e vara opcionais (podem ficar em branco). '
                            'Em ambos os casos é gerado um protocolo de registro ao salvar.',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<NaturezaLiminar>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment<NaturezaLiminar>(
                                value: NaturezaLiminar.judicial,
                                label: Text(NaturezaLiminar.judicial.labelPt),
                                icon:
                                    const Icon(Icons.gavel_outlined, size: 18),
                              ),
                              ButtonSegment<NaturezaLiminar>(
                                value: NaturezaLiminar.extrajudicial,
                                label:
                                    Text(NaturezaLiminar.extrajudicial.labelPt),
                                icon: const Icon(Icons.handshake_outlined,
                                    size: 18),
                              ),
                            ],
                            selected: {_natureza},
                            onSelectionChanged: _salvando
                                ? null
                                : (Set<NaturezaLiminar> s) {
                                    if (s.isEmpty) return;
                                    final nova = s.first;
                                    setState(() {
                                      _natureza = nova;
                                      _formKey.currentState?.validate();
                                    });
                                  },
                            multiSelectionEnabled: false,
                            emptySelectionAllowed: false,
                            style: SegmentedButton.styleFrom(
                              selectedBackgroundColor: SisLiminarTheme
                                  .sidebarActive
                                  .withValues(alpha: 0.2),
                              selectedForegroundColor:
                                  SisLiminarTheme.sidebarBg,
                              side: BorderSide(color: Colors.grey.shade400),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _numeroOficio,
                        decoration: const InputDecoration(
                          labelText: 'Número do ofício',
                          border: OutlineInputBorder(),
                          hintText:
                              'Ex.: OFÍCIO Nº 15/2026/DGP/SETOR ou texto livre',
                          helperText:
                              'Opcional. Sugestão (Manual de Redação): OFÍCIO Nº sequencial/ano/siglas separadas por /.',
                          counterText: '',
                        ),
                      ),
                      Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            'Qual o formato do número do ofício?',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          childrenPadding: const EdgeInsets.only(bottom: 8),
                          children: [
                            SelectableText(
                              'Conforme o Manual de Redação da Presidência: o documento é identificado como '
                              'OFÍCIO (sempre em maiúsculas), seguido de Nº, do número sequencial sem zeros à esquerda '
                              '(ex.: 5 e não 005), da barra, do ano com quatro dígitos e das siglas da unidade emissora, '
                              'separadas por barra quando houver mais de um nível.\n\n'
                              'Exemplo: OFÍCIO Nº 15/2026/DGP/SETOR',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _procJud,
                        keyboardType: TextInputType.number,
                        inputFormatters: [ProcessoJudicialCnjInputFormatter()],
                        decoration: InputDecoration(
                          labelText: _natureza == NaturezaLiminar.judicial
                              ? 'Número do processo judicial (CNJ) *'
                              : 'Número do processo judicial (CNJ)',
                          border: const OutlineInputBorder(),
                          hintText:
                              'Ex.: 0001234-56.2025.8.11.0123 ou só os 20 dígitos',
                          helperText: _natureza == NaturezaLiminar.judicial
                              ? 'Numeração Única CNJ: 20 dígitos (com ou sem pontuação). '
                                  'Não é permitido cadastro duplicado.'
                              : 'Opcional para natureza extrajudicial. Se preencher, use os 20 dígitos.',
                          counterText: '',
                        ),
                        validator: (v) {
                          final t = v?.trim() ?? '';
                          if (_natureza == NaturezaLiminar.extrajudicial) {
                            if (t.isEmpty) return null;
                            if (!processoJudicialCnjVinteDigitos(t)) {
                              return 'Informe os 20 dígitos ou deixe em branco.';
                            }
                            return null;
                          }
                          if (t.isEmpty) {
                            return 'Obrigatório quando a natureza é Judicial';
                          }
                          if (!processoJudicialCnjVinteDigitos(t)) {
                            return 'Informe os 20 dígitos da Numeração Única (Res. CNJ 65/2008).';
                          }
                          return null;
                        },
                      ),
                      Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            'Como é o número CNJ?',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          childrenPadding: const EdgeInsets.only(bottom: 8),
                          children: [
                            SelectableText(
                              'O número segue o padrão de Numeração Única do CNJ (Resolução CNJ nº 65/2008): '
                              '20 dígitos no formato NNNNNNN-DD.AAAA.J.TR.OOOO.\n\n'
                              '• NNNNNNN (7): sequencial na unidade de origem (reinicia a cada ano).\n'
                              '• DD (2): dígitos verificadores (módulo 97 base 10).\n'
                              '• AAAA (4): ano de ajuizamento.\n'
                              '• J (1): segmento — ex.: 8 = Justiça Estadual; 4 Federal; 5 Trabalho; 6 Eleitoral; etc.\n'
                              '• TR (2): código do tribunal no segmento — TJMT (Mato Grosso) = 11; MG=13, SP=26, RS=21.\n'
                              '• OOOO (4): unidade de origem (comarca/vara; tabela de cada tribunal).\n\n'
                              'Exemplo: 0001234-56.2025.8.11.0123',
                              style: TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: Colors.grey.shade800),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildComarcaTjDropdown(context)),
                          const SizedBox(width: 12),
                          Expanded(child: _buildVaraTjField(context)),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 4),
                        child: Text(
                          _comarcaVaraObrigatorias
                              ? 'Selecione primeiro a comarca (OK/X indica se já há varas cadastradas); '
                                  'em seguida escolha a vara ou descreva manualmente se aparecer o campo livre.'
                              : 'Para natureza extrajudicial, comarca e vara são opcionais. '
                                  'Se preencher a comarca, pode escolher ou descrever a vara; caso contrário deixe vazio.',
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: Colors.grey.shade700),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _valor,
                        decoration: const InputDecoration(
                          labelText: 'Valor da causa',
                          border: OutlineInputBorder(),
                          prefixText: 'R\$ ',
                          hintText: '0,00',
                          helperText:
                              'Real brasileiro: digite só números; milhares com ponto e centavos com vírgula.',
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [MoedaBrInputFormatter()],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _apenso,
                        keyboardType: TextInputType.number,
                        inputFormatters: [SesProProcessoInputFormatter()],
                        decoration: const InputDecoration(
                          labelText: 'Processo apenso',
                          border: OutlineInputBorder(),
                          hintText:
                              'Digite só números · ex.: 202616052 → SES-PRO-2026/16052',
                          helperText:
                              'Mesmo formato automático SES-PRO-AAAA/número do processo principal. Opcional.',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          if (normalizarProcessoSesPro(v) == null) {
                            return 'Informe ano (4 dígitos) e a inscrição (após a /), só números.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _procInicial,
                        keyboardType: TextInputType.number,
                        inputFormatters: [ProcessoJudicialCnjInputFormatter()],
                        decoration: const InputDecoration(
                          labelText: 'Processo inicial',
                          border: OutlineInputBorder(),
                          hintText:
                              'Opcional · Numeração Única CNJ (20 dígitos)',
                          helperText:
                              'Opcional. Mesmo formato do CNJ; diferente do campo «Número do processo judicial», quando fizer sentido no caso.',
                          counterText: '',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return null;
                          }
                          if (!processoJudicialCnjVinteDigitos(v)) {
                            return 'Informe os 20 dígitos do CNJ ou deixe em branco.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildCampoRepresentante(context),
                      const SizedBox(height: 12),
                      _buildPatronoSelector(context),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.flag_outlined,
                          color: Colors.blueGrey.shade600,
                        ),
                        title: const Text('Status de fase'),
                        subtitle: Text(
                          'Após o registro: '
                          '${ClassificacaoStatusProcesso.atendimentoInicialPrestado.labelPt}. '
                          'Esse indicador é automático no cadastro.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.liminarParaEdicao == null)
                    Text(
                      'Ao salvar uma nova liminar, o envio ao assessor jurídico e o início do fluxo são registrados automaticamente.',
                      style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: Colors.grey.shade700),
                    )
                  else
                    Text(
                      'As alterações entram no histórico da liminar com data, hora e identificação do usuário logado.',
                      style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: Colors.grey.shade700),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton(
                        onPressed:
                            _salvando ? null : () => Navigator.pop(context),
                        child: const Text('Cancelar'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _salvando ? null : _salvar,
                        style: FilledButton.styleFrom(
                          backgroundColor: SisLiminarTheme.sidebarBg,
                        ),
                        icon: _salvando
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          _salvando ? 'Salvando...' : 'Salvar',
                        ),
                      ),
                    ],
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

Color _corDpEstadual(PrioridadeDpEstadual p) {
  return switch (p) {
    PrioridadeDpEstadual.p0 => Colors.red.shade700,
    PrioridadeDpEstadual.p1 => Colors.deepOrange.shade700,
    PrioridadeDpEstadual.p2 => Colors.amber.shade800,
    PrioridadeDpEstadual.p3 => Colors.blueGrey.shade600,
  };
}
