import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../../utils/input_formatters.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_acolhimento_catalog.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_prioridade_inferencia.dart';
import '../domain/liminar_rules.dart';
import 'cadastro_paciente_liminar_dialog.dart';
import 'sis_liminar_theme.dart';
import 'widgets/liminar_acolhimento_picker_dialog.dart';
import 'widgets/liminar_atendimento_itens_editor.dart';
import 'widgets/liminar_insumo_manual_dialog.dart';
import 'widgets/liminar_home_care_form_dialog.dart';
import 'widgets/liminar_inclusao_itens_aux.dart';
import 'widgets/liminar_medicamento_busca_unificada_dialog.dart';
import 'widgets/liminar_patrono_picker_dialog.dart';
import 'widgets/liminar_sigtap_busca_dialog.dart';
import 'widgets/liminar_vara_tjmt_picker_dialog.dart';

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

class _NovaLiminarDialog extends StatefulWidget {
  const _NovaLiminarDialog({
    required this.repo,
    this.usuarioLogado,
    required this.onCadastrado,
    this.onAbrirLiminarExistente,
  });

  final LiminaresRepository repo;
  final UsuarioModel? usuarioLogado;
  final VoidCallback onCadastrado;
  final void Function(String liminarId)? onAbrirLiminarExistente;

  @override
  State<_NovaLiminarDialog> createState() => _NovaLiminarDialogState();
}

class _NovaLiminarDialogState extends State<_NovaLiminarDialog> {
  final _formKey = GlobalKey<FormState>();
  final _sigadoc = TextEditingController();
  final _buscaPac = TextEditingController();
  final _procJud = TextEditingController();
  final _vara = TextEditingController();
  final _apenso = TextEditingController();
  final _valor = TextEditingController();
  final _rep = TextEditingController();

  /// Rótulo institucional (ver [kPatronoOpcoesLiminar]); `null` = não informado.
  String? _patrono;
  final _situacaoCompl = TextEditingController();
  List<LiminarSetor> _setores = [];
  String? _setorId;
  ClassificacaoSituacaoTipo? _classificacaoSituacao;
  bool _carregandoSetores = false;

  /// CID, diagnóstico, fatos da petição — alimenta a classificação automática (Portaria 2048 / risco).
  final _contextoPrioridade = TextEditingController();

  PrioridadeLiminar _prio = PrioridadeLiminar.eletivo;
  PrioridadeDpEstadual _prioridadeDp = PrioridadeDpEstadual.p3;

  /// Quando true, não sobrescreve [_prio] ao mudar os itens solicitados.
  bool _prioridadeManual = false;
  PrioridadeInferidaResult _inferenciaPrioridade =
      inferirPrioridadePorItens(const []);
  LiminarPaciente? _pacienteSelecionado;

  /// Faixa efetiva desta liminar (persistida em `liminares.faixa_etaria`).
  FaixaEtariaLiminar? _faixaEtariaLiminar;

  /// `true` quando derivada apenas da data de nascimento do paciente.
  bool _faixaPorDataNascimento = false;
  List<LiminarPaciente> _resultadosPaciente = [];
  bool _buscandoPaciente = false;
  String _meio = 'SigaDoc';
  SituacaoGeralLiminar _situacaoGeral = SituacaoGeralLiminar.naoCumprido;
  DateTime _dataReceb = DateTime.now();
  Timer? _relogioRegistro;
  String? _assessorId;
  List<UsuarioModel> _usuarios = [];
  bool _carregandoUsers = true;
  bool _salvando = false;
  String? _erroUsers;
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
  static const _componentesOpcoes = <String>[
    _componenteMedicamento,
    _componenteInsumos,
    _componenteProcedimento,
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

  FaixaEtariaConsulta? get _faixaConsultaTravadaLiminar =>
      faixaConsultaTravadaParaPaciente(
        referencia:
            DateTime(_dataReceb.year, _dataReceb.month, _dataReceb.day),
        pacienteDataNascimento: _pacienteSelecionado?.dataNascimento,
        faixaCadastroOuLiminarSemDn: _pacienteSelecionado?.dataNascimento == null
            ? (_faixaEtariaLiminar ??
                _pacienteSelecionado?.faixaEtariaCadastroSemDn)
            : null,
      );

  Future<void> _abrirHomeCareFormulario() async {
    final form = await showLiminarHomeCareFormDialog(context);
    if (!mounted || form == null) return;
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
    if (!mounted || item == null) return;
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
      if (mounted) setState(() {});
    });
    _atualizarInferenciaPrioridade();
    _rep.addListener(_onRepresentanteChanged);
    _carregarUsuarios();
    _carregarComarcasTj();
    _carregarRepresentantes();
    _carregarSetores();
  }

  Future<void> _carregarSetores() async {
    setState(() => _carregandoSetores = true);
    try {
      final list = await widget.repo.listarSetoresLiminar();
      if (!mounted) return;
      setState(() {
        _setores = list;
        _carregandoSetores = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _setores = [];
          _carregandoSetores = false;
        });
      }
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
      contextoClinicoAdicional: _contextoPrioridade.text,
    );
    if (!_prioridadeManual) {
      _prio = _inferenciaPrioridade.prioridade;
    }
  }

  /// Categorias deduzidas dos itens em «Itens solicitados» (quando nenhum chip está marcado, estas prevalecem na gravação).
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

  int _quantidadeItensAcolhimentoNaLista() =>
      _atendimentoItens.where((i) => i.tipo == LiminarAtendimentoTipo.acolhimento).length;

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
        final tem = _atendimentoItens.any((i) => i.tipo == LiminarAtendimentoTipo.insumoCatmat);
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
        final tem = _atendimentoItens.any((i) => i.tipo == LiminarAtendimentoTipo.homeCare);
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
      if (!mounted || r == null) return;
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
    if (!mounted || item == null) return;
    setState(() {
      final dup = _atendimentoItens.any((i) => liminarItensInsumoMesmaChave(i, item));
      if (!dup) _atendimentoItens.add(item);
      _sincronizarChipsComInferenciaDosItens();
      _atualizarInferenciaPrioridade();
    });
  }

  /// Busca unificada CATMED + SIGTAP grupo 06 — após marcar o chip [Medicamento].
  Future<void> _abrirFluxoMedicamentoPosSelecionarChip() async {
    if (!mounted || _salvando) return;
    final pick = await showLiminarMedicamentoBuscaUnificadaDialog(context);
    if (!mounted || pick == null) return;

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
              (i.catmedDescritivo ?? '').trim().toLowerCase() == desc.toLowerCase(),
        );
        if (!dup) {
          _atendimentoItens.add(
            LiminarAtendimentoItem.medicamentoManualNaoPadronizado(descricao: desc),
          );
        }
        _sincronizarChipsComInferenciaDosItens();
        _atualizarInferenciaPrioridade();
      });
    }
  }

  /// Abre a busca SIGTAP (mesma base do cadastro) e inclui o procedimento em [_atendimentoItens].
  Future<void> _abrirSigtapParaIncluirProcedimento() async {
    if (!mounted || _salvando) return;
    final p = await showLiminarSigtapBuscaDialog(context);
    if (!mounted || p == null) return;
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

  Future<void> _carregarUsuarios() async {
    try {
      final list = await UsuarioRepository().getUsuarios();
      list.sort((a, b) => a.nome.compareTo(b.nome));
      if (mounted) {
        setState(() {
          _usuarios = list.where((u) => u.podeSerAssessorLiminares).toList();
          _carregandoUsers = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregandoUsers = false;
          _erroUsers = '$e';
        });
      }
    }
  }

  @override
  void dispose() {
    _sigadoc.dispose();
    _buscaPac.dispose();
    _procJud.dispose();
    _vara.dispose();
    _apenso.dispose();
    _valor.dispose();
    _rep.removeListener(_onRepresentanteChanged);
    _rep.dispose();
    _situacaoCompl.dispose();
    _contextoPrioridade.dispose();
    _relogioRegistro?.cancel();
    super.dispose();
  }

  double? _parseValor() => moedaBrParaDoubleOpcional(_valor.text.trim());

  String? _rotuloSetorCompetenteParaGravar() {
    if (_setorId == null) return null;
    for (final s in _setores) {
      if (s.id == _setorId) return '${s.sigla} — ${s.descricao}';
    }
    return null;
  }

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

  Future<void> _abrirCadastroPaciente() async {
    final p =
        await showCadastroPacienteLiminarDialog(context, repo: widget.repo);
    if (!mounted) return;
    if (p != null) await _definirPaciente(p);
  }

  void _sincronizarFaixaEtaria() {
    final p = _pacienteSelecionado;
    if (p == null) {
      _faixaEtariaLiminar = null;
      _faixaPorDataNascimento = false;
      return;
    }
    final ref = DateTime(_dataReceb.year, _dataReceb.month, _dataReceb.day);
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

  Future<void> _definirPaciente(LiminarPaciente? resumo) async {
    if (resumo == null) {
      setState(() {
        _pacienteSelecionado = null;
        _sincronizarFaixaEtaria();
      });
      return;
    }
    final full = await widget.repo.pacienteLiminarPorId(resumo.id) ?? resumo;
    if (!mounted) return;
    setState(() {
      _pacienteSelecionado = full;
      _resultadosPaciente = [];
      _buscaPac.clear();
      _sincronizarFaixaEtaria();
    });
  }

  Future<void> _informarDataNascimentoPaciente() async {
    final p0 = _pacienteSelecionado;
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
        _pacienteSelecionado = atualizado;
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

  Future<void> _salvar({bool notificarAssessorParaInicioFluxo = false}) async {
    if (_pacienteSelecionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Selecione um paciente (busca) ou cadastre um novo antes de salvar a liminar.'),
        ),
      );
      return;
    }
    if (_componentesEfetivos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Indique o pedido: marque ao menos uma categoria acima ou inclua itens em «Itens solicitados» '
            '(Medicamento, Insumos, Procedimento, Home Care, Acolhimento e/ou Especialidade Médica).',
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
    final procNorm = normalizarProcessoSesPro(_sigadoc.text);
    if (procNorm == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Processo inválido: informe ano (4 dígitos) e o número após a barra.'),
        ),
      );
      return;
    }

    final jaExiste = await widget.repo.liminarPorProcessoSigadoc(procNorm);
    if (jaExiste != null) {
      await _oferecerAbrirLiminarExistente(procNorm, jaExiste);
      return;
    }

    final judNorm = digitosNumeroProcessoJudicial(_procJud.text);
    if (judNorm.length == 20) {
      final jaJud =
          await widget.repo.liminarPorProcessoJudicialNormalizado(judNorm);
      if (jaJud != null) {
        await _oferecerAbrirLiminarExistentePorJudicial(jaJud);
        return;
      }
    }

    if (!mounted) return;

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
    final comarcaFinal = comSel.rotulo;
    late final String varaFinal;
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
          const SnackBar(content: Text('Vara inválida. Selecione novamente.')),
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

    setState(() => _salvando = true);
    try {
      if (!_faixaPorDataNascimento &&
          _pacienteSelecionado!.dataNascimento == null) {
        await widget.repo.atualizarDemografiaPacienteLiminar(
          pacienteId: _pacienteSelecionado!.id,
          faixaSemDataNascimento: _faixaEtariaLiminar,
        );
        final rec =
            await widget.repo.pacienteLiminarPorId(_pacienteSelecionado!.id);
        if (rec != null && mounted) {
          setState(() => _pacienteSelecionado = rec);
        }
      }
      UsuarioModel? assessor;
      if (_assessorId != null) {
        for (final u in _usuarios) {
          if (u.id == _assessorId) {
            assessor = u;
            break;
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

      final registradoEm = DateTime.now();
      final dto = LiminarCadastroDto(
        processoSigadoc: procNorm,
        pacienteId: _pacienteSelecionado!.id,
        representante: repGravar,
        componente: _montarComponenteParaGravar(),
        atendimentoItens: List<LiminarAtendimentoItem>.from(_atendimentoItens),
        prioridade: _prio,
        prioridadeDpEstadual: _prioridadeDp,
        faixaEtaria: _faixaEtariaLiminar!.dbValue,
        processoJudicial: _procJud.text.trim(),
        natureza: _natureza,
        patrono: _patrono == null || _patrono!.trim().isEmpty
            ? null
            : _patrono!.trim(),
        vara: varaFinal,
        comarca: comarcaFinal,
        assessorJuridicoId: assessor?.id,
        assessorJuridicoNome: assessor?.nome ?? '—',
        dataRecebimento:
            DateTime(_dataReceb.year, _dataReceb.month, _dataReceb.day),
        meioRecebimento: _meio,
        situacaoGeral: _situacaoGeral,
        registradoEm: registradoEm,
        registranteNome: nomeReg,
        registranteMatricula: matReg,
        processoApenso:
            _apenso.text.trim().isEmpty ? null : _apenso.text.trim(),
        valorCausa: _parseValor(),
        setorCompetente: _rotuloSetorCompetenteParaGravar(),
        setorCompetenteId: _setorId,
        classificacaoSituacao: _classificacaoSituacao,
        classificacaoSituacaoComplemento:
            _classificacaoSituacao == null ? null : _situacaoCompl.text.trim(),
        urgencia: false,
        notificarAssessorParaInicioFluxo: notificarAssessorParaInicioFluxo,
      );
      await widget.repo.criarLiminar(
        dto,
        operadorNome: widget.usuarioLogado?.nome ?? 'Usuário',
        operadorId: widget.usuarioLogado?.id,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onCadastrado();
    } on PostgrestException catch (e) {
      if (!mounted) return;
      final dup = e.message.contains('liminares_processo_sigadoc_unique') ||
          e.message.toLowerCase().contains('duplicate') ||
          e.code == '23505';
      if (dup) {
        final procNorm = normalizarProcessoSesPro(_sigadoc.text);
        if (procNorm != null) {
          final ex = await widget.repo.liminarPorProcessoSigadoc(procNorm);
          if (ex != null) {
            await _oferecerAbrirLiminarExistente(procNorm, ex);
            return;
          }
        }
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
              'Já existe liminar com este número (SIGADOC ou processo judicial CNJ).',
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
    final d = await showDatePicker(
      context: context,
      initialDate: _dataReceb,
      firstDate: DateTime(2018),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) {
      setState(() {
        _dataReceb = d;
        _sincronizarFaixaEtaria();
      });
    }
  }

  Widget _buildComarcaTjDropdown(BuildContext context) {
    if (_carregandoComarcasTj) {
      return const InputDecorator(
        decoration: InputDecoration(
          labelText: 'Comarca *',
          border: OutlineInputBorder(),
        ),
        child: SizedBox(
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
      return const InputDecorator(
        decoration: InputDecoration(
          labelText: 'Comarca *',
          border: OutlineInputBorder(),
          errorText:
              'Não foi possível carregar as comarcas. Verifique a conexão e se a migração TJMT foi aplicada.',
        ),
        child: SizedBox(height: 8),
      );
    }
    return DropdownButtonFormField<String?>(
      // ignore: deprecated_member_use — valor controlado ao trocar comarca; initialValue não atualiza.
      value: _comarcaTjId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Comarca *',
        border: OutlineInputBorder(),
        helperText:
            'TJMT — ordem 01 a 85. OK = há varas no cadastro; X = use o campo ao lado para descrever a vara.',
        isDense: true,
      ),
      selectedItemBuilder: (context) => [
        for (final c in _comarcasTj)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _linhaComarcaComIndicador(context, c, umaLinha: true),
          ),
      ],
      items: [
        for (final c in _comarcasTj)
          DropdownMenuItem<String?>(
            value: c.id,
            child: _linhaComarcaComIndicador(context, c),
          ),
      ],
      onChanged: _salvando ? null : (v) => _onComarcaTjChanged(v),
      validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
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
    if (_carregandoVarasTj) {
      return const InputDecorator(
        decoration: InputDecoration(
          labelText: 'Vara *',
          border: OutlineInputBorder(),
        ),
        child: SizedBox(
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
      return const InputDecorator(
        decoration: InputDecoration(
          labelText: 'Vara *',
          border: OutlineInputBorder(),
          helperText: 'Escolha primeiro a comarca.',
        ),
        child: SizedBox(height: 8),
      );
    }
    if (_varasTj.isEmpty) {
      return TextFormField(
        key: ValueKey<String>('vara-livre-$_comarcaTjId'),
        controller: _vara,
        decoration: const InputDecoration(
          labelText: 'Vara *',
          border: OutlineInputBorder(),
          helperText:
              'Sem lista para esta comarca no sistema — descreva a unidade (ex.: vara ou juizado).',
        ),
        validator: (v) =>
            (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
      );
    }
    return FormField<String?>(
      key: ValueKey<String>('vara-form-$_comarcaTjId'),
      initialValue: _varaTjId,
      validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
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
            labelText: 'Vara *',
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
                              selection:
                                  TextSelection.collapsed(offset: r.nome.length),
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
    final selected = _patrono == label;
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
          label: label,
          child: InkWell(
            onTap: _salvando ? null : () => setState(() => _patrono = label),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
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

  /// Texto do assessor no dropdown fechado: evita overflow horizontal (largura estreita / nome longo).
  Widget _textoAssessorDropdown(String texto) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        texto,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  /// Bloco isolado no topo: auditoria (não faz parte do formulário editável).
  Widget _blocoMetadadosRegistro(BuildContext context) {
    final dfData = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dfHms = DateFormat('HH:mm:ss', 'pt_BR');
    final agora = DateTime.now();
    final border = Colors.blueGrey.shade200;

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
                Icon(Icons.verified_user_outlined,
                    size: 22, color: Colors.blueGrey.shade800),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Registro no sistema',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.blueGrey.shade900,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Estes dados são fixos pela sessão e pelo instante do envio; não integram o formulário abaixo.',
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
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.schedule, color: Colors.blueGrey.shade700),
              title: const Text('Data e hora do registro'),
              subtitle: Text(
                '${dfData.format(agora)} ${dfHms.format(agora)}',
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Pré-visualização do relógio. Ao tocar em Cadastrar, grava-se o instante exato — '
                'após salvar, data/hora, nome e matrícula ficam registrados e não podem ser alterados.',
                style: TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: Colors.blueGrey.shade800),
              ),
            ),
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
            const SizedBox(height: 10),
            Text(
              'Fixado pelo usuário logado — não editável após gravar a liminar.',
              style: TextStyle(
                  fontSize: 11, height: 1.35, color: Colors.blueGrey.shade800),
            ),
          ],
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
    final dfData = DateFormat('dd/MM/yyyy', 'pt_BR');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Preenchimento da liminar',
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Forma de recebimento, situação geral, processos e demais campos editáveis.',
          style: TextStyle(
              fontSize: 12, height: 1.35, color: Colors.grey.shade700),
        ),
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
        const SizedBox(height: 16),
        Text(
          'Situação geral *',
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SituacaoGeralLiminar.values.map((e) {
            final sel = _situacaoGeral == e;
            return sel
                ? FilledButton(
                    onPressed: _salvando
                        ? null
                        : () => setState(() => _situacaoGeral = e),
                    style: FilledButton.styleFrom(
                      backgroundColor: SisLiminarTheme.sidebarBg,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                    child: Text(e.labelPt),
                  )
                : OutlinedButton(
                    onPressed: _salvando
                        ? null
                        : () => setState(() => _situacaoGeral = e),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                    child: Text(e.labelPt),
                  );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Builder(
          builder: (context) {
            final dr = DateTime(_dataReceb.year, _dataReceb.month, _dataReceb.day);
            final prazoCalc = calcularPrazoFinalPorPrioridade(dr, _prio);
            return Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: SisLiminarTheme.sidebarBg, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.schedule, color: SisLiminarTheme.sidebarBg, size: 28),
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
                            'Prioridade ${_prio.labelPt}: serão contados ${_prio.diasUteisPadrao} dia(s) úteis '
                            '(segunda a sexta) a partir da data de recebimento.',
                            style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Data limite: ${dfData.format(prazoCalc)}',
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
        const SizedBox(height: 16),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Data de recebimento *'),
          subtitle: Text(dfData.format(_dataReceb)),
          trailing: IconButton(
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: _salvando ? null : _pickData,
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
    // Largura maior em desktop; em telas estreitas mantém margem lateral.
    final maxW = w >= 1200
        ? 960.0
        : w >= 900
            ? 820.0
            : w >= 640
                ? 680.0
                : w - 28;
    // Até ~88% da altura útil (área segura + rodapé do teclado), mín. 600.
    final maxH = (h - pad.vertical - MediaQuery.viewInsetsOf(context).bottom) *
        0.88;
    final maxHeight = maxH.clamp(600.0, 940.0);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.add_circle_outline,
                      color: SisLiminarTheme.primaryBlue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Nova liminar',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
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
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_erroUsers != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Aviso: não foi possível carregar a lista de usuários ($_erroUsers). '
                            'Você ainda pode salvar sem assessor.',
                            style: TextStyle(
                                color: Colors.orange.shade900, fontSize: 12),
                          ),
                        ),
                      _blocoMetadadosRegistro(context),
                      const SizedBox(height: 20),
                      _blocoInicioFormularioLiminar(context),
                      TextFormField(
                        controller: _sigadoc,
                        decoration: const InputDecoration(
                          labelText: 'Número do processo (SES-PRO) *',
                          border: OutlineInputBorder(),
                          hintText:
                              'Digite só números · ex.: 202616052 → SES-PRO-2026/16052',
                          helperText:
                              'Formato automático SES-PRO-AAAA/número. Não é permitido cadastro duplicado.',
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [SesProProcessoInputFormatter()],
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Obrigatório';
                          }
                          if (normalizarProcessoSesPro(v) == null) {
                            return 'Informe ano (4 dígitos) e a inscrição (após a /), só números.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Paciente *',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Busque um paciente já cadastrado ou abra o cadastro para incluir um novo. '
                        'O mesmo CPF/CNS não pode ser cadastrado duas vezes.',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade700),
                      ),
                      const SizedBox(height: 12),
                      if (_pacienteSelecionado != null) ...[
                        Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            title: Text(
                              _pacienteSelecionado!.nomeCompleto,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${_pacienteSelecionado!.sexo == 'M' ? 'Masculino' : 'Feminino'} · '
                              '${_pacienteSelecionado!.cpfCns?.isNotEmpty == true ? _pacienteSelecionado!.cpfCns : 'sem documento'}',
                            ),
                            trailing: TextButton(
                              onPressed: _salvando
                                  ? null
                                  : () => _definirPaciente(null),
                              child: const Text('Trocar'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _salvando
                                ? null
                                : _informarDataNascimentoPaciente,
                            icon: const Icon(Icons.cake_outlined, size: 20),
                            label: Text(
                              _pacienteSelecionado!.dataNascimento != null
                                  ? 'Alterar data de nascimento no cadastro'
                                  : 'Informar data de nascimento no cadastro',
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
                                    'Faixa etária *',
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
                                  _pacienteSelecionado!.dataNascimento !=
                                      null) ...[
                                Text(
                                  'Calculada automaticamente pela data de nascimento '
                                  '(${DateFormat('dd/MM/yyyy', 'pt_BR').format(_pacienteSelecionado!.dataNascimento!)}) '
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
                                  _pacienteSelecionado!
                                              .faixaEtariaCadastroSemDn !=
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
                      ] else ...[
                        TextField(
                          controller: _buscaPac,
                          decoration: InputDecoration(
                            labelText: 'Buscar por nome completo ou CPF/CNS',
                            border: const OutlineInputBorder(),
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
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed:
                                _salvando ? null : _abrirCadastroPaciente,
                            icon: const Icon(Icons.person_add_outlined),
                            label: const Text('Cadastrar novo paciente'),
                          ),
                        ),
                        if (_buscandoPaciente)
                          const LinearProgressIndicator(minHeight: 2),
                        if (_resultadosPaciente.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Resultados (${_resultadosPaciente.length})',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 220),
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: _resultadosPaciente.length,
                              itemBuilder: (context, i) {
                                final p = _resultadosPaciente[i];
                                return ListTile(
                                  dense: true,
                                  title: Text(p.nomeCompleto),
                                  subtitle: Text(p.cpfCns ?? '—'),
                                  trailing: const Icon(Icons.touch_app_outlined,
                                      size: 20),
                                  onTap: _salvando
                                      ? null
                                      : () => _definirPaciente(p),
                                );
                              },
                            ),
                          ),
                        ],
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
                        'Insumos: cadastro manual com sugestões dos textos já usados neste aparelho. Home Care abre o formulário dedicado; '
                        'os demais tipos de item usam «Adicionar» ao marcar o chip e ao tocar de novo.',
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
                            selectedColor:
                                SisLiminarTheme.sidebarActive.withValues(alpha: 0.16),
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
                        faixaConsultaTravada: _faixaConsultaTravadaLiminar,
                        repo: widget.repo,
                        onChanged: (v) => setState(() {
                          _atendimentoItens
                            ..clear()
                            ..addAll(v);
                          _sincronizarChipsComInferenciaDosItens();
                          if (_componentes.contains(_componenteAcolhimento)) {
                            _rebuildAcolhimentoMapFromItens();
                          }
                          _atualizarInferenciaPrioridade();
                        }),
                        operadorId: widget.usuarioLogado?.id,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _contextoPrioridade,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText:
                              'CID / clínica / fatos relevantes (opcional)',
                          hintText:
                              'Ex.: gestante com pré-eclâmpsia, CID I10, dor torácica típica de IAM…',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) =>
                            setState(_atualizarInferenciaPrioridade),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade100),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.auto_awesome,
                                    size: 20, color: Colors.blue.shade800),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Sugestão automática: ${_inferenciaPrioridade.prioridade.labelPt}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Colors.blue.shade900,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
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
                                label:
                                    Text(PrioridadeLiminar.emergencia.labelPt),
                                icon: const Icon(Icons.emergency_outlined,
                                    size: 18),
                              ),
                              ButtonSegment<PrioridadeLiminar>(
                                value: PrioridadeLiminar.urgencia,
                                label: Text(PrioridadeLiminar.urgencia.labelPt),
                                icon: const Icon(Icons.priority_high, size: 18),
                              ),
                              ButtonSegment<PrioridadeLiminar>(
                                value: PrioridadeLiminar.eletivo,
                                label: Text(PrioridadeLiminar.eletivo.labelPt),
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
                                              setState(() => _prioridadeDp = p);
                                            }
                                          },
                                  ),
                              ],
                            ),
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
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _procJud,
                        keyboardType: TextInputType.number,
                        inputFormatters: [ProcessoJudicialCnjInputFormatter()],
                        decoration: const InputDecoration(
                          labelText: 'Número do processo judicial (CNJ) *',
                          border: OutlineInputBorder(),
                          hintText:
                              'Ex.: 0001234-56.2025.8.11.0123 ou só os 20 dígitos',
                          helperText:
                              'Numeração Única CNJ: 20 dígitos (com ou sem pontuação). '
                              'Não é permitido cadastro duplicado.',
                          counterText: '',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Obrigatório';
                          }
                          if (!processoJudicialCnjVinteDigitos(v)) {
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
                          'Selecione primeiro a comarca (OK/X indica se já há varas cadastradas); '
                          'em seguida escolha a vara ou descreva manualmente se aparecer o campo livre.',
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: Colors.grey.shade700),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_carregandoUsers)
                        const LinearProgressIndicator(minHeight: 2)
                      else
                        DropdownButtonFormField<String?>(
                          key: ValueKey<String?>(_assessorId),
                          initialValue: _assessorId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Assessor jurídico (usuário do sistema)',
                            border: OutlineInputBorder(),
                            helperText:
                                'Opcional — só quem tem acesso liberado à Gestão Jurídica',
                            isDense: true,
                          ),
                          selectedItemBuilder: (context) => [
                            _textoAssessorDropdown('Nenhum'),
                            ..._usuarios.map(
                              (u) => _textoAssessorDropdown(
                                u.email != null && u.email!.isNotEmpty
                                    ? '${u.nome} · ${u.email}'
                                    : u.nome,
                              ),
                            ),
                          ],
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Nenhum'),
                            ),
                            ..._usuarios.map(
                              (u) => DropdownMenuItem<String?>(
                                value: u.id,
                                child: Text(
                                  u.email != null && u.email!.isNotEmpty
                                      ? '${u.nome} · ${u.email}'
                                      : u.nome,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _assessorId = v),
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
                        decoration: const InputDecoration(
                          labelText: 'Processo apenso',
                          border: OutlineInputBorder(),
                        ),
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
                      const SizedBox(height: 8),
                      DropdownButtonFormField<ClassificacaoSituacaoTipo?>(
                        initialValue: _classificacaoSituacao,
                        decoration: const InputDecoration(
                          labelText: 'Situação (natureza do caso)',
                          border: OutlineInputBorder(),
                          helperText:
                              'Se escolher uma opção, o complemento abaixo é obrigatório.',
                        ),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem<ClassificacaoSituacaoTipo?>(
                            value: null,
                            child: Text('Nenhuma'),
                          ),
                          ...ClassificacaoSituacaoTipo.values.map(
                            (e) => DropdownMenuItem<ClassificacaoSituacaoTipo?>(
                              value: e,
                              child: Text(e.labelPt),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          _classificacaoSituacao = v;
                          if (v == null) _situacaoCompl.clear();
                        }),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _situacaoCompl,
                        decoration: const InputDecoration(
                          labelText: 'Complemento da situação',
                          border: OutlineInputBorder(),
                          hintText:
                              'Ex.: nº do convênio, fundamento, órgão, observações',
                        ),
                        maxLines: 3,
                        validator: (t) {
                          if (_classificacaoSituacao == null) return null;
                          if (t == null || t.trim().isEmpty) {
                            return 'Preencha o complemento para a situação escolhida.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      if (_carregandoSetores)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(),
                        )
                      else
                        DropdownButtonFormField<String?>(
                          initialValue: _setorId,
                          decoration: const InputDecoration(
                            labelText: 'Setor competente *',
                            border: OutlineInputBorder(),
                            helperText:
                                'Obrigatório. Cadastro em Configurações → Setores competentes.',
                          ),
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Selecione o setor'),
                            ),
                            ..._setores.map(
                              (s) => DropdownMenuItem<String?>(
                                value: s.id,
                                child: Text(
                                  '${s.sigla} — ${s.descricao}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (id) => setState(() => _setorId = id),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Selecione o setor competente.';
                            }
                            return null;
                          },
                        ),
                      if (!_carregandoSetores && _setorId != null && _setorId!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Builder(
                          builder: (context) {
                            LiminarSetor? sel;
                            for (final s in _setores) {
                              if (s.id == _setorId) {
                                sel = s;
                                break;
                              }
                            }
                            if (sel == null) return const SizedBox.shrink();
                            return Card(
                              margin: EdgeInsets.zero,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      sel.sigla,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      sel.descricao,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade800,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Competências',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      sel.competencias.isEmpty
                                          ? '—'
                                          : sel.competencias,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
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
                  Text(
                    'Salvar apenas grava o cadastro. “Salvar e enviar” notifica o assessor jurídico, '
                    'registra o envio com data/hora e inicia o fluxo até o setor competente.',
                    style: TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton(
                        onPressed: _salvando ? null : () => Navigator.pop(context),
                        child: const Text('Cancelar'),
                      ),
                      const Spacer(),
                      OutlinedButton.icon(
                        onPressed: _salvando
                            ? null
                            : () => _salvar(notificarAssessorParaInicioFluxo: false),
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_salvando ? 'Aguarde…' : 'Salvar'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _salvando
                            ? null
                            : () => _salvar(notificarAssessorParaInicioFluxo: true),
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
                            : const Icon(Icons.send_outlined),
                        label: Text(
                          _salvando
                              ? 'Salvando...'
                              : 'Salvar e enviar ao setor competente',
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
