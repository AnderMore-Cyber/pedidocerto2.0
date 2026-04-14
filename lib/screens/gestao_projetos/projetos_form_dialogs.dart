import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/services/projetos_date_bounds_service.dart';
import '../../modules/gestao_projetos/services/tap_hierarquia_codigo.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../utils/input_formatters.dart';

String? _textoCampoOpcional(String raw) {
  final t = raw.trim();
  return t.isEmpty ? null : t;
}

/// Outras entregas do mesmo projeto como possível pré-requisito (concluir antes).
List<DropdownMenuItem<String?>> dropdownRiscosMatriz(ProjectTree? tree) {
  final items = <DropdownMenuItem<String?>>[
    const DropdownMenuItem<String?>(
      value: null,
      child: Text('Nenhum'),
    ),
  ];
  if (tree == null) return items;
  for (final r in tree.riscosMatriz) {
    items.add(
      DropdownMenuItem<String?>(
        value: r.id,
        child: Text(
          '${r.descricaoDoRisco} (P×I=${r.pontuacaoRisco})',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
  return items;
}

List<DropdownMenuItem<String?>> dropdownEntregasPredecessoras(
  ProjectTree? tree, {
  String? excluirDemandId,
}) {
  final items = <DropdownMenuItem<String?>>[
    const DropdownMenuItem<String?>(
      value: null,
      child: Text('Nenhuma'),
    ),
  ];
  if (tree == null) return items;
  for (var ai = 0; ai < tree.areas.length; ai++) {
    final at = tree.areas[ai];
    for (var di = 0; di < at.demands.length; di++) {
      final d = at.demands[di].demand;
      if (excluirDemandId != null && d.id == excluirDemandId) continue;
      final cod = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
      items.add(
        DropdownMenuItem<String?>(
          value: d.id,
          child: Text(
            '$cod ${d.nome}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
  }
  return items;
}

/// Busca um usuário para definir como responsável (etapa, entrega ou tarefa).
/// [usuarioIdsMembrosDeTimes] restringe a quem está em `team_members` (crivo do módulo).
Future<UsuarioModel?> showUsuarioResponsavelPicker(
  BuildContext context,
  UsuarioRepository repo, {
  required Set<String> usuarioIdsMembrosDeTimes,
}) async {
  if (usuarioIdsMembrosDeTimes.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Responsável'),
        content: const Text(
          'Não há usuários em times. Inclua pessoas com acesso ao módulo de projetos '
          'em Gestão de times antes de definir responsáveis.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Ok')),
        ],
      ),
    );
    return null;
  }

  final busca = TextEditingController();
  var resultados = <UsuarioModel>[];
  final picked = await showDialog<UsuarioModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        return AlertDialog(
          title: const Text('Responsável'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Apenas membros cadastrados em algum time (aprovados no módulo).',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: busca,
                  decoration: const InputDecoration(
                    labelText: 'Filtrar por nome, e-mail ou matrícula',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) async {
                    final r = await repo.buscarUsuariosParaProjetos(
                      v,
                      apenasIdsMembrosDeTimes: usuarioIdsMembrosDeTimes,
                    );
                    setS(() => resultados = r);
                  },
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 220,
                  child: resultados.isEmpty
                      ? Center(
                          child: Text(
                            busca.text.trim().isEmpty
                                ? 'Digite para filtrar a lista de membros de times.'
                                : 'Nenhum membro encontrado com esse filtro.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.builder(
                          itemCount: resultados.length,
                          itemBuilder: (_, i) {
                            final u = resultados[i];
                            return ListTile(
                              title: Text(u.nome),
                              subtitle: Text(
                                [u.cargo, u.matricula, u.email]
                                    .whereType<String>()
                                    .where((s) => s.isNotEmpty)
                                    .join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                if (u.id != null) Navigator.pop(ctx, u);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar')),
          ],
        );
      },
    ),
  );
  busca.dispose();
  return picked;
}

Future<ProjectModel?> showProjetoFormDialog(
  BuildContext context, {
  ProjectModel? existente,
  String? createdBy,
}) async {
  final nome = TextEditingController(text: existente?.nome ?? '');
  final desc = TextEditingController(text: existente?.descricao ?? '');
  final tipo = TextEditingController(text: existente?.tipoProjeto ?? '');
  DateTime ini = existente?.dataInicio ?? DateTime.now();
  DateTime fim =
      existente?.dataFim ?? DateTime.now().add(const Duration(days: 90));
  String? erro;

  return showDialog<ProjectModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(existente == null ? 'Novo projeto' : 'Editar projeto'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                TextField(
                  controller: tipo,
                  decoration: const InputDecoration(
                    labelText: 'Tipo (híbrido, TI, obras…)',
                  ),
                ),
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ini,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: DateTime(2000),
                          paiFim: DateTime(2100),
                          entidade: 'Projeto',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: fim,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: DateTime(2000),
                          paiFim: DateTime(2100),
                          entidade: 'Projeto',
                        );
                      });
                    }
                  },
                ),
                if (erro != null)
                  Text(erro!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: DateTime(2000),
                  paiFim: DateTime(2100),
                  entidade: 'Projeto',
                );
                if (nome.text.trim().isEmpty) {
                  setSt(() => erro = 'Informe o nome.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                Navigator.pop(
                  ctx,
                  ProjectModel(
                    id: existente?.id ?? '',
                    nome: nome.text.trim(),
                    descricao:
                        desc.text.trim().isEmpty ? null : desc.text.trim(),
                    tipoProjeto:
                        tipo.text.trim().isEmpty ? null : tipo.text.trim(),
                    dataInicio: ini,
                    dataFim: fim,
                    createdBy: existente?.createdBy ?? createdBy,
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

Future<ProjectAreaModel?> showAreaFormDialog(
  BuildContext context, {
  required ProjectModel projeto,
  required List<TeamModel> times,
  required Set<String> usuarioIdsMembrosDeTimes,
  ProjectAreaModel? existente,
  UsuarioRepository? usuarioRepo,
  /// Plano do mesmo projeto (para escolher entrega pré-requisito).
  ProjectTree? arvorePlano,
}) async {
  if (times.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cadastre um time antes de criar áreas.')),
    );
    return null;
  }
  final nome = TextEditingController(text: existente?.nome ?? '');
  final justificativa =
      TextEditingController(text: existente?.justificativa ?? '');
  final objetivos = TextEditingController(text: existente?.objetivos ?? '');
  final escopoInclui =
      TextEditingController(text: existente?.escopoInclui ?? '');
  final escopoExclui =
      TextEditingController(text: existente?.escopoExclui ?? '');
  final alinhamentoEstrategico =
      TextEditingController(text: existente?.alinhamentoEstrategico ?? '');
  final teamInicial = existente?.teamId;
  String? teamId =
      (teamInicial != null && times.any((t) => t.id == teamInicial))
          ? teamInicial
          : times.first.id;
  DateTime ini = existente?.dataInicio ?? projeto.dataInicio;
  DateTime fim = existente?.dataFim ?? projeto.dataFim;
  String? erro;
  String? respId = existente?.responsavelId;
  String? respNome = existente?.responsavelNome;
  String? depOnDemandId = existente?.dependsOnDemandId;
  var marcoConclusao = existente?.marcoDeConclusao ?? false;

  return showDialog<ProjectAreaModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(
              existente == null ? 'Nova etapa (área)' : 'Editar etapa (área)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome da etapa'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: justificativa,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Justificativa',
                    helperText:
                        'Por que esta etapa existe e qual problema ela endereça.',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: objetivos,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Objetivos',
                    helperText: 'O que se pretende alcançar ao concluir a etapa.',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: escopoInclui,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Escopo — o que inclui',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: escopoExclui,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Escopo — o que não inclui',
                    helperText:
                        'Fronteiras explícitas (fora de escopo) para evitar expectativas ambíguas.',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: alinhamentoEstrategico,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Alinhamento estratégico',
                    helperText:
                        'Como esta etapa se conecta ao TAP, ao portfólio ou às metas institucionais.',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: teamId,
                  decoration:
                      const InputDecoration(labelText: 'Time de execução'),
                  items: times
                      .map((t) =>
                          DropdownMenuItem(value: t.id, child: Text(t.nome)))
                      .toList(),
                  onChanged: (v) => setSt(() => teamId = v),
                ),
                if (usuarioRepo != null) ...[
                  const SizedBox(height: 8),
                  if (usuarioIdsMembrosDeTimes.isEmpty)
                    Text(
                      'Responsável: inclua usuários em Gestão de times para poder escolher.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Responsável pela etapa',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          if (respNome != null)
                            Chip(
                              label: Text(respNome!,
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              onDeleted: () => setSt(() {
                                respId = null;
                                respNome = null;
                              }),
                            ),
                          TextButton.icon(
                            onPressed: () async {
                              final u = await showUsuarioResponsavelPicker(
                                context,
                                usuarioRepo,
                                usuarioIdsMembrosDeTimes: usuarioIdsMembrosDeTimes,
                              );
                              if (u?.id != null) {
                                setSt(() {
                                  respId = u!.id;
                                  respNome = u.nome;
                                });
                              }
                            },
                            icon: const Icon(Icons.person_search_outlined,
                                size: 18),
                            label: Text(respNome == null ? 'Definir' : 'Alterar'),
                          ),
                        ],
                      ),
                    ),
                ],
                if (arvorePlano != null) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: depOnDemandId,
                    decoration: const InputDecoration(
                      labelText: 'Só concluir esta etapa após finalizar a entrega',
                      helperText:
                          'Opcional. Exige o término da entrega escolhida (todas as tarefas concluídas) antes desta etapa.',
                    ),
                    items: dropdownEntregasPredecessoras(arvorePlano),
                    onChanged: (v) => setSt(() => depOnDemandId = v),
                  ),
                ],
                CheckboxListTile(
                  value: marcoConclusao,
                  onChanged: (v) => setSt(() => marcoConclusao = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Marco de conclusão (milestone)'),
                  subtitle: Text(
                    'Indica que o fim desta etapa é um marco importante do projeto.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ),
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: projeto.dataInicio,
                      paiFim: projeto.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(
                          ini, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: projeto.dataInicio,
                          paiFim: projeto.dataFim,
                          entidade: 'Área',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: projeto.dataInicio,
                      paiFim: projeto.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(
                          fim, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: projeto.dataInicio,
                          paiFim: projeto.dataFim,
                          entidade: 'Área',
                        );
                      });
                    }
                  },
                ),
                if (erro != null)
                  Text(erro!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: projeto.dataInicio,
                  paiFim: projeto.dataFim,
                  entidade: 'Área',
                );
                if (nome.text.trim().isEmpty || teamId == null) {
                  setSt(() => erro = 'Preencha nome e time.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                String? nz(String s) {
                  final x = s.trim();
                  return x.isEmpty ? null : x;
                }

                Navigator.pop(
                  ctx,
                  ProjectAreaModel(
                    id: existente?.id ?? '',
                    projectId: projeto.id,
                    teamId: teamId!,
                    nome: nome.text.trim(),
                    dataInicio: ini,
                    dataFim: fim,
                    responsavelId: respId,
                    responsavelNome: respNome,
                    dependsOnDemandId: depOnDemandId,
                    marcoDeConclusao: marcoConclusao,
                    incluidoAltaGestao: existente?.incluidoAltaGestao ?? false,
                    arquivadoAt: existente?.arquivadoAt,
                    justificativa: nz(justificativa.text),
                    objetivos: nz(objetivos.text),
                    escopoInclui: nz(escopoInclui.text),
                    escopoExclui: nz(escopoExclui.text),
                    alinhamentoEstrategico: nz(alinhamentoEstrategico.text),
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

Future<ProjectDemandModel?> showDemandaFormDialog(
  BuildContext context, {
  required ProjectAreaModel area,
  required Set<String> usuarioIdsMembrosDeTimes,
  ProjectDemandModel? existente,
  UsuarioRepository? usuarioRepo,
  ProjectTree? arvorePlano,
}) async {
  final nome = TextEditingController(text: existente?.nome ?? '');
  final desc = TextEditingController(text: existente?.descricao ?? '');
  final criteriosAceite =
      TextEditingController(text: existente?.criteriosDeAceite ?? '');
  DemandaTipoRito rito = existente?.tipoRito ?? DemandaTipoRito.agile;
  DateTime ini = existente?.dataInicio ?? area.dataInicio;
  DateTime fim = existente?.dataFim ?? area.dataFim;
  DateTime? dataLimite = existente?.dataLimite;
  String? erro;
  String? respId = existente?.responsavelId;
  String? respNome = existente?.responsavelNome;
  String? apId = existente?.responsavelAprovacaoId;
  String? apNome = existente?.responsavelAprovacaoNome;
  String? depOnDemandId = existente?.dependsOnDemandId;
  String? riscoVinculadoId = existente?.riscoVinculadoId;

  return showDialog<ProjectDemandModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(existente == null
              ? 'Nova entrega (demanda)'
              : 'Editar entrega (demanda)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nome,
                  decoration:
                      const InputDecoration(labelText: 'Nome da entrega'),
                ),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                TextField(
                  controller: criteriosAceite,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Critérios de aceite',
                    hintText: 'O que define que a entrega está pronta?',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Rito', style: Theme.of(context).textTheme.labelLarge),
                SegmentedButton<DemandaTipoRito>(
                  segments: const [
                    ButtonSegment(
                      value: DemandaTipoRito.agile,
                      label: Text('Agile'),
                      icon: Icon(Icons.bolt_outlined),
                    ),
                    ButtonSegment(
                      value: DemandaTipoRito.waterfall,
                      label: Text('Obra'),
                      icon: Icon(Icons.architecture_outlined),
                    ),
                  ],
                  selected: {rito},
                  onSelectionChanged: (s) {
                    if (s.isEmpty) return;
                    setSt(() => rito = s.first);
                  },
                ),
                if (usuarioRepo != null) ...[
                  const SizedBox(height: 8),
                  if (usuarioIdsMembrosDeTimes.isEmpty)
                    Text(
                      'Responsável: inclua usuários em Gestão de times para poder escolher.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Responsável pela entrega',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          if (respNome != null)
                            Chip(
                              label: Text(respNome!,
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              onDeleted: () => setSt(() {
                                respId = null;
                                respNome = null;
                              }),
                            ),
                          TextButton.icon(
                            onPressed: () async {
                              final u = await showUsuarioResponsavelPicker(
                                context,
                                usuarioRepo,
                                usuarioIdsMembrosDeTimes: usuarioIdsMembrosDeTimes,
                              );
                              if (u?.id != null) {
                                setSt(() {
                                  respId = u!.id;
                                  respNome = u.nome;
                                });
                              }
                            },
                            icon: const Icon(Icons.person_search_outlined,
                                size: 18),
                            label: Text(respNome == null ? 'Definir' : 'Alterar'),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (usuarioIdsMembrosDeTimes.isEmpty)
                    Text(
                      'Responsável pela aprovação: inclua usuários em Gestão de times.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Responsável pela aprovação (homologação)',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          if (apNome != null)
                            Chip(
                              label: Text(apNome!,
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              onDeleted: () => setSt(() {
                                apId = null;
                                apNome = null;
                              }),
                            ),
                          TextButton.icon(
                            onPressed: () async {
                              final u = await showUsuarioResponsavelPicker(
                                context,
                                usuarioRepo,
                                usuarioIdsMembrosDeTimes: usuarioIdsMembrosDeTimes,
                              );
                              if (u?.id != null) {
                                setSt(() {
                                  apId = u!.id;
                                  apNome = u.nome;
                                });
                              }
                            },
                            icon: const Icon(Icons.verified_user_outlined, size: 18),
                            label: Text(apNome == null ? 'Definir' : 'Alterar'),
                          ),
                        ],
                      ),
                    ),
                ],
                if (arvorePlano != null) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: depOnDemandId,
                    decoration: const InputDecoration(
                      labelText: 'Só concluir esta entrega após finalizar a entrega',
                      helperText:
                          'Opcional. Exige o término da outra entrega (todas as tarefas concluídas) antes desta.',
                    ),
                    items: dropdownEntregasPredecessoras(
                      arvorePlano,
                      excluirDemandId: existente?.id,
                    ),
                    onChanged: (v) => setSt(() => depOnDemandId = v),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: riscoVinculadoId,
                    decoration: const InputDecoration(
                      labelText: 'Risco vinculado (matriz)',
                      helperText:
                          'Associe um risco cadastrado na aba Riscos do workspace.',
                    ),
                    items: dropdownRiscosMatriz(arvorePlano),
                    onChanged: (v) => setSt(() => riscoVinculadoId = v),
                  ),
                ],
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: area.dataInicio,
                      paiFim: area.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(
                          ini, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: area.dataInicio,
                          paiFim: area.dataFim,
                          entidade: 'Demanda',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: area.dataInicio,
                      paiFim: area.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(
                          fim, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: area.dataInicio,
                          paiFim: area.dataFim,
                          entidade: 'Demanda',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Data limite crítica (entrega)'),
                  subtitle: Text(
                    dataLimite == null ? 'Opcional' : _fmt(dataLimite!),
                  ),
                  trailing: dataLimite != null
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          tooltip: 'Remover',
                          onPressed: () => setSt(() => dataLimite = null),
                        )
                      : null,
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: area.dataInicio,
                      paiFim: area.dataFim,
                    );
                    final base = dataLimite ?? fim;
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(
                          base, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) setSt(() => dataLimite = d);
                  },
                ),
                if (erro != null)
                  Text(erro!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: area.dataInicio,
                  paiFim: area.dataFim,
                  entidade: 'Demanda',
                );
                if (nome.text.trim().isEmpty) {
                  setSt(() => erro = 'Informe o nome.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                Navigator.pop(
                  ctx,
                  ProjectDemandModel(
                    id: existente?.id ?? '',
                    areaId: area.id,
                    nome: nome.text.trim(),
                    descricao:
                        desc.text.trim().isEmpty ? null : desc.text.trim(),
                    tipoRito: rito,
                    dataInicio: ini,
                    dataFim: fim,
                    responsavelId: respId,
                    responsavelNome: respNome,
                    criteriosDeAceite: _textoCampoOpcional(criteriosAceite.text),
                    responsavelAprovacaoId: apId,
                    responsavelAprovacaoNome: apNome,
                    dataLimite: dataLimite,
                    riscoVinculadoId: riscoVinculadoId,
                    dependsOnDemandId: depOnDemandId,
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

/// Responsáveis únicos já definidos em etapas, entregas ou tarefas do [tree].
Map<String, String> responsaveisUnicosDoPlano(ProjectTree? tree) {
  final out = <String, String>{};
  if (tree == null) return out;
  void put(String? id, String? nome) {
    if (id == null || id.isEmpty) return;
    final n = nome?.trim();
    if (n == null || n.isEmpty) return;
    out[id] = n;
  }

  for (final at in tree.areas) {
    put(at.area.responsavelId, at.area.responsavelNome);
    for (final dt in at.demands) {
      put(dt.demand.responsavelId, dt.demand.responsavelNome);
      put(dt.demand.responsavelAprovacaoId, dt.demand.responsavelAprovacaoNome);
      for (final tk in dt.tasks) {
        put(tk.responsavelId, tk.responsavelNome);
      }
    }
  }
  return out;
}

/// Restringe a quem está em times (crivo do módulo). Se [usuarioIdsMembrosDeTimes] estiver vazio, retorna vazio.
Map<String, String> responsaveisPlanoVisiveisParaTarefa(
  Map<String, String> doPlano,
  Set<String> usuarioIdsMembrosDeTimes,
) {
  if (usuarioIdsMembrosDeTimes.isEmpty) return {};
  return {
    for (final e in doPlano.entries)
      if (usuarioIdsMembrosDeTimes.contains(e.key)) e.key: e.value
  };
}

Future<TaskProjetoModel?> showTarefaFormDialog(
  BuildContext context, {
  required ProjectDemandModel demanda,
  required Set<String> usuarioIdsMembrosDeTimes,
  TaskProjetoModel? existente,
  UsuarioRepository? usuarioRepo,

  /// id -> nome: pessoas já responsáveis em alguma etapa/entrega/tarefa (filtrado por times no chamador).
  Map<String, String> responsaveisRapidosDoPlano = const {},
  ProjectTree? arvorePlano,
}) async {
  final titulo = TextEditingController(text: existente?.titulo ?? '');
  final desc = TextEditingController(text: existente?.descricao ?? '');
  final porQue = TextEditingController(text: existente?.porQue ?? '');
  final onde = TextEditingController(text: existente?.onde ?? '');
  final como = TextEditingController(text: existente?.como ?? '');
  final quanto = TextEditingController(
    text: existente?.quanto != null
        ? formatarMoedaBr(existente!.quanto!)
        : '',
  );
  final estimativaEsforco =
      TextEditingController(text: existente?.estimativaEsforco ?? '');
  final impedimentoTexto =
      TextEditingController(text: existente?.impedimentoTexto ?? '');
  TaskStatusProjeto st = existente?.status ?? TaskStatusProjeto.aberta;
  DateTime ini = existente?.dataInicio ?? demanda.dataInicio;
  DateTime fim = existente?.dataFim ?? demanda.dataFim;
  String? erro;
  String? respId = existente?.responsavelId;
  String? respNome = existente?.responsavelNome;
  String? depOnDemandId = existente?.dependsOnDemandId;
  var temImpedimento = existente?.temImpedimento ?? false;
  var mostrar5w2h = false;

  return showDialog<TaskProjetoModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(existente == null ? 'Nova tarefa' : 'Editar tarefa'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titulo,
                  decoration: const InputDecoration(labelText: 'Título'),
                ),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                const SizedBox(height: 4),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('5W2H (opcional)'),
                  subtitle: Text(
                    'O quê, quem e quando já estão acima (título, descrição, responsável e datas). '
                    'Abra para preencher por quê, onde, como e quanto.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  trailing: Icon(
                    mostrar5w2h ? Icons.expand_less : Icons.expand_more,
                  ),
                  onTap: () => setSt(() => mostrar5w2h = !mostrar5w2h),
                ),
                TextField(
                  controller: estimativaEsforco,
                  decoration: const InputDecoration(
                    labelText: 'Estimativa de esforço',
                    hintText: 'Ex.: 8h, 3 SP',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Impedimento'),
                  subtitle: const Text(
                    'Marque se a tarefa está travada e bloqueia a entrega.',
                  ),
                  value: temImpedimento,
                  onChanged: (v) => setSt(() => temImpedimento = v),
                ),
                if (temImpedimento)
                  TextField(
                    controller: impedimentoTexto,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Descrição do impedimento',
                      alignLabelWithHint: true,
                    ),
                  ),
                if (mostrar5w2h) ...[
                  TextField(
                    controller: porQue,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Por quê?',
                      hintText: 'Motivo ou objetivo da tarefa',
                    ),
                  ),
                  TextField(
                    controller: onde,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Onde?',
                      hintText: 'Local, sistema ou canal',
                    ),
                  ),
                  TextField(
                    controller: como,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Como?',
                      hintText: 'Método, ferramentas ou passos',
                    ),
                  ),
                  TextField(
                    controller: quanto,
                    keyboardType: TextInputType.number,
                    inputFormatters: [MoedaBrInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Quanto?',
                      hintText: '0.000,00',
                      prefixText: 'R\$ ',
                      helperText:
                          'Valor em reais (somado no total do projeto)',
                    ),
                  ),
                ],
                if (usuarioRepo != null) ...[
                  const SizedBox(height: 8),
                  if (usuarioIdsMembrosDeTimes.isEmpty)
                    Text(
                      'Responsável: inclua usuários em Gestão de times para poder escolher.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    )
                  else ...[
                    Text(
                      'Responsável pela tarefa',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    if (responsaveisRapidosDoPlano.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Quem já figura como responsável em alguma etapa, entrega ou tarefa do plano — selecione sem buscar.',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                      const SizedBox(height: 8),
                      Builder(
                        builder: (context) {
                          final sorted = responsaveisRapidosDoPlano.entries.toList()
                            ..sort(
                              (a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()),
                            );
                          final orphanBusca = respId != null &&
                              respId!.isNotEmpty &&
                              !responsaveisRapidosDoPlano.containsKey(respId);
                          return InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Envolvidos no plano',
                              border: OutlineInputBorder(),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String?>(
                                isExpanded: true,
                                value: respId,
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('Não definir'),
                                  ),
                                  ...sorted.map(
                                    (e) => DropdownMenuItem<String?>(
                                      value: e.key,
                                      child: Text(e.value, overflow: TextOverflow.ellipsis),
                                    ),
                                  ),
                                  if (orphanBusca)
                                    DropdownMenuItem<String?>(
                                      value: respId,
                                      child: Text(
                                        respNome ?? respId!,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (v) => setSt(() {
                                  respId = v;
                                  respNome = v == null
                                      ? null
                                      : (responsaveisRapidosDoPlano[v] ?? respNome);
                                }),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (responsaveisRapidosDoPlano.isEmpty && respNome != null)
                            Chip(
                              label: Text(
                                respNome!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onDeleted: () => setSt(() {
                                respId = null;
                                respNome = null;
                              }),
                            ),
                          TextButton.icon(
                            onPressed: () async {
                              final u = await showUsuarioResponsavelPicker(
                                context,
                                usuarioRepo,
                                usuarioIdsMembrosDeTimes: usuarioIdsMembrosDeTimes,
                              );
                              if (u?.id != null) {
                                setSt(() {
                                  respId = u!.id;
                                  respNome = u.nome;
                                });
                              }
                            },
                            icon: const Icon(Icons.person_search_outlined, size: 18),
                            label: Text(
                              responsaveisRapidosDoPlano.isEmpty
                                  ? (respNome == null ? 'Definir' : 'Alterar')
                                  : 'Outro membro de time (buscar)',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (arvorePlano != null) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: depOnDemandId,
                    decoration: const InputDecoration(
                      labelText: 'Só concluir esta tarefa após finalizar a entrega',
                      helperText:
                          'Opcional. Exige o término da entrega escolhida (todas as suas tarefas concluídas).',
                    ),
                    items: dropdownEntregasPredecessoras(
                      arvorePlano,
                      excluirDemandId: demanda.id,
                    ),
                    onChanged: (v) => setSt(() => depOnDemandId = v),
                  ),
                ],
                DropdownButtonFormField<TaskStatusProjeto>(
                  initialValue: st,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: TaskStatusProjeto.values
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(_rotuloStatusTarefa(s)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) =>
                      setSt(() => st = v ?? TaskStatusProjeto.aberta),
                ),
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: demanda.dataInicio,
                      paiFim: demanda.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(
                          ini, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: demanda.dataInicio,
                          paiFim: demanda.dataFim,
                          entidade: 'Tarefa',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: demanda.dataInicio,
                      paiFim: demanda.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(
                          fim, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: demanda.dataInicio,
                          paiFim: demanda.dataFim,
                          entidade: 'Tarefa',
                        );
                      });
                    }
                  },
                ),
                if (erro != null)
                  Text(erro!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: demanda.dataInicio,
                  paiFim: demanda.dataFim,
                  entidade: 'Tarefa',
                );
                if (titulo.text.trim().isEmpty) {
                  setSt(() => erro = 'Informe o título.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                Navigator.pop(
                  ctx,
                  TaskProjetoModel(
                    id: existente?.id ?? '',
                    demandId: demanda.id,
                    titulo: titulo.text.trim(),
                    descricao:
                        desc.text.trim().isEmpty ? null : desc.text.trim(),
                    porQue: _textoCampoOpcional(porQue.text),
                    onde: _textoCampoOpcional(onde.text),
                    como: _textoCampoOpcional(como.text),
                    quanto: moedaBrParaDoubleOpcional(quanto.text),
                    estimativaEsforco: _textoCampoOpcional(estimativaEsforco.text),
                    temImpedimento: temImpedimento,
                    impedimentoTexto: temImpedimento
                        ? _textoCampoOpcional(impedimentoTexto.text)
                        : null,
                    status: st,
                    dataInicio: ini,
                    dataFim: fim,
                    responsavelId: respId,
                    responsavelNome: respNome,
                    dependsOnDemandId: depOnDemandId,
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

/// Após cada tarefa criada com sucesso, pergunta se deseja abrir de novo o formulário
/// para a mesma entrega (evita clicar em "Nova tarefa" e reexpandir a árvore a cada item).
Future<void> fluxoNovaTarefaComOpcaoRepetir({
  required BuildContext context,
  required ProjectDemandModel demanda,
  required Set<String> usuarioIdsMembrosDeTimes,
  required UsuarioRepository usuarioRepo,
  required Future<void> Function(TaskProjetoModel tk) persistir,
  Future<void> Function(Object e)? onErro,
  Map<String, String> responsaveisRapidosDoPlano = const {},

  /// Se informado, é chamado antes de cada abertura do formulário (ex.: após salvar, o plano recarrega e novos envolvidos aparecem).
  Map<String, String> Function()? responsaveisRapidosResolver,
  ProjectTree? arvorePlano,
}) async {
  while (true) {
    if (!context.mounted) return;
    final rapidos = responsaveisRapidosResolver?.call() ?? responsaveisRapidosDoPlano;
    final tk = await showTarefaFormDialog(
      context,
      demanda: demanda,
      usuarioIdsMembrosDeTimes: usuarioIdsMembrosDeTimes,
      usuarioRepo: usuarioRepo,
      responsaveisRapidosDoPlano: rapidos,
      arvorePlano: arvorePlano,
    );
    if (tk == null) return;
    try {
      await persistir(tk);
    } catch (e) {
      if (onErro != null) await onErro(e);
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tarefa criada.')),
    );
    final continuar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cadastrar outra tarefa?'),
        content: Text(
          'Incluir outra tarefa na entrega "${demanda.nome}"?\n\n'
          'Você continua no mesmo fluxo, sem precisar clicar de novo em "Nova tarefa".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Não'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sim, cadastrar outra'),
          ),
        ],
      ),
    );
    if (continuar != true) return;
  }
}

String _fmt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String _rotuloStatusTarefa(TaskStatusProjeto s) {
  switch (s) {
    case TaskStatusProjeto.aberta:
      return 'Aberta';
    case TaskStatusProjeto.emAndamento:
      return 'Em andamento';
    case TaskStatusProjeto.impedida:
      return 'Impedida';
    case TaskStatusProjeto.revisao:
      return 'Em revisão';
    case TaskStatusProjeto.concluida:
      return 'Concluída';
  }
}
