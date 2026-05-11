import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_cadastro_dto_factory.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_models.dart';
import '../domain/paciente_classificacao_etaria_vinculo_liminar.dart';
import 'sis_liminar_theme.dart';
import 'widgets/liminar_acolhimento_picker_dialog.dart';
import 'widgets/liminar_busca_leito_dialog.dart';
import 'widgets/liminar_home_care_form_dialog.dart';
import 'widgets/liminar_inclusao_itens_aux.dart';
import 'widgets/liminar_insumo_manual_dialog.dart';

/// Inclui um novo item de atendimento com justificativa; pastas novas entram no fluxo automaticamente.
Future<void> showLiminarIncluirItemExtraDialog({
  required BuildContext context,
  required LiminaresRepository repo,
  required Liminar liminar,
  UsuarioModel? usuarioLogado,
  List<LiminarSetor> setoresTitulosPastas = const [],
  required VoidCallback onConcluido,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _IncluirItemBody(
      repo: repo,
      liminar: liminar,
      usuarioLogado: usuarioLogado,
      setoresTitulosPastas: setoresTitulosPastas,
      onConcluido: () {
        Navigator.pop(ctx);
        onConcluido();
      },
    ),
  );
}

class _IncluirItemBody extends StatefulWidget {
  const _IncluirItemBody({
    required this.repo,
    required this.liminar,
    required this.onConcluido,
    this.usuarioLogado,
    this.setoresTitulosPastas = const [],
  });

  final LiminaresRepository repo;
  final Liminar liminar;
  final UsuarioModel? usuarioLogado;
  final List<LiminarSetor> setoresTitulosPastas;
  final VoidCallback onConcluido;

  @override
  State<_IncluirItemBody> createState() => _IncluirItemBodyState();
}

class _IncluirItemBodyState extends State<_IncluirItemBody> {
  final _justificativa = TextEditingController();
  bool _salvando = false;

  FaixaEtariaConsulta? get _faixaConsultaTravada =>
      faixaConsultaTravadaParaPaciente(
        referencia: DateTime(
          widget.liminar.dataRecebimento.year,
          widget.liminar.dataRecebimento.month,
          widget.liminar.dataRecebimento.day,
        ),
        pacienteDataNascimento: null,
        faixaCadastroOuLiminarSemDn: FaixaEtariaLiminar.fromDb(widget.liminar.faixaEtaria),
      );

  Map<String, Set<String>> _mapaAcolhimentoDeItens(List<LiminarAtendimentoItem> itens) {
    final map = <String, Set<String>>{};
    for (final i in itens) {
      if (i.tipo != LiminarAtendimentoTipo.acolhimento) continue;
      final a = i.acolhimentoAreaTitulo?.trim() ?? '';
      final s = i.acolhimentoSubitem?.trim() ?? '';
      if (a.isEmpty || s.isEmpty) continue;
      map.putIfAbsent(a, () => <String>{});
      map[a]!.add(s);
    }
    return map;
  }

  Future<LiminarAtendimentoItem?> _dialogTransferenciaHospitalar() async {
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
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.35),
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Incluir'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || r == null) return null;
    return LiminarAtendimentoItem.transferenciaHospitalar(
      descricao: r.isEmpty ? null : r,
    );
  }

  @override
  void dispose() {
    _justificativa.dispose();
    super.dispose();
  }

  Future<void> _escolherTipoEItem() async {
    final j0 = _justificativa.text.trim();
    if (j0.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha a justificativa (mínimo 8 caracteres) antes de escolher o item.')),
      );
      return;
    }

    final tipo = await showLiminarInclusaoTipoMenuBottomSheet(context);
    if (!mounted || tipo == null) return;

    LiminarAtendimentoItem? item;
    switch (tipo) {
      case 'sigtap':
        item = await showLiminarProcedimentoSigtapInclusaoDialog(context);
        break;
      case 'medicamento_unificado':
        item = await showLiminarMedicamentoItemInclusaoUnificada(context);
        break;
      case 'insumo_manual':
        final extras = widget.liminar.atendimentoItens
            .where((i) => i.tipo == LiminarAtendimentoTipo.insumoCatmat)
            .map((i) => i.catmatDescricaoItem ?? '')
            .where((s) => s.trim().isNotEmpty)
            .toList();
        item = await showLiminarInsumoManualDialog(
          context,
          descricoesNestaLiminar: extras,
          repoParaPadronizacao: widget.repo,
        );
        break;
      case 'busca_leito':
        final sel = await showLiminarBuscaLeitoDialog(context);
        if (!mounted || sel == null) return;
        item = LiminarAtendimentoItem.buscaLeito(sel);
        break;
      case 'transferencia_hospitalar':
        item = await _dialogTransferenciaHospitalar();
        break;
      case 'home_care':
        final form = await showLiminarHomeCareFormDialog(context);
        if (form != null) {
          item = LiminarAtendimentoItem.homeCareForm(form);
        }
        break;
      case 'consulta':
        item = await showLiminarConsultaItemInclusaoDialog(
          context,
          faixaConsultaTravada: _faixaConsultaTravada,
        );
        break;
      case 'acolhimento':
        final mapa = await showLiminarAcolhimentoPickerDialog(
          context,
          initialSelecoes: _mapaAcolhimentoDeItens(widget.liminar.atendimentoItens),
        );
        if (!mounted || mapa == null) return;
        await _persistirAcolhimento(mapa, j0);
        return;
      default:
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tipo não suportado neste atalho.')),
          );
        }
        return;
    }

    if (!mounted || item == null) return;

    await _persistir(item, j0);
  }

  String _resumoAcolhimentoParaHistorico(Map<String, Set<String>> mapa) {
    final partes = <String>[];
    for (final e in mapa.entries) {
      for (final sub in e.value) {
        partes.add('${e.key}: $sub');
      }
    }
    return partes.join(' · ');
  }

  Future<void> _persistirAcolhimento(Map<String, Set<String>> mapa, String justificativa) async {
    LiminarAtendimentoItem? ref;
    for (final e in mapa.entries) {
      for (final sub in e.value) {
        ref = LiminarAtendimentoItem.acolhimento(areaTitulo: e.key, subitem: sub);
        break;
      }
      if (ref != null) break;
    }
    if (ref == null) return;

    await _persistirComLista(
      (atual) {
        final novos = List<LiminarAtendimentoItem>.from(atual.atendimentoItens);
        novos.removeWhere((i) => i.tipo == LiminarAtendimentoTipo.acolhimento);
        for (final e in mapa.entries) {
          for (final sub in e.value) {
            novos.add(LiminarAtendimentoItem.acolhimento(areaTitulo: e.key, subitem: sub));
          }
        }
        return novos;
      },
      justificativa,
      itemRefHistorico: ref,
      descricaoHistoricoOverride: _resumoAcolhimentoParaHistorico(mapa),
    );
  }

  Future<void> _persistir(LiminarAtendimentoItem item, String justificativa) async {
    await _persistirComLista(
      (atual) => [...atual.atendimentoItens, item],
      justificativa,
      itemRefHistorico: item,
    );
  }

  Future<void> _persistirComLista(
    List<LiminarAtendimentoItem> Function(Liminar atual) montarNovosItens,
    String justificativa, {
    required LiminarAtendimentoItem itemRefHistorico,
    String? descricaoHistoricoOverride,
  }) async {
    final l = widget.liminar;
    setState(() => _salvando = true);
    try {
      await widget.repo.refreshLiminarCache(l.id);
      final atual = widget.repo.getById(l.id);
      if (atual == null) throw StateError('Liminar não encontrada.');
      final novosItens = montarNovosItens(atual);

      final base = liminarCadastroDtoFromLiminar(atual);
      final dto = LiminarCadastroDto(
        processoSigadoc: base.processoSigadoc,
        pacientesTodosIdsOrdenados: List<String>.from(base.pacientesTodosIdsOrdenados),
        categoriaRegistro: base.categoriaRegistro,
        representante: base.representante,
        componente: base.componente,
        atendimentoItens: novosItens,
        prioridade: base.prioridade,
        prioridadeDpEstadual: base.prioridadeDpEstadual,
        faixaEtaria: base.faixaEtaria,
        processoJudicial: base.processoJudicial,
        numeroOficio: base.numeroOficio,
        natureza: base.natureza,
        patrono: base.patrono,
        vara: base.vara,
        comarca: base.comarca,
        assessorJuridicoId: base.assessorJuridicoId,
        assessorJuridicoNome: base.assessorJuridicoNome,
        dataRecebimento: base.dataRecebimento,
        meioRecebimento: base.meioRecebimento,
        situacaoGeral: base.situacaoGeral,
        registradoEm: base.registradoEm,
        registranteNome: base.registranteNome,
        registranteMatricula: base.registranteMatricula,
        processoApenso: base.processoApenso,
        processoInicial: base.processoInicial,
        valorCausa: base.valorCausa,
        setorCompetente: base.setorCompetente,
        setorCompetenteId: base.setorCompetenteId,
        classificacaoSituacao: base.classificacaoSituacao,
        classificacaoSituacaoComplemento: base.classificacaoSituacaoComplemento,
        urgencia: base.urgencia,
        ligadaSecretarioSaudeMt: base.ligadaSecretarioSaudeMt,
        notificarAssessorParaInicioFluxo: base.notificarAssessorParaInicioFluxo,
        assessorPastaDirecionadoUsuarioId: base.assessorPastaDirecionadoUsuarioId,
        pastasDefinirAssessorDepois: base.pastasDefinirAssessorDepois,
        pacientesClassEtariaPorPacienteId:
            Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
                base.pacientesClassEtariaPorPacienteId),
      );

      final pasta = pastaAssessoramentoDoItem(itemRefHistorico);
      final agora = DateTime.now();
      final extra = <HistoricoAlteracaoLiminar>[
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-inc',
          quando: agora,
          usuario: widget.usuarioLogado?.nome.trim().isNotEmpty == true
              ? widget.usuarioLogado!.nome.trim()
              : 'Usuário',
          usuarioMatricula: widget.usuarioLogado?.matricula?.trim().isNotEmpty == true
              ? widget.usuarioLogado!.matricula!.trim()
              : null,
          campo: 'cadastro.inclusao_item',
          valorAnterior: '',
          valorNovo: 'Inclusão de item ao pedido da liminar.',
          detalhes: [
            HistoricoDetalheItem(
                rotulo: 'Pasta de assessoramento',
                valor:
                    '${pasta.numero} · ${pasta.tituloParaExibicao(widget.setoresTitulosPastas)}'),
            HistoricoDetalheItem(rotulo: 'Categoria', valor: categoriaExibicaoLiminarItem(itemRefHistorico)),
            HistoricoDetalheItem(
              rotulo: 'Descrição',
              valor: descricaoHistoricoOverride ?? detalheDescricaoLiminarItem(itemRefHistorico),
            ),
            HistoricoDetalheItem(rotulo: 'Justificativa', valor: justificativa),
          ],
        ),
      ];

      await widget.repo.atualizarLiminarCadastro(
        atual.id,
        dto,
        editorNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
            ? widget.usuarioLogado!.nome.trim()
            : 'Usuário',
        editorMatricula: widget.usuarioLogado?.matricula?.trim(),
        historicoAdicionalAntesDaEdicao: extra,
      );
      if (!mounted) return;
      widget.onConcluido();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Incluir item ao pedido'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Informe a justificativa e escolha o tipo de item. Se o item for de outra pasta de assessoramento, '
                'ela será acrescentada automaticamente ao fluxo da liminar.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade800, height: 1.35),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _justificativa,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Justificativa (obrigatória) *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.primaryBlue),
                onPressed: _salvando
                    ? null
                    : () async {
                        await _escolherTipoEItem();
                      },
                icon: _salvando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.add_circle_outline),
                label: Text(_salvando ? 'Salvando…' : 'Escolher tipo de item e incluir'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
