import 'package:flutter/material.dart';

import '../../data/especialidade_medica_repository.dart';
import '../../data/sigtap_procedimento_custom_repository.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_atendimento_item.dart';
import 'liminar_medicamento_busca_unificada_dialog.dart';
import 'liminar_sigtap_busca_dialog.dart';

/// Especialidades compatíveis com a faixa (`adulto` / `pediatrica` / `neonatal`) ou `todas`.
List<EspecialidadeMedica> filtrarEspecialidadesPorFaixaEtariaLiminar(
  List<EspecialidadeMedica> todas,
  FaixaEtariaConsulta faixa,
) {
  final alvo = faixa.dbValue;
  final out = todas.where((e) {
    final f = e.focoPrincipal.toLowerCase().trim();
    if (f == 'todas') return true;
    return f == alvo;
  }).toList();
  out.sort((a, b) => a.nome.compareTo(b.nome));
  return out;
}

/// Mesmas opções do menu «+ Adicionar» em [LiminarAtendimentoItensEditor].
Future<String?> showLiminarInclusaoTipoMenuBottomSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.medical_information_outlined),
            title: const Text('Realização de procedimento (SIGTAP)'),
            subtitle: const Text('Busca avançada com código oficial'),
            onTap: () => Navigator.pop(ctx, 'sigtap'),
          ),
          ListTile(
            leading: Icon(Icons.vaccines_outlined, color: Colors.teal.shade700),
            title: const Text('Medicamento (CATMED + SIGTAP)'),
            subtitle: const Text('Busca unificada — SIAG e SIGTAP grupo 06'),
            onTap: () => Navigator.pop(ctx, 'medicamento_unificado'),
          ),
          ListTile(
            leading: Icon(Icons.inventory_2_outlined, color: Colors.brown.shade700),
            title: const Text('Insumo (cadastro manual)'),
            subtitle: const Text('Descrição livre; sugestões dos itens já usados neste aparelho'),
            onTap: () => Navigator.pop(ctx, 'insumo_manual'),
          ),
          ListTile(
            leading: Icon(Icons.health_and_safety_outlined, color: Colors.indigo.shade700),
            title: const Text('Home Care (formulário)'),
            subtitle: const Text('Equipe, medicamentos, nutrição, materiais, equipamentos…'),
            onTap: () => Navigator.pop(ctx, 'home_care'),
          ),
          ListTile(
            leading: const Icon(Icons.person_search_outlined),
            title: const Text('Consulta'),
            subtitle: const Text('Faixa etária e especialidade compatível'),
            onTap: () => Navigator.pop(ctx, 'consulta'),
          ),
          ListTile(
            leading: const Icon(Icons.content_cut_outlined),
            title: const Text('Realização de cirurgia'),
            subtitle: const Text('Ex.: bariátrica, ortopédica…'),
            onTap: () => Navigator.pop(ctx, 'cirurgia'),
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add_outlined),
            title: const Text('Procedimento fora do SIGTAP'),
            subtitle: const Text('Cadastro complementar quando não houver código'),
            onTap: () => Navigator.pop(ctx, 'custom'),
          ),
        ],
      ),
    ),
  );
}

/// Opções de inclusão restritas à pasta de assessoramento (Pasta 4 usa fluxo de acolhimento no formulário).
Future<String?> showLiminarInclusaoTipoMenuBottomSheetForPasta(
  BuildContext context,
  PastaAssessoramento pasta,
) {
  assert(
    pasta != PastaAssessoramento.pasta4,
    'Pasta 4: use o fluxo de acolhimento (chip + editar itens).',
  );

  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final children = <Widget>[];

      void addSigtap() {
        children.add(
          ListTile(
            leading: const Icon(Icons.medical_information_outlined),
            title: const Text('Realização de procedimento (SIGTAP)'),
            subtitle: const Text('Busca avançada com código oficial'),
            onTap: () => Navigator.pop(ctx, 'sigtap'),
          ),
        );
      }

      void addMedicamento() {
        children.add(
          ListTile(
            leading: Icon(Icons.vaccines_outlined, color: Colors.teal.shade700),
            title: const Text('Medicamento (CATMED + SIGTAP)'),
            subtitle: const Text('Busca unificada — SIAG e SIGTAP grupo 06'),
            onTap: () => Navigator.pop(ctx, 'medicamento_unificado'),
          ),
        );
      }

      void addInsumo() {
        children.add(
          ListTile(
            leading: Icon(Icons.inventory_2_outlined, color: Colors.brown.shade700),
            title: const Text('Insumo (cadastro manual)'),
            subtitle: const Text('Descrição livre; sugestões dos itens já usados neste aparelho'),
            onTap: () => Navigator.pop(ctx, 'insumo_manual'),
          ),
        );
      }

      void addHomeCare() {
        children.add(
          ListTile(
            leading: Icon(Icons.health_and_safety_outlined, color: Colors.indigo.shade700),
            title: const Text('Home Care (formulário)'),
            subtitle: const Text('Equipe, medicamentos, nutrição, materiais, equipamentos…'),
            onTap: () => Navigator.pop(ctx, 'home_care'),
          ),
        );
      }

      void addConsulta() {
        children.add(
          ListTile(
            leading: const Icon(Icons.person_search_outlined),
            title: const Text('Consulta'),
            subtitle: const Text('Faixa etária e especialidade compatível'),
            onTap: () => Navigator.pop(ctx, 'consulta'),
          ),
        );
      }

      void addCirurgia() {
        children.add(
          ListTile(
            leading: const Icon(Icons.content_cut_outlined),
            title: const Text('Realização de cirurgia'),
            subtitle: const Text('Ex.: bariátrica, ortopédica…'),
            onTap: () => Navigator.pop(ctx, 'cirurgia'),
          ),
        );
      }

      void addCustom() {
        children.add(
          ListTile(
            leading: const Icon(Icons.playlist_add_outlined),
            title: const Text('Procedimento fora do SIGTAP'),
            subtitle: const Text('Cadastro complementar quando não houver código'),
            onTap: () => Navigator.pop(ctx, 'custom'),
          ),
        );
      }

      switch (pasta) {
        case PastaAssessoramento.pasta1:
          addMedicamento();
          addInsumo();
          break;
        case PastaAssessoramento.pasta2:
          addSigtap();
          addCirurgia();
          addCustom();
          break;
        case PastaAssessoramento.pasta3:
          addHomeCare();
          break;
        case PastaAssessoramento.pasta4:
          break;
        case PastaAssessoramento.pasta5:
          addConsulta();
          break;
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      );
    },
  );
}

Future<LiminarAtendimentoItem?> showLiminarConsultaItemInclusaoDialog(
  BuildContext context, {
  required FaixaEtariaConsulta? faixaConsultaTravada,
}) async {
  final repo = EspecialidadeMedicaRepository();
  List<EspecialidadeMedica> especialidades;
  try {
    especialidades = await repo.listarOrdenadas();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível carregar especialidades: $e')),
      );
    }
    return null;
  }

  if (!context.mounted) return null;

  final travada = faixaConsultaTravada;
  FaixaEtariaConsulta faixa = travada ?? FaixaEtariaConsulta.adulto;
  var filtradas = filtrarEspecialidadesPorFaixaEtariaLiminar(especialidades, faixa);
  EspecialidadeMedica? sel = filtradas.isNotEmpty ? filtradas.first : null;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        void aoMudarFaixa(FaixaEtariaConsulta nova) {
          if (travada != null) return;
          final lista = filtrarEspecialidadesPorFaixaEtariaLiminar(especialidades, nova);
          final atual = sel;
          EspecialidadeMedica? proxima;
          if (atual != null) {
            try {
              proxima = lista.firstWhere((e) => e.id == atual.id);
            } catch (_) {
              proxima = lista.isNotEmpty ? lista.first : null;
            }
          } else {
            proxima = lista.isNotEmpty ? lista.first : null;
          }
          setS(() {
            faixa = nova;
            filtradas = lista;
            sel = proxima;
          });
        }

        return AlertDialog(
          title: const Text('Consulta'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (travada != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Text(
                      'Faixa etária definida pelo paciente (data de nascimento ou classificação '
                      'da liminar) — ${travada.labelPt}. Não é possível alterar aqui.',
                      style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade900),
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  Text(
                    'Primeiro escolha a faixa etária; a lista de especialidades mostra apenas as '
                    'compatíveis (e as de atuação em todas as idades).',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                if (travada == null) const SizedBox(height: 12),
                DropdownButtonFormField<FaixaEtariaConsulta>(
                  key: ValueKey<FaixaEtariaConsulta>(faixa),
                  initialValue: faixa,
                  decoration: const InputDecoration(
                    labelText: 'Faixa etária atendida *',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final f in FaixaEtariaConsulta.values)
                      DropdownMenuItem(value: f, child: Text(f.labelPt)),
                  ],
                  onChanged: travada != null
                      ? null
                      : (v) {
                          if (v != null) aoMudarFaixa(v);
                        },
                ),
                const SizedBox(height: 12),
                if (filtradas.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Não há especialidades cadastradas para esta faixa etária.',
                      style: TextStyle(color: Colors.orange.shade900, fontSize: 13),
                    ),
                  )
                else
                  DropdownButtonFormField<EspecialidadeMedica>(
                    key: ValueKey<String>('${faixa.dbValue}_${sel?.id ?? 'x'}'),
                    initialValue: sel,
                    decoration: const InputDecoration(
                      labelText: 'Especialidade *',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final e in filtradas)
                        DropdownMenuItem(
                          value: e,
                          child: Text(
                            e.focoPrincipal == 'todas'
                                ? '${e.nome} · todas idades'
                                : e.nome,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setS(() => sel = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: (sel == null || filtradas.isEmpty) ? null : () => Navigator.pop(ctx, true),
              child: const Text('Adicionar'),
            ),
          ],
        );
      },
    ),
  );

  if (ok != true) return null;
  final escolhida = sel;
  if (escolhida == null) return null;
  return LiminarAtendimentoItem.consulta(
    especialidadeId: escolhida.id,
    especialidadeNome: escolhida.nome,
    faixa: faixa,
  );
}

Future<LiminarAtendimentoItem?> showLiminarCirurgiaItemInclusaoDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cirurgia'),
      content: TextField(
        controller: ctrl,
        decoration: const InputDecoration(
          labelText: 'Descrição *',
          hintText: 'Ex.: Bariátrica',
          border: OutlineInputBorder(),
        ),
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (ctrl.text.trim().isEmpty) return;
            Navigator.pop(ctx, true);
          },
          child: const Text('Adicionar'),
        ),
      ],
    ),
  );
  final t = ctrl.text.trim();
  ctrl.dispose();
  if (ok != true || t.isEmpty) return null;
  return LiminarAtendimentoItem.cirurgia(descricao: t);
}

Future<LiminarAtendimentoItem?> showLiminarProcedimentoCustomItemInclusaoDialog(
  BuildContext context, {
  String? operadorId,
}) async {
  final ctrl = TextEditingController();
  var salvar = true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: const Text('Procedimento fora do SIGTAP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Nome do procedimento *',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Salvar no cadastro para reutilizar'),
              value: salvar,
              onChanged: (v) => setS(() => salvar = v ?? true),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    ),
  );
  final nome = ctrl.text.trim();
  ctrl.dispose();
  if (ok != true || nome.isEmpty) return null;

  String? cid;
  if (salvar) {
    try {
      final repo = SigtapProcedimentoCustomRepository();
      final r = await repo.criar(nome: nome, createdBy: operadorId);
      cid = r.id;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível salvar no cadastro: $e. Item adicionado só nesta liminar.',
            ),
          ),
        );
      }
    }
  }
  return LiminarAtendimentoItem.procedimentoCustom(nome: nome, customId: cid);
}

/// Inclusão de medicamento (CATMED + SIGTAP) — retorna item ou null.
Future<LiminarAtendimentoItem?> showLiminarMedicamentoItemInclusaoUnificada(
  BuildContext context,
) async {
  final pick = await showLiminarMedicamentoBuscaUnificadaDialog(context);
  if (pick == null) return null;
  final m = pick.catmed;
  if (m != null) {
    final desc = (m.descritivoTecnico ?? '').trim();
    return LiminarAtendimentoItem.medicamentoCatmed(
      codigoSiag: m.codigoSiag,
      descricao: desc.isEmpty ? m.codigoSiag : desc,
    );
  }
  final p = pick.sigtap;
  if (p != null) {
    return LiminarAtendimentoItem.medicamentoSigtap(
      coProcedimento: p.coProcedimento,
      noProcedimento: p.noProcedimento,
    );
  }
  final manual = pick.nomeCadastroManualNaoPadronizado;
  if (manual != null && manual.isNotEmpty) {
    return LiminarAtendimentoItem.medicamentoManualNaoPadronizado(descricao: manual);
  }
  return null;
}

/// Procedimento SIGTAP (qualquer grupo).
Future<LiminarAtendimentoItem?> showLiminarProcedimentoSigtapInclusaoDialog(
  BuildContext context, {
  bool medicamentosApenas = false,
}) async {
  final p = await showLiminarSigtapBuscaDialog(
    context,
    medicamentosApenas: medicamentosApenas,
  );
  if (p == null) return null;
  return LiminarAtendimentoItem.procedimentoSigtap(
    coProcedimento: p.coProcedimento,
    noProcedimento: p.noProcedimento,
  );
}
